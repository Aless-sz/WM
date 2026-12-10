"""Choose an installed-runtimes iPhone 14 Pro or explicitly labeled visual fallback."""
import json
import re
import subprocess
import sys

PREFERRED = [("iPhone 14 Pro", "target"),
             ("iPhone 15 Pro", "393x852 fallback"),
             ("iPhone 15", "393x852 fallback"),
             ("iPhone 16", "393x852 fallback")]


def choose(inventory, create, fresh_name=None):
    pattern = re.compile(r"\.iOS-(\d+(?:-\d+)*)$")
    runtimes = {r["identifier"]: r for r in inventory.get("runtimes", [])
                if r.get("isAvailable")}
    version = lambda ident: tuple(map(int, pattern.search(ident)[1].split("-")))
    devices = [(version(ident), row) for ident, rows in inventory["devices"].items()
               if pattern.search(ident)
               for row in rows if row.get("isAvailable") and row.get("state") == "Shutdown"
               and row.get("name", "").startswith("iPhone")]
    types = {r["name"]: r["identifier"] for r in inventory.get("devicetypes", [])}
    for name, role in ([(fresh_name, "fresh activation probe")] if fresh_name else PREFERRED):
        for v, row in sorted(devices, key=lambda entry: entry[0], reverse=True):
            if row["name"] == name and not fresh_name:
                return row["udid"], False, name, v, role
        kind = types.get(name)
        if kind:
            for ident in sorted(filter(pattern.search, runtimes), key=version, reverse=True):
                supported = runtimes[ident].get("supportedDeviceTypes") or []
                if supported and not any(s.get("identifier") == kind for s in supported):
                    continue
                if udid := create(name, kind, ident):
                    return udid, True, name, version(ident), role
    if fresh_name:
        raise SystemExit(f"No clean simulator could be created for {fresh_name}")
    if devices:
        v, row = max(devices, key=lambda e: (e[0], e[1]["name"]))
        return row["udid"], False, row["name"], v, "different geometry"
    raise SystemExit("No available iPhone simulator")


def create(name, kind, runtime):
    command = ["xcrun", "simctl", "create", "WM Visual " + name, kind, runtime]
    try:
        result = subprocess.run(command, capture_output=True, text=True, check=False, timeout=20)
    except subprocess.TimeoutExpired:
        print(f"Could not create {name} within 20s", file=sys.stderr)
        return None
    udid = result.stdout.strip()
    if result.returncode == 0 and re.fullmatch(r"[A-Fa-f0-9-]{36}", udid):
        return udid
    print(f"Could not create {name} with {runtime}: {result.stderr.strip()}", file=sys.stderr)
    return None


if __name__ == "__main__":
    with open(sys.argv[1]) as handle:
        udid, ephemeral, name, version, role = choose(json.load(handle), create, sys.argv[2] if len(sys.argv) > 2 else None)
    print(f"WM SIMULATOR: {name} / iOS {'.'.join(map(str, version))} ({role})", file=sys.stderr)
    print(f"{udid}\t{int(ephemeral)}")
