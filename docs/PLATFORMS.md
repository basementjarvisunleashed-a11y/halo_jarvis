# Platforms
See ../platforms/README.md for the matrix. Gateway is Python stdlib
(zero deps) so every OS bundle is the same code; only the supervisor
differs: systemd (Linux/Deck), scheduled task (Windows), launchd
(macOS). iPhone/Android are the Flutter bridge; signing is the owner's.
Steam Deck is a console/client; the model stays on the Acer.
