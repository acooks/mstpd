# prints compact kernel MST view: vlan->msti per bridge, per-port msti states, per-port per-vlan states
import json, subprocess, sys
def j(*a): 
    o = subprocess.run(["bridge","-j"]+list(a), capture_output=True, text=True).stdout
    return json.loads(o or "[]")
ab = {"disabled":"dis","listening":"lis","learning":"lrn","forwarding":"FWD","blocking":"BLK"}
print("  vlan->msti:", "; ".join(f'{d["ifname"]}: ' + ",".join(f'{v["vlan"]}->{v.get("msti")}' for v in d["vlans"]) for d in j("vlan","global","show")))
print("  kernel mst:", "; ".join(f'{d["ifname"]} ' + ",".join(f'{m["msti"]}={ab[m["state"]]}' for m in d["mst"]) for d in sorted(j("mst","show"), key=lambda d:d["ifname"])))
print("  vlan state:", "; ".join(f'{d["ifname"]} ' + ",".join(f'{v["vlan"]}={ab.get(v.get("state"),"?")}' for v in d["vlans"]) for d in sorted(j("-d","vlan","show"), key=lambda d:d["ifname"]) if not d["ifname"].startswith("br")))
