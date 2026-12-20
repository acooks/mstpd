kill $MP; wait $MP 2>/dev/null
echo "== mstpd killed"; python3 -I $S/kst.py
LOG=$LOG.2; startd; addbr; cfg; sleep 6
echo "== mstpd restarted + reconfigured"; st
