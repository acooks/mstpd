import socket, sys, struct
dev, n = sys.argv[1], int(sys.argv[2])
s = socket.socket(socket.AF_PACKET, socket.SOCK_RAW); s.bind((dev, 0))
src = open(f"/sys/class/net/{dev}/address").read().strip().replace(":","")
fr = b"\xff"*6 + bytes.fromhex(src) + b"\x88\xb5" + b"x"*46
for _ in range(n): s.send(fr)
