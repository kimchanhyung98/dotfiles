#!/usr/bin/env bash
set -euo pipefail

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
destination="$HOME/.ruler/skills"
overrides="$HOME/.ruler/overrides"
upstream="${XDG_CACHE_HOME:-$HOME/.cache}/ruler/upstream"
export PATH="$HOME/.local/bin:$PATH"

mkdir -p "$upstream" "$destination"
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
sources=$(yq -o=json -I=0 '.[]' "$scripts/skills.yaml")
while IFS= read -r source; do
    id=$(yq -er '.id' <<< "$source")
    url=$(yq -er '.url' <<< "$source")
    commit=$(yq -r '.commit // ""' <<< "$source")
    clone="$upstream/$id"

    if [[ -n $commit && ! $commit =~ ^[0-9a-f]{40}$ ]]; then
        echo "[skills-sync][error] invalid commit for $id: $commit" >&2
        exit 1
    fi
    git init --quiet --bare "$clone.git"
    if [[ -n $commit ]]; then
        # 고정 커밋이 이미 캐시에 있으면 원격에 접속하지 않는다.
        if ! git --git-dir="$clone.git" cat-file -e "$commit^{commit}" 2>/dev/null; then
            git --git-dir="$clone.git" fetch --no-tags --depth 1 "$url" "$commit"
        fi
    else
        branch=$(yq -er '.branch' <<< "$source")
        # 이번에 가져온 브랜치 끝 커밋만 배포해 원격에서 철회한 커밋이 남지 않게 한다.
        git --git-dir="$clone.git" fetch --no-tags --depth 1 "$url" "refs/heads/$branch"
        commit=$(git --git-dir="$clone.git" rev-parse --verify 'FETCH_HEAD^{commit}')
    fi

    entries=$(yq -r '.skills[] | [.name, .path] | @tsv' <<< "$source")
    while IFS=$'\t' read -r name source_path; do
        # 작업 디렉터리에 남은 파일이 섞이지 않도록 지정한 커밋에서만 추출한다.
        source_dir="$staging/$name"
        mkdir "$source_dir"
        tree="$commit:$source_path"
        # 대소문자를 구분하지 않는 디스크에서 파일이 덮어써지기 전에 Git 원본으로 판별한다.
        entry=$(git --git-dir="$clone.git" ls-tree --name-only "$tree" | LC_ALL=C awk 'tolower($0) == "skill.md"')
        paths=(.)
        if [[ $entry == *$'\n'* ]]; then
            if ! grep -Fxq SKILL.md <<< "$entry"; then
                echo "[skills-sync][error] ambiguous SKILL.md filename in $id:$source_path" >&2
                exit 1
            fi
            # 이름이 충돌하는 파일 시스템에서만 다른 표기를 추출 대상에서 뺀다.
            : > "$staging/.case-probe"
            if [[ -e $staging/.CASE-PROBE ]]; then
                while IFS= read -r variant; do
                    [[ $variant == SKILL.md ]] || paths+=(":(exclude,literal)$variant")
                done <<< "$entry"
            fi
            entry=SKILL.md
        fi
        git --git-dir="$clone.git" archive "$tree" -- "${paths[@]}" | tar -xf - -C "$source_dir"

        target="$source_dir/SKILL.md"
        entry="$source_dir/$entry"
        if [[ -f $entry && ! -L $entry && $entry != "$target" ]]; then
            if [[ $entry -ef $target ]]; then
                mv "$entry" "$target"
            else
                cp -p "$entry" "$target"
            fi
        fi
        if [[ -L $target || ( -e $target && ! -f $target ) ]]; then
            echo "[skills-sync][error] invalid SKILL.md in $id:$source_path" >&2
            exit 1
        fi
        replacement="$overrides/$name/SKILL.md.replace"
        if [[ -f $replacement && ! -s $replacement ]]; then
            echo "[skills-sync][error] empty SKILL.md.replace: $replacement" >&2
            exit 1
        elif [[ ! -f $replacement && ! -s $target ]]; then
            echo "[skills-sync][error] missing SKILL.md in $id:$source_path" >&2
            exit 1
        fi

        skill_dir="$destination/$name"
        # 목록의 외부 스킬만 교체하고 나머지 사용자 스킬은 보존합니다.
        rm -rf "${destination:?}/${name:?}"
        mkdir -p "$destination/$name"
        cp -Rp "$source_dir/." "$destination/$name/"

        for override in "$overrides/$name"/*.replace "$overrides/$name"/*.prefix "$overrides/$name"/*.append; do
            [[ -f $override ]] || continue
            filename=${override##*/}
            target="$skill_dir/${filename%.*}"
            if [[ -L $target ]]; then
                echo "[skills-sync][error] override target is a symlink: $target" >&2
                exit 1
            fi
            if [[ $override == *.replace ]]; then
                cat "$override" > "$target"
            elif [[ $override == *.prefix ]]; then
                (
                    tmp=$(mktemp "$target.XXXXXX")
                    trap 'rm -f "$tmp"' EXIT
                    cp -p "$target" "$tmp"
                    cat "$override" "$target" > "$tmp"
                    mv "$tmp" "$target"
                )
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
