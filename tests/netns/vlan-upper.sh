#!/bin/sh
# usage: vlan-upper.sh BINDIR LOG -- PR 151 scenario: br0 vlan_filtering pvid 10 with upper br0.10; loop to br1 (br1 is root)
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
ip link add br0 type bridge stp_state 0 vlan_filtering 1 vlan_protocol 802.1Q vlan_default_pvid 10
ip link add br1 type bridge stp_state 0
for br in br0 br1; do python3 -I $S/setmode.py $br 1; done
ip link add link br0 name br0.10 type vlan id 10 reorder_hdr on
ip link add a0 type veth peer name b0; ip link add a1 type veth peer name b1
for p in a0 a1; do ip link set $p master br0; bridge vlan add vid 10 dev $p pvid untagged; done
for p in b0 b1; do ip link set $p master br1; done
for i in a0 a1 b0 b1 br0 br1 br0.10; do ip link set $i up; done
for br in br0 br1; do ip link set $br type bridge stp_state 1; done
$B/mstpctl addbridge br0 br1
$B/mstpctl settreeprio br1 0 1
for p in a0 a1; do $B/mstpctl setportp2p br0 $p yes; done
for p in b0 b1; do $B/mstpctl setportp2p br1 $p yes; done
sleep 6
st() { for p in a0 a1 b0 b1; do printf "%s=%s " $p $(cat /sys/class/net/$p/brport/state); done; echo "(0 dis,1 lis,2 lrn,3 fwd,4 blk)"; }
echo "converged: $(st)"
$B/mstpctl showport br0
kill $MP; wait $MP 2>/dev/null
echo "rx BPDU lines with wrong ifindex? $(grep -c 'ifindex' $LOG)"
echo "errors in log: $(grep -ci error $LOG)"; grep -i error $LOG | cut -c21- | sed 's/ifindex.*//' | sort | uniq -c | sort -rn | head -6
