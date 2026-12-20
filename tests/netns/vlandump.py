import socket, struct, sys
RTM_GETVLAN=114; F=1|0x100|0x200
s=socket.socket(socket.AF_NETLINK, socket.SOCK_RAW, 0); s.bind((0,0))
for name,body in (("rtgenmsg(1B)", struct.pack("B",7)+b"\0\0\0"), ("br_vlan_msg(8B)", struct.pack("BBHI",7,0,0,0))):
    ln = 16+ (1 if name.startswith("rtgen") else 8)
    s.send(struct.pack("IHHII", ln, RTM_GETVLAN, F, 1, 0)+body)
    n=0
    while True:
        d=s.recv(65536); off=0; done=False
        while off < len(d):
            l,t=struct.unpack_from("IH",d,off)
            if t in (2,3):
                print(name, "type", "ERROR" if t==2 else "DONE", "errno", struct.unpack_from("i",d,off+16)[0], "after", n, "msgs"); done=True; break
            n+=1; off+=(l+3)&~3
        if done: break
