# Character assets

## Bodies (Petr, Patrik, Mr. T)

Bodies + skeleton + animations are from **Ultimate Modular Men Pack** by Quaternius
https://quaternius.com/packs/ultimatemodularcharacters.html

- License: **CC0 1.0** (public domain), see `models/QUATERNIUS_LICENSE.txt`
- `models/casual.glb`: Casual Character, used for Petr
- `models/suit.glb`: Business Man, used for Patrik and Mr. T
- `models/punk.glb`: Punk, currently unused

## Heads (PS1 / SA style)

`scripts/character_look.gd` keeps the Quaternius skeleton and animations and swaps
the meshes at runtime for a clothed body and a low-poly head (plus hair or cap).

- **Bodies and head: "Characters PSX" by Elbolilloduro**
  https://elbolilloduro.itch.io/characters-psx
  Free to use in commercial and non-commercial projects, no attribution required, but
  **the models must not be re-uploaded, even modified**. So `looks/*_pack.*` is in
  `.gitignore`: never commit it. It may ship inside the built game.
- To make them: unpack `Characters_psx_1.2.zip`, copy `Character_Male_37/40/43/45/54`
  (`.fbx` from `Models/Rig/Male`, `.png` from `Textures`) into a scratch copy of the
  project as `m/`, import, run `tools/make_bodies.gd`, then `tools/make_body_textures.py`,
  and copy the `looks/*_pack.*` files back.
- Without them the game uses our own bodies: `scripts/psx_body.gd` with
  `looks/<id>_body.png` (dumped by `tools/dump_bodies.gd`, painted by the same script)
- Face textures: `looks/<id>_head.png`, baked by `tools/make_head_textures.py`
  from the reference photos in `photos/` (ignored by Godot, so they are not shipped)
- Mr. T's face is painted procedurally in the same script (an invented face, no photo)
- To change a face, edit the landmarks (eye and chin pixels) in the script and rerun it
- Dev preview: `godot --path . --script tools/render_characters.gd -- <out_dir> [full|close] [yaw] [poses]`
