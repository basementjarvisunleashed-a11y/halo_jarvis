import base64
import struct
import unittest

from halo_gateway.config import Config
from halo_gateway.images import image_dimensions, resize_advice
from halo_gateway.server import HaloGateway
from halo_gateway.tiers import tier_for_model, vram_budget_gb
from halo_gateway.unsloth import UnslothClient


def png(w, h):
    return b"\x89PNG\r\n\x1a\n" + b"\x00\x00\x00\x0dIHDR" + struct.pack(">II", w, h)


class TierTests(unittest.TestCase):
    def test_epic_unchanged(self):
        t = tier_for_model("Huihui-Qwen3.5-2B-abliterated.Q4_K_M")
        self.assertEqual((t.name, t.max_tokens), ("epic-2b", 64))

    def test_bigger_shrinks(self):
        self.assertEqual(tier_for_model("Qwen3-VL-4B-Q4").max_tokens, 56)
        self.assertEqual(tier_for_model("Qwen3-8B-Q4").name, "pro-8b")
        self.assertEqual(tier_for_model("x", "max-14b+").max_tokens, 40)
        self.assertEqual(tier_for_model("unknown").name, "epic-2b")

    def test_vram(self):
        self.assertTrue(vram_budget_gb(2, "q4")["fits_6gb"])
        self.assertFalse(vram_budget_gb(8, "q4")["fits_6gb"])
        self.assertTrue(vram_budget_gb(8, "q4")["fits_12gb"])

    def test_gateway_tier_cap(self):
        cfg = Config(allow_no_auth=True, mock_model=True,
                     unsloth_model="Qwen3-8B-Q4")
        gw = HaloGateway(cfg)
        self.assertEqual(gw.status()["limits"]["max_tokens"], 48)
        self.assertEqual(gw.ask({"prompt": "hi"})["model_tier"], "pro-8b")

    def test_cache_hint(self):
        c = UnslothClient(Config(allow_no_auth=True, mock_model=True))
        self.assertTrue(c._payload("m", [], False)["cache_prompt"])


class ImageTests(unittest.TestCase):
    def test_png_dims_and_advice(self):
        self.assertEqual(image_dimensions(png(4000, 3000)), (4000, 3000))
        self.assertIn("512px", resize_advice((4000, 3000), 512))
        self.assertIsNone(resize_advice((512, 512), 512))

    def test_advice_in_ask(self):
        cfg = Config(allow_no_auth=True, mock_model=True)
        gw = HaloGateway(cfg)
        body = gw.ask({"prompt": "what", "mode": "vision",
                       "image_base64": base64.b64encode(png(4000, 3000)).decode()})
        self.assertIn("image_advice", body)


if __name__ == "__main__":
    unittest.main()
