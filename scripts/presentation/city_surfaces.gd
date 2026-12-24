class_name CitySurfaces
extends RefCounted
## Dresses the flat-coloured streets and facades with painted tiles. Colours come
## from the model's own materials, so the palette stays in the level art.

const FOLDER := "res://assets/levels/jewelry_district/surfaces/"
const SURFACE_SHADER := preload(FOLDER + "city_surface.gdshader")
const GRIME := preload(FOLDER + "grime.png")
const ASPHALT := {"tile": preload(FOLDER + "asphalt.png"), "size": 12.0, "mean": 0.80, "grime": 0.16}
const ROOF := {"tile": preload(FOLDER + "asphalt.png"), "size": 5.0, "mean": 0.80, "grime": 0.24}
# The sidewalk models have a seam every 5.4 m; four slabs fit between two seams.
const PAVING := {"tile": preload(FOLDER + "paving.png"), "size": 5.4, "mean": 0.859, "grime": 0.12, "offset": Vector2(-1.8, 0.0)}
const BRICK := {"tile": preload(FOLDER + "brick.png"), "size": 3.2, "mean": 0.688, "grime": 0.14, "splash": 1.3}
const PAINTED_BRICK := {"tile": preload(FOLDER + "brick.png"), "size": 3.2, "mean": 0.688, "grime": 0.14, "splash": 1.3, "strength": 0.55}
const PLASTER := {"tile": preload(FOLDER + "plaster.png"), "size": 5.0, "mean": 0.884, "grime": 0.13, "splash": 1.3}
const STONE := {"tile": preload(FOLDER + "plaster.png"), "size": 3.0, "mean": 0.884, "grime": 0.08}

## Model material names, without Blender's ".001" duplicates.
const STYLES := {
	"Street | weathered asphalt": ASPHALT,
	"Street | slate gutter": ASPHALT,
	"Street | concrete": PAVING,
	"Street | limestone curb": STONE,
	"Roof | tar and gravel": ROOF,
	"Facade | russet": BRICK,
	"Facade | dried clay": BRICK,
	"Facade | dusty umber": BRICK,
	"Facade | slate blue": PAINTED_BRICK,
	"Facade | blue-grey": PAINTED_BRICK,
	"Facade | cream": PLASTER,
	"Facade | sage": PLASTER,
	"Facade | dusty rose": PLASTER,
	"Masonry | limestone": STONE,
	"Auirel | oatmeal limestone": STONE,
}

static var _dressed: Dictionary[Material, ShaderMaterial] = {}


## Returns the number of surfaces that received a painted tile.
static func dress(architecture: Node) -> int:
	var count := 0
	for part: MeshInstance3D in architecture.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for index: int in part.mesh.get_surface_count():
			var flat := part.mesh.surface_get_material(index) as StandardMaterial3D
			if flat == null or part.get_surface_override_material(index) != null:
				continue
			var style: Dictionary = STYLES.get(flat.resource_name.get_slice(".", 0), {})
			if style.is_empty():
				continue
			if not _dressed.has(flat):
				_dressed[flat] = _paint(flat, style)
			part.set_surface_override_material(index, _dressed[flat])
			count += 1
	return count


static func _paint(flat: StandardMaterial3D, style: Dictionary) -> ShaderMaterial:
	var painted := ShaderMaterial.new()
	painted.shader = SURFACE_SHADER
	painted.resource_name = flat.resource_name
	painted.set_shader_parameter("tint", flat.albedo_color)
	painted.set_shader_parameter("roughness_base", flat.roughness)
	painted.set_shader_parameter("surface", style.tile)
	painted.set_shader_parameter("grime", GRIME)
	painted.set_shader_parameter("tile_size", style.size)
	painted.set_shader_parameter("surface_mean", style.mean)
	painted.set_shader_parameter("grime_strength", style.grime)
	painted.set_shader_parameter("splash_height", style.get("splash", 0.0))
	painted.set_shader_parameter("tile_offset", style.get("offset", Vector2.ZERO))
	painted.set_shader_parameter("strength", style.get("strength", 1.0))
	return painted
