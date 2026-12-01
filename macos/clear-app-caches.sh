#!/bin/bash
#
# clear-app-caches.sh
#
# Root-safe cache clear for Chrome and Slack, rewritten from a self-service
# script so it can run from an MDM (Fleet, Jamf, Kandji) as root. It finds the
# logged-in console user, quits Chrome and Slack gracefully as that user, then
# clears every Chrome profile's GPU/code caches and Slack's caches (both the
# direct-download and Mac App Store builds).
#
# STATUS: untested from an MDM. Test with `sudo bash clear-app-caches.sh`
# while logged in as a normal user.
#
# Exit codes: 0 done (or nobody logged in), 1 could not find the user's home

set -u

# MDMs run scripts as root, so find the person actually logged in.
CONSOLE_USER="$(stat -f%Su /dev/console)"
if [[ -z "$CONSOLE_USER" || "$CONSOLE_USER" == "root" || "$CONSOLE_USER" == "loginwindow" ]]; then
    echo "No user is logged in. Nothing to do."
    exit 0
fi

USER_UID="$(id -u "$CONSOLE_USER")"
USER_HOME="$(dscl . -read "/Users/$CONSOLE_USER" NFSHomeDirectory | awk '{print $2}')"

if [[ -z "$USER_HOME" || ! -d "$USER_HOME" ]]; then
    echo "Could not determine home directory for $CONSOLE_USER"
    exit 1
fi

run_as_user() {
    launchctl asuser "$USER_UID" sudo -u "$CONSOLE_USER" "$@"
}

quit_app() {
    local app="$1"
    if pgrep -x "$app" >/dev/null; then
        echo "Quitting $app..."
        run_as_user osascript -e "tell application \"$app\" to quit"
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            pgrep -x "$app" >/dev/null || return 0
            sleep 1
        done
        echo "$app did not quit gracefully, forcing..."
        pkill -x "$app"
        sleep 1
    fi
}

clear_dir() {
    local dir="$1"
    if [[ -n "$dir" && -d "$dir" ]]; then
        echo "Clearing: $dir"
        # ${dir:?} stops this ever expanding to "/*"
        rm -rf "${dir:?}/"* 2>/dev/null
    fi
}

quit_app "Google Chrome"
quit_app "Slack"

shopt -s nullglob

# Chrome: every profile, plus shared shader caches
CHROME="$USER_HOME/Library/Application Support/Google/Chrome"
for profile in "$CHROME"/Default "$CHROME"/Profile\ *; do
    clear_dir "$profile/GPUCache"
    clear_dir "$profile/Code Cache"
done
clear_dir "$CHROME/GrShaderCache"
clear_dir "$CHROME/ShaderCache"

# Slack (direct download build)
SLACK="$USER_HOME/Library/Application Support/Slack"
clear_dir "$SLACK/Cache"
clear_dir "$SLACK/Code Cache"
clear_dir "$SLACK/GPUCache"

# Slack (Mac App Store build, sandboxed)
SLACK_MAS="$USER_HOME/Library/Containers/com.tinyspeck.slackmacgap/Data/Library/Application Support/Slack"
clear_dir "$SLACK_MAS/Cache"
clear_dir "$SLACK_MAS/Code Cache"
clear_dir "$SLACK_MAS/GPUCache"

echo "Done. Chrome and Slack can be reopened."
exit 0
