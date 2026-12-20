#!/bin/sh
# usage: msti-ping.sh BINDIR LOG -- MSTI test: br0/br1 vlan_filtering, two links, VID 20 -> FID 20 -> MSTI 1
# CIST: b1 should block.  MSTI1: b0 should block (a0 has worse MSTI1 port prio), b1 forward.
B=$1; LOG=$2; S=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 > $LOG 2>&1 & MP=$!
sleep 0.3
for br in br0 br1; do ip link add $br type bridge stp_state 0 vlan_filtering 1; python3 -I $S/setmode.py $br 1; done
ip link add a0 type veth peer name b0; ip link add a1 type veth peer name b1
for p in a0 a1; do ip link set $p master br0; done
for p in b0 b1; do ip link set $p master br1; done
for p in a0 a1 b0 b1; do bridge vlan add vid 10 dev $p; bridge vlan add vid 20 dev $p; done
for i in a0 a1 b0 b1 br0 br1; do ip link set $i up; done
for br in br0 br1; do ip link set $br type bridge stp_state 1; done
$B/mstpctl addbridge br0 br1
for br in br0 br1; do
  $B/mstpctl setforcevers $br mstp; $B/mstpctl setmstconfid $br 1 test
  $B/mstpctl createtree $br 1
  $B/mstpctl setvid2fid $br 20:20
  $B/mstpctl setfid2mstid $br 1:20
done
$B/mstpctl settreeprio br0 0 1; $B/mstpctl settreeprio br0 1 1
$B/mstpctl settreeportprio br0 a0 1 15
for p in a0 a1; do $B/mstpctl setportp2p br0 $p yes; done
for p in b0 b1; do $B/mstpctl setportp2p br1 $p yes; done
sleep 8
for p in b0 b1; do echo "mstpd br1 $p: CIST $($B/mstpctl showtreeport br1 $p 0 | grep -m1 -i 'state'|tr -s ' ') | MSTI1 $($B/mstpctl showtreeport br1 $p 1 | grep -m1 -i 'state'|tr -s ' ')"; done
for p in a0 a1 b0 b1; do echo "kernel $p port-state=$(cat /sys/class/net/$p/brport/state)"; done
bridge -d vlan show | awk '/^[ab][01]/{p=$1} /^[ \t]+[0-9]+/{v=$1} /^[ab][01]/{v=$2} /state/{printf "%s:vid%s:%s ", p, v, $2}'; echo
# hosts on VLAN 10 and VLAN 20 at each end, each in its own netns
mkhost() { # name bridge vid ip
  unshare -n sleep 60 & eval "P_$1=$!"; sleep 0.2
  ip link add $1 type veth peer name $1p; ip link set $1p master $2; bridge vlan add vid $3 dev $1p pvid untagged; bridge vlan del vid 1 dev $1p
  ip link set $1p up; ip link set $1 netns $(eval echo \$P_$1)
  nsenter -t $(eval echo \$P_$1) -n sh -c "ip link set lo up; ip link set $1 up; ip addr add $4/24 dev $1"
}
mkhost h10a br0 10 10.0.10.1; mkhost h10b br1 10 10.0.10.2; mkhost h20a br0 20 10.0.20.1; mkhost h20b br1 20 10.0.20.2
for h in h10ap h10bp h20ap h20bp; do $B/mstpctl setportp2p $(cat /sys/class/net/$h/brport/bridge/uevent | sed -n 's/INTERFACE=//p') $h yes 2>/dev/null; done
sleep 6
echo "ping VLAN10 (CIST):  $(nsenter -t $P_h10a -n ping -c3 -W1 -q 10.0.10.2 | grep -o '[0-9]* received')"
echo "ping VLAN20 (MSTI1): $(nsenter -t $P_h20a -n ping -c3 -W1 -q 10.0.20.2 | grep -o '[0-9]* received')"
kill $P_h10a $P_h10b $P_h20a $P_h20b
kill $MP; wait $MP 2>/dev/null
echo "errors in log: $(grep -ci error $LOG)"; grep -i error $LOG | cut -c21- | sort | uniq -c | sort -rn | head -6
