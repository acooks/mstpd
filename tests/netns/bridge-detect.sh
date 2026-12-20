#!/bin/sh
# usage: bridge-detect.sh BINDIR LOG -- bridge detection cases for PR 198
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
ports() { for p in "$@"; do printf "%s=%s " $p "$(cat /sys/class/net/$p/brport/state 2>/dev/null)"; done; }
# (a) bridge with no ports exists before mstpd starts; ports added later
ip link add br0 type bridge stp_state 0; python3 -I $S/setmode.py br0 1; ip link set br0 up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.5
ip link set br0 type bridge stp_state 1
$B/mstpctl addbridge br0 2>&1 | grep -v '^$' | sed 's/^/  addbridge br0: /'
ip link add a0 type veth peer name b0; ip link set a0 master br0; ip link set a0 up; ip link set b0 up
sleep 4; echo "(a) portless bridge at start, port added later: $($B/mstpctl showport br0 2>&1 | head -2 | tr '\n' ' ') kernel: $(ports a0)"
# (b) bridge enslaved to a VRF
ip link add vrf0 type vrf table 10; ip link set vrf0 up
ip link add br1 type bridge stp_state 0; python3 -I $S/setmode.py br1 1; ip link set br1 master vrf0
ip link add a1 type veth peer name b1; ip link set a1 master br1; ip link set a1 up; ip link set b1 up; ip link set br1 up
ip link set br1 type bridge stp_state 1
$B/mstpctl addbridge br1 2>&1 | grep -v '^$' | sed 's/^/  addbridge br1: /'
sleep 4; echo "(b) bridge in a VRF: $($B/mstpctl showport br1 2>&1 | head -2 | tr '\n' ' ') kernel: $(ports a1)"
# (c) delete br1 while running, then recreate it
ip link del br1; sleep 1
kill -0 $MP 2>/dev/null && echo "(c) after deleting br1: mstpd alive; bridges: $($B/mstpctl showbridge 2>&1 | grep -c 'bridge id')" || echo "(c) mstpd DIED after deleting br1"
kill $MP 2>/dev/null; wait $MP 2>/dev/null; echo "    exit status $?"
echo "errors in log: $(grep -ci error $LOG)"; grep -i error $LOG | cut -c21- | sort | uniq -c | sort -rn | head -5
