#!/bin/sh
# usage: config-after.sh BINDIR LOG CFG -- PR 201: mstpd started after bridges+ports exist, with config
B=$1; LOG=$2; CFG=$3; H=$(dirname $0)
ip link set lo up
mkbr() { ip link add $1 type bridge stp_state 0; python3 -I $H/setmode.py $1 1; ip link set $1 up; }
addp() { ip link add $2 type veth peer name $2_; ip link set $2 master $1; ip link set $2 up; ip link set ${2}_ up; }
mkbr br0; addp br0 p1; addp br0 p0; addp br0 p5; mkbr br1; addp br1 x0
$B/mstpd -d -v 2 -c $CFG > $LOG 2>&1 & MP=$!
sleep 0.5
for b in br0 br1; do ip link set $b type bridge stp_state 1; done; $B/mstpctl addbridge br0 br1; sleep 0.3
$B/mstpctl showbridge br0 | grep -E "bridge id|force protocol"| tr -s ' ' | tr '\n' ';'; echo
$B/mstpctl showbridge br1 | grep -E "bridge id|force protocol"| tr -s ' ' | tr '\n' ';'; echo
$B/mstpctl showmstilist br0 | tr '\n' ' '; echo
for p in p0 p1 p5; do echo "$p: $($B/mstpctl showportdetail br0 $p | grep -E 'port id|admin external cost|admin edge' | tr -s ' ' | tr '\n' ';')"; done
echo "x0: $($B/mstpctl showportdetail br1 x0 | grep -E 'port id' | tr -s ' ')"
echo "p0 tree1: $($B/mstpctl showtreeport br0 p0 1 | tr -s ' ' | tr '\n' ';' | cut -c1-300)"
kill $MP; wait $MP 2>/dev/null
echo "errors in log: $(grep -ci error $LOG)"; grep -i error $LOG | cut -c21- | sort | uniq -c | sort -rn | head -5
