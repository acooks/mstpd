#!/bin/sh
# usage: square.sh BINDIR LOG TRIALS -- RSTP square A-B-C-D-A, silent failure on A-B
B=$1; LOG=$2; N=${3:-3}; S=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
for x in A B C D; do ip link add br$x type bridge stp_state 0; python3 -I $S/setmode.py br$x 1; done
link() { ip link add $1$2 type veth peer name $2$1; ip link set $1$2 master br$1; ip link set $2$1 master br$2; ip link set $1$2 up; ip link set $2$1 up; }
link A B; link B C; link A D; link D C
for x in A B C D; do ip link set br$x up; ip link set br$x type bridge stp_state 1; $B/mstpctl addbridge br$x; $B/mstpctl setforcevers br$x rstp; done
$B/mstpctl settreeprio brA 0 1; $B/mstpctl settreeprio brB 0 2; $B/mstpctl settreeprio brD 0 3
for p in AB AD; do $B/mstpctl setportp2p brA $p yes; done
for p in BA BC; do $B/mstpctl setportp2p brB $p yes; done
for p in CB CD; do $B/mstpctl setportp2p brC $p yes; done
for p in DA DC; do $B/mstpctl setportp2p brD $p yes; done
P="AB AD BA BC CB CD DA DC"
st() { blk=""; for p in $P; do [ "$(cat /sys/class/net/$p/brport/state)" = 3 ] || blk="$blk $p:$(cat /sys/class/net/$p/brport/state)"; done; echo "not forwarding:${blk:- NONE (loop)}"; }
sleep 8; echo "converged      $(st)"
t=1; while [ $t -le $N ]; do
  tc qdisc add dev AB root netem loss 100%; tc qdisc add dev BA root netem loss 100%
  sleep 10; echo "#$t silent A-B  $(st)"
  tc qdisc del dev AB root; tc qdisc del dev BA root
  for d in 2 3 5 10; do sleep $d; echo "#$t +restore    $(st)"; done
  t=$((t+1))
done
kill $MP; wait $MP 2>/dev/null
echo "errors in log: $(grep -ci error $LOG)"
