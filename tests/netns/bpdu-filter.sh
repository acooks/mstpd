#!/bin/sh
# usage: bpdu-filter.sh BINDIR LOG -- A(root)--B over a0-b0; toggle filter options on A's a0, count BPDUs on the wire both ways
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
for br in brA brB; do ip link add $br type bridge stp_state 0; python3 -I $S/setmode.py $br 1; done
ip link add a0 type veth peer name b0; ip link set a0 master brA; ip link set b0 master brB
for i in a0 b0 brA brB; do ip link set $i up; done
for br in brA brB; do ip link set $br type bridge stp_state 1; $B/mstpctl addbridge $br; $B/mstpctl setforcevers $br rstp; done
$B/mstpctl settreeprio brA 0 0; $B/mstpctl settreeprio brB 0 8
sleep 5
f() { $B/mstpctl showportdetail brA a0 $1 2>&1 | head -1 | cut -c1-30; }
cnt() { $B/mstpctl showportdetail $1 $2 $3 2>&1; }
phase() { # name, then commands already applied; measure 8s
  tcpdump -Z root -i a0 -nn -l -Q out stp > $S/cap.out.$$ 2>/dev/null & T1=$!
  tcpdump -Z root -i a0 -nn -l -Q in stp > $S/cap.in.$$ 2>/dev/null & T2=$!
  ta=$(cnt brA a0 num-tx-bpdu); ra=$(cnt brA a0 num-rx-bpdu); fa=$(cnt brA a0 num-rx-bpdu-filtered)
  sleep 8
  kill $T1 $T2; wait $T1 $T2 2>/dev/null
  o=$(grep -c STP $S/cap.out.$$); i=$(grep -c STP $S/cap.in.$$)
  printf "%-34s wire a0->b0:%2s b0->a0:%2s | A.a0 txcnt +%s rxcnt +%s filtered +%s | A.a0 role %s state %s | B.b0 role %s\n" "$1" $o $i \
    $(( $(cnt brA a0 num-tx-bpdu) - ta )) $(( $(cnt brA a0 num-rx-bpdu) - ra )) $(( $(cnt brA a0 num-rx-bpdu-filtered) - fa )) \
    "$(cnt brA a0 role)" "$(cnt brA a0 state)" "$(cnt brB b0 role)"
  echo "    query: bpdu-filter-port=$(f bpdu-filter-port | tr '\n' ' ') enable-bpdu-rx=$(f enable-bpdu-rx | tr '\n' ' ') enable-bpdu-tx=$(f enable-bpdu-tx | tr '\n' ' ')"
}
phase "baseline"
$B/mstpctl setportbpdufilter brA a0 yes; echo "rc setportbpdufilter=$?"; phase "setportbpdufilter yes"
$B/mstpctl setportbpdufilter brA a0 no; phase "setportbpdufilter no"
$B/mstpctl setportdonttxmt brA a0 yes; echo "rc setportdonttxmt=$?"; phase "setportdonttxmt yes"
$B/mstpctl setportdonttxmt brA a0 no; phase "setportdonttxmt no"
$B/mstpctl setportenablebpdurx brA a0 no 2>&1 | head -2; phase "setportenablebpdurx no"
$B/mstpctl setportenablebpdurx brA a0 yes >/dev/null 2>&1; phase "setportenablebpdurx yes"
$B/mstpctl setportenablebpdutx brA a0 no 2>&1 | head -2; phase "setportenablebpdutx no"
$B/mstpctl setportenablebpdutx brA a0 yes >/dev/null 2>&1
echo "--- showportdetail lines:"; $B/mstpctl showportdetail brA a0 | grep -iE 'bpdu|filter' | cat -A | cut -c1-90
echo "--- json keys:"; $B/mstpctl -f json showportdetail brA a0 | tr ',' '\n' | grep -iE 'filter|enable-bpdu|txmt'
echo "--- ifupdown command names:"; $B/mstpctl setenablebpdurx brA a0 no 2>&1 | head -2
rm -f $S/cap.*.$$
kill $MP; wait $MP 2>/dev/null
