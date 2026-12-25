# Gateway config: env-driven, epic-speed defaults (max_tokens 64).
# Secrets never live here; DPAPI file on Windows, env elsewhere.
from __future__ import annotations

import os
from dataclasses import dataclass


def _bool(name: str, default: bool = False) -> bool:
    value = os.getenv(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


def _int(name: str, default: int) -> int:
    try:
        return int(os.getenv(name, str(default)))
    except ValueError:
        return default


@dataclass(frozen=True)
class Config:
    host: str = "127.0.0.1"
    port: int = 8765
    bridge_token: str = ""
    allow_no_auth: bool = False
    unsloth_base_url: str = "http://127.0.0.1:8888/v1"
    unsloth_api_key: str = ""
    unsloth_model: str = ""
    mock_model: bool = False
    upstream_timeout_seconds: int = 120
    max_body_bytes: int = 8 * 1024 * 1024
    max_image_bytes: int = 4 * 1024 * 1024
    max_prompt_chars: int = 8000
    session_turns: int = 2  # history diet: fewer prefill tokens
    max_tokens: int = 64
    temperature: float = 0.2  # epic-speed: less sampling wander, shorter answers
    model_cache_seconds: int = 300
    rate_limit_per_minute: int = 120
    max_concurrent_asks: int = 2
    mock_token_delay_ms: int = 0
    pairing_code: str = ""
    index_root: str = ""  # repo/docs tree for indexed search
    audit_path: str = ""  # optional JSONL audit log path
    # Epic-speed Halo model: small vision model entirely on 6GB GPU.
    halo_model_name: str = "unsloth/Qwen3-VL-4B-Instruct-GGUF:Q4_K_M"
    model_context_tokens: int = 4096
    history_answer_chars: int = 320
    history_user_chars: int = 240
    warmup_interval_seconds: int = 120  # epic-speed: keep model/conn hot
    model_tier: str = ""  # epic-2b|plus-4b|pro-8b|max-14b+; blank=auto
    prompt_cache_hint: bool = True  # cache_prompt for llama.cpp/Unsloth
    vision_warmup: bool = True  # explicit warmup generates text+vision
    # Static-first, prefix-cache friendly: never interpolate time/user data.
    system_prompt: str = (
        "Jarvis on Halo glasses. First sentence <=12 words. "
        "1-3 short sentences total. Image: visible facts only, flag doubt. "
        "Never claim an action happened without proof."
    )

    @classmethod
    def from_env(cls) -> "Config":
        return cls(
            host=os.getenv("HALO_GATEWAY_HOST", "127.0.0.1"),
            port=_int("HALO_GATEWAY_PORT", 8765),
            bridge_token=os.getenv("HALO_BRIDGE_TOKEN", ""),
            allow_no_auth=_bool("HALO_ALLOW_NO_AUTH", False),
            unsloth_base_url=os.getenv(
                "UNSLOTH_BASE_URL", "http://127.0.0.1:8888/v1"
            ).rstrip("/"),
            unsloth_api_key=os.getenv("UNSLOTH_API_KEY", ""),
            unsloth_model=os.getenv("UNSLOTH_MODEL", ""),
            mock_model=_bool("HALO_MOCK_MODEL", False),
            upstream_timeout_seconds=_int("HALO_UPSTREAM_TIMEOUT_SECONDS", 120),
            max_body_bytes=_int("HALO_MAX_BODY_BYTES", 8 * 1024 * 1024),
            max_image_bytes=_int("HALO_MAX_IMAGE_BYTES", 4 * 1024 * 1024),
            max_prompt_chars=_int("HALO_MAX_PROMPT_CHARS", 8000),
            session_turns=_int("HALO_SESSION_TURNS", 2),
            max_tokens=_int("HALO_MAX_TOKENS", 64),
            temperature=float(os.getenv("HALO_TEMPERATURE", "0.2")),
            model_cache_seconds=_int("HALO_MODEL_CACHE_SECONDS", 300),
            rate_limit_per_minute=_int("HALO_RATE_LIMIT_PER_MINUTE", 120),
            max_concurrent_asks=_int("HALO_MAX_CONCURRENT_ASKS", 2),
            mock_token_delay_ms=_int("HALO_MOCK_TOKEN_DELAY_MS", 0),
            pairing_code=os.getenv("HALO_PAIRING_CODE", ""),
            index_root=os.getenv("HALO_INDEX_ROOT", ""),
            audit_path=os.getenv("HALO_AUDIT_PATH", ""),
            halo_model_name=os.getenv(
                "HALO_MODEL_NAME", "unsloth/Qwen3-VL-4B-Instruct-GGUF:Q4_K_M"
            ),
            model_context_tokens=_int("HALO_MODEL_CONTEXT_TOKENS", 4096),
            history_answer_chars=_int("HALO_HISTORY_ANSWER_CHARS", 320),
            history_user_chars=_int("HALO_HISTORY_USER_CHARS", 240),
            warmup_interval_seconds=_int("HALO_WARMUP_INTERVAL_SECONDS", 120),
            model_tier=os.getenv("HALO_MODEL_TIER", ""),
            prompt_cache_hint=_bool("HALO_PROMPT_CACHE_HINT", True),
            vision_warmup=_bool("HALO_VISION_WARMUP", True),
            system_prompt=os.getenv("HALO_SYSTEM_PROMPT", cls.system_prompt),
        )

    def validate(self) -> None:
        if not self.bridge_token and not self.allow_no_auth:
            raise ValueError(
                "HALO_BRIDGE_TOKEN is required. Set HALO_ALLOW_NO_AUTH=1 only for local tests."
            )
        if self.host not in {"127.0.0.1", "localhost", "::1"} and not self.bridge_token:
            raise ValueError("Refusing non-loopback bind without HALO_BRIDGE_TOKEN.")
