import hashlib
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from halo_gateway.engineering import (  # noqa: E402
    AuditLog, SearchIndex, TaskStore, TokenStore, UploadStore,
    atomic_write_json, redact, sandbox_probe,
)

JPEG = b"\xff\xd8\xff" + b"\x00" * 100


class TestTokens(unittest.TestCase):
    def test_scoped_hashed_revoke_grant(self):
        store = TokenStore()
        created = store.create("phone", ["ask", "upload"])
        self.assertIsNotNone(store.verify(created["token"], "ask"))
        self.assertIsNone(store.verify(created["token"], "admin"))
        self.assertTrue(store.grant(created["id"], 60))
        self.assertIsNotNone(store.verify(created["token"], "admin"))
        self.assertTrue(store.revoke(created["id"]))
        self.assertIsNone(store.verify(created["token"], "ask"))
        # hash at rest: raw token never appears in records
        self.assertNotIn(created["token"], str(store._tokens))


class TestTasks(unittest.TestCase):
    def test_idempotent_dag_cascade_feed(self):
        store = TaskStore()
        a, deduped = store.submit("a", idempotency_key="k1")
        again, deduped2 = store.submit("a", idempotency_key="k1")
        self.assertFalse(deduped)
        self.assertTrue(deduped2)
        self.assertEqual(a["id"], again["id"])
        b, _ = store.submit("b", depends_on=[a["id"]])
        self.assertEqual(b["state"], "blocked")
        store.transition(a["id"], "done", result={"ok": True})
        self.assertEqual(store.get(b["id"])["state"], "ready")
        c, _ = store.submit("c", depends_on=[b["id"]])
        store.transition(b["id"], "failed", error="boom")
        self.assertEqual(store.get(c["id"])["state"], "failed")  # cascade
        feed = store.feed(since=0)
        self.assertGreaterEqual(len(feed["events"]), 5)
        self.assertEqual(store.feed(since=feed["seq"], wait_seconds=0)["events"], [])


class TestUploads(unittest.TestCase):
    def test_binary_and_chunked(self):
        store = UploadStore()
        photo = store.put_photo(JPEG)
        raw, mime = store.get_photo(photo["photo_id"])
        self.assertEqual((raw, mime), (JPEG, "image/jpeg"))
        session = store.begin(len(JPEG), hashlib.sha256(JPEG).hexdigest())
        store.put_chunk(session["upload_id"], 1, JPEG[50:])
        store.put_chunk(session["upload_id"], 0, JPEG[:50])
        done = store.complete(session["upload_id"])
        self.assertEqual(done["sha256"], hashlib.sha256(JPEG).hexdigest())
        with self.assertRaises(ValueError):
            store.put_photo(b"not an image")


class TestIndexPolicyAudit(unittest.TestCase):
    def test_index_and_policy_and_redact(self):
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "a.md").write_text("halo epic speed glasses")
            Path(tmp, "b.md").write_text("unrelated content here")
            result = SearchIndex(tmp).search("epic glasses")
            self.assertEqual(result["results"][0]["path"], "a.md")
        probe = sandbox_probe()
        self.assertFalse(probe["exec_enabled"])  # fail-closed
        self.assertEqual(redact({"api_key": "x", "ok": 1}),
                         {"api_key": "<redacted>", "ok": 1})
        log = AuditLog()
        log.record("phone", "ask", {"token": "secret", "mode": "vision"})
        self.assertEqual(log.recent()[0]["detail"]["token"], "<redacted>")

    def test_atomic_write_change_detection(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = str(Path(tmp) / "status.json")
            digest = atomic_write_json(path, {"state": "ready"})
            atomic_write_json(path, {"state": "done"}, expected_sha256=digest)
            with self.assertRaises(ValueError):
                atomic_write_json(path, {"state": "x"}, expected_sha256=digest)


if __name__ == "__main__":
    unittest.main()


class MemoryCardTests(unittest.TestCase):
    def test_add_list_search_cap(self):
        from halo_gateway.engineering import MemoryCardStore
        store = MemoryCardStore(cap=3)
        store.add("Maya", "Lease due Friday", ["people"])
        store.add("Bike", "North rack", ["where"])
        self.assertEqual(len(store.list()), 2)
        self.assertEqual(store.list("maya")[0]["title"], "Maya")
        self.assertEqual(store.list("where")[0]["title"], "Bike")
        for i in range(5):
            store.add(f"c{i}", "x")
        self.assertEqual(len(store.list()), 3)
