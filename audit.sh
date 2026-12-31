#!/bin/bash
set -euo pipefail
if [[ $# -lt 1 || ! -f "$1" || ! -s "$1" ]]; then
    echo 'Usage: ./audit.sh executable [extra-private-marker ...]' >&2
    exit 2
fi
root="$(cd "$(dirname "$0")" && pwd -P)"
work="$(mktemp -d "${TMPDIR:-/tmp}/prism-audit.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
cc -O2 -std=c11 -Wall -Wextra -Werror "$root/Tools/audit.c" -o "$work/audit"
"$work/audit" "$@" "$root" "$PWD" "$(pwd -P)"
