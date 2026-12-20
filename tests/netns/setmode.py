import socket, struct, sys
dev, mode = sys.argv[1], int(sys.argv[2])
def attr(t, data):
    n = 4 + len(data)
    return struct.pack("HH", n, t) + data + bytes((4 - n % 4) % 4)
NESTED, IFLA_LINKINFO, IFLA_INFO_KIND, IFLA_INFO_DATA, IFLA_BR_STP_MODE = 0x8000, 18, 1, 2, 50
info = attr(IFLA_INFO_KIND, b"bridge\0") + attr(IFLA_INFO_DATA | NESTED,
                                                attr(IFLA_BR_STP_MODE, struct.pack("I", mode)))
body = struct.pack("BxHiII", 0, 0, socket.if_nametoindex(dev), 0, 0) + attr(IFLA_LINKINFO | NESTED, info)
RTM_NEWLINK, NLM_F_REQUEST, NLM_F_ACK = 16, 1, 4
s = socket.socket(socket.AF_NETLINK, socket.SOCK_RAW, 0)
s.bind((0, 0))
s.send(struct.pack("IHHII", 16 + len(body), RTM_NEWLINK, NLM_F_REQUEST | NLM_F_ACK, 1, 0) + body)
err = struct.unpack("i", s.recv(4096)[16:20])[0]
sys.exit(f"IFLA_BR_STP_MODE: error {err}" if err else 0)
