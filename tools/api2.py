import json, re, sys

API = r"C:\Games\inZOIModKit\inZOIModKit\Content\Data\Lua\BlueLuaKit\cpp_export.json"
data = json.load(open(API, encoding="utf-8-sig"))
types = data["exports"]["types"]
calls = data["luaCalls"]

# usage: api2.py <type regex> <member regex>  (only B2/B1 simulation members that Lua can call)
type_re, member_re = re.compile(sys.argv[1]), re.compile(sys.argv[2], re.I)
found = {}
for call in calls:
    owner, name = call.get("ownerType", ""), call.get("funcName", "")
    if type_re.search(owner) and member_re.search(name):
        found.setdefault(owner, set()).add(name + "()")
for owner, info in types.items():
    if not type_re.search(owner):
        continue
    for key, value in info.items():
        if isinstance(value, list):
            for item in value:
                name = item if isinstance(item, str) else (item.get("luaName") or item.get("name") or item.get("funcName") or "")
                if name and member_re.search(name):
                    found.setdefault(owner, set()).add(name)
for owner in sorted(found):
    print(f"{owner}: {', '.join(sorted(found[owner])[:25])}")
print(f"-- {len(found)} types")
