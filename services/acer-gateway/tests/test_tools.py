import unittest

from halo_gateway.config import Config
from halo_gateway.server import HaloGateway
from halo_gateway.tools import (
    ToolError, ToolRunner, assert_public_https_url, calculator,
    current_time, deterministic_tool, parse_search_html, web_search,
)

FAKE_HTML = """
<html><body><table>
<tr><td><a class="result-link" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fexample.com%2Fbtc">Bitcoin price today</a></td></tr>
<tr><td class="result-snippet">BTC trades near a round number.</td></tr>
<tr><td><a class="result-link" href="https://news.example.org/story">Market news</a></td></tr>
<tr><td class="result-snippet">Markets moved.</td></tr>
</table></body></html>
"""


def fake_search(query):
    return {"tool": "web_search", "query": query,
            "results": [{"title": "Bitcoin price today",
                         "url": "https://example.com/btc",
                         "snippet": "BTC near a round number."}],
            "sources": [{"title": "Bitcoin price today",
                         "url": "https://example.com/btc"}]}


class ToolUnitTests(unittest.TestCase):
    def test_calculator_safe_ast(self):
        self.assertEqual(calculator("2 + 3 * 4")["result"], 14)
        self.assertEqual(calculator("sqrt(144) + pi")["result"], round(12 + 3.141592653589793, 10))
        for bad in ("__import__('os')", "2**9999", "1/0", "open('x')", "x + 1"):
            with self.assertRaises(ToolError, msg=bad):
                calculator(bad)

    def test_current_time(self):
        body = current_time("America/Toronto")
        self.assertIn("iso", body)
        with self.assertRaises(ToolError):
            current_time("Not/AZone")

    def test_parse_search_html(self):
        results = parse_search_html(FAKE_HTML)
        self.assertEqual(len(results), 2)
        self.assertEqual(results[0]["url"], "https://example.com/btc")
        self.assertIn("round number", results[0]["snippet"])

    def test_web_search_pluggable_provider(self):
        seen = {}

        def fetcher(url, cap):
            seen["url"] = url
            return FAKE_HTML.encode(), "text/html"

        out = web_search("bitcoin price", search_url="https://search.example.com/?q={query}",
                         fetcher=fetcher)
        self.assertIn("q=bitcoin+price", seen["url"])
        self.assertEqual(len(out["sources"]), 2)

    def test_ssrf_guards(self):
        for url in ("http://example.com/", "https://127.0.0.1/",
                    "https://10.0.0.5/admin", "https://[::1]/",
                    "https://localhost:8765/", "https://user:pass@example.com/"):
            with self.assertRaises(ToolError, msg=url):
                assert_public_https_url(url)

    def test_deterministic_triggers(self):
        self.assertEqual(deterministic_tool("search for halo glasses")[0], "web_search")
        self.assertEqual(deterministic_tool("latest bitcoin price")[0], "web_search")
        self.assertEqual(deterministic_tool("weather tomorrow")[0], "web_search")
        self.assertEqual(deterministic_tool("what time is it")[0], "current_time")
        self.assertEqual(deterministic_tool("calculate 12 * 9")[0], "calculator")
        self.assertEqual(deterministic_tool("read https://example.com/x")[0], "fetch_url")
        self.assertIsNone(deterministic_tool("tell me a story"))


class _ToolStubClient:
    """First reply asks for a tool; second answers from the injection."""

    def __init__(self):
        self.calls = 0

    def chat(self, messages):
        self.calls += 1
        if self.calls == 1:
            return "TOOL:calculator:6*7", "stub-qwen"
        assert "42" in messages[-1]["content"]
        return "Six times seven is 42.", "stub-qwen"


class ToolAskTests(unittest.TestCase):
    def setUp(self):
        config = Config(bridge_token="test-token", mock_model=True,
                        unsloth_model="mock-jarvis")
        self.gateway = HaloGateway(config)
        self.gateway.tool_runner = ToolRunner(search_fn=fake_search)

    def test_deterministic_search_ask_with_sources(self):
        body = self.gateway.ask({"prompt": "latest bitcoin price",
                                 "mode": "text", "tools": True})
        self.assertEqual(body["tools_used"][0]["name"], "web_search")
        self.assertTrue(body["tools_used"][0]["ok"])
        self.assertEqual(body["sources"][0]["url"], "https://example.com/btc")
        self.assertIn("Sources: example.com", body["display_text"])
        self.assertLessEqual(len(body["display_text"]), 280)

    def test_model_tool_line_loop(self):
        stub = _ToolStubClient()
        self.gateway._client_by_mode["text"] = stub
        body = self.gateway.ask({"prompt": "six times seven, think hard",
                                 "mode": "text", "tools": True})
        self.assertEqual(stub.calls, 2)
        self.assertIn("42", body["answer"])
        self.assertEqual(body["tools_used"][0]["name"], "calculator")

    def test_tools_off_by_default(self):
        body = self.gateway.ask({"prompt": "latest bitcoin price", "mode": "text"})
        self.assertNotIn("tools_used", body)

    def test_tools_must_be_bool(self):
        with self.assertRaises(ValueError):
            self.gateway.ask({"prompt": "hi", "tools": "yes"})

    def test_stream_with_tools(self):
        events = list(self.gateway.ask_stream(
            {"prompt": "search halo glasses news", "mode": "text", "tools": True}))
        kinds = [e[0] for e in events]
        self.assertIn("tool", kinds)
        self.assertEqual(kinds[-1], "done")
        self.assertTrue(events[-1][1]["sources"])

    def test_status_lists_tools(self):
        tools = self.gateway.status()["tools"]
        self.assertEqual(tools[:4],
                         ["web_search", "fetch_url", "current_time", "calculator"])
        self.assertEqual(len(tools), 27)  # 4 core + 23 toolpack (docs/100-TOOLS.md)


if __name__ == "__main__":
    unittest.main()
