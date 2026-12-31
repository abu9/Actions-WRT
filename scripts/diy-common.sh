#!/usr/bin/env bash

# Shared helper functions used by device-specific DIY scripts.

# Fail fast when a clone destination already exists. GitHub Actions runs these
# scripts without an interactive terminal, so conflicts must not prompt or skip.
diy_git_handle_conflict() {
    local localdir="$1"
    if [[ -e "$localdir" || -L "$localdir" ]]; then
        echo "Error: Git clone target already exists: $localdir" >&2
        return 1
    fi
}

# Clone the complete repository into the directory derived from its URL.
diy_git_clone() {
    local localdir
    localdir="$(basename "$1" .git)"
    diy_git_handle_conflict "$localdir" || return 1
    git clone --depth 1 --filter=blob:none "$1"
}

# Clone only selected paths from a repository using sparse checkout.
# On failure, remove the temporary clone and return a non-zero status.
diy_git_sparse_clone() {
    local branch="$1"
    local rurl="$2"
    local localdir="$3"
    local tempdir="${localdir}_temp"
    local path
    shift 3

    diy_git_handle_conflict "$localdir" || return 1
    diy_git_handle_conflict "$tempdir" || return 1

    echo "Cloning into temporary directory $tempdir"
    if ! git clone -b "$branch" --depth 1 --filter=blob:none --sparse "$rurl" "$tempdir"; then
        echo "Clone failed: $rurl" >&2
        rm -rf -- "$tempdir" || echo "Warning: failed to remove $tempdir" >&2
        return 1
    fi

    # This block is used in an if condition, so check each critical command
    # explicitly instead of relying on errexit inside the subshell.
    if ! (
        cd "$tempdir" || exit 1
        git sparse-checkout init --cone || exit 1
        git sparse-checkout set "$@" || exit 1
        mkdir -p "../$localdir" || exit 1
        for path in "$@"; do
            mkdir -p "../$localdir/$(dirname "$path")" || exit 1
            mv -n -- "$path" "../$localdir/$path" || exit 1
            if [[ -f "../$localdir/$path/Makefile" ]]; then
                # shellcheck disable=SC2016
                sed -i 's|include ../../luci.mk|include $(TOPDIR)/feeds/luci/luci.mk|' "../$localdir/$path/Makefile" || exit 1
            fi
        done
    ); then
        echo "Sparse checkout or extraction failed: $rurl" >&2
        rm -rf -- "$tempdir" || echo "Warning: failed to remove $tempdir" >&2
        # The destination may contain partially extracted files; remove it as well.
        rm -rf -- "$localdir" || echo "Warning: failed to remove $localdir" >&2
        return 1
    fi

    echo "Cleaning up temporary directory $tempdir"
    rm -rf -- "$tempdir"
}

# Change the default LAN address used by generated network configuration.
diy_set_default_ip() {
    sed -i 's/192.168.1.1/192.168.2.254/g' package/base-files/files/bin/config_generate
}

# Move a LuCI application's menu entry to a different menu path.
# Arguments: menu JSON file, current path, replacement path.
diy_luci_app_menu_path_replacement() {
    local file="$1"
    local search_text="$2"
    local replacement_text="$3"
    local temp_file line replaced=0

    if [[ ! -f "$file" ]]; then
        echo "File not found: $file" >&2
        return 1
    fi
    if [[ -z "$search_text" ]]; then
        echo "Search text must not be empty." >&2
        return 1
    fi

    temp_file="$(mktemp "${file}.tmp.XXXXXX")" || return 1
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" == *"$search_text"* ]]; then
            line="${line//"$search_text"/"$replacement_text"}"
            replaced=1
        fi
        printf '%s\n' "$line"
    done < "$file" > "$temp_file" || {
        rm -f -- "$temp_file"
        return 1
    }

    if (( replaced == 0 )); then
        rm -f -- "$temp_file"
        echo "Text not found in $file: $search_text" >&2
        return 1
    fi

    chmod --reference="$file" "$temp_file" || {
        rm -f -- "$temp_file"
        return 1
    }
    mv -f -- "$temp_file" "$file"
}

# Remove one exact package dependency from a LuCI application's LUCI_DEPENDS.
diy_luci_remove_dependency() {
    local makefile="$1"
    local package_name="$2"
    local temp_file

    if [[ ! -f "$makefile" ]]; then
        echo "Makefile not found: $makefile" >&2
        return 1
    fi
    if [[ ! "$package_name" =~ ^[A-Za-z0-9_.+-]+$ ]]; then
        echo "Invalid package name: $package_name" >&2
        return 1
    fi

    temp_file="$(mktemp "${makefile}.tmp.XXXXXX")" || return 1
    if ! awk -v dependency="+$package_name" '
        /^[[:space:]]*LUCI_DEPENDS[[:space:]]*:=/ {
            match($0, /^[[:space:]]*LUCI_DEPENDS[[:space:]]*:=/)
            prefix = substr($0, 1, RLENGTH)
            remainder = substr($0, RLENGTH + 1)
            count = split(remainder, tokens, /[[:space:]]+/)
            rebuilt = prefix
            for (i = 1; i <= count; i++) {
                if (tokens[i] == "") continue
                if (tokens[i] == dependency) {
                    removed = 1
                    continue
                }
                if (rebuilt != prefix) rebuilt = rebuilt " "
                rebuilt = rebuilt tokens[i]
            }
            print rebuilt
            next
        }
        { print }
        END { if (!removed) exit 2 }
    ' "$makefile" > "$temp_file"; then
        rm -f -- "$temp_file"
        echo "LUCI_DEPENDS entry +$package_name not found in $makefile." >&2
        return 1
    fi

    chmod --reference="$makefile" "$temp_file" || {
        rm -f -- "$temp_file"
        return 1
    }
    mv -f -- "$temp_file" "$makefile"
}
