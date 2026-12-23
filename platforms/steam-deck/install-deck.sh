#!/bin/sh
set -eu
mkdir -p "$HOME/.local/share/halo-jarvis" "$HOME/.config/systemd/user"
cp -r services/acer-gateway/* "$HOME/.local/share/halo-jarvis/"
cat > "$HOME/.config/systemd/user/halo-jarvis-gateway.service" <<UNIT
[Unit]
Description=Halo Jarvis gateway
After=network.target
[Service]
WorkingDirectory=%h/.local/share/halo-jarvis
ExecStart=/usr/bin/python3 run_gateway.py
Restart=on-failure
[Install]
WantedBy=default.target
UNIT
systemctl --user daemon-reload
systemctl --user enable --now halo-jarvis-gateway.service
curl -fsS http://127.0.0.1:8765/health
