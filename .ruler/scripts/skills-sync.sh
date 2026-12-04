#!/usr/bin/env bash
set -euo pipefail

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
repo=$(cd "$scripts/../.." && pwd -P)
destination="$repo/.ruler/skills"
overrides="$repo/.ruler/overrides"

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
        git -C "$clone" --git-dir=.git remote set-url origin "$url"
        git -C "$clone" --git-dir=.git pull --ff-only origin "$branch"
    fi

    entries=$(yq -r '.skills[] | [.name, .path] | @tsv' <<< "$source")
    while IFS=$'\t' read -r name source_path; do
        # Git에서 제외한 다운로드 파일만 정리, 직접 작성한 파일 보존
        test -d "$clone/$source_path"
        git -C "$repo" clean -fdX -- ".ruler/skills/${name:?}"
        mkdir -p "$destination/$name"
        while IFS= read -r -d '' entry; do
            relative="${entry#"$clone/$source_path/"}"
            if git -C "$repo" check-ignore -q -- ".ruler/skills/$name/$relative"; then
                mkdir -p "$(dirname "$destination/$name/$relative")"
                cp -Rp "$entry" "$destination/$name/$relative"
            fi
        done < <(find "$clone/$source_path" \( -type f -o -type l \) -print0)
        for override in "$overrides/$name"/*.replace "$overrides/$name"/*.append; do
            [[ -f $override ]] || continue
            filename=${override##*/}
            target="$destination/$name/${filename%.*}"
            git -C "$repo" check-ignore -q -- "$target" || continue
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
        (cd "$repo" && bash -euo pipefail -c "$setup")
    fi
done <<< "$sources"

"$repo/node_modules/.bin/ruler" apply --local-only --project-root "$repo"
