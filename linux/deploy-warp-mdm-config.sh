#!/bin/bash
#
# deploy-warp-mdm-config.sh
#
# Deploy a Cloudflare WARP managed config (mdm.xml) on Linux, with two
# profiles the user can switch between: MASQUE and WireGuard.
# Does NOT install WARP; it only manages the config. Safe to re-run: it only
# rewrites the file (and restarts warp-svc) when the content changed.
#
# Usage (as root):  WARP_ORG=your-team-name ./deploy-warp-mdm-config.sh
#
# Exit codes: 0 written or already up to date, 1 not root / invalid XML

set -euo pipefail

ORG="${WARP_ORG:-your-org}"
MDM_DIR="${WARP_MDM_DIR:-/var/lib/cloudflare-warp}"
MDM_FILE="${MDM_DIR}/mdm.xml"
LOG_TAG="warp-config"

log() { echo "[$(date '+%F %T')] $*" | tee >(logger -t "${LOG_TAG}" 2>/dev/null || true); }

[[ "${EUID}" -eq 0 ]] || { log "ERROR: must run as root."; exit 1; }

install -d -m 755 -o root -g root "${MDM_DIR}"
TMP_MDM="$(mktemp)"
trap 'rm -f "${TMP_MDM}"' EXIT

cat > "${TMP_MDM}" <<XML
<dict>
  <key>configs</key>
  <array>
    <dict>
      <key>organization</key>
      <string>${ORG}</string>
      <key>display_name</key>
      <string>WARP (MASQUE)</string>
      <key>warp_tunnel_protocol</key>
      <string>masque</string>
    </dict>
    <dict>
      <key>organization</key>
      <string>${ORG}</string>
      <key>display_name</key>
      <string>WARP (WireGuard)</string>
      <key>warp_tunnel_protocol</key>
      <string>wireguard</string>
    </dict>
  </array>
</dict>
XML

# Validate before touching the live file (suggested in review).
if command -v xmllint >/dev/null 2>&1; then
    xmllint --noout "${TMP_MDM}" || { log "ERROR: generated XML is invalid."; exit 1; }
fi

if [[ -f "${MDM_FILE}" ]] && cmp -s "${TMP_MDM}" "${MDM_FILE}"; then
    log "${MDM_FILE} already up to date; nothing to do."
    exit 0
fi

install -m 644 -o root -g root "${TMP_MDM}" "${MDM_FILE}"
log "Wrote ${MDM_FILE}."

# Only restart the client when the config actually changed (suggested in review).
if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet warp-svc 2>/dev/null; then
    systemctl restart warp-svc
    log "Restarted warp-svc."
fi
exit 0
