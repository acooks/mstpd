#!/bin/sh
# usage: conv.sh BINDIR LOG TRIALS -- A(root)=B via two links; carrier loss on the root-port link, then restore.
B=$1; LOG=$2; N=${3:-5}; S=$(dirname $0)
ip link set lo up
T0=$(date +%s.%N)
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
for br in br0 br1; do ip link add $br type bridge stp_state 0; python3 -I $S/setmode.py $br 1; done
ip link add a0 type veth peer name b0; ip link add a1 type veth peer name b1
for p in a0 a1; do ip link set $p master br0; done
for p in b0 b1; do ip link set $p master br1; done
for i in a0 a1 b0 b1 br0 br1; do ip link set $i up; done
for br in br0 br1; do ip link set $br type bridge stp_state 1; done
python3 -I $S/sample.py 8 a0 a1 b0 b1 > $S/conv0.$MP & SP=$!
sleep 0.5; $B/mstpctl addbridge br0 br1; $B/mstpctl settreeprio br0 0 1; wait $SP
echo "initial convergence (t=0.5 = addbridge):"; sed 's/^/   /' $S/conv0.$MP
cpu() { awk '{print $14+$15}' /proc/$MP/stat; }
t=1; while [ $t -le $N ]; do
  sleep 1.$(shuf -i 0-999 -n1)
  c0=$(cpu)
  python3 -I $S/sample.py 6.5 a0 a1 b0 b1 > $S/conv1.$MP & SP=$!
  sleep 0.5; ip link set a0 down
  t1=$(date +%s.%N); $B/mstpctl showbridge br1 root-port >/dev/null; t2=$(date +%s.%N)
  wait $SP; c1=$(cpu)
  echo "#$t a0 down -> b1 forwarding at $(awk '$5=="b1=3"{print $1-0.5;exit}' $S/conv1.$MP)s; mstpctl latency $(echo "$t2-$t1"|bc)s; mstpd cpu $((c1-c0)) ticks/6s"
  python3 -I $S/sample.py 6.5 a0 a1 b0 b1 > $S/conv1.$MP & SP=$!
  sleep 0.5; ip link set a0 up
  wait $SP
  echo "   a0 up (t=0.5): $(tr '\n' '|' < $S/conv1.$MP)"
  t=$((t+1))
done
rm -f $S/conv*.$MP
kill $MP; wait $MP 2>/dev/null
