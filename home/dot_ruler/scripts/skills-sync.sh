#!/usr/bin/env bash
set -euo pipefail

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
destination="$HOME/.ruler/skills"
overrides="$HOME/.ruler/overrides"
upstream="${XDG_CACHE_HOME:-$HOME/.cache}/ruler/upstream"
export PATH="$HOME/.local/bin:$PATH"

mkdir -p "$upstream" "$destination"
sources=$(yq -o=json -I=0 '.[]' "$scripts/skills.yaml")
while IFS= read -r source; do
    id=$(yq -er '.id' <<< "$source")
    url=$(yq -er '.url' <<< "$source")
    branch=$(yq -er '.branch' <<< "$source")
    clone="$upstream/$id"

    # 최초 실행은 복제, 재실행은 갱신
    if [[ ! -d $clone ]]; then
        git clone --depth 1 --branch "$branch" "$url" "$clone"
    else
        git -C "$clone" --git-dir=.git remote set-url origin "$url"
        git -C "$clone" --git-dir=.git pull --ff-only origin "$branch"
    fi

    entries=$(yq -r '.skills[] | [.name, .path] | @tsv' <<< "$source")
    while IFS=$'\t' read -r name source_path; do
        # 목록의 외부 스킬만 교체하고 나머지 사용자 스킬은 보존합니다.
        test -d "$clone/$source_path"
        rm -rf "${destination:?}/${name:?}"
        mkdir -p "$destination/$name"
        cp -Rp "$clone/$source_path/." "$destination/$name/"
        for override in "$overrides/$name"/*.replace "$overrides/$name"/*.append; do
            [[ -f $override ]] || continue
            filename=${override##*/}
            target="$destination/$name/${filename%.*}"
            if [[ -L $target ]]; then
                echo "[skills-sync][error] override target is a symlink: $target" >&2
                exit 1
            fi
            if [[ $override == *.replace ]]; then
                cat "$override" > "$target"
            else
                printf '\n' >> "$target"
                cat "$override" >> "$target"
            fi
        done
    done <<< "$entries"

    setup=$(yq -r '.setup // ""' <<< "$source")
    if [[ -n $setup ]]; then
        (cd "$HOME" && bash -euo pipefail -c "$setup")
    fi
done <<< "$sources"

ruler apply --local-only --project-root "$HOME"
