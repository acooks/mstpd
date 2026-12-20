#!/bin/sh
# usage: bpdu-guard.sh BINDIR LOG -- issue #62: how does a port shut down by BPDU guard recover?
# BPDU guard sets the guarded interface administratively down; bringing it back up clears the error.
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
for br in br0 br1; do ip link add $br type bridge stp_state 0; python3 -I $S/setmode.py $br 1; done
ip link add a0 type veth peer name b0; ip link set a0 master br0; ip link set b0 master br1
for i in a0 b0 br0 br1; do ip link set $i up; done
for br in br0 br1; do ip link set $br type bridge stp_state 1; $B/mstpctl addbridge $br; done
$B/mstpctl setbpduguard br0 a0 yes
st() { printf "a0 %s, guard error=%s, mstpd state=%s, kernel state=%s" "$(ip -o link show a0 | grep -q "<.*,UP" && echo up || echo admin-down)" "$($B/mstpctl showportdetail br0 a0 bpdu-guard-error)" "$($B/mstpctl showportdetail br0 a0 state)" "$(cat /sys/class/net/a0/brport/state)"; }
sleep 4; echo "1. BPDUs arriving from br1:          $(st)"
$B/mstpctl delbridge br1; ip link set br1 type bridge stp_state 0; sleep 4
echo "2. br1 stopped sending BPDUs:        $(st)"
ip link set b0 down; sleep 1; ip link set b0 up; sleep 4
echo "3. after bouncing the PEER's link:   $(st)"
ip link set a0 up; sleep 4
echo "4. after ip link set a0 up:          $(st)"
kill $MP; wait $MP 2>/dev/null
