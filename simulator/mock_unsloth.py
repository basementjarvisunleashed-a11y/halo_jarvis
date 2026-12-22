#!/usr/bin/env python3
"""Tiny OpenAI-compatible mock for Unsloth gateway integration tests."""

from __future__ import annotations

import argparse
import json
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


TOKEN_DELAY_MS = 0
FIRST_TOKEN_DELAY_MS = 0


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, fmt, *args):
        print(fmt % args, flush=True)

    def _json(self, status, payload):
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/v1/models":
            self._json(200, {"data": [{"id": "mock-unsloth-vision"}]})
        else:
            self._json(404, {"error": "not found"})

    def do_POST(self):
        if self.path != "/v1/chat/completions":
            self._json(404, {"error": "not found"})
            return
        length = int(self.headers.get("Content-Length", "0"))
        payload = json.loads(self.rfile.read(length) or b"{}")
        messages = payload.get("messages") or []
        last = messages[-1].get("content", "") if messages else ""
        has_image = isinstance(last, list) and any(
            isinstance(part, dict) and part.get("type") == "image_url" for part in last
        )
        text = (
            next((part.get("text", "") for part in last if part.get("type") == "text"), "")
            if isinstance(last, list)
            else str(last)
        )
        answer = f"Mock Unsloth answer to: {text[:160]}"
        if has_image:
            answer += " Image received."
        if payload.get("stream"):
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Transfer-Encoding", "chunked")
            self.end_headers()
            if FIRST_TOKEN_DELAY_MS:
                time.sleep(FIRST_TOKEN_DELAY_MS / 1000)
            words = answer.split(" ")
            for i, word in enumerate(words):
                if TOKEN_DELAY_MS and i:
                    time.sleep(TOKEN_DELAY_MS / 1000)
                token = word if i == 0 else " " + word
                chunk = {"model": payload.get("model") or "mock-unsloth-vision", "choices": [{"delta": {"content": token}}]}
                data = f"data: {json.dumps(chunk)}\n\n".encode()
                self.wfile.write(f"{len(data):X}\r\n".encode() + data + b"\r\n")
                self.wfile.flush()
            data = b"data: [DONE]\n\n"
            self.wfile.write(f"{len(data):X}\r\n".encode() + data + b"\r\n0\r\n\r\n")
            self.wfile.flush()
            return
        self._json(
            200,
            {
                "model": payload.get("model") or "mock-unsloth-vision",
                "choices": [{"message": {"role": "assistant", "content": answer}}],
            },
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=18888)
    parser.add_argument("--token-delay-ms", type=int, default=0)
    parser.add_argument("--first-token-delay-ms", type=int, default=0)
    args = parser.parse_args()
    globals()["TOKEN_DELAY_MS"] = args.token_delay_ms
    globals()["FIRST_TOKEN_DELAY_MS"] = args.first_token_delay_ms
    TOKEN_DELAY_MS = args.token_delay_ms
    FIRST_TOKEN_DELAY_MS = args.first_token_delay_ms
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print(f"Mock Unsloth on http://127.0.0.1:{args.port}/v1", flush=True)
    server.serve_forever()
