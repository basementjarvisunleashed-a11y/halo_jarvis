# Always on, always local
Halo glasses -> iPhone -> tailnet -> Acer gateway -> abliterated
Qwen3.5-2B in Unsloth, resident on GPU (mlock, idle unload 0,
Always load). Vision encoder prewarm on gateway start + timer.
Gateway scheduled task auto-restart; Serve tailnet-only.
No cloud fallback by default. If Acer sleeps, honest queued state.
