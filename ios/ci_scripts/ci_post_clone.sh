#!/bin/sh
# Xcode Cloud only. Runs after Apple clones the repo, before it builds.
# The .xcodeproj is not in git (XcodeGen makes it from project.yml), so make it here.
# Xcode Cloud signs by itself, so swap the hand-made profile names the GitHub
# release workflow uses for the team id. Nothing in git changes.
set -eu
ROOT="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/../.." && pwd)}"
cd "$ROOT/ios"
command -v xcodegen >/dev/null 2>&1 || brew install xcodegen

sed -i '' -E "s/^([[:space:]]*)PROVISIONING_PROFILE_SPECIFIER:.*$/\\1DEVELOPMENT_TEAM: ${CI_TEAM_ID:-U5RH897WA9}/" project.yml
# A workflow whose name has "Mac" in it builds the Mac app (Mac Catalyst plus
# the menu bar item), which XcodeGen makes from project-mac.yml instead.
case "${CI_WORKFLOW:-}" in
  *Mac*|*mac*)
    sed -i '' '/PROVISIONING_PROFILE_SPECIFIER/d' project-mac.yml
    xcodegen generate --spec project-mac.yml
    ;;
  *)
    xcodegen generate
    ;;
esac
