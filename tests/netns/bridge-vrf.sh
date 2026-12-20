#!/bin/sh
# usage: bridge-vrf.sh BINDIR LOG -- a bridge enslaved to a VRF: is its own up/down tracked?
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
ip link add vrf0 type vrf table 10; ip link set vrf0 up
ip link add br1 type bridge stp_state 0; python3 -I $S/setmode.py br1 1; ip link set br1 master vrf0
ip link add a1 type veth peer name b1; ip link set a1 master br1; ip link set a1 up; ip link set b1 up; ip link set br1 up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.5; ip link set br1 type bridge stp_state 1; $B/mstpctl addbridge br1; sleep 2
ip link set br1 down; sleep 1; ip link set br1 up; sleep 1
kill $MP; wait $MP 2>/dev/null
