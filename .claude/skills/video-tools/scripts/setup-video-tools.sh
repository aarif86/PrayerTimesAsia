#!/usr/bin/env bash
# Video editing tools for every Nasar / PrayerTimesAsia project. Run from the repo root of the project that needs them.
# Created 28 Dec 2026 by Claude for Aarif Raziff. Safe to re-run.
set -e
# 1. HyperFrames (HTML to MP4, Apache 2.0). CLI plus agent skills.
npm i -g hyperframes
npx -y skills add heygen-com/hyperframes -y
# 2. OpenFilm (MIT). Agent skill, then `npx -y openfilm@latest` prints its own skills.
npx -y skills add openfilm/openfilm -y
# 3. OpenChatCut (AGPL-3.0, needs Node 24, optional visual editor). Cloud sessions have Node 22, so run it on the PC.
#    git clone https://github.com/0xsline/OpenChatCut && cd OpenChatCut && npm install && cp .env.example .env.local && npm run dev  (http://localhost:5199)
echo "Done. Test: hyperframes init demo --non-interactive && cd demo && hyperframes render -q draft"
