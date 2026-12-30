#!/usr/bin/env bash

set -euo pipefail

managed="$(chezmoi managed --include=all)"
for target in \
    Brewfile \
    .config/cmux/cmux.json \
    .config/egasu/egasu.plist \
    .config/rectangle/RectangleConfig.json \
    .config/stats/Stats.plist \
    .config/tokscale/submit.sh \
    .local/bin/dotfiles-update \
    Library/LaunchAgents/ai.tokscale.submit.plist \
    Library/LaunchAgents/dev.dotfiles.update.plist \
    Pictures/Wallpapers/tahoe-untitled.png; do
    if grep -Fxq "$target" <<<"$managed"; then
        echo "macOS-only target is managed on Linux: $target" >&2
        exit 1
    fi
done
