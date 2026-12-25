"""Builds data/osm_city.json — a lightweight low-poly Arbesovo náměstí (Praha 5)
from an OpenStreetMap extract (tools/osm/arbes_area.osm.json, © OpenStreetMap
contributors, ODbL 1.0).

The playable house is slotted into the row on the south side of the square
(facing NNE, its courtyard pointing at SSPŠ). Everything is converted to game
coordinates (x right, z toward the street, metres) and OSM buildings that would
cut into the playable house are clipped away.

Needs Python with shapely:  python tools/gen_osm_city.py
"""
import json
import math
import os

from shapely.geometry import Polygon, LineString, box, Point
from shapely.ops import unary_union, polygonize

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "osm", "arbes_area.osm.json")
OUT = os.path.join(ROOT, "data", "osm_city.json")

LAT0, LON0 = 50.0762, 14.4050
# Facade line of the row south of the square: direction and offset fitted to OSM.
ANG = math.radians(-22.2)
U = (math.cos(ANG), math.sin(ANG))
N = (-U[1], U[0])
FRONT_N = -13.3      # facade line offset along N (metres)
ANCHOR_U = 14.0      # where along the row the playable house's facade centre sits
GAME_FRONT_Z = 46.8  # playable house street facade (game z)
GAME_MID_X = 13.0
RADIUS = 240.0       # keep features within this distance of the house


def metres(lat, lon):
    return ((lon - LON0) * 111320 * math.cos(math.radians(LAT0)), (lat - LAT0) * 110540)


A = (U[0] * ANCHOR_U + N[0] * FRONT_N, U[1] * ANCHOR_U + N[1] * FRONT_N)


# The game house is ~49 m deep, the real ones in the row ~20 m. Rather than
# carving the neighbours, stretch the map *behind* the facade line: depth
# behind the row grows smoothly by up to DEPTH_PUSH metres, so the inner block
# and SSPŠ move back behind the house and the square / street stay exact.
DEPTH_PUSH = 32.0
PUSH_FROM, PUSH_TO = -4.0, -40.0


def depth_map(b):
    if b >= PUSH_FROM:
        return b
    t = min(1.0, (PUSH_FROM - b) / (PUSH_FROM - PUSH_TO))
    s = t * t * (3.0 - 2.0 * t)
    return b - DEPTH_PUSH * s


def to_game(p):
    dx, dy = p[0] - A[0], p[1] - A[1]
    a = dx * U[0] + dy * U[1]
    b = dx * N[0] + dy * N[1]
    return (GAME_MID_X - a, GAME_FRONT_Z + depth_map(b))


def r2(v):
    return round(v, 2)


def main():
    d = json.load(open(SRC))
    nodes = {e["id"]: metres(e["lat"], e["lon"]) for e in d["elements"] if e["type"] == "node" and "lat" in e}
    centre = Point(GAME_MID_X, 22.0)

    # Playable house footprint (all floors), with a little air around it.
    rooms = []
    for f in ("floor0_ground", "floor_repeat", "floor4_top"):
        for r in json.load(open(os.path.join(ROOT, "data", f + ".json")))["rooms"]:
            rooms.append(box(r["x"], r["z"], r["x"] + r["width"], r["z"] + r["depth"]))
    house = unary_union(rooms).buffer(0.35, join_style=2)
    # The game house is deeper than the real one, so its open-air yard (spur +
    # west court, x 0..9.2, z -2.6..17) would look straight into SSPŠ's wall.
    # Keep a strip of inner block (vnitroblok) clear behind the yard fence so
    # the school stands across an open yard instead.
    # Keep the inner block (vnitroblok) open behind the yard: the yard opens
    # west (x < 0) and south (z < 0). Row neighbours are cut back to a rear
    # wall instead, and slivers left by the cut are dropped (they rendered as
    # paper-thin "2D" walls).
    keep_out = unary_union([house, box(-26.0, -42.0, 12.0, 19.0), box(-26.0, -42.0, 30.0, -2.6)])

    out = {"buildings": [], "roads": [], "green": [], "tram": [], "stops": [], "trees": [],
           "attribution": "Map data © OpenStreetMap contributors, ODbL 1.0"}

    def way_pts(e):
        return [to_game(nodes[n]) for n in e["nodes"] if n in nodes]

    for e in d["elements"]:
        if e["type"] != "way":
            continue
        t = e.get("tags", {})
        pts = way_pts(e)
        if len(pts) < 2:
            continue
        closed = e["nodes"][0] == e["nodes"][-1]
        if "building" in t and closed and len(pts) >= 4:
            poly = Polygon(pts).buffer(0)
            if poly.is_empty or poly.distance(centre) > RADIUS:
                continue
            levels = float(t.get("building:levels", "5").split(";")[0] or 5)
            if "height" in t:
                try:
                    h = float(t["height"])
                except ValueError:
                    h = levels * 4.0 + 1.0
            else:
                h = levels * 4.0 + 1.0
            kind = "school" if (t.get("amenity") == "school" or t.get("building") == "school") else (
                "civic" if t.get("building") in ("civic", "government", "office", "commercial", "retail") else "res")
            if t.get("building") in ("houseboat", "roof", "garage", "shed"):
                continue
            pieces = poly.difference(keep_out)
            geoms = getattr(pieces, "geoms", [pieces])
            for g in geoms:
                if g.geom_type != "Polygon" or g.area < 25.0:
                    continue
                if g.buffer(-2.0).is_empty:
                    continue  # thinner than 4 m: a cut sliver, not a building
                g = g.simplify(0.25)
                ring = list(g.exterior.coords)[:-1]
                if Polygon(ring).exterior.is_ccw:
                    ring.reverse()
                out["buildings"].append({
                    "p": [[r2(x), r2(z)] for x, z in ring],
                    "h": r2(max(h, 4.0)),
                    "levels": int(levels),
                    "kind": kind,
                    "name": t.get("name", ""),
                    "pitched": t.get("roof:shape", "") in ("gabled", "hipped") or (kind == "res" and levels <= 6),
                })
        elif "highway" in t:
            hw = t["highway"]
            width = {"secondary": 11.0, "tertiary": 9.0, "residential": 7.0, "service": 4.0,
                     "footway": 2.2, "path": 1.6, "steps": 2.0, "pedestrian": 4.0}.get(hw, 0.0)
            if width <= 0.0 or t.get("area") == "yes":
                continue
            line = LineString(pts)
            if line.distance(centre) > RADIUS:
                continue
            out["roads"].append({"p": [[r2(x), r2(z)] for x, z in pts], "w": width, "kind": hw,
                                 "tram_platform": t.get("railway") == "platform"})
        elif t.get("railway") == "tram":
            if LineString(pts).distance(centre) > RADIUS:
                continue
            out["tram"].append([[r2(x), r2(z)] for x, z in pts])
        elif closed and (t.get("landuse") in ("grass", "village_green") or t.get("leisure") in ("park", "garden")):
            poly = Polygon(pts).buffer(0)
            if poly.is_empty or poly.distance(centre) > RADIUS:
                continue
            poly = poly.difference(house)
            for g in getattr(poly, "geoms", [poly]):
                if g.geom_type == "Polygon" and g.area > 10:
                    ring = list(g.simplify(0.4).exterior.coords)[:-1]
                    if Polygon(ring).exterior.is_ccw:
                        ring.reverse()
                    out["green"].append([[r2(x), r2(z)] for x, z in ring])
    for e in d["elements"]:
        if e["type"] != "node":
            continue
        t = e.get("tags", {})
        if "lat" not in e:
            continue
        p = to_game(metres(e["lat"], e["lon"]))
        if Point(p).distance(centre) > RADIUS:
            continue
        if t.get("railway") == "tram_stop" or (t.get("highway") == "bus_stop" and "Arbes" in t.get("name", "")):
            out["stops"].append([r2(p[0]), r2(p[1]), t.get("name", ""),
                                 "tram" if t.get("railway") == "tram_stop" else "bus"])
        elif t.get("natural") == "tree":
            out["trees"].append([r2(p[0]), r2(p[1])])

    # Which walls face a street (shop fronts / doors in the ground floor)
    # versus the inner block (plain rear facades).
    street_lines = [LineString(r["p"]) for r in out["roads"] if r["w"] >= 6.0]
    street_u = unary_union(street_lines) if street_lines else None
    for b in out["buildings"]:
        ring = b["p"]
        n = len(ring)
        area = sum(ring[i][0] * ring[(i + 1) % n][1] - ring[(i + 1) % n][0] * ring[i][1] for i in range(n))
        flags = []
        for i in range(n):
            ax, az = ring[i]
            cx, cz = ring[(i + 1) % n]
            ex, ez = cx - ax, cz - az
            L = math.hypot(ex, ez) or 1.0
            nx, nz = (ez / L, -ex / L) if area > 0 else (-ez / L, ex / L)
            mx, mz = (ax + cx) / 2, (az + cz) / 2
            probe = LineString([(mx + nx * 0.5, mz + nz * 0.5), (mx + nx * 16.0, mz + nz * 16.0)])
            flags.append(1 if street_u is not None and probe.intersects(street_u) else 0)
        b["street"] = flags

    # Inner block (vnitroblok) around the yard: the city block face the house
    # sits in, pulled in from the street centrelines. The game lays snowy
    # ground over it at yard level. Plus a few sprite trees in the SSPŠ
    # school yard (the open part of the block inside the school's L).
    lines = [LineString(r["p"]) for r in out["roads"] if r["w"] >= 5.0]
    block = None
    for f in polygonize(unary_union(lines)):
        if f.contains(Point(-20.0, -20.0)):
            block = f.buffer(-7.0)
    out["block"] = []
    out["school_trees"] = []
    if block is not None and not block.is_empty:
        if block.geom_type != "Polygon":
            block = max(block.geoms, key=lambda g: g.area)
        block = block.simplify(0.5)
        bl = unary_union([Polygon(b["p"]) for b in out["buildings"]] + [house])
        school = [Polygon(b["p"]) for b in out["buildings"] if b["kind"] == "school"]
        school = max(school, key=lambda g: g.area) if school else None
        if school is not None:
            free = block.intersection(school.convex_hull.buffer(4.0)).difference(bl.buffer(4.5))
            free = free.difference(box(-6.0, -6.0, 30.0, 50.0))
            cands = []
            x0, z0, x1, z1 = free.bounds
            z = z0
            while z < z1:
                x = x0
                while x < x1:
                    pt = Point(x, z)
                    if free.contains(pt):
                        cands.append((bl.distance(pt), x, z))
                    x += 2.0
                z += 2.0
            cands.sort(reverse=True)
            picked = []
            for dist, x, z in cands:
                if all(math.hypot(x - px, z - pz) > 9.0 for px, pz in picked):
                    picked.append((x, z))
                if len(picked) >= 9:
                    break
            out["school_trees"] = [[r2(x), r2(z)] for x, z in picked
                                   if math.hypot(x + 15.0, z + 15.0) < 32.0]
            # Raised yard-level ground only over the school yard + the cleared
            # strip behind our yard, not out to the streets.
            yard = block.intersection(unary_union([school.convex_hull.buffer(2.0),
                                                   box(-30.0, -46.0, 32.0, 19.0)]))
            if yard.geom_type != "Polygon":
                yard = max(yard.geoms, key=lambda g: g.area)
            yard = yard.simplify(0.5)
            ring = list(yard.exterior.coords)[:-1]
            out["block"] = [[r2(x), r2(z)] for x, z in ring]
    print("block", len(out["block"]), "school_trees", out["school_trees"])

    # Walk for the loading screen: from the Arbesovo náměstí tram stop nearest
    # the row, along the sidewalk in front of the row, to the street door.
    tram_stops = [s for s in out["stops"] if s[2] == "Arbesovo náměstí" and s[3] == "tram"]
    door = (13.6, GAME_FRONT_Z + 1.2)
    start = min(tram_stops, key=lambda s: (s[0] - door[0]) ** 2 + (s[1] - door[1]) ** 2) if tram_stops else [door[0] + 70, door[1] + 4]
    walk_z = GAME_FRONT_Z + 3.0   # sidewalk ~3 m off the facade line
    # Step off the platform onto the Štefánikova sidewalk: just outside the
    # corner building of the row (so the walk never cuts through it).
    corner_x = max([Polygon(b["p"]).bounds[2] for b in out["buildings"]
                    if Polygon(b["p"]).intersects(box(door[0] + 20.0, start[1] - 2.0, start[0] - 0.5, walk_z - 1.0))]
                   or [start[0] - 6.0])
    sx = r2(min(start[0] - 1.5, corner_x + 2.6))
    out["walk"] = [[start[0], start[1]], [sx, start[1] + 2.5], [sx, walk_z - 1.0], [sx - 4.0, walk_z],
                   [door[0] + 24.0, walk_z], [door[0] + 6.0, walk_z], [door[0], door[1] + 0.4]]
    # Trees on Arbesovo náměstí: OSM's mapped trees plus a loose scatter over
    # the open (non-road, non-building) part of the square in front of the row.
    blds = unary_union([Polygon(b["p"]) for b in out["buildings"]] + [house])
    roads_u = unary_union([LineString(r["p"]).buffer(r["w"] * 0.5 + 1.2) for r in out["roads"] if r["w"] >= 5.0])
    free = box(-20.0, GAME_FRONT_Z + 6.0, 95.0, 125.0).difference(blds.buffer(3.5)).difference(roads_u)
    picked = [tuple(t) for t in out["trees"]]
    zz = GAME_FRONT_Z + 6.0
    while zz < 125.0:
        xx = -20.0 + (zz * 0.37) % 5.0
        while xx < 95.0:
            pt = Point(xx, zz)
            if free.contains(pt) and all(math.hypot(xx - px, zz - pz) > 10.0 for px, pz in picked):
                picked.append((xx, zz))
            xx += 5.0
        zz += 5.0
    out["square_trees"] = [[r2(x), r2(z)] for x, z in picked
                           if -25.0 < x < 100.0 and GAME_FRONT_Z + 5.0 < z < 130.0]
    print("square_trees", len(out["square_trees"]))
    out["house"] = {"x0": 0.0, "z0": 0.0, "x1": 26.0, "z1": GAME_FRONT_Z}
    json.dump(out, open(OUT, "w"), ensure_ascii=False, separators=(",", ":"))
    print("buildings", len(out["buildings"]), "roads", len(out["roads"]), "green", len(out["green"]),
          "tram", len(out["tram"]), "stops", out["stops"], "trees", len(out["trees"]))
    print("walk", out["walk"])


if __name__ == "__main__":
    main()
