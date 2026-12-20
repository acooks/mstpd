#!/bin/sh
# usage: spin-linkdown.sh BINDIR LOG -- bridge with one port whose link is down; measure mstpd CPU and responsiveness
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
ip link add br0 type bridge stp_state 0; python3 -I $S/setmode.py br0 1
ip link add p0 type veth peer name q0; ip link add p1 type veth peer name q1
ip link set p0 master br0; ip link set p1 master br0
ip link set p0 up; ip link set q0 up; ip link set p1 up   # q1 stays down -> p1 has no carrier
ip link set br0 up; ip link set br0 type bridge stp_state 1
$B/mstpctl addbridge br0; $B/mstpctl setforcevers br0 rstp
sleep 2
cpu() { awk '{print $14+$15}' /proc/$MP/stat; }
c0=$(cpu); sleep 10; c1=$(cpu)
echo "mstpd CPU over 10s with a link-down port: $((c1-c0)) ticks (100/s)"
t0=$(date +%s.%N); $B/mstpctl showport br0 >/dev/null; t1=$(date +%s.%N)
echo "mstpctl showport latency: $(echo "$t1 - $t0" | bc) s"
ip link set q1 up; sleep 2
c0=$(cpu); sleep 10; c1=$(cpu)
echo "mstpd CPU over 10s, all ports up: $((c1-c0)) ticks"
$B/mstpctl showport br0
kill $MP; wait $MP 2>/dev/null
echo "errors in log: $(grep -ci error $LOG)"
