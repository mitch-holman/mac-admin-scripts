#!/bin/bash
#
# nudge-enforcement-history.sh
#
# Audit evidence for macOS patch enforcement: walks every merge to main that
# touched a Nudge configuration profile and prints the required macOS version
# and install deadline at each point in time.
#
# In real use this produced the table behind a patch-compliance audit:
# 23 merged PRs over 16 months, required versions from 15.4.1 to 26.7.1.
#
# Caveat: this proves the POLICY was enforced, not that devices complied.
# Pair it with MDM compliance data.
#
# Usage (from inside the repo that holds your Nudge profile):
#   ./nudge-enforcement-history.sh [path/to/nudge.mobileconfig] [branch] > nudge-history.txt
#
# Notes:
#   --first-parent  keeps only the merges on main, whatever branch is checked out
#   git show "$sha:$FILE" + grep/sed was more reliable than parsing diffs of
#   a .mobileconfig

set -euo pipefail

FILE="${1:-nudge/nudge.mobileconfig}"
BRANCH="${2:-origin/main}"

# Prints the first <string>/<date> value that follows a plist key.
plist_value() {
    local key="$1" tag="$2"
    grep -A1 "<key>${key}</key>" |
        grep -o "<${tag}>[^<]*" |
        head -n1 |
        sed "s/<${tag}>//" || true
}

echo "commit | date | required_version | deadline | merged_by | subject"

git log "$BRANCH" --first-parent --reverse --date=short \
    --format='%h|%ad|%an|%s' -- "$FILE" |
while IFS='|' read -r sha date author subj; do
    f="$(git show "${sha}:${FILE}" 2>/dev/null || true)"
    ver="$(printf '%s\n' "$f" | plist_value requiredMinimumOSVersion string)"
    dt="$(printf '%s\n' "$f" | plist_value requiredInstallationDate date)"
    echo "${sha} | ${date} | ${ver:--} | ${dt:--} | ${author} | ${subj}"
done
