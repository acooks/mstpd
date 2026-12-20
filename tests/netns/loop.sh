#!/bin/sh
# usage: loop.sh BINDIR LOG  -- two bridges, two parallel links (a loop); mstpd started first
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
for br in br0 br1; do ip link add $br type bridge stp_state 0; python3 -I $S/setmode.py $br 1; done
ip link add a0 type veth peer name b0; ip link add a1 type veth peer name b1
for p in a0 a1; do ip link set $p master br0; done
for p in b0 b1; do ip link set $p master br1; done
for i in a0 a1 b0 b1 br0 br1; do ip link set $i up; done
for br in br0 br1; do ip link set $br type bridge stp_state 1; done
$B/mstpctl addbridge br0 br1
$B/mstpctl settreeprio br0 0 1
for p in a0 a1; do $B/mstpctl setportp2p br0 $p yes; done
for p in b0 b1; do $B/mstpctl setportp2p br1 $p yes; done
sleep 6
st() { for p in a0 a1 b0 b1; do printf "%s=%s " $p $(cat /sys/class/net/$p/brport/state); done; echo "(0 dis,1 lis,2 lrn,3 fwd,4 blk)"; }
echo "converged: $(st)"
ip link set b1 down     # carrier loss on link a1-b1
sleep 3; echo "a1-b1 down: $(st)"
ip link set b1 up; sleep 6; echo "restored:   $(st)"
kill $MP; wait $MP 2>/dev/null
echo "errors in log: $(grep -ci error $LOG)"; grep -i error $LOG | cut -c21- | sort | uniq -c | sort -rn | head -6
