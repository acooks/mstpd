import sys, time
# sample.py DURATION PORTS... : print "t state..." whenever states change, t relative to start
dur=float(sys.argv[1]); ports=sys.argv[2:]
t0=time.monotonic(); last=None
while True:
    t=time.monotonic()-t0
    if t>dur: break
    st=[]
    for p in ports:
        try: st.append(open(f"/sys/class/net/{p}/brport/state").read().strip())
        except Exception: st.append('-')
    if st!=last:
        print(f"{t:6.3f} "+" ".join(f"{p}={s}" for p,s in zip(ports,st)), flush=True); last=st
    time.sleep(0.01)
