# Appends Tier 1 list entries to the ZeroTrace JsonPatch files (UTF-16 LE + BOM, CRLF, tabs).
import json, sys, shutil, os
ROOT = r"C:/Games/inZOIModKit/inZOIModKit/Mods/ZeroTrace_B5204066/Content/JsonPatch"
BACKUP = os.path.join(os.environ["TEMP"], "zt_backup_tier1")
os.makedirs(BACKUP, exist_ok=True)

def crime(bag, score):
    return {"Method": "Append", "Query": "Crime[Id=Crime_Hacking].CriminalBehaviors",
            "Value": {"InteractionIds": [], "TalkInteractionBagIds": [bag], "VehicleAccidentIds": [],
                      "MobileMessageTags": [], "ScriptTriggerTags": [], "ConditionIds": [],
                      "ScoreAddMin": score, "ScoreAddMax": score}}

def lst(query, value):
    return {"Method": "Append", "Query": query, "Value": value}

SELF = "ObjectSelectionSet[Id=SelfCharacter].SelectionSets[StateGroupId=Normal].InteractionBagList"
ADD = {
    "Crime_patch.autosave.json": [crime("ZT_Talk_Blackmail", 30), crime("ZT_Talk_Cheating", 25),
                                  crime("ZT_Phone_TipOff", 20), crime("ZT_Phone_Grades", 25),
                                  crime("ZT_Phone_Court", 40), crime("ZT_Cam_Feed", 15)],
    "TalkSelection_patch.autosave.json": [lst("TalkSelection[Id=Conflict].InteractionBagList", "ZT_Talk_Blackmail"),
                                          lst("TalkSelection[Id=Conflict].InteractionBagList", "ZT_Talk_Cheating")],
    "ObjectSelectionSet_patch.autosave.json": [lst(SELF, b) for b in
        ("ZT_Phone_Contracts", "ZT_Phone_TipOff", "ZT_Phone_Grades", "ZT_Phone_Court")] + [
        lst("ObjectSelectionSet[Id=CCTV01].SelectionSets[StateGroupId=Normal].InteractionBagList", "ZT_Cam_Feed"),
        lst("ObjectSelectionSet[Id=CCTV01].SelectionSets[StateGroupId=CCTVOnOff].InteractionBagList", "ZT_Cam_Feed"),
        lst("ObjectSelectionSet[Id=JailCCTV01].SelectionSets[StateGroupId=Normal].InteractionBagList", "ZT_Cam_Feed")],
}

for name, entries in ADD.items():
    path = os.path.join(ROOT, name)
    raw = open(path, "rb").read()
    doc = json.loads(raw.decode("utf-16"))
    shutil.copy(path, os.path.join(BACKUP, name))
    have = {json.dumps(p, sort_keys=True) for p in doc["PatchList"]}
    added = 0
    for e in entries:
        if json.dumps(e, sort_keys=True) not in have:
            doc["PatchList"].append(e); added += 1
    text = json.dumps(doc, indent="\t", ensure_ascii=False).replace("\n", "\r\n")
    open(path, "wb").write(b"\xff\xfe" + text.encode("utf-16-le"))
    print(name, "added", added)
