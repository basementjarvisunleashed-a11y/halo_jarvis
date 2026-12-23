# Engineering extraction layer: tokens/tasks/uploads/search/audit.
# Patterns ported natively from MuseLink (MIT); see docs/engineering-extraction.md.
# Invariants: exec fail-closed, hashes at rest, idempotency everywhere.
"""Engineering extracted from MuseLink (MIT, Copyright (c) 2026 Aenvo).

Upstream source vendored verbatim in third_party/muselink/ (see
third_party/muselink/PROVENANCE.md). This module is the native Halo
implementation of its transferable patterns, stdlib-only so the gateway
stays a small latency appliance:

1. Binary + chunked photo/file transfer (no base64 on the hot path).
2. Idempotent task dispatch with DAG dependencies + cascade failure.
3. Push feed (long-poll) instead of STATUS polling.
4. Indexed search over the repo/docs tree.
5. Per-client scoped tokens, SHA-256 at rest, timed grants, revoke.
6. Approval tiers + fail-closed sandbox policy (exec off by default).
7. Audit log with redaction; atomic JSON writes with change detection.
"""
from __future__ import annotations

import hashlib
import hmac
import json
import os
import re
import secrets
import shutil
import threading
import time
import uuid
from pathlib import Path
from typing import Any

# ---------------------------------------------------------------- tokens
SCOPES = {"read", "ask", "tasks", "upload", "admin"}
# Approval tiers: scope -> risk tier. Higher tier = stronger approval.
APPROVAL_TIERS = {"read": 0, "ask": 1, "upload": 1, "tasks": 2, "admin": 3, "exec": 4}


class TokenStore:
    """Scoped tokens; only SHA-256 hashes are kept. Timed grants are
    in-memory only and expire (MuseLink timed-grant pattern)."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._tokens: dict[str, dict[str, Any]] = {}  # id -> record (hash only)
        self._grants: dict[str, float] = {}  # token id -> grant expiry (epoch)

    def create(self, name: str, scopes: list[str], ttl_seconds: int = 0) -> dict[str, Any]:
        scopes = [s for s in scopes if s in SCOPES] or ["read"]
        raw = "halo_" + secrets.token_urlsafe(32)
        token_id = uuid.uuid4().hex[:12]
        record = {
            "id": token_id,
            "name": str(name)[:80] or "client",
            "scopes": scopes,
            "hash": hashlib.sha256(raw.encode()).hexdigest(),
            "created_at": time.time(),
            "expires_at": (time.time() + ttl_seconds) if ttl_seconds > 0 else None,
            "revoked": False,
        }
        with self._lock:
            self._tokens[token_id] = record
        return {"id": token_id, "name": record["name"], "scopes": scopes,
                "token": raw, "expires_at": record["expires_at"]}

    def verify(self, raw: str, scope: str) -> dict[str, Any] | None:
        if not raw:
            return None
        digest = hashlib.sha256(raw.encode()).hexdigest()
        now = time.time()
        with self._lock:
            for record in self._tokens.values():
                if record["revoked"]:
                    continue
                if record["expires_at"] and now > record["expires_at"]:
                    continue
                if hmac.compare_digest(digest, record["hash"]):
                    granted = self._grants.get(record["id"], 0) > now
                    if scope in record["scopes"] or "admin" in record["scopes"] or granted:
                        return {"id": record["id"], "name": record["name"],
                                "scopes": list(record["scopes"])}
                    return None
        return None

    def revoke(self, token_id: str) -> bool:
        with self._lock:
            record = self._tokens.get(token_id)
            if not record:
                return False
            record["revoked"] = True
            self._grants.pop(token_id, None)
            return True

    def grant(self, token_id: str, seconds: int) -> bool:
        """Timed grant: temporarily widen a token; memory-only, expires."""
        seconds = max(1, min(int(seconds), 3600))
        with self._lock:
            if token_id not in self._tokens:
                return False
            self._grants[token_id] = time.time() + seconds
            return True

    def list(self) -> list[dict[str, Any]]:
        with self._lock:
            return [{"id": r["id"], "name": r["name"], "scopes": r["scopes"],
                     "expires_at": r["expires_at"], "revoked": r["revoked"]}
                    for r in self._tokens.values()]


# ---------------------------------------------------------------- tasks
class TaskStore:
    """Idempotent dispatch + DAG + cascade circuit-breaker + push feed.

    A task is ready when all depends_on tasks are done. Failing a task
    cascade-fails its dependents (they can never become ready).
    Every transition appends to the feed; clients long-poll the feed
    instead of polling a status file.
    """

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._cond = threading.Condition(self._lock)
        self._tasks: dict[str, dict[str, Any]] = {}
        self._by_idempotency: dict[str, str] = {}
        self._feed: list[dict[str, Any]] = []
        self._seq = 0

    def _emit(self, kind: str, task: dict[str, Any]) -> None:
        self._seq += 1
        self._feed.append({"seq": self._seq, "kind": kind,
                           "task_id": task["id"], "state": task["state"],
                           "at": time.time()})
        del self._feed[:-500]
        self._cond.notify_all()

    def _refresh_locked(self) -> None:
        changed = True
        while changed:
            changed = False
            for task in self._tasks.values():
                if task["state"] != "blocked":
                    continue
                deps = [self._tasks.get(d) for d in task["depends_on"]]
                if any(d is None or d["state"] in {"failed", "cancelled"} for d in deps):
                    task["state"] = "failed"
                    task["error"] = "dependency failed (cascade)"
                    self._emit("task_failed", task)
                    changed = True
                elif all(d["state"] == "done" for d in deps):
                    task["state"] = "ready"
                    self._emit("task_ready", task)
                    changed = True

    def submit(self, title: str, payload: dict[str, Any] | None = None,
               depends_on: list[str] | None = None,
               idempotency_key: str = "") -> tuple[dict[str, Any], bool]:
        with self._cond:
            if idempotency_key and idempotency_key in self._by_idempotency:
                return dict(self._tasks[self._by_idempotency[idempotency_key]]), True
            task = {
                "id": uuid.uuid4().hex[:16],
                "title": str(title)[:200],
                "payload": payload or {},
                "depends_on": list(depends_on or []),
                "state": "blocked" if depends_on else "ready",
                "result": None, "error": None,
                "created_at": time.time(), "updated_at": time.time(),
                # Worktree isolation contract for the local model:
                "isolation": "git-worktree", "evidence": "diff-required",
            }
            self._tasks[task["id"]] = task
            if idempotency_key:
                self._by_idempotency[idempotency_key] = task["id"]
            self._emit("task_submitted", task)
            self._refresh_locked()
            return dict(task), False

    def transition(self, task_id: str, state: str,
                   result: Any = None, error: str | None = None) -> dict[str, Any] | None:
        if state not in {"running", "done", "failed", "cancelled"}:
            raise ValueError("state must be running/done/failed/cancelled")
        with self._cond:
            task = self._tasks.get(task_id)
            if not task:
                return None
            if task["state"] in {"done", "failed", "cancelled"}:
                return dict(task)  # terminal: idempotent no-op
            task["state"] = state
            task["result"] = result
            task["error"] = error
            task["updated_at"] = time.time()
            self._emit(f"task_{state}", task)
            self._refresh_locked()
            return dict(task)

    def get(self, task_id: str) -> dict[str, Any] | None:
        with self._lock:
            task = self._tasks.get(task_id)
            return dict(task) if task else None

    def list(self) -> list[dict[str, Any]]:
        with self._lock:
            return [dict(t) for t in self._tasks.values()]

    def feed(self, since: int = 0, wait_seconds: float = 0) -> dict[str, Any]:
        deadline = time.monotonic() + max(0.0, min(wait_seconds, 25.0))
        with self._cond:
            while True:
                events = [e for e in self._feed if e["seq"] > since]
                if events or time.monotonic() >= deadline:
                    return {"events": events, "seq": self._seq}
                self._cond.wait(timeout=max(0.05, deadline - time.monotonic()))


# ---------------------------------------------------------------- uploads
class UploadStore:
    """Binary + chunked transfer. Photos land as raw bytes, verified by
    SHA-256, referenced by photo_id in asks. No base64 on the hot path."""

    def __init__(self, max_bytes: int = 4 * 1024 * 1024, ttl_seconds: int = 600):
        self.max_bytes = max_bytes
        self.ttl = ttl_seconds
        self._lock = threading.Lock()
        self._sessions: dict[str, dict[str, Any]] = {}
        self._photos: dict[str, tuple[bytes, str, float]] = {}

    def _prune_locked(self) -> None:
        now = time.time()
        self._sessions = {k: v for k, v in self._sessions.items()
                          if now - v["created_at"] < self.ttl}
        self._photos = {k: v for k, v in self._photos.items()
                        if now - v[2] < self.ttl}

    @staticmethod
    def sniff_mime(raw: bytes) -> str | None:
        if raw.startswith(b"\xff\xd8\xff"):
            return "image/jpeg"
        if raw.startswith(b"\x89PNG\r\n\x1a\n"):
            return "image/png"
        if raw.startswith((b"GIF87a", b"GIF89a")):
            return "image/gif"
        if raw.startswith(b"RIFF") and raw[8:12] == b"WEBP":
            return "image/webp"
        return None

    def put_photo(self, raw: bytes) -> dict[str, Any]:
        if not raw or len(raw) > self.max_bytes:
            raise ValueError(f"photo must be 1..{self.max_bytes} bytes")
        mime = self.sniff_mime(raw)
        if not mime:
            raise ValueError("Unsupported image type. Use JPEG, PNG, GIF, or WebP.")
        photo_id = uuid.uuid4().hex[:16]
        with self._lock:
            self._prune_locked()
            self._photos[photo_id] = (raw, mime, time.time())
        return {"photo_id": photo_id, "bytes": len(raw), "mime": mime,
                "sha256": hashlib.sha256(raw).hexdigest()}

    def get_photo(self, photo_id: str) -> tuple[bytes, str] | None:
        with self._lock:
            self._prune_locked()
            item = self._photos.get(photo_id)
            return (item[0], item[1]) if item else None

    def begin(self, total_bytes: int, sha256: str = "") -> dict[str, Any]:
        if total_bytes <= 0 or total_bytes > self.max_bytes:
            raise ValueError(f"total_bytes must be 1..{self.max_bytes}")
        upload_id = uuid.uuid4().hex[:16]
        with self._lock:
            self._prune_locked()
            self._sessions[upload_id] = {
                "total": total_bytes, "sha256": sha256.lower(),
                "chunks": {}, "received": 0, "created_at": time.time()}
        return {"upload_id": upload_id, "total_bytes": total_bytes}

    def put_chunk(self, upload_id: str, index: int, raw: bytes) -> dict[str, Any]:
        with self._lock:
            session = self._sessions.get(upload_id)
            if not session:
                raise ValueError("unknown upload_id")
            if index < 0 or index > 10000:
                raise ValueError("chunk index out of range")
            old = session["chunks"].get(index)
            session["received"] += len(raw) - (len(old) if old else 0)
            if session["received"] > session["total"]:
                raise ValueError("chunks exceed declared total_bytes")
            session["chunks"][index] = raw
            return {"upload_id": upload_id, "received": session["received"],
                    "total_bytes": session["total"]}

    def complete(self, upload_id: str) -> dict[str, Any]:
        with self._lock:
            session = self._sessions.pop(upload_id, None)
        if not session:
            raise ValueError("unknown upload_id")
        raw = b"".join(session["chunks"][i] for i in sorted(session["chunks"]))
        if len(raw) != session["total"]:
            raise ValueError(f"incomplete upload: {len(raw)}/{session['total']} bytes")
        digest = hashlib.sha256(raw).hexdigest()
        if session["sha256"] and not hmac.compare_digest(digest, session["sha256"]):
            raise ValueError("sha256 mismatch")
        return self.put_photo(raw)


# ---------------------------------------------------------------- index
_WORD = re.compile(r"[a-z0-9_]{2,}")
_INDEX_SUFFIXES = {".md", ".py", ".dart", ".lua", ".json", ".txt", ".toml", ".yaml", ".yml"}


class SearchIndex:
    """Inverted index over a docs/repo tree; mtime-invalidated rebuild."""

    def __init__(self, root: str = ""):
        self.root = Path(root) if root else None
        self._lock = threading.Lock()
        self._index: dict[str, set[str]] = {}
        self._stamp: float = 0.0
        self._files = 0

    def _build_locked(self) -> None:
        index: dict[str, set[str]] = {}
        files = 0
        if self.root and self.root.is_dir():
            for path in self.root.rglob("*"):
                if files >= 2000 or not path.is_file():
                    continue
                if path.suffix.lower() not in _INDEX_SUFFIXES:
                    continue
                if any(part in {"vendor", "third_party", "node_modules", ".git"}
                       for part in path.parts):
                    continue
                try:
                    text = path.read_text(encoding="utf-8", errors="ignore")[:200_000]
                except OSError:
                    continue
                files += 1
                rel = str(path.relative_to(self.root))
                for word in set(_WORD.findall(text.lower())):
                    index.setdefault(word, set()).add(rel)
        self._index, self._files, self._stamp = index, files, time.time()

    def search(self, query: str, limit: int = 20) -> dict[str, Any]:
        words = _WORD.findall(query.lower())
        with self._lock:
            if time.time() - self._stamp > 60:
                self._build_locked()
            hits: dict[str, int] = {}
            for word in words:
                for rel in self._index.get(word, ()):
                    hits[rel] = hits.get(rel, 0) + 1
            ranked = sorted(hits.items(), key=lambda kv: (-kv[1], kv[0]))[:limit]
            return {"query": query, "files_indexed": self._files,
                    "results": [{"path": p, "score": s} for p, s in ranked]}


# ---------------------------------------------------------------- policy/audit
def sandbox_probe() -> dict[str, Any]:
    """Fail-closed: exec is refused unless a real sandbox backend exists
    AND exec is explicitly enabled. The glasses gateway never execs."""
    backend = None
    if shutil.which("bwrap"):
        backend = "bubblewrap"
    elif os.name == "nt":
        backend = "windows-restricted-token (vendored MuseLink)"
    return {"backend": backend, "exec_enabled": False,
            "policy": "fail-closed: no sandbox or no explicit enable = no exec",
            "approval_tiers": APPROVAL_TIERS}


_SECRETISH = re.compile(r"(?i)(token|secret|password|api[_-]?key|authorization)")


def redact(value: Any) -> Any:
    if isinstance(value, dict):
        return {k: ("<redacted>" if _SECRETISH.search(str(k)) else redact(v))
                for k, v in value.items()}
    if isinstance(value, list):
        return [redact(v) for v in value]
    return value


class AuditLog:
    def __init__(self, path: str = ""):
        self.path = path
        self._lock = threading.Lock()
        self._recent: list[dict[str, Any]] = []

    def record(self, actor: str, action: str, detail: dict[str, Any] | None = None) -> None:
        entry = {"at": time.time(), "actor": actor, "action": action,
                 "detail": redact(detail or {})}
        with self._lock:
            self._recent.append(entry)
            del self._recent[:-200]
            if self.path:
                try:
                    with open(self.path, "a", encoding="utf-8") as fh:
                        fh.write(json.dumps(entry) + "\n")
                except OSError:
                    pass

    def recent(self, limit: int = 50) -> list[dict[str, Any]]:
        with self._lock:
            return list(self._recent[-limit:])


def atomic_write_json(path: str, data: dict[str, Any],
                      expected_sha256: str = "") -> str:
    """Handle-style write: verify current content hash (409-style error
    on change), write temp in same dir, fsync, atomic replace."""
    target = Path(path)
    if expected_sha256 and target.exists():
        current = hashlib.sha256(target.read_bytes()).hexdigest()
        if not hmac.compare_digest(current, expected_sha256):
            raise ValueError("path changed; retry")
    body = json.dumps(data, indent=2, sort_keys=True).encode()
    tmp = target.with_suffix(target.suffix + ".tmp")
    with open(tmp, "wb") as fh:
        fh.write(body)
        fh.flush()
        os.fsync(fh.fileno())
    os.replace(tmp, target)
    return hashlib.sha256(body).hexdigest()


# ------------------------------------------------------------ memory cards
class MemoryCardStore:
    """Epic feature (Dreamlayer-inspired, native): glance-able memory
    cards. Veil-gated by design: cards exist only when explicitly added
    via the API (deliberate capture), never auto-harvested. In-memory,
    capped, newest first; search is substring over title/body/tags."""

    def __init__(self, cap: int = 0, path: str | None = None) -> None:
        # cap 0 = unlimited (local disk is the only limit).
        # path / HALO_MEMORY_FILE = JSON persistence across restarts.
        self._lock = threading.Lock()
        self._cards: list[dict[str, Any]] = []
        self._cap = cap
        self._path = path or os.environ.get("HALO_MEMORY_FILE")
        if self._path and os.path.exists(self._path):
            try:
                self._cards = json.loads(open(self._path).read())
            except Exception:
                self._cards = []

    def add(self, title: str, body: str, tags: list[str] | None = None) -> dict[str, Any]:
        card = {"id": uuid.uuid4().hex[:12], "title": str(title)[:120],
                "body": str(body)[:1000],
                "tags": [str(t)[:40] for t in (tags or [])][:8],
                "created_at": time.time()}
        with self._lock:
            self._cards.insert(0, card)
            if self._cap:
                del self._cards[self._cap:]
            if self._path:
                atomic_write_json(self._path, self._cards)
        return card

    def list(self, query: str = "") -> list[dict[str, Any]]:
        q = query.lower()
        with self._lock:
            cards = list(self._cards)
        if not q:
            return cards
        return [c for c in cards if q in c["title"].lower()
                or q in c["body"].lower()
                or any(q in t.lower() for t in c["tags"])]
