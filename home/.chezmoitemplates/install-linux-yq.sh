#!/usr/bin/env bash
set -euo pipefail

# https://github.com/mikefarah/yq/releases/tag/v4.54.3
case "$(uname -m)" in
    x86_64)
        arch=amd64
        sha256=129534601871538efe0ba4c5e62a34fb1d5f469bcb975c4fddeb467d82974973
        ;;
    aarch64|arm64)
        arch=arm64
        sha256=89f69310b61b68d1245065a1241d1fc843f7a36cd6103ffd77ad987613bd1b67
        ;;
    *)
        echo '[install-packages][error] install mikefarah/yq manually on platforms other than amd64 and arm64' >&2
        exit 1
        ;;
esac

mkdir -p "$HOME/.local/bin"
download=$(mktemp "$HOME/.local/bin/.yq.XXXXXXXX")
trap 'rm -f "$download"' EXIT
curl -fsSL "https://github.com/mikefarah/yq/releases/download/v4.54.3/yq_linux_$arch" -o "$download"
printf '%s  %s\n' "$sha256" "$download" | sha256sum -c - >/dev/null || {
    echo '[install-packages][error] yq SHA-256 verification failed' >&2
    exit 1
}
chmod 755 "$download"
mv -fT "$download" "$HOME/.local/bin/yq"
