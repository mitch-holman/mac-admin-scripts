#!/bin/zsh
#
# santa-version-check.zsh
#
# Passes (exit 0) when the installed Santa daemon is at or above a minimum
# version. Written for an MDM audit and reusable as a Fleet script or a
# custom compliance check in any MDM.
#
# For an exact-match check (flag anything that is not one version), replace
# the is-at-least block with:  [[ "$SANTA_VERSION" == "$MIN_SANTA_VERSION" ]]

MIN_SANTA_VERSION="${MIN_SANTA_VERSION:-2026.5}"
SANTACTL="/usr/local/bin/santactl"

setopt pipefail
echo "Checking Santa daemon health..."

if [[ ! -x "$SANTACTL" ]]; then
    echo "FAIL: santactl not found"
    exit 1
fi

# GUESS: assumes `santactl version` prints a line like
#   santad  | 2026.5 (build 123, commit abcdef)
SANTA_VERSION="$("$SANTACTL" version 2>/dev/null |
    awk -F'|' '/^santad/ { gsub(/^ +/, "", $2); split($2, v, " "); print v[1] }')"

if [[ -z "$SANTA_VERSION" ]]; then
    echo "FAIL: unable to determine installed santad version"
    exit 1
fi
echo "Installed santad version: ${SANTA_VERSION}"

autoload -U is-at-least
if is-at-least "$MIN_SANTA_VERSION" "$SANTA_VERSION"; then
    echo "PASS: Santa ${SANTA_VERSION} >= ${MIN_SANTA_VERSION}"
    exit 0
else
    echo "FAIL: Santa ${SANTA_VERSION} is older than ${MIN_SANTA_VERSION}"
    exit 1
fi
