import json, re, sys

CLI = r"C:\Games\inZOIModKit\inZOIModKit\Data\Tools\mcp\modkit\cli_catalog.json"
data = json.load(open(CLI, encoding="utf-8-sig"))


def commands(node):
    if isinstance(node, dict):
        if "id" in node and ("params" in node or "description" in node):
            yield node
            return
        for value in node.values():
            yield from commands(value)
    elif isinstance(node, list):
        for value in node:
            yield from commands(value)


cmds = {c["id"]: c for c in commands(data)}
pattern = re.compile(sys.argv[1], re.I)
print(f"total {len(cmds)}")
for cid in sorted(cmds):
    if pattern.search(cid):
        c = cmds[cid]
        params = ",".join(p["name"] + ("?" if p.get("optional") else "") for p in c.get("params", []))
        desc = " ".join(str(c.get("description", "")).split())[:110]
        print(f"{cid}({params}) [{c.get('scope', '')}] {desc}")
