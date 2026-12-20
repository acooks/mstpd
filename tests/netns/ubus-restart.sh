#!/bin/sh
# usage: ubus-restart.sh BINDIR UBUSPREFIX -- PR 178: mstpd CPU after ubusd dies, and reconnection
B=$1; P=$2
export LD_LIBRARY_PATH=$P/lib:$P/lib64
mount -t tmpfs tmpfs /run; mkdir -p /run/ubus; ip link set lo up
$P/sbin/ubusd -s /run/ubus/ubus.sock & UP=$!; sleep 0.3
$B/mstpd -d -v 2 > /dev/null 2>&1 & MP=$!; sleep 1
echo "mstpd CPU ticks before ubusd kill: $(awk '{print $14+$15}' /proc/$MP/stat)"
kill $UP; sleep 3
echo "mstpd CPU ticks 3s after ubusd kill: $(awk '{print $14+$15}' /proc/$MP/stat) (alive: $(kill -0 $MP 2>/dev/null && echo yes || echo no))"
$P/sbin/ubusd -s /run/ubus/ubus.sock & UP=$!; sleep 1
echo "after ubusd restart, ubus list: [$($P/bin/ubus -s /run/ubus/ubus.sock list)]"
kill $MP $UP
