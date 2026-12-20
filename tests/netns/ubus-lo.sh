#!/bin/sh
# usage: ubus-lo.sh BINDIR UBUSPREFIX -- PR 178: ubus add_bridge on a non-bridge (lo), under gdb
B=$1; P=$2
export LD_LIBRARY_PATH=$P/lib:$P/lib64
mount -t tmpfs tmpfs /run; mkdir -p /run/ubus; ip link set lo up
$P/sbin/ubusd -s /run/ubus/ubus.sock & UP=$!; sleep 0.3
gdb -q -batch -ex run -ex bt --args $B/mstpd -d -v 2 2>&1 | grep -E "^#|SIG|free|Add bridge" | head -12 &
sleep 1.5
$P/bin/ubus -s /run/ubus/ubus.sock -t 3 call mstpd add_bridge '{"name":"lo"}'
sleep 2; kill $UP
