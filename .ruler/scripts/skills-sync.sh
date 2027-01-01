#!/usr/bin/env bash
set -euo pipefail

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
repo=$(cd "$scripts/../.." && pwd -P)
destination="$repo/.ruler/skills"
overrides="$repo/.ruler/overrides"

mkdir -p "$repo/.temp/upstream" "$destination"
staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
sources=$(yq -o=json -I=0 '.[]' "$scripts/skills.yaml")
while IFS= read -r source; do
    id=$(yq -er '.id' <<< "$source")
    url=$(yq -er '.url' <<< "$source")
    branch=$(yq -er '.branch' <<< "$source")
    clone="$repo/.temp/upstream/$id"

    git check-ref-format "refs/heads/$branch"
    git init --quiet --bare "$clone.git"
    # 원격 브랜치가 되돌아가도 이번에 가져온 내용만 사용한다.
    git --git-dir="$clone.git" fetch --no-tags --depth 1 "$url" "refs/heads/$branch"
    commit=$(git --git-dir="$clone.git" rev-parse --verify 'FETCH_HEAD^{commit}')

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
        if git -C "$repo" check-ignore -q -- "$skill_dir/SKILL.md"; then
            skill_entry="$source_dir/SKILL.md"
        elif git -C "$repo" ls-files --error-unmatch -- "$skill_dir/SKILL.md" >/dev/null 2>&1; then
            skill_entry="$skill_dir/SKILL.md"
        else
            echo "[skills-sync][error] SKILL.md is neither ignored nor tracked: $skill_dir" >&2
            exit 1
        fi

        for override in "$overrides/$name"/*.replace "$overrides/$name"/*.prefix "$overrides/$name"/*.append; do
            [[ -f $override ]] || continue
            filename=${override##*/}
            git -C "$repo" check-ignore -q -- "$skill_dir/${filename%.*}" || continue
            target="$source_dir/${filename%.*}"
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

        # Ruler는 직접 추적하는 진입 파일이 심볼릭 링크이면 복사하지 않는다.
        if [[ -L $skill_entry || ! -f $skill_entry || ! -s $skill_entry ]]; then
            echo "[skills-sync][error] missing or invalid SKILL.md: $skill_dir" >&2
            exit 1
        fi
    done <<< "$entries"
done <<< "$sources"

# 모든 원본과 변경 파일을 준비한 뒤 Git에서 제외한 파일만 교체한다.
while IFS= read -r source; do
    names=$(yq -er '.skills[].name' <<< "$source")
    while IFS= read -r name; do
        source_dir="$staging/$name"
        skill_dir="$destination/$name"
        git -C "$repo" clean -fdX -- ".ruler/skills/${name:?}"
        mkdir -p "$skill_dir"
        while IFS= read -r -d '' entry; do
            relative="${entry#"$source_dir/"}"
            if git -C "$repo" check-ignore -q -- "$skill_dir/$relative"; then
                mkdir -p "$(dirname "$skill_dir/$relative")"
                cp -Rp "$entry" "$skill_dir/$relative"
            fi
        done < <(find "$source_dir" \( -type f -o -type l \) -print0)
    done <<< "$names"

    setup=$(yq -r '.setup // ""' <<< "$source")
    if [[ -n $setup ]]; then
        (cd "$repo" && bash -euo pipefail -c "$setup")
    fi
done <<< "$sources"

"$repo/node_modules/.bin/ruler" apply --local-only --project-root "$repo"
