# Network-namespace tests for mstpd

These scripts test mstpd against real Linux kernel bridges, as an unprivileged
user, in throwaway namespaces. They were written with Claude (Claude Code) while
reviewing the open mstpd pull requests in December 2026. Each one reproduces a
bug, or checks a fix, described below.

## Running

    tests/netns/run.sh tests/netns/<script> <BINDIR> <LOG> [args]

- `BINDIR` is a directory holding the `mstpd` and `mstpctl` to test.
- `LOG` is where mstpd's log goes.
- `run.sh` uses `unshare -rnm --pid --fork` and remounts `/sys`. That needs
  unprivileged user namespaces, which most distributions enable.
- Bridges are put into user-space STP mode (`IFLA_BR_STP_MODE` = user) by
  `setmode.py`, because iproute2 has no option for it. The kernel then hands
  STP to mstpd even outside the initial namespace.
- mstpd runs in the foreground (`-d`), so each namespace gets its own daemon
  and control socket.

Requirements: Linux 6.x or later (tested on 7.3), iproute2, python3, and
`tc` with netem for the failure tests. `mst.sh` needs kernel bridge MST
support (5.18+). `bpdu-filter.sh` needs tcpdump. The ubus scripts need
libubox, ubus and ubusd.

Kernel port states in the output: 0 disabled, 1 listening, 2 learning,
3 forwarding, 4 blocking.

## Scripts

### General regression tests

| Script | What it does | Expected on a good build |
|---|---|---|
| `startup.sh` | One bridge whose 4 ports exist before mstpd starts | All 4 ports listed and forwarding, 0 errors |
| `loop.sh` | Two bridges joined by two links; carrier loss and restore | One port blocking (b1) before and after, 0 errors |
| `square.sh N` | RSTP ring of 4 bridges; N silent failures (netem 100% loss) on one link, then restore | Port CD blocking after each restore. All ports forward *during* the silence, which is normal RSTP |

### Bugs on master since af06ff4 ("replace libnetlink with libmnl"), fixed by PR #203

| Bug | Shown by | Master | With #203 |
|---|---|---|---|
| `mnl_talk()` receives replies into 1 byte | any script: log has "mnl_socket_recvfrom failed: No space left on device" on every state change | errors | 0 errors |
| `link_cb()` returns 0 (`MNL_CB_STOP`), so the startup dump stops after the first port | `startup.sh` | only p0 is managed; "Couldn't find port with index N" for the rest | all 4 ports |

### Issues

| Issue | Script | Result |
|---|---|---|
| #62 clearing BPDU guard | `bpdu-guard.sh` | BPDU guard sets the guarded interface administratively down. `ip link set <port> up` clears the error and the port forwards again; bouncing the peer's link does not |
| #120 bundled ifquery | `../utils/test_ifquery.sh` on branch `fix-ifquery-source` | With a `source` line, master's emulator reports every interface as unknown unless every sourced file defines it |

### Pull-request findings

| PR | Script | Result |
|---|---|---|
| #202 credentials echo | `startup.sh` run with `unshare -rnm` but *without* `--pid` | Without #202: every mstpctl call times out ("Couldn't send response: Operation not permitted"). With it: works |
| #198 IFLA_INFO_KIND | `bridge-updown.sh` | As submitted: mstpd segfaults when a tun device is created, and never sees the bridge go up or down. With `tb_info[IFLA_INFO_KIND]` in place of `tb[...]`: same as master |
| #198 | `bridge-detect.sh`, `bridge-vrf.sh` | Portless bridge, bridge in a VRF, bridge deletion: same as master on kernel 7.3 |
| #144 timerfd auto-edge | `race-autoedge.sh 20 2700` (new link whose BPDUs arrive 2.7 s late) | Without #144: temporary loops in 3–15 of 20 trials, varying run to run. With #144: 0 of 20 |
| #144 | `spin-linkdown.sh` | With #144: mstpd at 100% CPU while any port is link-down (also with an admin-edge port, or the bridge down), and mstpctl takes ~2 s. Without: ~0% |
| #144 | `conv.sh N` | With #144: initial convergence ~4 s (master 0.15 s), restore 0.5–2.5 s (master ~0) |
| #150 kernel MST | `mst.sh ORDER` with ORDER `mapfirst`, `vlanfirst`, `late`, `nomst`, `poke-mapfirst`, `poke-vlanfirst`; `EXTRA=mst-restart.inc` or `EXTRA=mst-back0.inc` | Works in the `poke-*` orders. `late` and restart: MSTI VLANs stay disabled, no traffic. `vlanfirst`: kernel gets MSTI 256/512 (byte order) |
| #150 | `vlandump.py` | RTM_GETVLAN dump with a 1-byte rtgenmsg header gets -EINVAL; with a `br_vlan_msg` header it works |
| #174 enableBPDUrx/tx | `bpdu-filter.sh` | `setportenablebpdurx no` also stops transmission (0 BPDUs out). ifupdown's `setenablebpdurx` is "Unknown command" |
| #201 config file | `config-func.sh` and `config-after.sh` with `config/functional.json` | Settings applied to bridges and ports created before and after mstpd starts; reload/reapply work |
| #201 | `config/unknown_key.json`, `msti100.json`, `trailing.json`, `vid_lenient.json` (load with `mstpd -c`) | Misspelled keys silently ignored; MSTI 100 rejected; trailing garbage and `" 5"`/`"+7"` VIDs accepted |
| #112 platform module | `msti-ping.sh` | With #112: ping on the MSTI VLAN 0/3 (CIST port block also blocks the MSTI). Without: 3/3 |
| #151 per-port sockets | `vlan-upper.sh` | The PR's bug (BPDUs reported on the VLAN upper) does not reproduce on 7.3 with veth; master blocks the loop |
| #178 ubus | `ubus.sh`, `ubus-lo.sh`, `ubus-restart.sh` | `add_bridge` never enables STP (loop stays); `add_bridge lo` aborts mstpd; killing ubusd sends mstpd to 100% CPU |

## Helpers

- `setmode.py BRIDGE MODE`: sets `IFLA_BR_STP_MODE` (1 = user) over rtnetlink.
- `sample.py SECONDS PORTS...`: prints port states every 10 ms when they change.
- `kst.py`: prints the kernel's MST view (VLAN→MSTI, per-MSTI port states).
- `send.py DEV N`: sends N broadcast frames from DEV.
