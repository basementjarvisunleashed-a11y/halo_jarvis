from __future__ import annotations

import http.client
import json
import socket
import ssl
import threading
import time
from typing import Any, Iterator
from urllib.parse import urlparse

from .config import Config


class UpstreamError(RuntimeError):
    def __init__(self, message: str, status: int = 502):
        super().__init__(message)
        self.status = status


class UnslothClient:
    """OpenAI-compatible Unsloth client with keepalive and model caching.

    Latency choices:
    - one persistent HTTP connection per gateway thread (no TCP/TLS setup per ask)
    - loaded-model ID cached, so /models is not called before every ask
    - streaming chat for time-to-first-token instead of full-answer wait
    """

    def __init__(self, config: Config):
        self.config = config
        parsed = urlparse(config.unsloth_base_url)
        self.scheme = parsed.scheme or "http"
        self.host = parsed.hostname or "127.0.0.1"
        self.port = parsed.port or (443 if self.scheme == "https" else 80)
        self.base_path = parsed.path.rstrip("/")
        self._local = threading.local()
        self._model_lock = threading.Lock()
        self._cached_model: str = ""
        self._cached_at: float = 0.0
        self._headers_cache = {"Content-Type": "application/json", "Connection": "keep-alive"}
        if config.unsloth_api_key:
            self._headers_cache["Authorization"] = f"Bearer {config.unsloth_api_key}"

    def _connection(self) -> http.client.HTTPConnection:
        conn = getattr(self._local, "conn", None)
        if conn is not None:
            return conn
        timeout = self.config.upstream_timeout_seconds
        if self.scheme == "https":
            conn = http.client.HTTPSConnection(
                self.host, self.port, timeout=timeout, context=ssl.create_default_context()
            )
        else:
            conn = http.client.HTTPConnection(self.host, self.port, timeout=timeout)
        self._local.conn = conn
        return conn

    def _reset_connection(self) -> None:
        conn = getattr(self._local, "conn", None)
        if conn is not None:
            try:
                conn.close()
            except Exception:
                pass
            self._local.conn = None

    def _headers(self) -> dict[str, str]:
        return self._headers_cache

    def _raw_request(
        self, method: str, path: str, payload: dict[str, Any] | None = None
    ) -> http.client.HTTPResponse:
        body = None if payload is None else json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        url = f"{self.base_path}{path}"
        last_exc: Exception | None = None
        # One retry only for a stale keepalive socket that never sent.
        for attempt in range(2):
            conn = self._connection()
            try:
                if conn.sock is None:
                    conn.connect()
                    conn.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                conn.request(method, url, body=body, headers=self._headers())
                return conn.getresponse()
            except (http.client.CannotSendRequest, ConnectionResetError, BrokenPipeError) as exc:
                last_exc = exc
                self._reset_connection()
                if attempt == 1:
                    break
            except (TimeoutError, OSError, http.client.HTTPException) as exc:
                self._reset_connection()
                raise UpstreamError(
                    f"Cannot reach Unsloth at {self.config.unsloth_base_url}: {exc}",
                    status=503,
                ) from exc
        raise UpstreamError(f"Cannot reach Unsloth: {last_exc}", status=503)

    def _request(self, method: str, path: str, payload: dict[str, Any] | None = None) -> dict[str, Any]:
        response = self._raw_request(method, path, payload)
        body = response.read()
        if response.status >= 400:
            detail = body[:2048].decode("utf-8", "replace")
            raise UpstreamError(
                f"Unsloth returned HTTP {response.status}: {detail[:500]}", status=502
            )
        try:
            parsed = json.loads(body)
        except (UnicodeDecodeError, json.JSONDecodeError) as exc:
            raise UpstreamError("Unsloth returned non-JSON data.", status=502) from exc
        if not isinstance(parsed, dict):
            raise UpstreamError("Unsloth returned an unexpected JSON shape.", status=502)
        return parsed

    def models(self, force: bool = False) -> dict[str, Any]:
        if self.config.mock_model:
            return {"data": [{"id": self.config.unsloth_model or "mock-jarvis"}]}
        return self._request("GET", "/models")

    def loaded_model_id(self) -> str:
        if self.config.unsloth_model:
            return self.config.unsloth_model
        now = time.monotonic()
        with self._model_lock:
            if self._cached_model and now - self._cached_at < self.config.model_cache_seconds:
                return self._cached_model
        data = self.models().get("data") or []
        if data and isinstance(data[0], dict) and data[0].get("id"):
            model = str(data[0]["id"])
            with self._model_lock:
                self._cached_model = model
                self._cached_at = now
            return model
        raise UpstreamError(
            "No model is loaded in Unsloth, or UNSLOTH_MODEL is not set.", status=503
        )

    def _mock_answer(self, messages: list[dict[str, Any]]) -> str:
        last = messages[-1].get("content", "")
        if isinstance(last, list):
            text = next(
                (str(part.get("text", "")) for part in last if part.get("type") == "text"), ""
            )
            has_image = any(part.get("type") == "image_url" for part in last)
        else:
            text = str(last)
            has_image = False
        suffix = " I can see the supplied image in mock mode." if has_image else ""
        return f"Mock Jarvis received: {text[:180]}{suffix}"

    def _payload(self, model: str, messages: list[dict[str, Any]], stream: bool) -> dict[str, Any]:
        payload: dict[str, Any] = {
            "model": model,
            "messages": messages,
            "temperature": self.config.temperature,
            "max_tokens": self.config.max_tokens,
            "stream": stream,
        }
        if self.config.prompt_cache_hint:
            # llama.cpp/Unsloth prefix reuse: static system+mode head
            # is byte-identical per mode, so prefill is paid once.
            payload["cache_prompt"] = True
        return payload

    def chat(self, messages: list[dict[str, Any]]) -> tuple[str, str]:
        model = self.loaded_model_id()
        if self.config.mock_model:
            return self._mock_answer(messages), model
        result = self._request("POST", "/chat/completions", self._payload(model, messages, False))
        choices = result.get("choices") or []
        if not choices or not isinstance(choices[0], dict):
            raise UpstreamError("Unsloth response contained no choices.", status=502)
        message = choices[0].get("message") or {}
        content = message.get("content") or message.get("reasoning_content") or ""
        if isinstance(content, list):
            content = "".join(
                str(part.get("text", "")) for part in content if isinstance(part, dict)
            )
        content = str(content).strip()
        if not content:
            raise UpstreamError("Unsloth returned an empty answer.", status=502)
        return content, str(result.get("model") or model)

    def chat_stream(self, messages: list[dict[str, Any]]) -> Iterator[tuple[str, str]]:
        """Yield (token_text, model). First yield is time-to-first-token."""
        model = self.loaded_model_id()
        if self.config.mock_model:
            answer = self._mock_answer(messages)
            words = answer.split(" ")
            for index, word in enumerate(words):
                if self.config.mock_token_delay_ms:
                    time.sleep(self.config.mock_token_delay_ms / 1000)
                yield (word if index == 0 else f" {word}", model)
            return

        response = self._raw_request(
            "POST", "/chat/completions", self._payload(model, messages, True)
        )
        if response.status >= 400:
            detail = response.read(2048).decode("utf-8", "replace")
            raise UpstreamError(
                f"Unsloth returned HTTP {response.status}: {detail[:500]}", status=502
            )
        content_type = response.getheader("Content-Type", "")
        if "text/event-stream" not in content_type:
            # Some local servers ignore stream=true. Fall back to whole answer.
            body = response.read()
            try:
                result = json.loads(body.decode("utf-8"))
                content = result["choices"][0]["message"]["content"]
            except Exception as exc:
                raise UpstreamError("Unsloth streaming response was not SSE or JSON.", 502) from exc
            yield str(content), str(result.get("model") or model)
            return

        while True:
            line = response.readline()
            if not line:
                break
            if not line.startswith(b"data:"):
                continue
            data = line[5:].strip()
            if data == b"[DONE]":
                break
            try:
                chunk = json.loads(data)
            except json.JSONDecodeError:
                continue
            choices = chunk.get("choices") or []
            if not choices:
                continue
            delta = choices[0].get("delta") or choices[0].get("message") or {}
            token = delta.get("content") or delta.get("reasoning_content") or ""
            if isinstance(token, list):
                token = "".join(
                    str(part.get("text", "")) for part in token if isinstance(part, dict)
                )
            if token:
                yield str(token), str(chunk.get("model") or model)
