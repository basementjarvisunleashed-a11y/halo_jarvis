#!/usr/bin/env python3
"""Run the Halo Jarvis Acer gateway without installing a package."""

from halo_gateway.config import Config
from halo_gateway.server import serve

if __name__ == "__main__":
    serve(Config.from_env())
