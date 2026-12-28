---
name: video-tools
description: "Use when making, editing or rendering any video, motion graphics, film-style clip, pixel effect, audio analysis, maths animation or 3D scene. Installs and explains the open source video toolkit: HyperFrames, OpenFilm, OpenChatCut, Lemo-Opuscar, Pixelfx, Manim, Librosa, react-three-rapier and Blender MCP."
---

# Video tools

Cloud sessions reset, so install the toolkit when a video job starts. Run both scripts from this skill's `scripts/` folder (safe to re-run):

1. `bash scripts/setup-video-tools.sh` installs HyperFrames (CLI and its skills) and the OpenFilm skill.
2. `bash scripts/setup-video-tools-2.sh` installs the Lemo-Opuscar and Pixelfx skills, Manim and Librosa (in `/tmp/venv-media`) and the Blender MCP helper.

Then read the installed skill that fits the job.

| Job | Tool |
|---|---|
| Video from HTML, captions, explainers, remake a video | HyperFrames. Render with `hyperframes render -q draft -w 2` to keep CPU low |
| Agent plus timeline editor, film as a web page | OpenFilm (`npx -y openfilm@latest`) |
| Film styles made entirely in code | Lemo-Opuscar |
| Pixel art effects and sprite sheets | Pixelfx |
| Maths and diagram animation | Manim (`/tmp/venv-media/bin/manim -ql file.py Scene`) |
| Beats, tempo, audio analysis | Librosa |
| 3D physics in a web page | `npm i @react-three/rapier @react-three/fiber three` inside the project |
| Blender scenes | Blender MCP. Needs Blender and its addon on the PC, not in the cloud |
| Visual chat editor | OpenChatCut. Needs Node 24, best run on the PC |

## Licences

OpenChatCut is AGPL-3.0 and Blender MCP is GPL-3.0. Use them for our own video work only. Never put their code inside a client site or an app. The rest are MIT or Apache 2.0.

## Rules that still apply

The project's own rules and the owner's taste come first. The tools do not change them. Show a draft video to the owner before anything is posted or sent.
