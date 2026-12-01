# Fleet GitOps patterns for kiosk iPads

Patterns from building single-app (kiosk) profiles for conference-room
controllers, desk stations, and guest iPads. Reconstructed from notes, so
check them against your own Fleet version.

## A manual label that temporarily lifts kiosk mode

Leave out `hosts:` so membership survives GitOps runs. Listing hosts in the
file resets membership on every run.

```yaml
# lib/all/labels/kiosk-troubleshooting.yml
- name: "Kiosk Troubleshooting"
  description: "Add a device here to temporarily lift its kiosk profiles"
  label_membership_type: manual
```

## Scope a kiosk profile to a role, minus the troubleshooting label

Fleet supports `labels_include_any` and `labels_exclude_any` on one profile:

```yaml
- path: ../lib/ipados/configuration-profiles/guest-kiosk-mode.mobileconfig
  labels_include_any:
    - "Guest Kiosk Mode"
  labels_exclude_any:
    - "Kiosk Troubleshooting"
```

## Custom host vital in the device name template

Define the vital once, in `default.yml`:

```yaml
custom_host_vitals:
  - name: "Device Location"
```

Then reference it in the name template. The pinned `fleetctl` version needed
the `$` escaped:

```yaml
name_template: '<existing template> \$FLEET_HOST_VITAL_2'
```

GitOps defines the vital but cannot set per-host values. To fill a default
for every iPad, see [`../api/set-host-vital-default.sh`](../api/set-host-vital-default.sh).

## Limits to test before relying on kiosk mode

A single-app profile does not cover every case. Two to check on your own
devices: what happens on a hardware force restart, and what happens when an
iPad moves between MDMs (the kiosk profile comes from the old MDM until the
device re-enrolls).
