#!/usr/bin/env bash

configure_skills_remotes() {
    local remote_root=$1
    local manifest=$2
    local source id url remote entry path name sources entries
    export GIT_CONFIG_NOSYSTEM=1
    export GIT_CONFIG_GLOBAL="${remote_root}.gitconfig"
    export GIT_ALLOW_PROTOCOL=file
    git config --global user.name 'Dotfiles Test'
    git config --global user.email 'dotfiles@example.invalid'
    mkdir -p "$remote_root"
    sources=$(yq -o=json -I=0 '.[]' "$manifest")
    while IFS= read -r source; do
        id=$(yq -r '.id' <<< "$source")
        url=$(yq -r '.url' <<< "$source")
        remote="$remote_root/$id"
        git config --global "url.file://$remote.insteadOf" "$url"
        git init --quiet -b "$(yq -r '.branch // "main"' <<< "$source")" "$remote"
        entries=$(yq -o=json -I=0 '.skills[]' <<< "$source")
        while IFS= read -r entry; do
            path=$(yq -r '.path' <<< "$entry")
            name=$(yq -r '.name' <<< "$entry")
            mkdir -p "$remote/$path/support" "$remote/$path/retired"
            case "$name" in
                pstack)
                    mkdir -p "$remote/$path/skills/fixture"
                    printf '%s\n' '---' 'name: fixture' 'description: fixture' '---' 'version 1' > "$remote/$path/skills/fixture/SKILL.md"
                    ;;
                knowledge-wiki)
                    printf '# Knowledge wiki quickstart\n' > "$remote/$path/skill.md"
                    ;;
                *)
                    printf '%s\n' '---' "name: $name" 'description: fixture' '---' 'version 1' > "$remote/$path/SKILL.md"
                    ;;
            esac
            printf '#!/bin/sh\nexit 0\n' > "$remote/$path/support/run.sh"
            chmod +x "$remote/$path/support/run.sh"
            printf 'fixture license\n' > "$remote/$path/LICENSE"
            printf 'README version 1\n' > "$remote/$path/README.md"
            printf 'retired file\n' > "$remote/$path/retired/stale.md"
        done <<< "$entries"
        printf 'unselected file\n' > "$remote/unselected.txt"
        git -C "$remote" add .
        git -C "$remote" commit --quiet -m 'First skills fixture'
    done <<< "$sources"
}

pin_fixture_commits() {
    local remote_root=$1 manifest=$2 ids id commit
    ids=$(yq -r '.[] | select(has("commit")) | .id' "$manifest")
    while IFS= read -r id; do
        commit=$(git -C "$remote_root/$id" rev-parse HEAD)
        ID="$id" COMMIT="$commit" yq -i '(.[] | select(.id == strenv(ID))).commit = strenv(COMMIT)' "$manifest"
    done <<< "$ids"
}

advance_skills_remote() {
    local remote=$1
    local path=$2
    git -C "$remote" rm --quiet "$path/retired/stale.md"
    printf 'version 2\n' >> "$remote/$path/skills/fixture/SKILL.md"
    printf 'added file\n' > "$remote/$path/new.md"
    git -C "$remote" add .
    git -C "$remote" commit --quiet -m 'Update skills fixture'
}
