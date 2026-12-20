#!/bin/sh
# usage: run.sh SCRIPT ARGS...
# Runs a test script as an unprivileged user in new user, network, mount and pid
# namespaces, with /sys remounted so it shows the namespace's own interfaces.
# No root needed. The pid namespace is needed on mstpd without PR 202: otherwise
# mstpd's reply to mstpctl fails with EPERM and every mstpctl call times out.
[ $# -ge 1 ] || { sed -n 2,6p "$0"; exit 2; }
script=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); shift
exec unshare -rnm --pid --fork sh -c 'mount -t sysfs sysfs /sys && exec "$0" "$@"' "$script" "$@"
