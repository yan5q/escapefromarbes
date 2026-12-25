"""Builds docs/plan/index.html: a clickable plan of the house (every floor,
every room by its id) plus the surroundings (yard, vnitroblok, SSPŠ, square),
straight from data/*.json. Rerun after changing a floor JSON."""
import json
import math

D = "data/"
floors_src = {0: "floor0_ground.json", 1: "floor_repeat.json", 2: "floor_repeat.json",
              3: "floor_repeat.json", 4: "floor4_top.json"}
LABEL = {0: "Přízemí", 1: "1. patro", 2: "2. patro", 3: "3. patro", 4: "Půda (4)"}
# Story / gameplay tags per (floor, room).
TAGS = {
    (3, "room_1"): "Tvůj kancl (vánoční řetěz, gauč, ticket)",
    (2, "room_6b"): "Petr (sedí na gauči)",
    (2, "room_5"): "Patrik (leží na zemi)",
    (0, "entrance"): "Vstup z ulice (dveře na Arbesovo nám.)",
    (0, "thinkhome"): "Thinkhome (řezačka / šroubovák)",
    (0, "courtyard"): "Dvůr (kouření)",
    (0, "staircase_upper"): "Hlavní schodiště",
    (4, "staircase_upper"): "Konec schodiště, zapečetěné dveře",
}
KIND = {"generic_room": "room", "corridor": "corr", "courtyard_exterior": "yard",
        "kitchen": "wet", "bathroom": "wet", "stairs": "stair", "entrance_hall": "corr"}

floors = []
for f, src in floors_src.items():
    d = json.load(open(D + src))
    rooms = [{"id": r["id"], "x": r["x"], "z": r["z"], "w": r["width"], "d": r["depth"],
              "k": KIND.get(r.get("material_id", ""), "room"), "note": r.get("note", ""),
              "tag": TAGS.get((f, r["id"]), "")} for r in d["rooms"]]
    byid = {r["id"]: r for r in rooms}
    doors = []
    for dr in d.get("doors", []):
        a, b = dr["rooms"]
        if a not in byid or b not in byid:
            continue
        A, B = byid[a], byid[b]
        # Shared edge of two rectangles.
        ox0, ox1 = max(A["x"], B["x"]), min(A["x"] + A["w"], B["x"] + B["w"])
        oz0, oz1 = max(A["z"], B["z"]), min(A["z"] + A["d"], B["z"] + B["d"])
        fr = dr.get("along_frac", 0.5)
        if abs(ox1 - ox0) < 0.05 and oz1 > oz0:
            doors.append([ox0, oz0 + (oz1 - oz0) * fr, 0, dr.get("type", "door")])
        elif abs(oz1 - oz0) < 0.05 and ox1 > ox0:
            doors.append([ox0 + (ox1 - ox0) * fr, oz0, 1, dr.get("type", "door")])
    floors.append({"f": f, "name": LABEL[f], "rooms": rooms, "doors": doors})

city = json.load(open(D + "osm_city.json"))
BOX = (-110, -100, 130, 140)
def inside(p):
    return BOX[0] < p[0] < BOX[2] and BOX[1] < p[1] < BOX[3]
site = {
    "b": [{"p": b["p"], "s": 1 if b["kind"] == "school" else 0}
          for b in city["buildings"] if any(inside(p) for p in b["p"])],
    "r": [{"p": r["p"], "w": r["w"]} for r in city["roads"] if any(inside(p) for p in r["p"]) and r["w"] >= 4],
    "t": [t for t in city.get("square_trees", []) + city.get("school_trees", []) if inside(t)],
    "block": city.get("block", []),
    "walk": city.get("walk", []),
    "stop": [s[:2] for s in city["stops"] if s[3] == "tram" and inside(s)],
}

html = open("tools/plan_template.html", encoding="utf-8").read()
html = html.replace("/*DATA*/", "const FLOORS=" + json.dumps(floors, ensure_ascii=False)
                    + ";\nconst SITE=" + json.dumps(site, ensure_ascii=False) + ";")
open("docs/plan/index.html", "w", encoding="utf-8").write(html)
print("wrote docs/plan/index.html", len(html) // 1024, "KB")
