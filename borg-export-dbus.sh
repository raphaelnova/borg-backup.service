# shellcheck shell=bash

if [ -n "$DISPLAY" ] && [ -n "$DBUS_SESSION_BUS_ADDRESS" ]
then
    export \
       | grep -E '^(declare -x DISPLAY=|declare -x DBUS_SESSION_BUS_ADDRESS=)' \
       | sed 's/^declare -x //' \
       > /run/user/$UID/session_env
fi

