#!/bin/bash
#
# restart-prompt.sh
#
# Asks the logged-in user to restart, using swiftDialog. Meant to be run by an
# MDM when an uptime policy fails (see ../fleet/policies/stressed-mac.yml).
# "Remind Me Later" just exits; the MDM runs it again on the next policy
# failure.
#
# STATUS: the original was tested locally with a dry run. This cleaned-up copy
# (configurable threshold and banner) has not been run since. The dialog
# size (700x480) and short message were tuned so the text does not clip.
#
# Set BANNER_IMAGE to your own logo URL or path, or leave it empty.

DIALOG="/usr/local/bin/dialog"
UPTIME_DAYS="${UPTIME_DAYS:-14}"
BANNER_IMAGE="${BANNER_IMAGE:-}"

# Bail if swiftDialog isn't installed yet.
[ ! -x "$DIALOG" ] && exit 0

# Bail if nobody is at the Mac (login window): nothing to prompt.
CURRENT_USER="$(stat -f %Su /dev/console)"
if [ -z "$CURRENT_USER" ] || [ "$CURRENT_USER" = "root" ] || [ "$CURRENT_USER" = "loginwindow" ]; then
    exit 0
fi

banner_args=()
[ -n "$BANNER_IMAGE" ] && banner_args=(--bannerimage "$BANNER_IMAGE")

# swiftDialog shows itself in the user's session when run as root.
# Wrapping it in `launchctl asuser` / `sudo -u` would trip macOS privacy
# prompts, so call it directly.
"$DIALOG" \
    --title "Restart Required" \
    "${banner_args[@]}" \
    --message "Your Mac has been running for more than ${UPTIME_DAYS} days. Restarting clears memory and installs pending updates." \
    --icon "caution" \
    --button1text "Restart Now" \
    --button2text "Remind Me Later" \
    --width 700 --height 480 \
    --moveable \
    --ontop

RESULT=$?

# swiftDialog exit codes: 0 = button 1 (Restart Now), 2 = button 2
case $RESULT in
    0)
        /sbin/shutdown -r +1 "macOS will restart in 1 minute"
        ;;
    *)
        # Postponed or closed: the MDM re-runs this on the next failure.
        exit 0
        ;;
esac
