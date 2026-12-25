import base64, struct, unittest
from halo_gateway.answers import apply_shape, currency_check, detect_shape
from halo_gateway.config import Config
from halo_gateway.server import HaloGateway

def png(w,h): return b"\x89PNG\r\n\x1a\n"+b"\x00\x00\x00\x0dIHDR"+struct.pack(">II",w,h)

class ShapeTests(unittest.TestCase):
    def test_shapes(self):
        self.assertEqual(apply_shape("Ottawa. That's the only answer.","one_word"),"Ottawa")
        self.assertEqual(apply_shape("81. Simple arithmetic","number"),"81")
        self.assertEqual(apply_shape("OK sure thing","ok"),"OK")
        self.assertEqual(detect_shape("Capital? One word."),"one_word")
        self.assertEqual(detect_shape("9x9? Number only."),"number")
    def test_currency(self):
        self.assertTrue(currency_check("Read price","HALO JARVIS.49"))
        self.assertTrue(currency_check("price?",".99"))
        self.assertFalse(currency_check("Read price","HALO JARVIS $5.49"))
        self.assertFalse(currency_check("Read sign","Gate B22"))
    def test_ask_shape_and_ocr_advice(self):
        gw=HaloGateway(Config(allow_no_auth=True,mock_model=True))
        b=gw.ask({"prompt":"Capital of Canada? One word."})
        self.assertEqual(len(b["answer"].split()),1); self.assertEqual(b["answer_shape"],"one_word")
        v=gw.ask({"prompt":"Read the price. One line.","mode":"vision",
                  "image_base64":base64.b64encode(png(512,512)).decode()})
        self.assertIn("640px",v["image_advice"]); self.assertIn("ocr_uncertain",v)
    def test_deep_warmup_mock(self):
        gw=HaloGateway(Config(allow_no_auth=True,mock_model=True))
        w=gw.warmup(); self.assertTrue(w["ok"] and w["vision_ok"] and w["deep"])
        self.assertFalse(gw.warmup(deep=False)["deep"])
if __name__=="__main__": unittest.main()
