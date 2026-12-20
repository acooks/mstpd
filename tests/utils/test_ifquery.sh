#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Tests for the ifquery emulator in utils/ifquery, with TAP output.
IFQ="$(dirname "$0")/../../utils/ifquery"
echo "1..5"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir "$T/interfaces.d"
printf 'auto lo\niface lo inet loopback\n' > "$T/interfaces.d/lo"
printf 'iface eth9 inet manual\n  mtu 9000\n' > "$T/interfaces.d/eth9"
cat > "$T/interfaces" <<EOI
source $T/interfaces.d/*

auto br0
iface br0 inet manual
  bridge_ports eth0 eth1
  mstpctl_treeprio   12
auto eth1
iface eth1 inet manual
EOI
fail=0; n=0
check() { # description, expected exit, expected stdout, args...
    d=$1; e=$2; o=$3; shift 3
    out=$("$IFQ" -i "$T/interfaces" "$@" 2>/dev/null); rc=$?
    n=$((n+1))
    if [ "$rc" = "$e" ] && [ "$out" = "$o" ]; then echo "ok $n - $d"
    else echo "not ok $n - $d (exit $rc, output '$out')"; fail=1; fi
}
nl='
'
check "bridge in main file, with a source line" 0 "bridge_ports: eth0 eth1${nl}mstpctl_treeprio: 12" br0
check "interface only in a sourced file" 0 "mtu: 9000" eth9
check "stanza with no options" 0 "" lo
check "auto line ends the previous stanza" 0 "" eth1
check "unknown interface" 1 "" nosuch
exit $fail
