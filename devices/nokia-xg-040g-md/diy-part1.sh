#!/usr/bin/env bash
set -euo pipefail

if [[ "${REPO_URL:-}" != "pbs05/ponwrt" ]]; then
    echo "Nokia XG-040G-MD configuration requires pbs05/ponwrt." >&2
    exit 1
fi

echo "PonWrt source detected; skipping generic custom-feed injection."
