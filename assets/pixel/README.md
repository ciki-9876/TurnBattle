# Pixel art assets

The game uses the transparent 128 × 128 PNG sprites here at nearest-neighbor scale. Blender creates the restrained, hard-edged shapes from integer pixel coordinates; Aseprite `.aseprite` files are editable one-layer source copies. The shared 12-color palette is in `hangar-palette.gpl`.

Regenerate the Blender base sprites with:

```text
blender --background --factory-startup --python tools/render_pixel_art.py -- assets/pixel
```

Sprite inventory: one player chassis and four enemy silhouettes (scout, armored, interceptor, flagship). Color changes are kept in large readable plates; cyan hardpoints share one color on the player aircraft.
