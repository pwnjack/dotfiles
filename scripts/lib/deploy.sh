#!/bin/bash
# Shared deployment plan: the tracked working-tree files are both the copy list
# and the backup list. Source this file; nothing happens until deploy_dotfiles.

_deploy_run() {
    local dry=$1
    shift
    if [ "$dry" = true ]; then
        printf '[DRY RUN]'; printf ' %q' "$@"; printf '\n'
    else
        "$@"
    fi
}

# _deploy_parent_ok <root> <relative directory> -- refuses directory symlinks
# and file/directory conflicts, up to the root, before any writes.
# A leaf symlink is safe: cp --remove-destination replaces the link itself.
_deploy_parent_ok() {
    local root=$1 parent=$2
    while [ -n "$parent" ]; do
        if [ -L "$root/$parent" ] || { [ -e "$root/$parent" ] && [ ! -d "$root/$parent" ]; }; then
            printf 'deploy: parent is not a regular directory: %s\n' "$root/$parent" >&2
            return 1
        fi
        case "$parent" in */*) parent=${parent%/*} ;; *) parent='' ;; esac
    done
}

deploy_dotfiles() {
    local source=$1 destination=$2 backup=$3 dry=$4 no_backup=$5
    local manifest path parent
    local -a files=() parents=()
    local -A seen=()
    manifest=$(mktemp) || return 1
    if ! git -C "$source" ls-files -z > "$manifest"; then
        rm -f "$manifest"
        echo 'deploy: a Git checkout is required to identify deployable files' >&2
        return 1
    fi
    while IFS= read -r -d '' path; do
        case "$path" in
            .github|.github/*) continue ;;
        esac
        files+=("$path")
        # Each directory once; files at the root need none beyond the root.
        case "$path" in */*) parent=${path%/*} ;; *) continue ;; esac
        [ -z "${seen[$parent]:-}" ] || continue
        seen[$parent]=1
        parents+=("$parent")
    done < "$manifest"
    rm -f "$manifest"
    [ "${#files[@]}" -gt 0 ] || { echo 'deploy: no tracked files found' >&2; return 1; }
    if [ -L "$destination" ] || { [ -e "$destination" ] && [ ! -d "$destination" ]; }; then
        echo 'deploy: destination must be a regular directory' >&2
        return 1
    fi
    if [ "$no_backup" = false ] && { [ -e "$backup" ] || [ -L "$backup" ]; }; then
        echo 'deploy: backup path already exists; refusing to overwrite it' >&2
        return 1
    fi
    for parent in "${parents[@]}"; do
        _deploy_parent_ok "$source" "$parent" || return 1
        _deploy_parent_ok "$destination" "$parent" || return 1
    done
    for path in "${files[@]}"; do
        if { [ ! -f "$source/$path" ] && [ ! -L "$source/$path" ]; } \
            || { [ -d "$destination/$path" ] && [ ! -L "$destination/$path" ]; }; then
            printf 'deploy: missing source or destination directory conflict: %s\n' "$path" >&2
            return 1
        fi
    done
    # Complete all backups before overwriting the first destination.
    if [ "$no_backup" = false ]; then
        _deploy_run "$dry" mkdir -p -- "$backup" || return 1
        seen=()
        for path in "${files[@]}"; do
            [ -e "$destination/$path" ] || [ -L "$destination/$path" ] || continue
            case "$path" in */*) parent=${path%/*} ;; *) parent='' ;; esac
            if [ -n "$parent" ] && [ -z "${seen[$parent]:-}" ]; then
                seen[$parent]=1
                _deploy_run "$dry" mkdir -p -- "$backup/$parent" || return 1
            fi
            _deploy_run "$dry" cp -aT -- "$destination/$path" "$backup/$path" || return 1
        done
    fi
    _deploy_run "$dry" mkdir -p -- "$destination" || return 1
    for parent in "${parents[@]}"; do
        _deploy_run "$dry" mkdir -p -- "$destination/$parent" || return 1
    done
    for path in "${files[@]}"; do
        _deploy_run "$dry" cp -aT --remove-destination -- "$source/$path" "$destination/$path" || return 1
    done
}
