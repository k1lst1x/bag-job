extends SceneTree
## Painted city tiles on the Auirel street models.
## Run with --headless --script res://tests/city_surfaces_smoke.gd

const MODELS := [
	"res://assets/levels/jewelry_district/auirel_architecture.glb",
	"res://assets/levels/jewelry_district/auirel_outer_blocks.glb",
]

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, label: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		_failures += 1


func _run() -> void:
	var used := {}
	for path: String in MODELS:
		var city := (load(path) as PackedScene).instantiate() as Node3D
		root.add_child(city)
		var dressed := CitySurfaces.dress(city)
		_check(dressed > 0, "%s receives painted tiles (%d surfaces)" % [path.get_file(), dressed])
		_check(CitySurfaces.dress(city) == 0, "Dressing %s twice changes nothing" % path.get_file())
		var palette_kept := true
		for part: MeshInstance3D in city.find_children("*", "MeshInstance3D", true, false):
			for index: int in part.mesh.get_surface_count():
				var flat := part.mesh.surface_get_material(index) as StandardMaterial3D
				var painted := part.get_surface_override_material(index) as ShaderMaterial
				if painted != null:
					used[flat.resource_name.get_slice(".", 0)] = true
					palette_kept = palette_kept and painted.get_shader_parameter("tint") == flat.albedo_color
		_check(palette_kept, "%s keeps its palette" % path.get_file())
		city.free()
	for label: String in CitySurfaces.STYLES:
		_check(used.has(label), "'%s' exists in the street models" % label)
	for style: Dictionary in [CitySurfaces.ASPHALT, CitySurfaces.PAVING, CitySurfaces.BRICK, CitySurfaces.PLASTER]:
		var image := (style.tile as Texture2D).get_image()
		_check(image.has_mipmaps(), "%s has mipmaps for distant streets" % (style.tile as Texture2D).resource_path.get_file())
	print("City surfaces smoke: %d failure(s)" % _failures)
	quit(mini(_failures, 1))
