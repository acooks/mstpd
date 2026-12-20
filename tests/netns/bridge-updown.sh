#!/bin/sh
# usage: bridge-updown.sh BINDIR LOG -- bridge up/down tracking, and a new device with link info but no MAC (tun)
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
ip link add br0 type bridge stp_state 0; python3 -I $S/setmode.py br0 1
ip link add a0 type veth peer name b0; ip link set a0 master br0; ip link set a0 up; ip link set b0 up; ip link set br0 up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.5; ip link set br0 type bridge stp_state 1; $B/mstpctl addbridge br0; sleep 3
ip link set br0 down; sleep 1
ip link set br0 up; sleep 1
ip tuntap add mode tun name tun0 2>&1; ip link set tun0 up 2>&1; sleep 1
kill -0 $MP 2>/dev/null && echo "(e) tun device added: mstpd alive" || { wait $MP; echo "(e) tun device added: mstpd DIED, exit status $?"; }
kill $MP 2>/dev/null; wait $MP 2>/dev/null
echo "(d) bridge up/down seen by mstpd (expect: Set up, Set down, Set up, then Set down at exit):"
grep -o 'br0 was [a-z]*. Set [a-z]*' $LOG | sed 's/^/    /'
