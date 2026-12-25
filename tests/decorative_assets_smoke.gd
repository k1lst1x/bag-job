extends SceneTree
## Run: godot --headless --path . --script res://tests/decorative_assets_smoke.gd
## Covers what the per-family checks leave out: Git LFS files, orphaned models,
## stone placement, copies, saved scenes and the watches' clock limits.
## Run it once without --headless too: only a real renderer keeps stone positions.

const GEMS := preload("res://scripts/presentation/decorative_gems.gd")
const CUTS := preload("res://assets/models/jewelry/gem_optics/gem_cuts.gd")
const WATCH := preload("res://scenes/objects/watches/watch_petite_lune.tscn")
## Folder with models -> folder with the scenes that show them.
const COLLECTIONS := {
	"res://assets/models/jewelry/bracelets/": "res://scenes/objects/bracelets/",
	"res://assets/models/jewelry/necklaces/collection/": "res://scenes/objects/necklaces/",
	"res://assets/models/jewelry/rings/collection/": "res://scenes/objects/rings/",
	"res://assets/models/jewelry/earrings/collection/": "res://scenes/objects/earrings/",
	"res://assets/models/jewelry/trinkets/collection/": "res://scenes/objects/trinkets/",
	"res://assets/models/jewelry/watches/collection/": "res://scenes/objects/watches/",
	"res://assets/models/jewelry/displays/collection/": "res://scenes/objects/displays/collection/",
	"res://assets/models/props/mouth_collection/": "res://scenes/objects/mouth_props/",
	"res://assets/models/characters/zombies/collection/": "res://scenes/characters/zombies/",
}

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var checked := 0
	for models: String in COLLECTIONS:
		var found := 0
		for file: String in DirAccess.get_files_at(models):
			if file.ends_with(".glb"):
				found += 1
				if _check_file(models + file):
					_check_scene(COLLECTIONS[models] + file.get_basename() + ".tscn", file.get_basename())
		_check(found > 0, "Models in " + models)
		checked += found
	await _check_watch()
	print("Decorative assets smoke: %d model(s), %d failure(s)" % [checked, _failures])
	quit(1 if _failures else 0)


## A checkout without Git LFS holds a short text pointer in place of the model.
func _check_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	var is_model := file != null and file.get_buffer(4).get_string_from_ascii() == "glTF"
	_check(is_model, path + " is a model, not a Git LFS pointer (see docs/setup/git_lfs.md)")
	return is_model


func _check_scene(path: String, slug: String) -> void:
	_check(ResourceLoader.exists(path), slug + " has a scene")
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	var prop := packed.instantiate() as Node3D
	root.add_child(prop)
	if prop is GEMS:
		_check_stones(prop, slug)
		_check_copies(prop, slug)
	prop.free()


## Compare every drawn stone with the one the artist placed in the GLB.
func _check_stones(prop: Node3D, slug: String) -> void:
	var source := (prop.get("model") as PackedScene).instantiate() as Node3D
	root.add_child(source)
	var placed := {}
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var key := _stone_key(part.name)
		if key != "":
			placed.get_or_add(key, []).append(part)
	var drawn := _stone_groups(prop)
	var has_positions := DisplayServer.get_name() != "headless"
	_check(drawn.size() == placed.size(), slug + " draws every kind of stone")
	for key: String in placed:
		var stones: MultiMesh = drawn.get(key)
		var same: bool = stones != null and stones.instance_count == placed[key].size()
		if same:
			for index: int in stones.instance_count:
				var part: MeshInstance3D = placed[key][index]
				same = same and part.mesh == stones.mesh
				if has_positions:
					same = same and stones.get_instance_transform(index).is_equal_approx(part.global_transform)
		_check(same, "%s draws its %s stones as modelled" % [slug, key])
	for part: MeshInstance3D in prop.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		_check(_stone_key(part.name) == "", "%s leaves no plain copy of %s" % [slug, part.name])
	source.free()


## Scenes built in the editor get duplicated, moved and saved.
func _check_copies(prop: Node3D, slug: String) -> void:
	var stones := _stone_count(prop)
	var copy := prop.duplicate() as Node3D
	root.add_child(copy)
	_check(_stone_count(copy) == stones and copy.get_child_count(true) == 1, slug + " survives duplication")
	copy.reparent(prop)
	root.remove_child(prop)
	root.add_child(prop)
	_check(_stone_count(copy) == stones and copy.get_child_count(true) == 1, slug + " survives moving")
	copy.free()
	var saved := PackedScene.new()
	_check(saved.pack(prop) == OK and saved.get_state().get_node_count() == 1, slug + " saves without baked models")


func _check_watch() -> void:
	var watch := WATCH.instantiate()
	root.add_child(watch)
	await process_frame
	await process_frame
	var hour := watch.get_node("Model").find_child("HourHand", true, false) as Node3D
	var now := Time.get_time_dict_from_system()
	var expected: float = -TAU * (now.hour * 3600.0 + now.minute * 60.0 + now.second) / 43200.0
	_check(absf(angle_difference(hour.rotation.y, expected)) < 0.002, "Watch shows the local time")
	watch.real_time = false
	watch.set_clock(86399.9)
	var before := hour.rotation.y
	watch.set_clock(86400.1)
	_check(absf(angle_difference(before, hour.rotation.y)) < 0.001, "Hour hand passes midnight smoothly")
	watch.set_clock(-3600.0)
	_check(absf(angle_difference(hour.rotation.y, TAU / 12.0)) < 0.001, "Clock accepts a time before midnight")
	var early := WATCH.instantiate()
	early.real_time = false
	early.start_time = Vector3i(3, 0, 0)
	root.add_child(early)
	await process_frame
	var early_hour := early.get_node("Model").find_child("HourHand", true, false) as Node3D
	_check(absf(angle_difference(early_hour.rotation.y, -TAU / 4.0)) < 0.001, "Fixed watch starts at three o'clock")
	paused = true
	var held := early_hour.rotation.y
	await create_timer(0.1).timeout
	_check(is_equal_approx(held, early_hour.rotation.y), "Fixed watch stops while the game is paused")
	paused = false
	watch.free()
	early.free()


func _stone_key(part_name: String) -> String:
	var bits := part_name.split("_")
	if bits.size() != 3 or not CUTS.PLANES.has(bits[0]) or not CUTS.COLOURS.has(bits[1]):
		return ""
	return bits[0] + "_" + bits[1]


func _stone_groups(prop: Node3D) -> Dictionary:
	var groups := {}
	for group: MultiMeshInstance3D in prop.get_node("Model").find_children("*", "MultiMeshInstance3D", true, false):
		groups[String(group.name).trim_prefix("Gems_")] = group.multimesh
	return groups


func _stone_count(prop: Node3D) -> int:
	var total := 0
	for stones: MultiMesh in _stone_groups(prop).values():
		total += stones.instance_count
	return total


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)
