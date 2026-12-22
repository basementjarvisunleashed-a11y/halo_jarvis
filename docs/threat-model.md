# Threat model - Halo Jarvis bridge

Scope: Halo glasses -> phone bridge app -> Tailscale -> Acer gateway ->
Unsloth local model, and the answer path back. Deployment controls are in
`security.md`; procedure is in `acer-tailscale-runbook.md`.

## Assets

| Asset | Why it matters |
|---|---|
| Local model compute (Acer GPU) | Abuse = free inference for an attacker, denial of HgX's own use |
| Unsloth API key | Direct model access if the API were ever exposed |
| Gateway token | Authorizes asks through the bridge |
| Voice, camera images, transcripts | Intimate household data; the privacy core of the design |
| Acer host integrity | Bitcoin stack, local models, files live on the same machine |
| Tailnet membership | The network boundary itself |
| Availability of the bridge | Jarvis must answer when called |

Explicitly **not** assets of this system, because they must never enter it:
wallet seeds, node/LND passwords, spending authority, email/calendar
credentials. The gateway offers ask/answer only - no tools, no shell, no
file access, no admin endpoints.

## Trust boundaries

```text
[glasses] --BLE--> [phone app] --WireGuard/Tailscale--> [Acer: Serve]
                                                            |
                                                     [gateway :8765]
                                                            |
                                                     [Unsloth :8888]
```

1. **BLE link (glasses <-> phone):** short range; pairing is the control.
   Anyone in radio range can see that a device exists; content requires
   the paired phone app.
2. **Phone app:** holds the gateway token in the keychain and the tailnet
   session. A compromised/unlocked phone crosses this boundary.
3. **Tailnet:** WireGuard-encrypted, identity-based. Membership is granted
   by the tailnet admin; Serve exposes the gateway to members only.
4. **Acer host:** gateway and Unsloth on localhost; DPAPI secrets and ACLs
   protect at rest; the scheduled task runs unprivileged.
5. **Model output:** untrusted text. It is displayed/spoken, never executed.

## Adversaries and threats

| # | Threat | Path | Mitigation | Residual risk |
|---|---|---|---|---|
| T1 | Internet attacker reaches gateway/model | Public exposure via Funnel, port-forward, or `0.0.0.0` bind | Localhost bind; Serve tailnet-only; scripts refuse Funnel; no router forwards; firewall rule tailnet-scoped | Misconfiguration by hand outside the scripts; health check flags Funnel |
| T2 | LAN attacker (compromised IoT, guest Wi-Fi) | Direct LAN connection to 8765/8888 | Both services bind 127.0.0.1; nothing listens on LAN | None known while binds hold |
| T3 | Stolen/lost phone | Tailnet session + stored gateway token | Phone lock/biometrics; remove device from tailnet; rotate gateway token | Window between loss and revocation |
| T4 | Tailnet account takeover | Attacker adds own device, reaches Serve | Strong IdP auth + MFA; device approval; key expiry; gateway token still required | Token is the second lock; rotate on suspicion |
| T5 | Token/key leakage | Screenshots, chat, git, logs, plain-text files | Hidden prompts; DPAPI at rest; no-logging rules; rotation procedure | Human error; rotation is cheap, use it |
| T6 | Prompt injection via voice/camera | Sign, screen, or bystander speech instructs the model | Model has no tools; output is text only; gateway system instructions treat scene content as data | Wrong/manipulated answers; social engineering of HgX via spoken output |
| T7 | Eavesdropping on content | Network sniffing phone->Acer | WireGuard encryption end to end; Serve TLS to the phone | Endpoint compromise only |
| T8 | Acer malware / local attacker | Reads DPAPI secrets as the user, abuses model, pivots to stack | BitLocker, Defender, least-privilege task, ACLs, separate secrets per system | Full host compromise is out of scope; rebuild + rotate |
| T9 | Denial of service | Ask flooding from a tailnet device; GPU contention with overnight jobs | Token required; single-user tailnet; gateway should timeout and cap concurrency/prompt size | Self-inflicted contention is the realistic case |
| T10 | Privacy leakage via logs/backups | Prompts/images persisted on Acer | No prompt/image logging by default; 14-day log retention; backups exclude secrets and content | Debug logging left on; checklist item |
| T11 | Supply-chain / update tampering | Malicious gateway source copy | Updates from HgX-controlled source; diff review; backup + health gate + rollback; keep gateway dependency-free (stdlib) | Review discipline |
| T12 | Physical observation | Bystanders hear spoken answers; display shoulder-surfing | Bone conduction is semi-private; short display cards; deliberate tap-to-ask | Inherent to wearables; user judgment |

## Abuse cases checked

- **"Just enable Funnel so the phone works without VPN."** Refused by
  design. That publishes a local-model endpoint to the internet behind one
  bearer token. The VPN toggle is the price of sovereignty.
- **Model asked to reveal its system prompt or keys.** Keys are never in
  the prompt; the gateway injects the Unsloth key as an HTTP header, not
  model context. Worst case is prompt disclosure, not credential loss.
- **Camera pointed at a malicious QR/sign:** treated as scene data (T6).
  No URL fetching, no tool calls, no actions from model output.
- **Replayed ask requests:** bearer token over TLS/WireGuard; replay
  requires already holding the token and tailnet access, at which point
  fresh requests are equally possible. Impact is bounded to model answers.
- **Gateway as pivot to the Bitcoin stack:** no endpoints, no shell, no
  file access, unprivileged user. A gateway bug should die in the gateway.

## Assumptions

- Tailscale's coordination and WireGuard implementation are trustworthy;
  traffic is end-to-end encrypted, relays see ciphertext only.
- Windows DPAPI + ACLs + BitLocker protect secrets at rest on a powered-off
  or locked machine.
- The phone OS keychain protects the gateway token on a locked phone.
- Unsloth's API key check and localhost bind behave as documented.
- HgX is the only tailnet user; devices are personally controlled.

## Out of scope

- Compromise of the Acer OS, phone OS, or Tailscale account beyond the
  mitigations above.
- The stock Noa app and Brilliant Labs cloud (separate system, separate
  data practices).
- Meta/Ray-Ban glasses path.
- Physical theft of the glasses themselves (no secrets stored on Halo;
  pairing lives on the phone).

## Review triggers

Revisit this model before any of: adding gateway endpoints or tools,
exposing anything beyond Serve, adding cloud model fallback, storing
transcripts/images, multi-user tailnet access, or moving the gateway off
the Acer.
