# Security Policy

Halo Jarvis is a personal, sovereign system: glasses and phone on the
owner's body, gateway and local model on the owner's Acer, reachable over
the owner's tailnet only. There is no public service to attack — and keeping
it that way is the security model.

## Invariants

- Halo is an untrusted sensor/display peripheral: no seeds, passwords,
  private keys, spending authority, or shell access on the glasses.
- The phone holds only a revocable bridge token in secure storage.
- The Acer gateway alone holds the Unsloth API key, DPAPI-encrypted for the
  installing Windows user; the bridge token is distinct from that key.
- The gateway binds Acer loopback and is exposed only through Tailscale
  Serve HTTPS (tailnet only). Tailscale Funnel and public port forwarding
  are forbidden for the gateway and the model.
- Unsloth stays on Acer loopback from the gateway's perspective; no cloud
  fallback by default.
- Pairing codes are single-use per gateway restart and are never committed,
  logged, or posted.
- Model output is not proof an action happened; exits and safety controls
  are never gated behind model behaviour.

See `docs/security.md` and `docs/threat-model.md` for the full design.

## Reporting a vulnerability

Do not open a public issue containing a secret, token, pairing code,
tailnet hostname, or exploit detail that endangers a live deployment.

Email **basementjarvisunleashed@gmail.com** with:

- the affected surface (Halo, iPhone, iPad, Watch, Acer gateway, Android),
- commit SHA and versions,
- a redacted reproduction,
- impact in plain terms.

You will get an acknowledgement, a fix or a plain explanation, and credit if
you want it. There is no bug bounty; this is an open-source personal
platform, maintained in the open.

## Supported versions

The `main` branch is the supported line. Fixes land there first; there are
no long-term support branches.

@basementjarvisu · basementjarvisunleashed@gmail.com
