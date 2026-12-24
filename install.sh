#!/usr/bin/env bash
# Keep the call last so an interrupted download cannot start the installation.
install_lemma() (
    set -euo pipefail
    if (( EUID == 0 )); then echo "Run as your regular user." >&2; exit 1; fi
    mode=${1:---auto}
    features=()
    case "$mode" in
        --auto|--full|--compact) ;;
        --semantic) mode=--auto; features=(--semantic) ;;
        --syntax|--senses|--fallback|--parents) features=("$mode"); mode=--full ;;
        *) echo "Use --full, --compact, --semantic, --syntax, --senses, --fallback or --parents" >&2; exit 2 ;;
    esac
    unset PYTHONPATH PYTHONHOME DICTIONARY_DATA
    /usr/bin/python3 -c 'import sys, site; sys.exit(0 if sys.version_info >= (3,11) and site.ENABLE_USER_SITE else "System Python 3.11+ with user packages is required.")'
    omarchy-shell shell ping >/dev/null || { echo "Run this inside Omarchy." >&2; exit 1; }
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    cd "$work"
    for repo in lemma lexcore; do
        git clone --quiet --depth 1 --branch main "https://github.com/rohitdotonl/$repo.git" "$work/$repo"
    done
    omarchy-plugin-validate "$work/lemma/apps/omarchy"
    /usr/bin/python3 "$work/lexcore/install.py" "$mode" "${features[@]}"
    target=$(/usr/bin/python3 "$work/lemma/install.py")
    omarchy-plugin-validate "$target"
    id=${target##*/}
    omarchy-shell shell reloadPlugins
    # The shell discovers new widgets asynchronously. Placement is idempotent.
    for delay in 0.3 0.5 1 2; do
        sleep "$delay"
        if omarchy-bar put "$id" >"$work/result" 2>&1 && grep -Fq "$id is on the bar" "$work/result"; then
            echo "Lemma is ready. Open it from the bar or run omarchy-shell $id open"
            exit 0
        fi
    done
    cat "$work/result" >&2
    echo "Files installed. Retry placement with omarchy-bar put $id" >&2
    exit 1
)
install_lemma "$@"
