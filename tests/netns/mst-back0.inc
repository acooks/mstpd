for br in br0 br1; do $B/mstpctl setfid2mstid $br 0:1 0:2; done; sleep 3
echo "== FIDs 1,2 moved back to CIST (setfid2mstid 0:1 0:2)"; st
