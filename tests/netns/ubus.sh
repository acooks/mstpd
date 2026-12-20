#!/bin/sh
# usage: ubus.sh BINDIR LOG UBUSPREFIX -- PR 178 functional test (UBUSPREFIX: where libubox/ubus/ubusd are installed)
B=$1; LOG=$2; P=$3; S=$(dirname $0)
export LD_LIBRARY_PATH=$P/lib:$P/lib64
mount -t tmpfs tmpfs /run; mkdir -p /run/ubus
ip link set lo up
$P/sbin/ubusd -s /run/ubus/ubus.sock & UP=$!
sleep 0.3
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.5
U="$P/bin/ubus -s /run/ubus/ubus.sock"
echo "--- ubus list -v:"; $U list -v
for br in br0 br1; do ip link add $br type bridge stp_state 0; python3 -I $S/setmode.py $br 1; done
ip link add a0 type veth peer name b0; ip link add a1 type veth peer name b1
for p in a0 a1; do ip link set $p master br0; done
for p in b0 b1; do ip link set $p master br1; done
for i in a0 a1 b0 b1 br0 br1; do ip link set $i up; done
for br in br0 br1; do ip link set $br type bridge stp_state 1; done
st() { for p in a0 a1 b0 b1; do printf "%s=%s " $p $(cat /sys/class/net/$p/brport/state); done; echo; }
echo "--- add_bridge br0 (proto rstp, forward_delay 4): rc=$($U call mstpd add_bridge '{"name":"br0","proto":"rstp","forward_delay":4}' >/dev/null 2>&1; echo $?)"
echo "--- add_bridge br1 (no args): rc=$($U call mstpd add_bridge '{"name":"br1"}' >/dev/null 2>&1; echo $?)"
sleep 1; echo "after 1s: $(st)"
sleep 11; echo "after 12s: $(st)"
echo "--- add_bridge nosuch: $($U call mstpd add_bridge '{"name":"nosuch"}' 2>&1; echo rc=$?)"
echo "--- add_bridge missing name: $($U call mstpd add_bridge '{}' 2>&1; echo rc=$?)"
echo "--- add_bridge invalid max_age 99: $($U call mstpd add_bridge '{"name":"br0","max_age":99}' 2>&1; echo rc=$?)"
echo "--- delete_bridge br1: $($U call mstpd delete_bridge '{"name":"br1"}' 2>&1; echo rc=$?)"
sleep 1; echo "after delete br1: $(st)"
echo "--- add_bridge lo (not a bridge): $($U call mstpd add_bridge '{"name":"lo"}' 2>&1; echo rc=$?)"
sleep 0.5; kill -0 $MP 2>/dev/null && echo "mstpd alive" || { wait $MP; echo "mstpd DIED, exit status $?"; }
kill $MP 2>/dev/null; kill $UP; wait 2>/dev/null
echo "--- log excerpt:"; grep -iE "error|ubus|Add bridge|Delete bridge|forward.?delay|bridge config" $LOG | cut -c21- | head -20
