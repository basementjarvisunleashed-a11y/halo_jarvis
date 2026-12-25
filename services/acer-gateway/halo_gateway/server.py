from __future__ import annotations

import base64
import binascii
import hmac
import json
import re
import socket
import threading
import time
import uuid
from collections import defaultdict, deque
from dataclasses import replace
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any, Iterator
from urllib.parse import parse_qs, urlparse

from . import __version__
from .config import Config
from .tools import TOOL_LINE, TOOL_NAMES, TOOL_SYSTEM_SUFFIX, ToolError, ToolRunner, deterministic_tool, format_tool_result
from .console import CONSOLE_HTML
from .engineering import (AuditLog, MemoryCardStore, SearchIndex, TaskStore, TokenStore,
                          UploadStore, sandbox_probe)
from .answers import OCR_SUFFIX, apply_shape, currency_check, detect_shape, is_ocr_prompt
from .images import image_dimensions, resize_advice
from .tiers import tier_for_model
from .unsloth import UnslothClient, UpstreamError


# Jarvis modes: name -> (short static suffix, HUD limit, max_tokens).
# Static-first prompts: base + suffix is byte-identical per mode, so the
# upstream prefix/KV cache hits; history and user turn come after.
JARVIS_MODES: dict[str, tuple[str, int]] = {
    "rea": ("REA: seen facts, risks, next action. Never invent price/owner/legal facts.", 280),
    "bench": ("Bench: one safe step, tool + check, warn before irreversible.", 240),
    "stack": ("Stack: read-only status only, from supplied data. No spend/seed/password actions.", 200),
    "drill": ("Drill: Security+ teach-back. One short question or grade + hook.", 280),
    "family": ("Family: warm, simple, child-safe, short.", 200),
    "translate": ("Translate: translation first, one usage line max.", 280),
    "compass": ("Compass: direction, landmark, next turn. Fewest words.", 160),
    "memory": ("Memory: supplied facts only, label doubt, never fabricate.", 240),
}
MODE_MAX_TOKENS = {"rea": 160, "bench": 160, "stack": 120, "drill": 80,
                   "family": 100, "translate": 60, "compass": 40, "memory": 120,
                   "text": 160, "voice": 120, "vision": 160}
BASE_MODES = {"text", "voice", "vision"}
ALL_MODES = BASE_MODES | set(JARVIS_MODES)

SESSIONS: dict[str, deque[dict[str, Any]]] = {}
SESSION_LOCK = threading.Lock()
RATE: dict[str, deque[float]] = defaultdict(deque)
RATE_LOCK = threading.Lock()


_WS = re.compile(r"\s+")


def display_text(answer: str, limit: int = 280) -> str:
    # Fast path: only the head can survive truncation, so never regex the
    # whole answer. Fall back to full normalisation only when long
    # whitespace runs make the head too short to decide.
    if len(answer) > limit:
        head = _WS.sub(" ", answer[: limit + 64]).strip()
        if len(head) > limit:
            cut = head[: limit - 1].rsplit(" ", 1)[0].rstrip(" ,;:")
            return f"{cut}…"
    compact = _WS.sub(" ", answer).strip()
    if len(compact) <= limit:
        return compact
    cut = compact[: limit - 1].rsplit(" ", 1)[0].rstrip(" ,;:")
    return f"{cut}…"


def validate_image(value: Any, max_bytes: int) -> str | None:
    if value in (None, ""):
        return None
    if not isinstance(value, str):
        raise ValueError("image_base64 must be a string.")
    encoded = value.split(",", 1)[1] if value.startswith("data:") and "," in value else value
    try:
        raw = base64.b64decode(encoded, validate=True)
    except (binascii.Error, ValueError) as exc:
        raise ValueError("image_base64 is not valid base64.") from exc
    if len(raw) > max_bytes:
        raise ValueError(f"Image exceeds {max_bytes} bytes.")
    if raw.startswith(b"\xff\xd8\xff"):
        mime = "image/jpeg"
    elif raw.startswith(b"\x89PNG\r\n\x1a\n"):
        mime = "image/png"
    elif raw.startswith((b"GIF87a", b"GIF89a")):
        mime = "image/gif"
    elif raw.startswith(b"RIFF") and raw[8:12] == b"WEBP":
        mime = "image/webp"
    else:
        raise ValueError("Unsupported image type. Use JPEG, PNG, GIF, or WebP.")
    return f"data:{mime};base64,{encoded}"


class HaloGateway:
    def __init__(self, config: Config):
        config.validate()
        self.config = config
        self.client = UnslothClient(config)
        self.started_at = time.time()
        self.ask_slots = threading.BoundedSemaphore(max(1, config.max_concurrent_asks))
        self.metrics_lock = threading.Lock()
        self.pairing_used = False
        self.metrics = {"asks": 0, "errors": 0, "latency_ms_total": 0, "ttft_ms_total": 0, "streams": 0, "tool_calls": 0}
        self.tool_runner = ToolRunner()  # injectable in tests (fake search)
        # MuseLink-extracted engineering (third_party/muselink, MIT):
        self.tokens = TokenStore()
        self.tasks = TaskStore()
        self.uploads = UploadStore(max_bytes=config.max_image_bytes)
        self.index = SearchIndex(config.index_root)
        self.audit = AuditLog(config.audit_path)
        self.memory = MemoryCardStore()  # epic: veil-gated memory cards
        self._system_by_mode = {
            mode: config.system_prompt + f" {suffix}"
            for mode, (suffix, _limit) in JARVIS_MODES.items()
        }
        self._hud_by_mode = {mode: limit for mode, (_s, limit) in JARVIS_MODES.items()}
        # Tier cap: bigger model = shorter HUD answers, never longer.
        # 2B epic cap 64 == config default, so epic path is unchanged.
        self.tier = tier_for_model(config.unsloth_model or config.halo_model_name,
                                   config.model_tier)
        cap = min(config.max_tokens, self.tier.max_tokens)
        # Per-mode clients carry per-mode max_tokens (client reads config).
        self._client_by_mode = {
            mode: UnslothClient(replace(config, max_tokens=min(cap, mt)))
            for mode, mt in MODE_MAX_TOKENS.items()
        }

    def status(self) -> dict[str, Any]:
        upstream: dict[str, Any] = {"reachable": False}
        try:
            models = self.client.models().get("data") or []
            upstream = {
                "reachable": True,
                "models": [str(m.get("id")) for m in models if isinstance(m, dict) and m.get("id")],
                "configured_model": self.config.unsloth_model or None,
                "mock": self.config.mock_model,
            }
        except UpstreamError as exc:
            upstream = {"reachable": False, "error": str(exc), "mock": self.config.mock_model}
        return {
            "service": "halo-jarvis-acer-gateway",
            "version": __version__,
            "uptime_seconds": round(time.time() - self.started_at, 1),
            "unsloth_base_url": self.config.unsloth_base_url,
            "upstream": upstream,
            "metrics": self.metrics_snapshot(),
            "modes": sorted(ALL_MODES),
            "tools": list(TOOL_NAMES),
            "engineering": ["binary-photo", "chunked-upload", "idempotent-tasks",
                            "dag-feed", "indexed-search", "scoped-tokens",
                            "timed-grants", "approval-tiers", "fail-closed-exec",
                            "memory-cards", "vision-warmup", "ocr-640",
                            "model-tiers", "image-resize-advice",
                            "prompt-cache-hint", "answer-shape", "ocr-currency-guard",
                            "vision-warmup-generation"],
            "model_tier": {"name": self.tier.name,
                           "max_tokens": self.tier.max_tokens,
                           "context_tokens": self.tier.context_tokens,
                           "image_max_dim": self.tier.image_max_dim,
                           "kv_quant": self.tier.kv_quant,
                           "note": self.tier.note},
            "limits": {
                "max_tokens": min(self.config.max_tokens, self.tier.max_tokens),
                "mode_max_tokens": {m: min(self.config.max_tokens, mt) for m, mt in MODE_MAX_TOKENS.items()},
                "warmup_interval_seconds": self.config.warmup_interval_seconds,
                "session_turns": self.config.session_turns,
                "max_concurrent_asks": self.config.max_concurrent_asks,
            },
        }

    def metrics_snapshot(self) -> dict[str, Any]:
        with self.metrics_lock:
            m = dict(self.metrics)
        asks = max(1, m["asks"])
        streams = max(1, m["streams"])
        m["avg_latency_ms"] = round(m["latency_ms_total"] / asks)
        m["avg_ttft_ms"] = round(m["ttft_ms_total"] / streams) if m["streams"] else None
        return m

    def _record(self, latency_ms: int, ttft_ms: int | None = None, error: bool = False) -> None:
        with self.metrics_lock:
            self.metrics["asks"] += 1
            self.metrics["latency_ms_total"] += latency_ms
            if error:
                self.metrics["errors"] += 1
            if ttft_ms is not None:
                self.metrics["streams"] += 1
                self.metrics["ttft_ms_total"] += ttft_ms

    def _prepare(self, payload: dict[str, Any]):
        prompt = payload.get("prompt")
        if not isinstance(prompt, str) or not prompt.strip():
            raise ValueError("prompt is required.")
        prompt = prompt.strip()
        if len(prompt) > self.config.max_prompt_chars:
            raise ValueError(f"prompt exceeds {self.config.max_prompt_chars} characters.")
        mode = str(payload.get("mode") or "text").lower()
        if mode not in ALL_MODES:
            raise ValueError(f"mode must be one of: {', '.join(sorted(ALL_MODES))}.")
        session_id = str(payload.get("session_id") or "default")[:128]
        use_tools = payload.get("tools", False)
        if not isinstance(use_tools, bool):
            raise ValueError("tools must be a boolean.")
        self._last_image_advice = None
        image_url = validate_image(payload.get("image_base64"), self.config.max_image_bytes)
        raw_img = base64.b64decode(image_url.split(",", 1)[1]) if image_url else None
        if not image_url and payload.get("photo_id"):
            found = self.uploads.get_photo(str(payload["photo_id"]))
            if not found:
                raise ValueError("unknown or expired photo_id; re-upload the photo.")
            raw_img, mime = found
            image_url = f"data:{mime};base64,{base64.b64encode(raw_img).decode()}"
        ocr = bool(image_url) and is_ocr_prompt(prompt)
        if image_url and raw_img:
            dims = image_dimensions(raw_img)
            target = 640 if ocr else self.tier.image_max_dim  # 640 enforced for OCR
            self._last_image_advice = resize_advice(dims, target)
            if ocr and dims and max(dims) < 640 and not self._last_image_advice:
                self._last_image_advice = (
                    f"OCR image {dims[0]}x{dims[1]} below 640px; re-capture "
                    "at 640px for price/document exactness")
        shape = detect_shape(prompt, payload.get("answer_shape"))
        if mode == "vision" and not image_url:
            raise ValueError("vision mode requires image_base64 or photo_id.")
        if image_url:
            user_content: Any = [
                {"type": "text", "text": prompt + (OCR_SUFFIX if ocr else "")},
                {"type": "image_url", "image_url": {"url": image_url}},
            ]
            history_content = prompt + " [image supplied]"
        else:
            user_content = prompt
            history_content = prompt
        with SESSION_LOCK:
            history = list(SESSIONS.get(session_id, ()))
        hud_limit = self._hud_by_mode.get(mode, 280)
        system = self._system_by_mode.get(mode, self.config.system_prompt)
        messages: list[dict[str, Any]] = [
            {"role": "system", "content": system},
            *history,
            {"role": "user", "content": user_content},
        ]
        return prompt, mode, session_id, history_content, self._client_by_mode[mode], use_tools, messages, hud_limit, shape, ocr

    def _remember(self, session_id: str, history_content: str, answer: str) -> None:
        with SESSION_LOCK:
            turns = SESSIONS.setdefault(
                session_id, deque(maxlen=max(2, self.config.session_turns * 2))
            )
            # History diet: truncated turns = fewer prefill tokens next ask.
            turns.append({"role": "user", "content": history_content[: self.config.history_user_chars]})
            turns.append({"role": "assistant", "content": answer[: self.config.history_answer_chars]})

    # ------------------------------------------------------------ tools
    def _run_tool(self, name: str, argument: str,
                  tools_used: list[dict[str, Any]],
                  sources: list[dict[str, str]]) -> str:
        with self.metrics_lock:
            self.metrics["tool_calls"] += 1
        try:
            result = self.tool_runner.run(name, argument)
        except ToolError as exc:
            tools_used.append({"name": name, "argument": argument[:200],
                               "ok": False, "error": str(exc)})
            return (f"[tool {name} failed: {exc}] Answer without it and "
                    "say the lookup failed; do not invent facts.")
        tools_used.append({"name": name, "argument": argument[:200], "ok": True})
        for src in result.get("sources", []):
            if src.get("url") and all(s["url"] != src["url"] for s in sources):
                sources.append({"title": str(src.get("title", ""))[:160],
                                "url": str(src["url"])})
        del sources[5:]
        return format_tool_result(result)

    def _ask_with_tools(self, client, messages, prompt):
        """Max 2 tool rounds. Deterministic trigger first (saves a model
        round on obvious search/time/math asks); else the model may emit
        one TOOL:<name>:<argument> line per round."""
        msgs = [dict(m) for m in messages]
        msgs[0] = {"role": "system",
                   "content": str(msgs[0]["content"]) + TOOL_SYSTEM_SUFFIX}
        tools_used: list[dict[str, Any]] = []
        sources: list[dict[str, str]] = []
        rounds = 0
        det = deterministic_tool(prompt)
        if det is not None:
            injected = self._run_tool(det[0], det[1], tools_used, sources)
            msgs.append({"role": "user", "content": injected})
            rounds = 1
        while True:
            answer, model = client.chat(msgs)
            match = TOOL_LINE.search(answer)
            if match is None or rounds >= 2:
                answer = TOOL_LINE.sub("", answer).strip() or answer.strip()
                return answer, model, tools_used, sources
            injected = self._run_tool(match.group(1).lower(), match.group(2),
                                      tools_used, sources)
            rounds += 1
            msgs.append({"role": "assistant", "content": answer})
            msgs.append({"role": "user", "content": injected +
                         "\nNow give the final short answer."})

    @staticmethod
    def _display_with_sources(answer: str, hud_limit: int,
                              sources: list[dict[str, str]]) -> str:
        if not sources:
            return display_text(answer, hud_limit)
        hosts: list[str] = []
        for src in sources:
            host = src["url"].split("/")[2] if "://" in src["url"] else src["url"]
            host = host.removeprefix("www.")
            if host not in hosts:
                hosts.append(host)
        suffix = " Sources: " + ", ".join(hosts[:3])
        return display_text(answer, max(40, hud_limit - len(suffix))) + suffix

    def _ask_stream_with_tools(self, prompt, mode, session_id, history_content,
                               client, messages, hud_limit):
        # Tool rounds need whole answers to detect TOOL lines, so the
        # final answer is replayed as token events; tool events first.
        if not self.ask_slots.acquire(timeout=30):
            raise UpstreamError("Gateway busy: too many concurrent asks.", status=429)
        started = time.monotonic()
        try:
            answer, model, tools_used, sources = self._ask_with_tools(
                client, messages, prompt)
        except Exception:
            self._record(round((time.monotonic() - started) * 1000), error=True)
            raise
        finally:
            self.ask_slots.release()
        latency_ms = round((time.monotonic() - started) * 1000)
        for used in tools_used:
            yield "tool", used
        words = answer.split(" ")
        for i, word in enumerate(words):
            yield "token", {"text": word if i == 0 else f" {word}"}
        self._remember(session_id, history_content, answer)
        self._record(latency_ms, latency_ms)
        yield "done", {
            "request_id": str(uuid.uuid4()),
            "answer": answer,
            "display_text": self._display_with_sources(answer, hud_limit, sources),
            "model": model,
            "mode": mode,
            "latency_ms": latency_ms,
            "ttft_ms": latency_ms,
            "tools_used": tools_used,
            "sources": sources,
        }

    def ask(self, payload: dict[str, Any]) -> dict[str, Any]:
        prompt, mode, session_id, history_content, client, use_tools, messages, hud_limit, shape, ocr = self._prepare(payload)
        if not self.ask_slots.acquire(timeout=30):
            raise UpstreamError("Gateway busy: too many concurrent asks.", status=429)
        started = time.monotonic()
        tools_used: list[dict[str, Any]] = []
        sources: list[dict[str, str]] = []
        try:
            if use_tools:
                answer, model, tools_used, sources = self._ask_with_tools(client, messages, prompt)
            else:
                answer, model = client.chat(messages)
        except Exception:
            self._record(round((time.monotonic() - started) * 1000), error=True)
            raise
        finally:
            self.ask_slots.release()
        latency_ms = round((time.monotonic() - started) * 1000)
        uncertain = ocr and currency_check(prompt, answer)
        answer = apply_shape(answer, shape)
        if uncertain and shape not in {"one_word", "number", "ok"}:
            answer += " Price uncertain - re-capture at 640px."
        self._remember(session_id, history_content, answer)
        self._record(latency_ms)
        body: dict[str, Any] = {
            "request_id": str(uuid.uuid4()),
            "answer": answer,
            "display_text": self._display_with_sources(answer, hud_limit, sources),
            "model": model,
            "mode": mode,
            "latency_ms": latency_ms,
            "ttft_ms": latency_ms,
        }
        if use_tools:
            body["tools_used"] = tools_used
            body["sources"] = sources
        if getattr(self, "_last_image_advice", None):
            body["image_advice"] = self._last_image_advice
        body["model_tier"] = self.tier.name
        if shape:
            body["answer_shape"] = shape
        if ocr:
            body["ocr_uncertain"] = bool(uncertain)
        return body

    def ask_stream(self, payload: dict[str, Any]) -> Iterator[tuple[str, dict[str, Any]]]:
        prompt, mode, session_id, history_content, client, use_tools, messages, hud_limit, shape, ocr = self._prepare(payload)
        if (shape or ocr) and not use_tools:
            body = self.ask(payload)  # shaped/guarded, replayed as one token
            yield "token", {"text": body["answer"]}
            yield "done", body
            return
        if use_tools:
            yield from self._ask_stream_with_tools(
                prompt, mode, session_id, history_content, client, messages, hud_limit)
            return
        if not self.ask_slots.acquire(timeout=30):
            raise UpstreamError("Gateway busy: too many concurrent asks.", status=429)
        started = time.monotonic()
        ttft_ms: int | None = None
        parts: list[str] = []
        model = ""
        try:
            for token, model in client.chat_stream(messages):
                if ttft_ms is None:
                    ttft_ms = round((time.monotonic() - started) * 1000)
                parts.append(token)
                yield "token", {"text": token}
        except Exception:
            self._record(round((time.monotonic() - started) * 1000), ttft_ms, error=True)
            raise
        finally:
            self.ask_slots.release()
        answer = "".join(parts).strip()
        if not answer:
            raise UpstreamError("Unsloth returned an empty answer.", status=502)
        latency_ms = round((time.monotonic() - started) * 1000)
        if ttft_ms is None:
            ttft_ms = latency_ms
        self._remember(session_id, history_content, answer)
        self._record(latency_ms, ttft_ms)
        yield "done", {
            "request_id": str(uuid.uuid4()),
            "answer": answer,
            "display_text": display_text(answer, hud_limit),
            "model": model,
            "mode": mode,
            "latency_ms": latency_ms,
            "ttft_ms": ttft_ms,
        }

    def pair(self, payload: dict[str, Any]) -> dict[str, Any]:
        code = str(payload.get("code") or "")
        if not self.config.pairing_code or self.pairing_used:
            raise UpstreamError("Pairing is not open. Restart gateway with a fresh pairing code.", status=403)
        if not hmac.compare_digest(code, self.config.pairing_code):
            raise UpstreamError("Invalid pairing code.", status=401)
        self.pairing_used = True
        return {"bridge_token": self.config.bridge_token, "paired": True}

    # 1x1 white PNG: smallest valid image to wake the vision encoder.
    _WARM_PNG = ("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8"
                 "Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=")

    def warmup(self, deep: bool = True) -> dict[str, Any]:
        """Deep warmup actually generates (text + vision) so the first
        real ask does not pay cold-encoder cost (1,512ms vision, P0).
        Loop timer calls deep=False (model-id only, no GPU load)."""
        started = time.monotonic()
        try:
            model = self.client.loaded_model_id()
        except UpstreamError as exc:
            return {"ok": False, "error": str(exc),
                    "warmup_ms": round((time.monotonic() - started) * 1000)}
        out: dict[str, Any] = {"ok": True, "model": model, "deep": deep}
        if deep:
            warm = UnslothClient(replace(self.config, max_tokens=8,
                                         temperature=0.0))
            try:
                t = time.monotonic()
                warm.chat([{"role": "user", "content": "Say OK."}])
                out["generation_ms"] = round((time.monotonic() - t) * 1000)
                if self.config.vision_warmup:
                    t = time.monotonic()
                    warm.chat([{"role": "user", "content": [
                        {"type": "text", "text": "Say OK."},
                        {"type": "image_url", "image_url": {
                            "url": f"data:image/png;base64,{self._WARM_PNG}"}}]}])
                    out["vision_ms"] = round((time.monotonic() - t) * 1000)
                    out["vision_ok"] = True
            except UpstreamError as exc:
                out.update(ok=False, error=str(exc), vision_ok=False)
        out["warmup_ms"] = round((time.monotonic() - started) * 1000)
        return out


def make_handler(gateway: HaloGateway):
    _expected_auth = f"Bearer {gateway.config.bridge_token}"

    class Handler(BaseHTTPRequestHandler):
        server_version = "HaloJarvisGateway/0.2"
        protocol_version = "HTTP/1.1"

        def setup(self) -> None:  # latency: no Nagle on small replies
            super().setup()
            try:
                self.connection.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            except OSError:
                pass

        def log_message(self, fmt: str, *args: Any) -> None:
            # Access log disabled: a flushed print per request costs more
            # than the gateway work itself. Errors still print in do_POST.
            pass

        def _send(self, status: int, payload: dict[str, Any]) -> None:
            body = json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
            head = (
                f"HTTP/1.1 {status} {self.responses.get(status, ('',))[0]}\r\n"
                "Content-Type: application/json\r\n"
                f"Content-Length: {len(body)}\r\n"
                "Cache-Control: no-store\r\n\r\n"
            ).encode("ascii")
            self.wfile.write(head + body)

        def _authorized(self) -> bool:
            if gateway.config.allow_no_auth and not gateway.config.bridge_token:
                return True
            supplied = self.headers.get("Authorization", "")
            return hmac.compare_digest(supplied, _expected_auth)

        def _actor(self, scope: str) -> str | None:
            # Legacy bridge token = admin. Scoped tokens checked by scope.
            if gateway.config.allow_no_auth and not gateway.config.bridge_token:
                return "local-no-auth"
            supplied = self.headers.get("Authorization", "")
            if hmac.compare_digest(supplied, _expected_auth):
                return "bridge-admin"
            raw = supplied.removeprefix("Bearer ").strip()
            record = gateway.tokens.verify(raw, scope)
            return record["name"] if record else None

        def _rate_limited(self) -> bool:
            now = time.monotonic()
            key = self.client_address[0]
            with RATE_LOCK:
                bucket = RATE[key]
                while bucket and now - bucket[0] > 60:
                    bucket.popleft()
                if len(bucket) >= gateway.config.rate_limit_per_minute:
                    return True
                bucket.append(now)
            return False

        def _send_stream(self, payload: dict[str, Any]) -> None:
            # Validate before committing to SSE headers where possible.
            events = gateway.ask_stream(payload)
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Connection", "keep-alive")
            self.send_header("X-Accel-Buffering", "no")
            self.send_header("Transfer-Encoding", "chunked")
            self.end_headers()
            try:
                write = self.wfile.write
                flush = self.wfile.flush
                for event, data in events:
                    chunk = (
                        f"event: {event}\ndata: ".encode("ascii")
                        + json.dumps(data, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
                        + b"\n\n"
                    )
                    write(b"%X\r\n" % len(chunk) + chunk + b"\r\n")
                    flush()
            except (BrokenPipeError, ConnectionResetError):
                return
            except Exception as exc:
                try:
                    chunk = f"event: error\ndata: {json.dumps({'error': str(exc)})}\n\n".encode("utf-8")
                    self.wfile.write(f"{len(chunk):X}\r\n".encode("ascii") + chunk + b"\r\n")
                    self.wfile.flush()
                except OSError:
                    pass
            finally:
                try:
                    self.wfile.write(b"0\r\n\r\n")
                    self.wfile.flush()
                except OSError:
                    pass

        def do_GET(self) -> None:  # noqa: N802
            parsed = urlparse(self.path)
            path, query = parsed.path, parse_qs(parsed.query)
            if path == "/health":
                self._send(200, {"ok": True, "service": "halo-jarvis-acer-gateway", "version": __version__})
                return
            if path in {"/", "/console"}:
                body = CONSOLE_HTML.encode("utf-8")
                head = ("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n"
                        f"Content-Length: {len(body)}\r\nCache-Control: no-store\r\n\r\n").encode("ascii")
                self.wfile.write(head + body)
                return
            scope = "admin" if path == "/v1/halo/tokens" else "read"
            if not self._actor(scope):
                self._send(401, {"error": "unauthorized"})
                return
            try:
                if path == "/v1/models":
                    self._send(200, gateway.client.models())
                elif path == "/v1/halo/status":
                    self._send(200, gateway.status())
                elif path == "/v1/halo/feed":
                    since = int(query.get("since", ["0"])[0] or 0)
                    wait = float(query.get("wait", ["0"])[0] or 0)
                    self._send(200, gateway.tasks.feed(since, wait))
                elif path == "/v1/halo/tasks":
                    self._send(200, {"tasks": gateway.tasks.list()})
                elif path.startswith("/v1/halo/tasks/"):
                    task = gateway.tasks.get(path.rsplit("/", 1)[1])
                    self._send(200 if task else 404, task or {"error": "unknown task"})
                elif path == "/v1/halo/index/search":
                    self._send(200, gateway.index.search(query.get("q", [""])[0]))
                elif path == "/v1/halo/policy":
                    self._send(200, sandbox_probe())
                elif path == "/v1/halo/tokens":
                    self._send(200, {"tokens": gateway.tokens.list()})
                elif path == "/v1/halo/memory":
                    self._send(200, {"cards": gateway.memory.list(query.get("q", [""])[0])})
                elif path == "/v1/halo/audit":
                    self._send(200, {"entries": gateway.audit.recent()})
                else:
                    self._send(404, {"error": "not found"})
            except (ValueError, UpstreamError) as exc:
                self._send(getattr(exc, "status", 400), {"error": str(exc)})

        def _read_body(self, limit: int) -> bytes | None:
            try:
                length = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                length = -1
            if length < 0 or length > limit:
                self._send(413, {"error": "invalid or oversized body"})
                return None
            return self.rfile.read(length)

        def do_PUT(self) -> None:  # noqa: N802
            # Chunked binary upload: PUT /v1/halo/uploads/{id}/chunks/{n}
            parts = urlparse(self.path).path.strip("/").split("/")
            actor = self._actor("upload")
            if not actor:
                self._send(401, {"error": "unauthorized"})
                return
            if len(parts) != 6 or parts[:3] != ["v1", "halo", "uploads"] or parts[4] != "chunks":
                self._send(404, {"error": "not found"})
                return
            raw = self._read_body(gateway.config.max_image_bytes)
            if raw is None:
                return
            try:
                self._send(200, gateway.uploads.put_chunk(parts[3], int(parts[5]), raw))
            except ValueError as exc:
                self._send(400, {"error": str(exc)})

        def do_DELETE(self) -> None:  # noqa: N802
            path = urlparse(self.path).path
            if not self._actor("admin"):
                self._send(401, {"error": "unauthorized"})
                return
            if path.startswith("/v1/halo/tokens/"):
                ok = gateway.tokens.revoke(path.rsplit("/", 1)[1])
                gateway.audit.record("admin", "token_revoke", {"ok": ok})
                self._send(200 if ok else 404, {"revoked": ok})
                return
            self._send(404, {"error": "not found"})

        def do_POST(self) -> None:  # noqa: N802
            path = urlparse(self.path).path
            if path == "/v1/halo/photo":
                # Single-shot raw binary photo: no base64, no JSON wrap.
                actor = self._actor("upload")
                if not actor:
                    self._send(401, {"error": "unauthorized"})
                    return
                if self._rate_limited():
                    self._send(429, {"error": "rate limited"})
                    return
                raw = self._read_body(gateway.config.max_image_bytes)
                if raw is None:
                    return
                try:
                    result = gateway.uploads.put_photo(raw)
                    gateway.audit.record(actor, "photo_upload", {"bytes": result["bytes"]})
                    self._send(200, result)
                except ValueError as exc:
                    self._send(400, {"error": str(exc)})
                return
            scope_by_prefix = [
                ("/v1/halo/tasks", "tasks"), ("/v1/halo/uploads", "upload"),
                ("/v1/halo/tokens", "admin"), ("/v1/halo/grants", "admin"),
            ]
            scope = next((sc for pre, sc in scope_by_prefix if path.startswith(pre)), "ask")
            actor = None
            if path != "/v1/halo/pair":
                actor = self._actor(scope)
                if not actor:
                    self._send(401, {"error": "unauthorized"})
                    return
            if self._rate_limited():
                self._send(429, {"error": "rate limited"})
                return
            raw = self._read_body(gateway.config.max_body_bytes)
            if raw is None:
                return
            if not raw.strip() and path != "/v1/halo/warmup":
                self._send(413, {"error": "invalid or oversized body"})
                return
            try:
                payload = json.loads(raw) if raw.strip() else {}
                if not isinstance(payload, dict):
                    raise ValueError("JSON object required.")
                if path == "/v1/halo/pair":
                    self._send(200, gateway.pair(payload))
                elif path == "/v1/halo/warmup":
                    self._send(200, gateway.warmup())
                elif path == "/v1/halo/ask/stream":
                    self._send_stream(payload)
                elif path == "/v1/halo/ask":
                    self._send(200, gateway.ask(payload))
                elif path == "/v1/halo/tasks":
                    task, deduped = gateway.tasks.submit(
                        str(payload.get("title") or "task"),
                        payload.get("payload") if isinstance(payload.get("payload"), dict) else {},
                        payload.get("depends_on") if isinstance(payload.get("depends_on"), list) else [],
                        self.headers.get("Idempotency-Key", "") or str(payload.get("idempotency_key") or ""))
                    gateway.audit.record(actor or "?", "task_submit",
                                         {"task_id": task["id"], "deduped": deduped})
                    self._send(200, {**task, "deduped": deduped})
                elif path.startswith("/v1/halo/tasks/") and path.endswith("/transition"):
                    task_id = path.split("/")[4]
                    task = gateway.tasks.transition(
                        task_id, str(payload.get("state") or ""),
                        payload.get("result"), payload.get("error"))
                    self._send(200 if task else 404, task or {"error": "unknown task"})
                elif path == "/v1/halo/uploads":
                    self._send(200, gateway.uploads.begin(
                        int(payload.get("total_bytes") or 0),
                        str(payload.get("sha256") or "")))
                elif path.startswith("/v1/halo/uploads/") and path.endswith("/complete"):
                    self._send(200, gateway.uploads.complete(path.split("/")[4]))
                elif path == "/v1/halo/tokens":
                    created = gateway.tokens.create(
                        str(payload.get("name") or "client"),
                        payload.get("scopes") if isinstance(payload.get("scopes"), list) else ["read"],
                        int(payload.get("ttl_seconds") or 0))
                    gateway.audit.record(actor or "?", "token_create",
                                         {"id": created["id"], "scopes": created["scopes"]})
                    self._send(200, created)
                elif path == "/v1/halo/memory":
                    card = gateway.memory.add(str(payload.get("title") or ""),
                        str(payload.get("body") or ""),
                        payload.get("tags") if isinstance(payload.get("tags"), list) else [])
                    gateway.audit.record(actor or "?", "memory_add", {"id": card["id"]})
                    self._send(200, card)
                elif path == "/v1/halo/grants":
                    ok = gateway.tokens.grant(str(payload.get("token_id") or ""),
                                              int(payload.get("seconds") or 0))
                    self._send(200 if ok else 404, {"granted": ok})
                else:
                    self._send(404, {"error": "not found"})
            except ValueError as exc:
                self._send(400, {"error": str(exc)})
            except UpstreamError as exc:
                self._send(exc.status, {"error": str(exc)})
            except Exception as exc:  # keep service alive; do not leak internals
                print(f"gateway error: {type(exc).__name__}: {exc}", flush=True)
                self._send(500, {"error": "internal gateway error"})

    return Handler


def _warmup_loop(gateway: HaloGateway) -> None:
    # Keep model-id cache + upstream connection hot; no generation.
    while True:
        time.sleep(max(30, gateway.config.warmup_interval_seconds))
        try:
            gateway.warmup(deep=False)
        except Exception:
            pass


def serve(config: Config) -> None:
    gateway = HaloGateway(config)
    if not config.mock_model:
        threading.Thread(target=gateway.warmup, daemon=True).start()
    if config.warmup_interval_seconds > 0 and not config.mock_model:
        threading.Thread(target=_warmup_loop, args=(gateway,), daemon=True).start()
    server = ThreadingHTTPServer((config.host, config.port), make_handler(gateway))
    server.daemon_threads = True
    print(
        f"Halo Jarvis gateway listening on http://{config.host}:{config.port} "
        f"(mock={config.mock_model})",
        flush=True,
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
