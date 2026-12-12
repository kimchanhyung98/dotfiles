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
    commit=$(yq -r '.commit // ""' <<< "$source")
    clone="$repo/.temp/upstream/$id"

    if [[ -n $commit ]]; then
        if [[ ! $commit =~ ^[0-9a-f]{40}$ ]]; then
            echo "[skills-sync][error] invalid commit for $id: $commit" >&2
            exit 1
        fi
        git init --quiet --bare "$clone.git"
        git --git-dir="$clone.git" fetch --no-tags --depth 1 "$url" "$commit"
    else
        branch=$(yq -er '.branch' <<< "$source")
        if [[ ! -d $clone ]]; then
            git clone --depth 1 --branch "$branch" "$url" "$clone"
        else
            # 상위 저장소를 탐색하지 않도록 Git 경로 지정
            git -C "$clone" --git-dir=.git remote set-url origin "$url"
            git -C "$clone" --git-dir=.git pull --ff-only origin "$branch"
        fi
    fi

    entries=$(yq -r '.skills[] | [.name, .path] | @tsv' <<< "$source")
    while IFS=$'\t' read -r name source_path; do
        source_dir="$clone/$source_path"
        if [[ -n $commit ]]; then
            # 작업 디렉터리에 남은 파일이 섞이지 않도록 지정한 커밋에서만 추출한다.
            source_dir="$staging/$name"
            mkdir "$source_dir"
            git --git-dir="$clone.git" archive "$commit:$source_path" | tar -xf - -C "$source_dir"
        fi
        # Git에서 제외한 다운로드 파일만 정리, 직접 작성한 파일 보존
        test -d "$source_dir"
        git -C "$repo" clean -fdX -- ".ruler/skills/${name:?}"
        mkdir -p "$destination/$name"
        while IFS= read -r -d '' entry; do
            relative="${entry#"$source_dir/"}"
            if git -C "$repo" check-ignore -q -- ".ruler/skills/$name/$relative"; then
                mkdir -p "$(dirname "$destination/$name/$relative")"
                cp -Rp "$entry" "$destination/$name/$relative"
            fi
        done < <(find "$source_dir" \( -type f -o -type l \) -print0)

        # 진입 파일명을 SKILL.md로 맞추되 원래 경로로도 읽을 수 있게 한다.
        skill_dir="$destination/$name"
        target="$skill_dir/SKILL.md"
        candidates=("$skill_dir"/[Ss][Kk][Ii][Ll][Ll].[Mm][Dd])
        if [[ ! -e $target && ${#candidates[@]} -gt 1 ]]; then
            echo "[skills-sync][error] ambiguous SKILL.md filename in $skill_dir" >&2
            exit 1
        fi
        for entry in "${candidates[@]}"; do
            [[ -f $entry && ! -L $entry && $entry != "$target" && ! -L $target ]] || continue
            git -C "$repo" check-ignore -q -- "$entry" || continue
            git -C "$repo" check-ignore -q -- "$target" || continue
            if [[ $entry -ef $target ]]; then
                mv "$entry" "$target"
            elif [[ ! -e $target ]]; then
                cp -p "$entry" "$target"
            fi
        done

        for override in "$overrides/$name"/*.replace "$overrides/$name"/*.prefix "$overrides/$name"/*.append; do
            [[ -f $override ]] || continue
            filename=${override##*/}
            target="$skill_dir/${filename%.*}"
            git -C "$repo" check-ignore -q -- "$target" || continue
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
        (cd "$repo" && bash -euo pipefail -c "$setup")
    fi
done <<< "$sources"

"$repo/node_modules/.bin/ruler" apply --local-only --project-root "$repo"
