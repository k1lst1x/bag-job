# City surfaces

Auirel's street models have flat colours and no UVs. When the level loads,
`CitySurfaces.dress()` (`scripts/presentation/city_surfaces.gd`) gives roads,
sidewalks, roofs, and facades a painted tile projected from world space. Each
tile multiplies the model's own colour, so the palette is still edited in the
Blender source. Glass, metal, trim, road paint, and the shop interior stay flat.

| Tile | Used on | Size |
| --- | --- | --- |
| `asphalt.png` | Roads and gutters; roofs at a smaller scale | 12 m |
| `paving.png` | Sidewalks | 5.4 m, aligned with the modelled seams |
| `brick.png` | Russet, clay, and umber houses; softer on blue ones | 3.2 m |
| `plaster.png` | Cream, sage, and rose houses; limestone and curbs | 3–5 m |
| `grime.png` | Broad stains over everything above | 23 m |

`city_surface.gdshader` also darkens the bottom metre or so of house walls.
To give another material a tile, add its Blender name to `STYLES`.

The tiles are original work, painted by a script that needs Python and numpy:

```sh
python assets/levels/jewelry_district/surfaces/build_surfaces.py
```

If a tile's overall brightness changes, update its `mean` in `CitySurfaces`.
This is the average of the tile in linear light and keeps the palette stable.
Import tiles with mipmaps and VRAM compression enabled.

```sh
godot --headless --path . --script res://tests/city_surfaces_smoke.gd
```
