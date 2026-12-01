#!/bin/bash
#
# test-fleet-and-audit-scripts.sh
#
# Tests the scripts that can run off a Mac:
#   audit/nudge-enforcement-history.sh  against a throwaway git repo
#   linux/deploy-warp-mdm-config.sh     into a temp dir (needs root, skipped otherwise)
#   fleet/api/set-host-vital-default.sh with curl stubbed out
#
# Usage: ./tests/test-fleet-and-audit-scripts.sh

set -u
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
PASSED=0
FAILED=0

check() { # check NAME HAYSTACK NEEDLE
    if printf '%s' "$2" | grep -qF -- "$3"; then
        PASSED=$((PASSED + 1)); echo "ok   $1"
    else
        FAILED=$((FAILED + 1)); echo "FAIL $1 (wanted: $3)"; printf '%s\n' "$2" | sed 's/^/     /'
    fi
}

# --- Nudge history ----------------------------------------------------------
repo="$WORK/nudge-repo"
mkdir -p "$repo/nudge"
(
    cd "$repo" || exit 1
    git init -q -b main
    git config user.email test@example.com
    git config user.name Tester
    write_profile() {
        printf '<plist><dict>\n<key>requiredMinimumOSVersion</key>\n<string>%s</string>\n<key>requiredInstallationDate</key>\n<date>%s</date>\n</dict></plist>\n' \
            "$1" "$2" > nudge/nudge.mobileconfig
    }
    write_profile 15.4.1 2025-05-20T00:00:00Z
    git add -A && git commit -qm "Require 15.4.1"
    git checkout -qb bump
    write_profile 26.7.1 2026-09-10T00:00:00Z
    git commit -qam "Bump to 26.7.1"
    git checkout -q main
    git merge -q --no-ff bump -m "Merge PR #2"
    echo unrelated > other.txt && git add -A && git commit -qm "Unrelated change"
)
out="$(cd "$repo" && "$REPO_ROOT/audit/nudge-enforcement-history.sh" nudge/nudge.mobileconfig main)"
check "nudge: first version" "$out" "| 15.4.1 | 2025-05-20T00:00:00Z |"
check "nudge: merge commit diff seen" "$out" "| 26.7.1 | 2026-09-10T00:00:00Z |"
rows="$(printf '%s\n' "$out" | grep -c '|' )"
check "nudge: unrelated commits skipped (header + 2 rows)" "$rows" "3"

# --- WARP config ------------------------------------------------------------
if [[ "$(id -u)" -eq 0 ]]; then
    dir="$WORK/warp"
    out="$(WARP_ORG=acme WARP_MDM_DIR="$dir" "$REPO_ROOT/linux/deploy-warp-mdm-config.sh" 2>&1)"
    check "warp: first run writes" "$out" "Wrote $dir/mdm.xml"
    check "warp: org filled in" "$(cat "$dir/mdm.xml")" "<string>acme</string>"
    out="$(WARP_ORG=acme WARP_MDM_DIR="$dir" "$REPO_ROOT/linux/deploy-warp-mdm-config.sh" 2>&1)"
    check "warp: second run is a no-op" "$out" "already up to date"
else
    echo "skip warp tests (need root)"
fi

# --- Fleet host vital (curl stubbed) ----------------------------------------
stub="$WORK/bin"
mkdir -p "$stub"
cat > "$stub/curl" <<'STUB'
#!/bin/bash
for a in "$@"; do [[ "$a" == "PUT" ]] && echo "PUT $*" >> "$CURL_LOG"; done
echo '{"hosts":[{"id":1,"hardware_serial":"AAA"},{"id":2,"hardware_serial":"BBB"}]}'
STUB
chmod +x "$stub/curl"
export CURL_LOG="$WORK/curl.log"
: > "$CURL_LOG"
env PATH="$stub:$PATH" FLEET_URL=https://fleet.example.com FLEET_API_TOKEN=x FLEET_ID=7 \
    SKIP_SERIALS="BBB" "$REPO_ROOT/fleet/api/set-host-vital-default.sh" > "$WORK/out" 2>&1
out="$(cat "$WORK/out")"
check "vital: dry run lists AAA" "$out" "set AAA (host 1) -> Office"
check "vital: skips BBB" "$out" "skip BBB"
check "vital: dry run sends no PUT" "$(wc -l < "$CURL_LOG" | tr -d ' ')" "0"
env PATH="$stub:$PATH" FLEET_URL=https://fleet.example.com FLEET_API_TOKEN=x FLEET_ID=7 \
    SKIP_SERIALS="BBB" DRY_RUN=0 "$REPO_ROOT/fleet/api/set-host-vital-default.sh" > /dev/null 2>&1
check "vital: real run PUTs one host" "$(cat "$CURL_LOG")" "/hosts/1/custom_host_vitals/2"

echo
echo "$PASSED passed, $FAILED failed"
[[ "$FAILED" -eq 0 ]]
