#!/bin/sh
# usage: startup.sh BINDIR LOG -- one bridge with 4 ports that exist BEFORE mstpd starts
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
ip link add br0 type bridge stp_state 0
python3 -I $S/setmode.py br0 1
for i in 0 1 2 3; do
  ip link add p$i type veth peer name q$i
  ip link set p$i master br0; ip link set p$i up; ip link set q$i up
done
ip link set br0 up
# mstpd started after the bridge and ports exist
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.5
ip link set br0 type bridge stp_state 1
echo "stp_state=$(cat /sys/class/net/br0/bridge/stp_state)"
$B/mstpctl addbridge br0
$B/mstpctl setforcevers br0 rstp
for i in 0 1 2 3; do $B/mstpctl setportp2p br0 p$i yes || echo "setportp2p p$i FAILED"; done
sleep 5
$B/mstpctl showport br0
for i in 0 1 2 3; do echo "kernel p$i: $(cat /sys/class/net/p$i/brport/state)"; done
kill $MP; wait $MP 2>/dev/null
echo "errors in log: $(grep -ci error $LOG)"; grep -i error $LOG | sort | uniq -c | sort -rn | head -8
