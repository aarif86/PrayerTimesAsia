#!/usr/bin/env bash
# Second batch of video and 3D tools. Run after setup-video-tools.sh. Safe to re-run. 28 Dec 2026.
set -e
npx -y skills add lemomo-ai/lemo-opuscar -y      # film styles made in code (MIT)
npx -y skills add patch-gg/pixelfx -y            # pixel art effects (MIT)
npm i -g github:patch-gg/pixelfx
# Python tools in one venv. manim needs cairo and pango headers first.
apt-get update -q && apt-get install -y -q libcairo2-dev libpango1.0-dev pkg-config python3-dev
python3 -m venv /tmp/venv-media && /tmp/venv-media/bin/pip install -q librosa manim
# Blender MCP server (GPL-3.0). It only works with Blender plus its addon on the PC.
pip install -q uv && claude mcp add blender uvx mcp-for-blender || true
# react-three-rapier is a library, add it inside a project that needs it:
#   npm i @react-three/rapier @react-three/fiber three
