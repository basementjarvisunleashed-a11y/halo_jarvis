# Model tiers: handle anything without breaking the 2B epic path.
# 2B epic is default and untouched; bigger tiers only shrink answer
# budget/context/session so latency stays HUD-shaped on slower decode.
from __future__ import annotations

import re
from dataclasses import dataclass

# quant -> bytes/param (GGUF effective, incl. overhead approx)
QUANT_BPP = {"q2": 0.35, "q3": 0.45, "q4": 0.58, "q5": 0.70, "q6": 0.82,
             "q8": 1.06, "f16": 2.0, "bf16": 2.0}


@dataclass(frozen=True)
class Tier:
    name: str
    max_params_b: float
    max_tokens: int        # cap; mode caps still apply below this
    context_tokens: int
    session_turns: int
    image_max_dim: int     # phone resize target; OCR exception 640
    kv_quant: str
    note: str


TIERS = (
    Tier("epic-2b", 2.5, 64, 4096, 2, 512, "q8_0",
         "Resident crown: abliterated Qwen3.5-2B Q4_K_M, MTP on."),
    Tier("plus-4b", 5.0, 56, 4096, 2, 512, "q8_0",
         "4B Q4 fits 6GB with mmproj; decode ~half of 2B."),
    Tier("pro-8b", 9.0, 48, 3072, 1, 448, "q4_0",
         "8B Q4 needs ~5GB weights alone: mmproj/KV squeeze on 6GB, "
         "prefer 12GB+ GPU or CPU-offload accepted."),
    Tier("max-14b+", 999.0, 40, 2048, 1, 384, "q4_0",
         "14B+ is a bigger-GPU tier; gateway stays HUD-short."),
)


def tier_for_params(params_b: float) -> Tier:
    for tier in TIERS:
        if params_b <= tier.max_params_b:
            return tier
    return TIERS[-1]


_PARAM_RE = re.compile(r"(\d+(?:\.\d+)?)\s*b\b", re.IGNORECASE)


def params_from_model_id(model_id: str) -> float | None:
    m = _PARAM_RE.search(model_id or "")
    return float(m.group(1)) if m else None


def tier_for_model(model_id: str, override: str = "") -> Tier:
    if override:
        for tier in TIERS:
            if tier.name == override.strip().lower():
                return tier
    params = params_from_model_id(model_id)
    return tier_for_params(params) if params else TIERS[0]


def vram_budget_gb(params_b: float, quant: str = "q4", context: int = 4096,
                   mmproj_gb: float = 0.67, kv_quant: str = "q8_0",
                   layers: int = 28, kv_heads: int = 8, head_dim: int = 128) -> dict:
    """Rough VRAM budget. KV = 2(K+V)*layers*kv_heads*head_dim*ctx*bytes.
    Estimates, not proof: verify with nvidia-smi after load."""
    q = quant.lower().split("_")[0]
    weights = params_b * QUANT_BPP.get(q, 0.58)
    kv_bytes = 1.0 if kv_quant.startswith("q8") else 0.5
    if kv_quant.startswith(("f16", "bf16")):
        kv_bytes = 2.0
    kv = 2 * layers * kv_heads * head_dim * context * kv_bytes / 1e9
    overhead = 0.35  # CUDA context, activations, fragmentation
    total = weights + mmproj_gb + kv + overhead
    return {"weights_gb": round(weights, 2), "mmproj_gb": mmproj_gb,
            "kv_gb": round(kv, 2), "overhead_gb": overhead,
            "total_gb": round(total, 2),
            "fits_6gb": total <= 5.7, "fits_12gb": total <= 11.5}
