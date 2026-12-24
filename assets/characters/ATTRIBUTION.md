# Character assets

## Bodies (Petr, Patrik, Mr. T)

Bodies + skeleton + animations are from **Ultimate Modular Men Pack** by Quaternius
https://quaternius.com/packs/ultimatemodularcharacters.html

- License: **CC0 1.0** (public domain), see `models/QUATERNIUS_LICENSE.txt`
- `models/casual.glb`: Casual Character, used for Petr
- `models/suit.glb`: Business Man, used for Patrik and Mr. T
- `models/punk.glb`: Punk, currently unused

## Heads (PS1 / SA style)

`scripts/character_look.gd` recolours the body, hides the Quaternius head and
attaches a low-poly head (plus hair or cap) to the `Head` bone at runtime.

- Face textures: `looks/<id>_head.png`, baked by `tools/make_head_textures.py`
  from the reference photos in `photos/` (ignored by Godot, so they are not shipped)
- Mr. T's face is painted procedurally in the same script (he has no photo)
- To change a face, edit the landmarks (eye and chin pixels) in the script and rerun it
- Dev preview: `godot --path . --script tools/render_characters.gd -- <out_dir> [full|close] [yaw] [poses]`
