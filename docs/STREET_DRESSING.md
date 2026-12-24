# Street dressing

`StreetDressing` (`scripts/presentation/street_dressing.gd`) adds shop fronts,
posters, graffiti, and clutter to Auirel's streets. It is built when the level
loads; the architecture model is unchanged.

Everything is placed from the tables at the top of the script. A row names a
wall, a position along it in world metres, and a height or a distance from the
wall:

| Table | Contents |
| --- | --- |
| `SHOPS` | Sign, striped awnings, and a painted door where the model has none |
| `POSTERS`, `GRAFFITI` | Cells of `street_art.png`, flat on the wall |
| `SOLID_PROPS` | Hydrants, mailboxes, vending machines, bins; these have collision |
| `LOOSE_PROPS` | Bags, boxes, litter; no collision |

Shops are fronts only: their doors do not open. Residents walk around solid
props because their walking grid is built from collision when the level starts.
Keep solid props at least 0.95 m from a resident's stop.

`PaintedMesh` merges coloured primitives, so each shop front, all loose clutter,
and all solid props are one mesh each. Sign lettering is a separate mesh.

The poster and graffiti atlas is original work, drawn by a script. It needs a
window. Import the result with mipmaps and VRAM compression enabled:

```sh
godot --path . --script res://scripts/tools/bake_street_art.gd
```

The test checks that art lies on bare wall and that props stand clear:

```sh
godot --headless --path . --script res://tests/street_dressing_smoke.gd
```
