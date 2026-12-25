import base64
import json
import threading
import unittest
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer

from halo_gateway.config import Config
from halo_gateway.server import HaloGateway, display_text, make_handler, validate_image


class GatewayUnitTests(unittest.TestCase):
    def test_display_text_truncates(self):
        self.assertLessEqual(len(display_text("word " * 200)), 280)

    def test_validate_jpeg(self):
        encoded = base64.b64encode(b"\xff\xd8\xff\xe0hello").decode()
        self.assertTrue(validate_image(encoded, 1024).startswith("data:image/jpeg"))

    def test_validate_rejects_unknown_image(self):
        encoded = base64.b64encode(b"not an image").decode()
        with self.assertRaises(ValueError):
            validate_image(encoded, 1024)


class GatewayHttpTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        config = Config(bridge_token="test-token", mock_model=True, unsloth_model="mock-jarvis")
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(HaloGateway(config)))
        cls.port = cls.server.server_address[1]
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def request(self, path, payload=None, token=None):
        data = None if payload is None else json.dumps(payload).encode()
        req = urllib.request.Request(
            f"http://127.0.0.1:{self.port}{path}",
            data=data,
            method="GET" if payload is None else "POST",
        )
        req.add_header("Content-Type", "application/json")
        if token:
            req.add_header("Authorization", f"Bearer {token}")
        try:
            with urllib.request.urlopen(req, timeout=5) as response:
                return response.status, json.loads(response.read())
        except urllib.error.HTTPError as exc:
            return exc.code, json.loads(exc.read())

    def test_health(self):
        status, body = self.request("/health")
        self.assertEqual(status, 200)
        self.assertTrue(body["ok"])

    def test_auth_required(self):
        status, _ = self.request("/v1/halo/ask", {"prompt": "hello"})
        self.assertEqual(status, 401)

    def test_mock_ask(self):
        status, body = self.request(
            "/v1/halo/ask",
            {"prompt": "status report", "mode": "voice", "session_id": "test"},
            token="test-token",
        )
        self.assertEqual(status, 200)
        self.assertIn("status report", body["answer"])
        self.assertEqual(body["model"], "mock-jarvis")
        self.assertIn("display_text", body)

    def test_vision_requires_image(self):
        status, body = self.request(
            "/v1/halo/ask",
            {"prompt": "what is this", "mode": "vision"},
            token="test-token",
        )
        self.assertEqual(status, 400)
        self.assertIn("image", body["error"])


if __name__ == "__main__":
    unittest.main()


class GatewayStreamTests(unittest.TestCase):
    def test_stream_events_and_warmup(self):
        config = Config(bridge_token="test-token", mock_model=True, unsloth_model="mock-jarvis")
        gateway = HaloGateway(config)
        events = list(gateway.ask_stream({"prompt": "hello stream", "mode": "text"}))
        self.assertEqual(events[-1][0], "done")
        self.assertIn("hello stream", events[-1][1]["answer"])
        self.assertIn("ttft_ms", events[-1][1])
        self.assertTrue(gateway.warmup()["ok"])


class JarvisModeTests(unittest.TestCase):
    def setUp(self):
        config = Config(bridge_token="test-token", mock_model=True, unsloth_model="mock-jarvis")
        self.gateway = HaloGateway(config)

    def test_each_jarvis_mode_mock_ask(self):
        from halo_gateway.server import JARVIS_MODES
        for mode, (_, hud_limit) in JARVIS_MODES.items():
            with self.subTest(mode=mode):
                body = self.gateway.ask(
                    {"prompt": f"{mode} check", "mode": mode, "session_id": f"mode-{mode}"}
                )
                self.assertEqual(body["mode"], mode)
                self.assertIn(f"{mode} check", body["answer"])
                self.assertLessEqual(len(body["display_text"]), hud_limit)

    def test_mode_system_prompt_injected(self):
        *_, messages, hud_limit, _shape, _ocr = self.gateway._prepare(
            {"prompt": "status", "mode": "stack"}
        )
        self.assertIn("read-only status only", messages[0]["content"])
        self.assertEqual(hud_limit, 200)

    def test_base_modes_still_work(self):
        for mode in ("text", "voice"):
            body = self.gateway.ask({"prompt": "hello", "mode": mode})
            self.assertEqual(body["mode"], mode)
        with self.assertRaises(ValueError):
            self.gateway.ask({"prompt": "see", "mode": "vision"})

    def test_invalid_mode_rejected(self):
        with self.assertRaises(ValueError):
            self.gateway.ask({"prompt": "hello", "mode": "bogus"})

    def test_mode_stream_done(self):
        events = list(self.gateway.ask_stream({"prompt": "drill me", "mode": "drill"}))
        self.assertEqual(events[-1][1]["mode"], "drill")

    def test_status_lists_modes(self):
        modes = self.gateway.status()["modes"]
        for mode in ("rea", "bench", "stack", "drill", "family",
                     "translate", "compass", "memory", "text", "voice", "vision"):
            self.assertIn(mode, modes)


class LatencyOptTests(unittest.TestCase):
    def test_display_text_matches_reference(self):
        import re as _re
        def ref(answer, limit=280):
            compact = _re.sub(r"\s+", " ", answer).strip()
            if len(compact) <= limit:
                return compact
            return compact[: limit - 1].rsplit(" ", 1)[0].rstrip(" ,;:") + "…"
        cases = [
            "short answer", "word " * 200, "a  b\n\n c\t" * 100,
            "x" * 500, " " * 400 + "hello world " * 60,
            "hello, " * 80, "  padded  ", "one " + "y" * 400,
        ]
        for limit in (160, 200, 240, 280):
            for case in cases:
                self.assertEqual(display_text(case, limit), ref(case, limit))

    def test_http_stream_chunked_intact(self):
        config = Config(bridge_token="test-token", mock_model=True,
                        unsloth_model="mock-jarvis", rate_limit_per_minute=10000)
        server = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(HaloGateway(config)))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            req = urllib.request.Request(
                f"http://127.0.0.1:{server.server_address[1]}/v1/halo/ask/stream",
                data=json.dumps({"prompt": "hi there", "mode": "text"}).encode(),
                method="POST")
            req.add_header("Authorization", "Bearer test-token")
            with urllib.request.urlopen(req, timeout=5) as resp:
                body = resp.read().decode()
            self.assertIn("event: token", body)
            self.assertIn("event: done", body)
            self.assertIn("hi there", body)
        finally:
            server.shutdown(); server.server_close()
