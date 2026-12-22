#!/usr/bin/env python3
"""Stress and latency harness for the Halo Jarvis Acer gateway.

Stdlib only. Works against a mock gateway (HALO_MOCK_MODEL=1) or, with an
explicit acknowledgement flag, the real Acer gateway over Tailscale.

Examples:
  # Mock, safe defaults
  HALO_BRIDGE_TOKEN=test-token python3 simulator/stress.py

  # Mock, all scenarios, strict budgets, JSON to file
  HALO_BRIDGE_TOKEN=test-token python3 simulator/stress.py \
      --scenario all --requests 50 --concurrency 4 --duration 10 \
      --budget-p95-ms 500 --max-error-rate 0.01 \
      --json-out /tmp/halo-stress.json

  # Real Acer over Tailscale (explicit acknowledgement required)
  HALO_BRIDGE_TOKEN=... python3 simulator/stress.py \
      --gateway https://<acer>.<tailnet>.ts.net:8443 \
      --scenario sequential,stream --requests 10 --concurrency 1 \
      --real-model-ack

Exit codes: 0 = within budgets, 1 = budget breach, 2 = usage/safety refusal.
"""

from __future__ import annotations

import argparse
import base64
import http.client
import json
import math
import os
import ssl
import sys
import threading
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from dataclasses import asdict, dataclass, field
from typing import Any, Callable
from urllib.parse import urlparse

# A real 1x1 JPEG, used for synthetic vision requests. The gateway checks
# magic bytes and forwards base64; a real model will see a blank frame,
# which is exactly what we want for transport/latency measurement.
TINY_JPEG_B64 = (
    "/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRof"
    "Hh0aHBwcJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAAB"
    "AAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/xAAUAQEAAAAAAAAAAAAA"
    "AAAAAAAA/8QAFBEBAAAAAAAAAAAAAAAAAAAAAP/aAAwDAQACEQMRAD8AvwH/2Q=="
)

LOCAL_HOSTS = {"localhost", "127.0.0.1", "::1", "[::1]"}
HIGH_CONCURRENCY = 4
MAX_REQUESTS_WITHOUT_ACK = 200
MAX_DURATION_WITHOUT_ACK = 120.0

PROMPTS = [
    "Status report in one sentence.",
    "What is the next thing I should do?",
    "Give me a one-line Security+ reminder.",
    "Summarise the bridge state in five words.",
]


@dataclass
class Result:
    scenario: str
    mode: str
    status: int | None
    latency_ms: float
    ttft_ms: float | None = None
    server_latency_ms: float | None = None
    server_ttft_ms: float | None = None
    error: str | None = None

    @property
    def ok(self) -> bool:
        return self.error is None and self.status is not None and 200 <= self.status < 300


class GatewayClient:
    """Thread-local keep-alive HTTP client.

    Connection reuse matters: the phone bridge should reuse its Tailscale
    connection, so the harness measures the warm path, not a fresh TCP/TLS
    handshake per ask. A failed request drops the pooled connection.
    """

    def __init__(self, base_url: str, token: str, timeout: float):
        parsed = urlparse(base_url)
        if parsed.scheme not in {"http", "https"} or not parsed.hostname:
            raise ValueError(f"Invalid gateway URL: {base_url!r}")
        self.scheme = parsed.scheme
        self.host = parsed.hostname
        self.port = parsed.port or (443 if parsed.scheme == "https" else 80)
        self.base_path = parsed.path.rstrip("/")
        self.token = token
        self.timeout = timeout
        self._local = threading.local()

    def _connection(self) -> http.client.HTTPConnection:
        conn = getattr(self._local, "conn", None)
        if conn is None:
            if self.scheme == "https":
                conn = http.client.HTTPSConnection(
                    self.host, self.port, timeout=self.timeout,
                    context=ssl.create_default_context(),
                )
            else:
                conn = http.client.HTTPConnection(
                    self.host, self.port, timeout=self.timeout
                )
            self._local.conn = conn
        return conn

    def _drop(self) -> None:
        conn = getattr(self._local, "conn", None)
        if conn is not None:
            try:
                conn.close()
            except OSError:
                pass
            self._local.conn = None

    def _headers(self) -> dict[str, str]:
        headers = {"Content-Type": "application/json", "Accept": "application/json"}
        if self.token:
            headers["Authorization"] = f"Bearer {self.token}"
        return headers

    def ask(self, scenario: str, payload: dict[str, Any]) -> Result:
        started = time.perf_counter()
        try:
            conn = self._connection()
            conn.request(
                "POST", f"{self.base_path}/v1/halo/ask",
                body=json.dumps(payload).encode(), headers=self._headers(),
            )
            response = conn.getresponse()
            body = response.read()
            latency = (time.perf_counter() - started) * 1000
            server_ms = None
            error = None
            try:
                data = json.loads(body or b"{}")
                if isinstance(data, dict) and isinstance(data.get("latency_ms"), (int, float)):
                    server_ms = float(data["latency_ms"])
                if not (200 <= response.status < 300):
                    error = str(data.get("error", body[:200]))[:300] if isinstance(data, dict) else body[:200].decode("utf-8", "replace")
            except (json.JSONDecodeError, UnicodeDecodeError):
                if not (200 <= response.status < 300):
                    error = body[:200].decode("utf-8", "replace")
            return Result(scenario, payload["mode"], response.status, latency,
                          server_latency_ms=server_ms, error=error)
        except (OSError, http.client.HTTPException) as exc:
            self._drop()
            return Result(scenario, payload["mode"], None,
                          (time.perf_counter() - started) * 1000,
                          error=f"{type(exc).__name__}: {exc}")

    def ask_stream(self, scenario: str, payload: dict[str, Any]) -> Result:
        """POST /v1/halo/ask/stream and parse SSE token/done events."""
        started = time.perf_counter()
        ttft_ms: float | None = None
        server_ms: float | None = None
        server_ttft: float | None = None
        status: int | None = None
        error: str | None = None
        try:
            conn = self._connection()
            headers = self._headers()
            headers["Accept"] = "text/event-stream"
            conn.request(
                "POST", f"{self.base_path}/v1/halo/ask/stream",
                body=json.dumps(payload).encode(), headers=headers,
            )
            response = conn.getresponse()
            status = response.status
            if not (200 <= status < 300):
                body = response.read()
                error = body[:300].decode("utf-8", "replace")
                return Result(scenario, payload["mode"], status,
                              (time.perf_counter() - started) * 1000, error=error)
            event_name = ""
            while True:
                raw = response.readline()
                if not raw:
                    break
                line = raw.decode("utf-8", "replace").strip()
                if line.startswith("event:"):
                    event_name = line.split(":", 1)[1].strip()
                elif line.startswith("data:"):
                    data_text = line.split(":", 1)[1].strip()
                    if data_text == "[DONE]":
                        break
                    try:
                        data = json.loads(data_text)
                    except json.JSONDecodeError:
                        data = {"token": data_text}
                    if not isinstance(data, dict):
                        data = {"token": str(data)}
                    is_done = event_name == "done" or "answer" in data
                    has_token = any(k in data for k in ("token", "content", "delta", "text"))
                    if has_token and not is_done and ttft_ms is None:
                        ttft_ms = (time.perf_counter() - started) * 1000
                    if is_done:
                        if isinstance(data.get("latency_ms"), (int, float)):
                            server_ms = float(data["latency_ms"])
                        if isinstance(data.get("ttft_ms"), (int, float)):
                            server_ttft = float(data["ttft_ms"])
                        if ttft_ms is None:
                            ttft_ms = server_ttft
                    if "error" in data:
                        error = str(data["error"])[:300]
                    if is_done:
                        # Stop at the done event; do not wait for the
                        # transport to close. Drop the pooled connection
                        # because unread stream bytes may remain.
                        self._drop()
                        break
                elif line == "":
                    event_name = ""
            if error is None and ttft_ms is None and server_ms is None:
                error = "stream ended without token or done event"
        except (OSError, http.client.HTTPException) as exc:
            self._drop()
            error = f"{type(exc).__name__}: {exc}"
        return Result(scenario, payload["mode"], status,
                      (time.perf_counter() - started) * 1000,
                      ttft_ms=ttft_ms, server_latency_ms=server_ms,
                      server_ttft_ms=server_ttft, error=error)


def percentile(values: list[float], pct: float) -> float | None:
    if not values:
        return None
    ordered = sorted(values)
    if len(ordered) == 1:
        return ordered[0]
    rank = (pct / 100.0) * (len(ordered) - 1)
    low = math.floor(rank)
    high = math.ceil(rank)
    if low == high:
        return ordered[int(rank)]
    return ordered[low] + (ordered[high] - ordered[low]) * (rank - low)


def stats(values: list[float]) -> dict[str, float | None]:
    if not values:
        return {"count": 0, "min": None, "mean": None, "p50": None,
                "p90": None, "p95": None, "p99": None, "max": None}
    return {
        "count": len(values),
        "min": round(min(values), 2),
        "mean": round(sum(values) / len(values), 2),
        "p50": round(percentile(values, 50), 2),
        "p90": round(percentile(values, 90), 2),
        "p95": round(percentile(values, 95), 2),
        "p99": round(percentile(values, 99), 2),
        "max": round(max(values), 2),
    }


def summarise(results: list[Result], wall_seconds: float) -> dict[str, Any]:
    errors = [r for r in results if not r.ok]
    status_counts: dict[str, int] = {}
    for r in results:
        key = str(r.status) if r.status is not None else "network_error"
        status_counts[key] = status_counts.get(key, 0) + 1
    ok = [r for r in results if r.ok]
    return {
        "count": len(results),
        "ok": len(ok),
        "errors": len(errors),
        "error_rate": round(len(errors) / len(results), 4) if results else 0.0,
        "status_counts": status_counts,
        "throughput_rps": round(len(results) / wall_seconds, 2) if wall_seconds > 0 else None,
        "wall_seconds": round(wall_seconds, 3),
        "latency_ms": stats([r.latency_ms for r in ok]),
        "ttft_ms": stats([r.ttft_ms for r in ok if r.ttft_ms is not None]),
        "server_latency_ms": stats(
            [r.server_latency_ms for r in ok if r.server_latency_ms is not None]
        ),
        "sample_errors": [r.error for r in errors[:5] if r.error],
    }


@dataclass
class Harness:
    client: GatewayClient
    args: argparse.Namespace
    counter: int = field(default=0)
    lock: threading.Lock = field(default_factory=threading.Lock)
    _next_slot: float = field(default=0.0)
    _pace_lock: threading.Lock = field(default_factory=threading.Lock)

    def pace(self) -> None:
        """Global pacing so real-model runs stay under the gateway rate
        limit (default 120 asks/minute/client IP) instead of measuring 429s."""
        if self.args.max_rps <= 0:
            return
        with self._pace_lock:
            now = time.perf_counter()
            slot = max(now, self._next_slot)
            self._next_slot = slot + 1.0 / self.args.max_rps
        delay = slot - time.perf_counter()
        if delay > 0:
            time.sleep(delay)

    def ask(self, scenario: str, mode: str) -> Result:
        self.pace()
        return self.client.ask(scenario, self.payload(scenario, mode))

    def ask_stream(self, scenario: str, mode: str = "text") -> Result:
        self.pace()
        return self.client.ask_stream(scenario, self.payload(scenario, mode))

    def payload(self, scenario: str, mode: str) -> dict[str, Any]:
        with self.lock:
            index = self.counter
            self.counter += 1
        session = (
            f"stress-{scenario}-shared"
            if self.args.session_mode == "shared"
            else f"stress-{scenario}-{uuid.uuid4().hex[:12]}"
        )
        payload: dict[str, Any] = {
            "prompt": self.args.prompt or PROMPTS[index % len(PROMPTS)],
            "mode": mode,
            "session_id": session,
        }
        if mode == "vision":
            payload["prompt"] = self.args.vision_prompt
            payload["image_base64"] = TINY_JPEG_B64
        return payload

    def run_pool(self, scenario: str, jobs: list[Callable[[], Result]]) -> tuple[list[Result], float]:
        started = time.perf_counter()
        if self.args.concurrency <= 1:
            results = [job() for job in jobs]
        else:
            with ThreadPoolExecutor(max_workers=self.args.concurrency) as pool:
                results = list(pool.map(lambda job: job(), jobs))
        return results, time.perf_counter() - started

    def sequential(self) -> tuple[list[Result], float]:
        jobs = [
            (lambda: self.ask("sequential", "text"))
            for _ in range(self.args.requests)
        ]
        started = time.perf_counter()
        results = [job() for job in jobs]
        return results, time.perf_counter() - started

    def burst(self) -> tuple[list[Result], float]:
        jobs = [
            (lambda: self.ask("burst", "text"))
            for _ in range(self.args.requests)
        ]
        return self.run_pool("burst", jobs)

    def mixed(self) -> tuple[list[Result], float]:
        jobs = []
        for i in range(self.args.requests):
            # Deterministic interleave: vision_ratio of requests are vision.
            mode = "vision" if (i % 100) < round(self.args.vision_ratio * 100) else "text"
            jobs.append(
                lambda mode=mode: self.ask("mixed", mode)
            )
        return self.run_pool("mixed", jobs)

    def stream(self) -> tuple[list[Result], float]:
        jobs = [
            (lambda: self.ask_stream("stream"))
            for _ in range(self.args.requests)
        ]
        return self.run_pool("stream", jobs)

    def soak(self) -> tuple[list[Result], float]:
        deadline = time.perf_counter() + self.args.duration
        results: list[Result] = []
        results_lock = threading.Lock()

        def worker() -> None:
            while time.perf_counter() < deadline:
                result = self.ask("soak", "text")
                with results_lock:
                    results.append(result)
                if self.args.soak_interval_ms > 0:
                    time.sleep(self.args.soak_interval_ms / 1000.0)

        started = time.perf_counter()
        with ThreadPoolExecutor(max_workers=max(1, self.args.concurrency)) as pool:
            list(pool.map(lambda _: worker(), range(max(1, self.args.concurrency))))
        return results, time.perf_counter() - started


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--gateway", default=os.getenv("HALO_GATEWAY_URL", "http://127.0.0.1:8765"))
    parser.add_argument("--token", default=os.getenv("HALO_BRIDGE_TOKEN", ""))
    parser.add_argument(
        "--scenario", default="sequential",
        help="comma list: sequential,burst,soak,mixed,stream,all",
    )
    parser.add_argument("--requests", type=int, default=20, help="per scenario (not soak)")
    parser.add_argument("--concurrency", type=int, default=2)
    parser.add_argument("--duration", type=float, default=10.0, help="soak seconds")
    parser.add_argument("--soak-interval-ms", type=float, default=0.0)
    parser.add_argument(
        "--max-rps", type=float, default=0.0,
        help="global pacing cap; use ~1 against the real gateway to stay "
             "under its per-minute rate limit (0 = unpaced, mock only)",
    )
    parser.add_argument("--warmup", type=int, default=3, help="excluded warmup asks")
    parser.add_argument("--timeout", type=float, default=120.0)
    parser.add_argument("--prompt", default="", help="fixed prompt; default rotates short prompts")
    parser.add_argument("--vision-prompt", default="What is in this image? One sentence.")
    parser.add_argument("--vision-ratio", type=float, default=0.3)
    parser.add_argument("--session-mode", choices=["unique", "shared"], default="unique")
    parser.add_argument("--format", choices=["human", "json", "both"], default="both")
    parser.add_argument("--json-out", default="", help="also write JSON report to this path")
    parser.add_argument("--max-error-rate", type=float, default=0.05)
    parser.add_argument("--budget-p50-ms", type=float, default=None)
    parser.add_argument("--budget-p95-ms", type=float, default=None)
    parser.add_argument("--budget-ttft-p95-ms", type=float, default=None)
    parser.add_argument("--min-throughput-rps", type=float, default=None)
    parser.add_argument(
        "--real-model-ack", action="store_true",
        help="required for non-localhost gateways, concurrency > 4, "
             ">200 requests/scenario, or soak > 120s",
    )
    args = parser.parse_args(argv)
    if args.requests < 1 or args.concurrency < 1 or args.duration <= 0:
        parser.error("--requests, --concurrency and --duration must be positive")
    if not 0.0 <= args.vision_ratio <= 1.0:
        parser.error("--vision-ratio must be between 0 and 1")
    return args


def safety_check(args: argparse.Namespace) -> str | None:
    host = (urlparse(args.gateway).hostname or "").lower()
    reasons = []
    if host not in LOCAL_HOSTS:
        reasons.append(f"gateway host {host!r} is not localhost (real Acer/model risk)")
    if args.concurrency > HIGH_CONCURRENCY:
        reasons.append(f"concurrency {args.concurrency} > {HIGH_CONCURRENCY}")
    if args.requests > MAX_REQUESTS_WITHOUT_ACK:
        reasons.append(f"requests {args.requests} > {MAX_REQUESTS_WITHOUT_ACK} per scenario")
    if args.duration > MAX_DURATION_WITHOUT_ACK:
        reasons.append(f"soak duration {args.duration}s > {MAX_DURATION_WITHOUT_ACK}s")
    if reasons and not args.real_model_ack:
        return (
            "Refusing to run without --real-model-ack: " + "; ".join(reasons) +
            ". This guard stops accidental hammering of the real local model. "
            "Re-run with --real-model-ack only when HgX has approved the load."
        )
    return None


def fmt(value: Any) -> str:
    return "-" if value is None else str(value)


def print_human(report: dict[str, Any]) -> None:
    print(f"Gateway: {report['gateway']}  scenarios: {', '.join(report['scenarios'])}")
    print(f"Warmup: {report['warmup']['count']} requests, "
          f"{report['warmup']['errors']} errors (excluded from stats)")
    header = (f"{'scenario':<12} {'n':>5} {'err%':>6} {'rps':>7} "
              f"{'p50ms':>9} {'p95ms':>9} {'p99ms':>9} {'maxms':>9} {'ttft95':>9}")
    print(header)
    print("-" * len(header))
    for name, summary in report["per_scenario"].items():
        lat = summary["latency_ms"]
        ttft = summary["ttft_ms"]
        print(f"{name:<12} {summary['count']:>5} {summary['error_rate']*100:>5.1f}% "
              f"{fmt(summary['throughput_rps']):>7} {fmt(lat['p50']):>9} "
              f"{fmt(lat['p95']):>9} {fmt(lat['p99']):>9} {fmt(lat['max']):>9} "
              f"{fmt(ttft['p95']):>9}")
        if summary["sample_errors"]:
            print(f"  sample errors: {summary['sample_errors']}")
    overall = report["overall"]
    print(f"Overall: {overall['count']} requests, error rate "
          f"{overall['error_rate']:.2%}, statuses {overall['status_counts']}")
    if report["breaches"]:
        print("BUDGET BREACHES:")
        for breach in report["breaches"]:
            print(f"  - {breach}")
    else:
        print("Budgets: OK")


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv if argv is not None else sys.argv[1:])
    refusal = safety_check(args)
    if refusal:
        print(refusal, file=sys.stderr)
        return 2

    requested = [s.strip().lower() for s in args.scenario.split(",") if s.strip()]
    if "all" in requested:
        requested = ["sequential", "burst", "mixed", "stream", "soak"]
    valid = {"sequential", "burst", "soak", "mixed", "stream"}
    unknown = [s for s in requested if s not in valid]
    if unknown:
        print(f"Unknown scenario(s): {unknown}. Valid: {sorted(valid)}, all", file=sys.stderr)
        return 2

    try:
        client = GatewayClient(args.gateway, args.token, args.timeout)
    except ValueError as exc:
        print(str(exc), file=sys.stderr)
        return 2
    harness = Harness(client, args)

    warmup_results = [
        client.ask("warmup", harness.payload("warmup", "text"))
        for _ in range(max(0, args.warmup))
    ]

    runners = {
        "sequential": harness.sequential,
        "burst": harness.burst,
        "soak": harness.soak,
        "mixed": harness.mixed,
        "stream": harness.stream,
    }
    per_scenario: dict[str, Any] = {}
    all_results: list[Result] = []
    total_wall = 0.0
    for name in requested:
        results, wall = runners[name]()
        per_scenario[name] = summarise(results, wall)
        all_results.extend(results)
        total_wall += wall

    overall = summarise(all_results, total_wall)
    breaches: list[str] = []
    if overall["error_rate"] > args.max_error_rate:
        breaches.append(
            f"error rate {overall['error_rate']:.2%} > budget {args.max_error_rate:.2%}"
        )
    checks = [
        ("p50 latency", overall["latency_ms"]["p50"], args.budget_p50_ms),
        ("p95 latency", overall["latency_ms"]["p95"], args.budget_p95_ms),
        ("p95 TTFT", overall["ttft_ms"]["p95"], args.budget_ttft_p95_ms),
    ]
    for label, value, budget in checks:
        if budget is not None:
            if value is None:
                breaches.append(f"{label}: no successful samples to measure")
            elif value > budget:
                breaches.append(f"{label} {value}ms > budget {budget}ms")
    if args.min_throughput_rps is not None:
        # Throughput is only meaningful per scenario; check the best
        # concurrent scenario rather than the sequential average.
        best = max(
            (s["throughput_rps"] or 0) for s in per_scenario.values()
        ) if per_scenario else 0
        if best < args.min_throughput_rps:
            breaches.append(
                f"best scenario throughput {best} rps < budget {args.min_throughput_rps} rps"
            )

    report = {
        "gateway": args.gateway,
        "scenarios": requested,
        "config": {
            "requests_per_scenario": args.requests,
            "concurrency": args.concurrency,
            "soak_duration_seconds": args.duration,
            "vision_ratio": args.vision_ratio,
            "session_mode": args.session_mode,
            "max_rps": args.max_rps,
            "real_model_ack": args.real_model_ack,
        },
        "warmup": {
            "count": len(warmup_results),
            "errors": sum(1 for r in warmup_results if not r.ok),
        },
        "per_scenario": per_scenario,
        "overall": overall,
        "budgets": {
            "max_error_rate": args.max_error_rate,
            "budget_p50_ms": args.budget_p50_ms,
            "budget_p95_ms": args.budget_p95_ms,
            "budget_ttft_p95_ms": args.budget_ttft_p95_ms,
            "min_throughput_rps": args.min_throughput_rps,
        },
        "breaches": breaches,
    }

    if args.format in {"human", "both"}:
        print_human(report)
    if args.format == "both":
        print("---JSON---")
    if args.format in {"json", "both"}:
        print(json.dumps(report, indent=2))
    if args.json_out:
        with open(args.json_out, "w", encoding="utf-8") as handle:
            json.dump(report, handle, indent=2)
    return 1 if breaches else 0


if __name__ == "__main__":
    raise SystemExit(main())
