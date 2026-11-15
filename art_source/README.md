# art_source

Editable source files for the game's art, mainly Pixelorama projects (`.pxo`).
Open them in [Pixelorama](https://pixelorama.org) v1.2 or newer.

**Godot never loads these.** The game uses the exported PNGs that live next to
the scenes that use them. The `.gdignore` file here tells Godot to skip this
folder, so it isn't imported and isn't included in exported builds.

The folders here mirror the game folders that use the art:

| Source | Exported PNGs it feeds | Used by |
|---|---|---|
| `backdrop/backdrop.pxo` | `backdrop/textures/*.png` | `backdrop/backdrop.tscn` |
| `ui/wave_banner.pxo` | `ui/wave_banner/textures/*.png` | `ui/wave_banner/wave_hud.tscn` |
| `maps/map01_sky_grove.pxo` | `maps/map01_sky_grove/textures/*.png` | `maps/map01_sky_grove/map01_sky_grove.tscn` |
| `ui/hearts.pxo` | `ui/hearts/textures/*.png` | `ui/hearts/heart_hud.tscn` |
| `ui/cursor.pxo` | `ui/cursor/textures/*.png` | `ui/cursor/game_cursor.tscn` |

## Editing art

1. Open the `.pxo` from this folder in Pixelorama and edit it.
2. Save the `.pxo` (Ctrl+S) so the next person gets your layers.
3. Export the layer you changed as a PNG and save it over the matching file in
   the game folder (see the table). Layer names match the PNGs, e.g.
   *Far clouds* -> `far_clouds.png`, *Top banner (banner_top)* -> `banner_top.png`.
   - **Backdrop:** every layer uses the full 320x288 canvas, so export it uncropped.
   - **Wave banner:** layers sit in place on the assembled banner, so crop the
     export to just that piece. Layers marked "reference" or "Labels in Godot"
     are not exported; the text is drawn by Godot.
   - **Maps:** every layer uses the full canvas, so export it uncropped.
     Collision and bouncer positions live in the map scene, so if you move a
     platform in the art, move its collision in Godot too.
4. Godot re-imports the PNG on its own when you switch back to the editor.
5. Commit both the `.pxo` and the PNG together.

## Adding new art

Put the `.pxo` in the folder matching where its PNGs will go (e.g. art for
`res://enemies/slime/` goes in `art_source/enemies/slime.pxo`), and add a row
to the table above.
