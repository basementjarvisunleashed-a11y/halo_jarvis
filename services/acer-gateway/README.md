# Acer gateway

Zero-dependency Python 3.10+ service. It binds to loopback by default and should be reached from the phone only through Tailscale Serve.

## Configure

Environment variables are documented in `.env.example`. Required:

- `HALO_BRIDGE_TOKEN` — long random token entered in the phone bridge.
- `UNSLOTH_API_KEY` — created in Unsloth Settings → API; never leaves the Acer.
- `UNSLOTH_BASE_URL` — default `http://127.0.0.1:8888/v1`.
- `UNSLOTH_MODEL` — optional; if empty, the first loaded model from `/v1/models` is used.

## Run

```powershell
python run_gateway.py
```

## Test

```powershell
python -m unittest discover -s tests -v
```

## Mock mode

```powershell
$env:HALO_BRIDGE_TOKEN = "test-token"
$env:HALO_MOCK_MODEL = "1"
python run_gateway.py
```

Mock mode proves phone/gateway wiring without Unsloth. It must not be used as evidence the real model works.
