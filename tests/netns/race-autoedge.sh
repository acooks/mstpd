#!/bin/sh
# usage: race-autoedge.sh BINDIR LOG TRIALS DELAYMS
# X (root) and P joined by L1 (x1-p1). Each trial adds L2 (x2-p2) whose BPDUs are delayed by DELAYMS
# in both directions (emulates a peer whose first BPDU arrives DELAYMS after link-up).
# A loop = x1,p1,x2,p2 all forwarding at the same time.
B=$1; LOG=$2; N=${3:-10}; D=${4:-2700}; S=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
for br in brX brP; do ip link add $br type bridge stp_state 0; python3 -I $S/setmode.py $br 1; done
ip link add x1 type veth peer name p1; ip link set x1 master brX; ip link set p1 master brP
for i in x1 p1 brX brP; do ip link set $i up; done
for br in brX brP; do ip link set $br type bridge stp_state 1; $B/mstpctl addbridge $br; $B/mstpctl setforcevers $br rstp; done
$B/mstpctl settreeprio brX 0 0
$B/mstpctl setportp2p brX x1 yes; $B/mstpctl setportp2p brP p1 yes
sleep 6
TF=$(mktemp -p $S); loops=0; t=1
while [ $t -le $N ]; do
  sleep 1.$(shuf -i 0-999 -n1)
  ip link add x2 type veth peer name p2
  tc qdisc add dev x2 root netem delay ${D}ms limit 10000; tc qdisc add dev p2 root netem delay ${D}ms limit 10000
  ip link set x2 up; ip link set p2 up
  python3 -I $S/sample.py 9 x1 p1 x2 p2 > $TF & SP=$!
  ip link set x2 master brX; ip link set p2 master brP
  wait $SP
  first_edge=$(awk '$4=="x2=3"||$5=="p2=3"{print $1; exit}' $TF)
  l=$(awk '$2=="x1=3"&&$3=="p1=3"&&$4=="x2=3"&&$5=="p2=3"{if(!s)s=$1} s&&!($2=="x1=3"&&$3=="p1=3"&&$4=="x2=3"&&$5=="p2=3")&&!e{e=$1} END{if(s)printf "LOOP from %.3f to %.3f (%.0f ms)", s, e, (e-s)*1000}' $TF)
  [ -n "$l" ] && loops=$((loops+1))
  echo "#$t first x2/p2 forwarding at ${first_edge:-never}s  ${l:-no loop}  final: $(tail -1 $TF | cut -d' ' -f2-)"
  [ -n "$VERBOSE" ] && cat $TF
  ip link del x2; t=$((t+1))
done
rm -f $TF
echo "loops: $loops / $N (delay ${D}ms)"
kill $MP; wait $MP 2>/dev/null
echo "errors in log: $(grep -ci error $LOG)"
