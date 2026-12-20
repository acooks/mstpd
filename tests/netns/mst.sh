#!/bin/sh
# usage: mst.sh BINDIR LOG ORDER
# Two bridges br0/br1 joined by links a0-b0 and a1-b1; VLAN 10->FID1->MSTI1, VLAN 20->FID2->MSTI2.
# br0 root in all trees; MSTI1 should block b1, MSTI2 should block b0, CIST blocks b1.
# poke-* = as named, but after addbridge a bridge RTM_NEWLINK is triggered so mstpd learns mst_en
# ORDER: mapfirst  = mstpd up, bridges+ports, MSTP mapping, then VLANs 10/20 added (runtime vlan notify path)
#        vlanfirst = mstpd up, bridges+ports+VLANs, then MSTP mapping (MSTP_OUT_set_vid2mstid path)
#        late      = everything incl. VLANs exists before mstpd starts (startup dump path)
#        nomst     = like vlanfirst but mst_enabled 0 (fallback)
B=$1; LOG=$2; ORDER=$3; S=$(dirname $0)
ip link set lo up
MST=1; [ "$ORDER" = nomst ] && MST=0
startd() { $B/mstpd -d -v 4 > $LOG 2>&1 & MP=$!; sleep 0.5; }
mkbr() {
  for br in br0 br1; do ip link add $br type bridge stp_state 0 vlan_filtering 1 mst_enabled $MST; python3 -I $S/setmode.py $br 1; done
  ip link add a0 type veth peer name b0; ip link add a1 type veth peer name b1
  for p in a0 a1; do ip link set $p master br0; done
  for p in b0 b1; do ip link set $p master br1; done
  for i in a0 a1 b0 b1 br0 br1; do ip link set $i up; done
  for br in br0 br1; do ip link set $br type bridge stp_state 1; done
}
vlans() {
  for p in a0 a1 b0 b1; do bridge vlan add vid 10 dev $p; bridge vlan add vid 20 dev $p; done
  for br in br0 br1; do bridge vlan add vid 10 dev $br self; bridge vlan add vid 20 dev $br self; done
  for v in 10 20; do ip link add link br1 name br1.$v type vlan id $v; ip link set br1.$v up; done
}
addbr() { $B/mstpctl addbridge br0 br1; }
poke() { for br in br0 br1; do ip link set $br type bridge mst_enabled $MST; done; sleep 0.2; }
cfg() {
  for br in br0 br1; do
    $B/mstpctl setforcevers $br mstp; $B/mstpctl setmstconfid $br 1 TEST
    $B/mstpctl createtree $br 1; $B/mstpctl createtree $br 2
    $B/mstpctl setvid2fid $br 1:10 2:20
    $B/mstpctl setfid2mstid $br 1:1 2:2
    for t in 0 1 2; do $B/mstpctl settreeprio $br $t 8; done
  done
  for t in 0 1 2; do $B/mstpctl settreeprio br0 $t 0; done
  $B/mstpctl settreeportprio br0 a1 0 9
  $B/mstpctl settreeportprio br0 a0 1 1; $B/mstpctl settreeportprio br0 a1 1 4
  $B/mstpctl settreeportprio br0 a0 2 4; $B/mstpctl settreeportprio br0 a1 2 1
  for p in a0 a1; do $B/mstpctl setportp2p br0 $p yes; done
  for p in b0 b1; do $B/mstpctl setportp2p br1 $p yes; done
}
case $ORDER in
  mapfirst) startd; mkbr; addbr; cfg; vlans;;
  vlanfirst|nomst) startd; mkbr; vlans; addbr; cfg;;
  late) mkbr; vlans; startd; addbr; cfg;;
  poke-mapfirst) startd; mkbr; addbr; poke; cfg; vlans;;
  poke-vlanfirst) startd; mkbr; addbr; poke; vlans; cfg;;
esac
tx() { cat /sys/class/net/$1/statistics/tx_packets; }
traffic() {
  for v in 10 20; do
    t0=$(tx b0); t1=$(tx b1); python3 -I $S/send.py br1.$v 300; sleep 0.3
    printf "  traffic vlan$v from br1: tx b0=+%d b1=+%d\n" $(( $(tx b0)-t0 )) $(( $(tx b1)-t1 ))
  done
}
st() {
  for t in 0 1 2; do
    printf "  mstpctl MSTI$t: "
    for x in br0:a0 br0:a1 br1:b0 br1:b1; do
      printf '%s=%s ' ${x#*:} $($B/mstpctl showtreeport ${x%:*} ${x#*:} $t 2>/dev/null | awk '$1=="state"{print substr($2,1,3); exit}')
    done; echo
  done
  python3 -I $S/kst.py
  traffic
}
sleep 6
echo "== converged ($ORDER)"; st
ip link set b1 down; sleep 4
echo "== a1-b1 down"; st
ip link set b1 up; sleep 6
echo "== a1-b1 restored"; st
[ -n "$EXTRA" ] && . $S/$EXTRA
kill $MP; wait $MP 2>/dev/null
echo "== after mstpd killed"; python3 -I $S/kst.py
echo "errors in log: $(grep -ci error $LOG)"; grep -i error $LOG | cut -c21- | sort | uniq -c | sort -rn | head -8
