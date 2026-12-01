#!/usr/bin/env bash
#
# set-host-vital-default.sh
#
# Bulk-fill a Fleet custom host vital (for example "Device Location") on every
# host in one fleet. Fleet GitOps can define a vital but cannot set per-host
# values, so hosts with no value would otherwise get an incomplete device name.
#
# STATUS: untested. The list-hosts call is a best guess at the API shape, so
# always run with DRY_RUN=1 (the default) first and read the output.
#
# It OVERWRITES existing values, except for serials listed in SKIP_SERIALS.
#
# Usage:
#   export FLEET_URL=https://your-instance.cloud.fleetdm.com
#   export FLEET_API_TOKEN=...        # API-only maintainer/admin user
#   FLEET_ID=12 VITAL_ID=2 DEFAULT_VALUE="Office" ./set-host-vital-default.sh
#   DRY_RUN=0 ... ./set-host-vital-default.sh   # actually write
#
# Requires: curl, jq

set -euo pipefail

: "${FLEET_URL:?set FLEET_URL in your shell}"
: "${FLEET_API_TOKEN:?set FLEET_API_TOKEN in your shell, never in this file}"
: "${FLEET_ID:?set FLEET_ID (shown in the URL when you select the fleet)}"
VITAL_ID="${VITAL_ID:-2}"
DEFAULT_VALUE="${DEFAULT_VALUE:-Office}"
SKIP_SERIALS="${SKIP_SERIALS:-}"     # space-separated serials that already have a real value
DRY_RUN="${DRY_RUN:-1}"

auth=(-H "Authorization: Bearer ${FLEET_API_TOKEN}")
payload="$(jq -cn --arg v "$DEFAULT_VALUE" '{value: $v}')"

curl -fsS "${auth[@]}" \
    "${FLEET_URL}/api/v1/fleet/hosts?fleet_id=${FLEET_ID}&per_page=500" |
    jq -r '.hosts[] | "\(.id) \(.hardware_serial)"' |
    while read -r id serial; do
        if [[ " ${SKIP_SERIALS} " == *" ${serial} "* ]]; then
            echo "skip ${serial}"
            continue
        fi
        echo "set ${serial} (host ${id}) -> ${DEFAULT_VALUE}"
        if [[ "$DRY_RUN" == "0" ]]; then
            curl -fsS -X PUT \
                "${FLEET_URL}/api/v1/fleet/hosts/${id}/custom_host_vitals/${VITAL_ID}" \
                "${auth[@]}" \
                -H "Content-Type: application/json" \
                -d "$payload" > /dev/null
        fi
    done
