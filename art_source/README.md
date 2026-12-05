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
| `ui/title.pxo` | `ui/title/textures/logo.png` | `ui/title/title_screen.tscn` |
| `ui/victory.pxo` | `ui/victory/textures/*.png` | `ui/victory/victory.tscn` (victory ceremony) |
| `ui/kit/buttons.pxo` | `ui/kit/textures/button*.png` | every menu button (through `ui/kit/button*.tres`) |
| `ui/kit/panel.pxo` | `ui/kit/textures/panel.png` | title screen controls box (through `ui/kit/panel.tres`) |
| `ui/kit/pause_button.pxo` | `ui/kit/textures/pause_button*.png` | `ui/pause/pause_menu.tscn` |
| `ui/kit/slider.pxo` | `ui/kit/textures/slider_*.png` | volume sliders in `ui/pause/pause_menu.tscn` |
| `ui/kit/boss_bar.pxo` | `ui/kit/textures/boss_bar_*.png` | `ui/boss_bar/boss_bar.gd` |
| `ui/font/pixel_font.pxo` | `ui/font/pixel_font.png` | `ui/font/pixel_font.fnt` (all menu text) |
| `ui/wave_banner/wave_font.pxo` | `ui/wave_banner/font/wave_font.png` | `ui/wave_banner/font/wave_font.fnt` (wave counter, damage numbers) |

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
   - **UI kit (buttons, panel, pause button, slider, boss bar):** each piece is
     drawn at real size, one layer per PNG at the top-left of the canvas. Hide the
     other layers and crop the export to the piece's own size. Godot draws them 3x
     and stretches the middle of buttons, panels and bars, so keep the edges (4px
     on buttons and panels, 3px on the bar ends and slider) as they are and keep the
     middle plain enough to stretch.
   - **Boss bar:** the three layers stack into the finished bar; the fill and the
     yellow chunk sit inside the frame and are transparent where it is.
   - **Victory:** layers sit at the top-left of the canvas; crop each export to
     its own size. The light shaft's soft edges are dithered alpha, so keep it
     to a few alpha steps.
   - **Fonts:** only change the glyphs inside their cells. Where each letter sits
     is stored in the matching `.fnt` file, so moving or resizing glyphs breaks the text.
4. Godot re-imports the PNG on its own when you switch back to the editor.
5. Commit both the `.pxo` and the PNG together.

## Adding new art

Put the `.pxo` in the folder matching where its PNGs will go (e.g. art for
`res://enemies/slime/` goes in `art_source/enemies/slime.pxo`), and add a row
to the table above.
