#!/usr/bin/env bash
set -euo pipefail
shopt -s dotglob

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
repo=$(cd "$scripts/../.." && pwd -P)
destination="$repo/.ruler/skills"

mkdir -p "$repo/.temp/upstream" "$destination"
sources=$(yq -o=json -I=0 '.[]' "$scripts/skills.yaml")
while IFS= read -r source; do
    id=$(yq -er '.id' <<< "$source")
    url=$(yq -er '.url' <<< "$source")
    branch=$(yq -er '.branch' <<< "$source")
    clone="$repo/.temp/upstream/$id"

    # 최초 실행은 복제, 재실행은 갱신
    if [[ ! -d $clone ]]; then
        git clone --depth 1 --branch "$branch" "$url" "$clone"
    else
        # 상위 저장소를 탐색하지 않도록 Git 경로 지정
        git -C "$clone" --git-dir=.git pull --ff-only origin "$branch"
    fi

    entries=$(yq -r '.skills[] | [.name, .path] | @tsv' <<< "$source")
    while IFS=$'\t' read -r name source_path; do
        # Git에서 제외한 다운로드 파일만 정리, 직접 작성한 파일 보존
        git -C "$repo" clean -fdX -- ".ruler/skills/${name:?}"
        mkdir -p "$destination/$name"
        for entry in "$clone/$source_path"/*; do
            if git -C "$repo" check-ignore -q -- ".ruler/skills/$name/${entry##*/}"; then
                cp -Rp "$entry" "$destination/$name/"
            fi
        done
    done <<< "$entries"

    setup=$(yq -r '.setup // ""' <<< "$source")
    if [[ -n $setup ]]; then
        (cd "$repo" && bash -euo pipefail -c "$setup")
    fi
done <<< "$sources"

"$repo/node_modules/.bin/ruler" apply --local-only --project-root "$repo"
