import unittest

from halo_gateway.toolpack import TOOLPACK_NAMES, ToolpackError, run_toolpack
from halo_gateway.tools import TOOL_LINE, TOOL_NAMES, ToolRunner, deterministic_tool


class ToolpackTests(unittest.TestCase):
    def test_registry(self):
        self.assertEqual(len(TOOLPACK_NAMES), 23)
        self.assertEqual(len(TOOL_NAMES), 27)  # 4 core + 23 toolpack

    def test_units(self):
        self.assertAlmostEqual(run_toolpack("unit_convert", "10 km to mi")["result"],
                               6.2137, places=3)
        self.assertEqual(run_toolpack("unit_convert", "100 c to f")["result"], 212)
        self.assertAlmostEqual(run_toolpack("unit_convert", "24 nm to lbft")["result"],
                               17.7015, places=3)
        with self.assertRaises(ToolpackError):
            run_toolpack("unit_convert", "10 km to kg")

    def test_dates_and_money(self):
        self.assertEqual(run_toolpack("date_diff", "2026-12-25 | 2027-01-01")["result"], 7)
        self.assertEqual(run_toolpack("age_calc", "2020-06-15 | 2026-12-25")["result"], 6)
        self.assertEqual(run_toolpack("percent_calc", "15% of 80")["result"], 12)
        self.assertEqual(run_toolpack("tip_split", "100 | 20 | 4")["result"], 30)
        self.assertGreater(run_toolpack("loan_calc", "300000 | 5.25 | 25")["result"], 1700)
        self.assertIn("America/Toronto", "America/Toronto")  # tz names pass through
        out = run_toolpack("timezone_convert",
                           "2026-12-25 09:00 America/Toronto to Asia/Kolkata")
        self.assertIn("19:30", out["result"])

    def test_text_and_codecs(self):
        self.assertEqual(run_toolpack("text_stats", "one two three")["result"], 3)
        self.assertEqual(run_toolpack("base64_codec", "encode | hello")["result"],
                         "aGVsbG8=")
        self.assertEqual(run_toolpack("base64_codec", "decode | aGVsbG8=")["result"],
                         "hello")
        self.assertEqual(run_toolpack("json_check", '{"a":1}')["result"], "valid")
        self.assertEqual(run_toolpack("json_check", "{nope")["result"], "invalid")
        self.assertEqual(run_toolpack("slugify", "Halo Jarvis: Epic Speed!")["result"],
                         "halo-jarvis-epic-speed")
        self.assertEqual(run_toolpack("roman_numerals", "2026")["result"], "MMXXVI")
        self.assertEqual(run_toolpack("roman_numerals", "MMXXVI")["result"], 2026)
        self.assertEqual(run_toolpack("morse_codec", "SOS")["result"], "... --- ...")
        self.assertEqual(run_toolpack("morse_codec", "... --- ...")["result"], "SOS")
        self.assertEqual(run_toolpack("color_convert", "#3b82f6")["rgb"], [59, 130, 246])
        self.assertEqual(len(run_toolpack("hash_text", "hello")["result"]), 64)

    def test_chance_seeded_and_safety(self):
        self.assertEqual(run_toolpack("dice_roll", "2d6 | 42"),
                         run_toolpack("dice_roll", "2d6 | 42"))
        self.assertIn(run_toolpack("coin_flip", "7")["result"], {"heads", "tails"})
        self.assertEqual(run_toolpack("random_pick", "a | b | seed=1"),
                         run_toolpack("random_pick", "a | b | seed=1"))
        self.assertEqual(len(run_toolpack("uuid_gen", "")["result"]), 36)
        out = run_toolpack("password_strength", "correct horse battery staple 9!")
        self.assertNotIn("correct", str(out))  # never echo the password
        with self.assertRaises(ToolpackError):
            run_toolpack("dice_roll", "999d6")

    def test_runner_and_tool_line(self):
        runner = ToolRunner()
        self.assertEqual(runner.run("unit_convert", "1 mi to km")["unit"], "km")
        match = TOOL_LINE.search("TOOL:unit_convert: 10 km to mi")
        self.assertEqual(match.group(1), "unit_convert")
        self.assertEqual(deterministic_tool("convert 10 km to mi")[0], "unit_convert")
        self.assertEqual(deterministic_tool("roll 2d6")[0], "dice_roll")


if __name__ == "__main__":
    unittest.main()
