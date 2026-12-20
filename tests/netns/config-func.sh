#!/bin/sh
# usage: config-func.sh BINDIR LOG CFG
B=$1; LOG=$2; CFG=$3; H=$(dirname $0)
ip link set lo up
$B/mstpd -d -v 2 -c $CFG > $LOG 2>&1 & MP=$!
sleep 0.5
mkbr() { ip link add $1 type bridge stp_state 0; python3 -I $H/setmode.py $1 1; ip link set $1 up; }
addp() { ip link add $2 type veth peer name $2_; ip link set $2 master $1; ip link set $2 up; ip link set ${2}_ up; }
brsum() { $B/mstpctl showbridge $1 | grep -E "bridge id|force protocol|max age|forward delay|tx hold|ageing|max hops" | tr -s ' ' | tr '\n' ';'; echo; }
prtsum() { $B/mstpctl showportdetail $1 $2 | grep -E "port id|admin external cost|admin internal cost|point-to-point|admin edge|auto edge|network port|bpdu guard port" | tr -s ' ' | tr '\n' ';'; echo; }
mkbr br0; addp br0 p0; addp br0 p1
ip link set br0 type bridge stp_state 1; $B/mstpctl addbridge br0
sleep 0.3
echo "== 1. br0 created after mstpd start"
brsum br0
echo "mstconfid: $($B/mstpctl showmstconfid br0 | tr -s ' ' | tr '\n' ';')"
echo "mstilist: $($B/mstpctl showmstilist br0 | tr '\n' ' ')"
echo "vid2fid: $($B/mstpctl showvid2fid br0 | tr '\n' ' ')"
echo "fid2mstid: $($B/mstpctl showfid2mstid br0 | tr '\n' ' ')"
echo "tree1: $($B/mstpctl showtree br0 1 | grep -E 'bridge id' | tr -s ' ')"
echo "p0: $(prtsum br0 p0)"
echo "p0 tree1: $($B/mstpctl showtreeport br0 p0 1 | grep -E 'port id|internal port path cost' | tr -s ' ' | tr '\n' ';')"
echo "p1 (not in cfg): $(prtsum br0 p1)"
echo "== 2. runtime changes, then add configured port p5"
$B/mstpctl settreeprio br0 0 9; $B/mstpctl setportpathcost br0 p0 1234
addp br0 p5; sleep 0.3
brsum br0
echo "p0: $(prtsum br0 p0)"
echo "p5: $(prtsum br0 p5)"
echo "== 3. br1 created later"
mkbr br1; addp br1 x0; ip link set br1 type bridge stp_state 1; $B/mstpctl addbridge br1; sleep 0.3
brsum br1
echo "x0: $(prtsum br1 x0)"
echo "== 4. p0 removed and re-added"
ip link set p0 nomaster; sleep 0.2; ip link set p0 master br0; sleep 0.3
echo "p0: $(prtsum br0 p0)"
echo "== 5. delbridge/addbridge br0"
$B/mstpctl delbridge br0; $B/mstpctl addbridge br0; sleep 0.3
brsum br0
echo "== 6. edit cfg (br0 prio 6), reload"
sed 's/"bridge-priority": 4/"bridge-priority": 6/' $CFG > $CFG.2
$B/mstpctl reload $CFG.2 > $LOG.reload 2>&1; echo "reload rc=$? output lines=$(wc -l < $LOG.reload)"; head -3 $LOG.reload
brsum br0
echo "== 7. reapply"
$B/mstpctl reapply $CFG.2 > $LOG.reapply 2>&1; echo "reapply rc=$?"
brsum br0
echo "== 8. reload - with invalid json; then reload nonexistent; relative path"
echo '{"bridges": {"br0": {"bridge-priority": 99}}}' | $B/mstpctl reload -; echo "rc=$?"
echo '{' | $B/mstpctl reapply -; echo "rc=$?"
$B/mstpctl reload /nonexistent.json; echo "rc=$?"
(cd $(dirname $CFG) && $B/mstpctl reload $(basename $CFG) > /dev/null; echo "relative rc=$?")
ls /dev/shm /run 2>/dev/null | grep mstpctl-config && echo "LEFTOVER TMPFILE" || echo "no leftover tmpfile"
echo "== 9. bridge not in config"
mkbr br9; addp br9 z0; ip link set br9 type bridge stp_state 1; $B/mstpctl addbridge br9; sleep 0.3
brsum br9; echo "z0: $(prtsum br9 z0)"
kill $MP; wait $MP 2>/dev/null
echo "errors in log: $(grep -ci error $LOG)"; grep -i error $LOG | cut -c21- | sort | uniq -c | sort -rn | head -12
