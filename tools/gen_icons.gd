extends SceneTree

## Dev tool: draws the 16x16 pixel item icons (scaled x4 to 64x64) for items
## that have no painted art yet.   godot --headless --path . --script tools/gen_icons.gd

const ICONS := {
	"clip": {
		"rows": [
			"................",
			"...........XX...",
			"..........XSSX..",
			".........XSXXSX.",
			"........XSXSXSX.",
			".......XSXSXSX..",
			"......XSXSXSX...",
			".....XSXSXSX....",
			".....XSXXSX.....",
			".....XSSSX......",
			"....XSXXX.......",
			"...XSX..........",
			"..XSX...........",
			".XSX............",
			".XX.............",
			"................",
		],
		"pal": {"X": Color(0.07, 0.07, 0.08), "S": Color(0.78, 0.8, 0.84)},
	},
	"switch": {
		"rows": [
			"................",
			"................",
			"................",
			"...XXXXXXXXXXX..",
			"..XTTTTTTTTTTX..",
			".XTTTTTTTTTTBX..",
			"XXXXXXXXXXXXBX..",
			"XGBGBGBGBGBXBX..",
			"XBBBBBBBBBBXBX..",
			"XKBKBKBKBKBXBX..",
			"XKBKBKBKBKBXX...",
			"XBBBBBBBBBBX....",
			"XXXXXXXXXXXX....",
			"................",
			"................",
			"................",
		],
		"pal": {"X": Color(0.06, 0.06, 0.07), "T": Color(0.42, 0.5, 0.62), "B": Color(0.24, 0.3, 0.4),
			"G": Color(0.3, 0.95, 0.45), "K": Color(0.09, 0.09, 0.1)},
	},
	"energy": {
		"rows": [
			"................",
			"......XXXX......",
			".....XSSSSX.....",
			".....XGGGGX.....",
			".....XGGGWX.....",
			".....XGGWGX.....",
			".....XGWWGX.....",
			".....XWWGGX.....",
			".....XGWWGX.....",
			".....XGWGGX.....",
			".....XWGGGX.....",
			".....XGGGGX.....",
			".....XKKKKX.....",
			".....XSSSSX.....",
			"......XXXX......",
			"................",
		],
		"pal": {"X": Color(0.06, 0.07, 0.06), "S": Color(0.72, 0.74, 0.76), "G": Color(0.22, 0.62, 0.28),
			"W": Color(0.96, 0.92, 0.45), "K": Color(0.12, 0.3, 0.15)},
	},
	"vacuum": {
		"rows": [
			"................",
			"..........XXX...",
			".........XHHHX..",
			"........XH...XX.",
			".......XH.....X.",
			"......XH......X.",
			"..XXXXH.......X.",
			".XBBBBX.......X.",
			"XBBLLBBX......X.",
			"XBLBBBBX......X.",
			"XBBBBBBX.....XNX",
			"XBBBBBBX....XNNX",
			".XBBBBX......XX.",
			"..XKXKX.........",
			"................",
			"................",
		],
		"pal": {"X": Color(0.06, 0.06, 0.07), "B": Color(0.95, 0.76, 0.1), "L": Color(1.0, 0.93, 0.6),
			"H": Color(0.25, 0.25, 0.27), "N": Color(0.45, 0.46, 0.5), "K": Color(0.12, 0.12, 0.12)},
	},
}


func _init() -> void:
	for id in ICONS:
		var d: Dictionary = ICONS[id]
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rows: Array = d["rows"]
		for y in rows.size():
			var row: String = rows[y]
			for x in mini(row.length(), 16):
				var ch := row[x]
				if d["pal"].has(ch):
					img.set_pixel(x, y, d["pal"][ch])
		img.resize(64, 64, Image.INTERPOLATE_NEAREST)
		var path := "res://assets/ui/inventory/item_%s.png" % id
		img.save_png(ProjectSettings.globalize_path(path))
		print("wrote ", path)
	quit()
