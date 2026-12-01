# Fleet, patching and endpoint security work (Aug to Nov 2026)

Scripts, osquery policies and GitOps patterns from migrating a mixed fleet
(macOS, Ubuntu, Windows, iOS and iPadOS) from Kandji to Fleet, run as
GitOps. Company names, internal repos, channels, serials and credentials
have been removed. Each file says whether it ran in production, was tested
here, or is still a draft.

| Path | What it is | Status |
| --- | --- | --- |
| [`fleet/policies/stressed-mac.yml`](fleet/policies/stressed-mac.yml) | osquery policies for uptime, memory pressure, and both together, to tell "slow Mac" apart from "bad Wi-Fi" on call-quality tickets | Run as ad hoc queries; not deployed as policies |
| [`fleet/reports/stressed-mac-report.yml`](fleet/reports/stressed-mac-report.yml) | Scheduled report collecting uptime, memory pressure and process counts | Run ad hoc |
| [`fleet/reports/failing-batteries.yml`](fleet/reports/failing-batteries.yml) | Daily report of Macs whose battery is not healthy | Used |
| [`fleet/policies/battery-health.yml`](fleet/policies/battery-health.yml) | Policy version of that report, so Slack and Jira automations can fire | Draft |
| [`fleet/policies/santa-system-extension.yml`](fleet/policies/santa-system-extension.yml) | Checks the Santa system extension is `activated_enabled`, not just that a file exists | Written for production (confirm) |
| [`fleet/gitops-patterns/kiosk-ipads.md`](fleet/gitops-patterns/kiosk-ipads.md) | Kiosk iPad patterns: a manual "troubleshooting" label that lifts kiosk mode, include/exclude label scoping, a custom host vital in the device name | Notes |
| [`fleet/api/set-host-vital-default.sh`](fleet/api/set-host-vital-default.sh) | Bulk-fills a custom host vital through the Fleet API, dry run by default | Tested with a stubbed API only |
| [`macos/santa-version-check.zsh`](macos/santa-version-check.zsh) | Passes when Santa is at or above a minimum version (used during a 2026.2 to 2026.7 upgrade) | Logic used; output parsing marked `GUESS` |
| [`macos/clear-app-caches.sh`](macos/clear-app-caches.sh) | Root-safe Chrome and Slack cache clear for an MDM: finds the console user, quits apps gracefully, clears every Chrome profile | Untested from an MDM |
| [`macos/restart-prompt.sh`](macos/restart-prompt.sh) | swiftDialog restart prompt, run when the uptime policy fails | Original tested locally |
| [`linux/deploy-warp-mdm-config.sh`](linux/deploy-warp-mdm-config.sh) | Idempotent Cloudflare WARP `mdm.xml` deploy for Ubuntu with MASQUE and WireGuard profiles, XML validation, restart only on change | Tested here |
| [`audit/nudge-enforcement-history.sh`](audit/nudge-enforcement-history.sh) | Audit evidence from git: required macOS version and deadline at every merge to main | Used for a real audit; tested here |

## Results behind this work

- Migration rollout: pilot group first, then about 50 people at one site
  moved by Oct 19, 2026, and about 95% of Macs migrated by Dec 2026, with a migration guide, a short 8-step version,
  Slack comms and an automated reminder workflow.
- GitOps repo: team files for Mac, Ubuntu, Windows, iOS, iPad, servers,
  shared devices, loaner Macs and non-SSO variants, with a global vs.
  team-scoped label design and CI dry runs on every PR.
- Patch enforcement audit: 23 merged PRs from May 2025 to Sept 2026, required
  macOS versions from 15.4.1 to 26.7.1, built with
  `audit/nudge-enforcement-history.sh`.
- Ubuntu patch ring review: 183 of 186 devices succeeded; found 31 devices
  not checked in for 14+ days that a SUCCESS status hid.

## Lessons worth keeping

- Fleet automations fire on policies, not reports. Write a report for data
  and a policy for alerts.
- A policy report proves a policy ran, not that a device is patched. Pair
  patch evidence with real compliance data (for example `apt list --upgradable`).
- MDM scripts run as root: find the console user with `stat -f%Su /dev/console`
  and use `launchctl asuser` for anything that touches the user's apps.
  swiftDialog is the exception; it draws in the user session on its own.
- `git log --first-parent` limits history to merges on main, and
  `--diff-merges=first-parent` shows what a merge changed.

## Tests

```bash
./tests/test-fleet-and-audit-scripts.sh
shellcheck fleet/api/*.sh macos/*.sh linux/*.sh audit/*.sh tests/test-fleet-and-audit-scripts.sh
```
