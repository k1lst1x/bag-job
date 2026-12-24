class_name StreetDressing
extends Node3D
## Shop fronts, posters, graffiti, and clutter on Auirel's four street walls.
## Walls use a local frame: x runs right for a viewer facing the wall, y is the
## height above the sidewalk, and z points out into the street.

const FONT := preload("res://assets/third_party/bungee/Bungee-Regular.ttf")
const ART := preload("res://assets/levels/jewelry_district/street_art/street_art.png")
const SIDEWALK := 0.144

const CHARCOAL := Color("2b3135")
const CREAM := Color("dccfae")
const GREEN := Color("2f5a4c")
const AMBER := Color("cf9238")
const RED := Color("96402f")
const BLUE := Color("45646f")
const ROSE := Color("a56a6a")
const STEEL := Color("7d8483")
const CARDBOARD := Color("a5815a")
const GLASS := Color("3b545d")

## Wall name: [plane, street direction]. The plane is the x or z it lies on.
const WALLS := {
	"north": [-6.75, Vector3.BACK],
	"south": [16.07, Vector3.FORWARD],
	"far_east": [55.98, Vector3.LEFT],
	"far_west": [-63.04, Vector3.RIGHT],
	"west_corner": [-41.4, Vector3.LEFT],
	"east_corner": [30.69, Vector3.RIGHT],
	"west_alley": [-18.63, Vector3.RIGHT],
}

## Positions run along the wall in world metres. A shop without a modelled door
## gets one between its windows.
const SHOPS := [
	{"wall": "north", "at": -27.3, "width": 8.6, "name": "GOLDEN GOOSE PAWN", "color": AMBER, "text": CHARCOAL, "windows": [-32.8, -21.8]},
	{"wall": "north", "at": 24.7, "width": 8.2, "name": "SUNNY SIDE DINER", "color": RED, "text": CREAM, "windows": [21.9]},
	{"wall": "south", "at": -31.25, "width": 8.2, "name": "SUDS LAUNDRY", "color": BLUE, "text": CREAM, "windows": [-33.7, -28.8], "door": true},
	{"wall": "south", "at": -21.45, "width": 7.4, "name": "CLOSE SHAVE", "color": CREAM, "text": RED, "windows": [-23.9, -19.0], "door": true},
	{"wall": "south", "at": -6.6, "width": 7.8, "name": "MIDNIGHT BOOKS", "color": CHARCOAL, "text": AMBER, "windows": [-8.9, -4.3], "door": true},
	{"wall": "south", "at": 16.85, "width": 7.8, "name": "PAPA ROLLO PIZZA", "color": GREEN, "text": CREAM, "windows": [14.6, 19.1], "door": true},
	{"wall": "far_east", "at": -0.6, "width": 9.0, "name": "MERIDIAN", "color": CHARCOAL, "text": CREAM, "windows": [-5.9, 4.7], "blade": "HOTEL"},
	{"wall": "far_west", "at": 6.3, "width": 7.8, "name": "LUCKY 8 ARCADE", "color": ROSE, "text": CREAM, "windows": [4.0, 8.6], "door": true},
]

## Wall, position along it, centre height, atlas cell, width, tilt in degrees.
const POSTERS := [
	["north", -35.6, 1.75, 3, 0.72, 1.5], ["north", -34.95, 1.72, 0, 0.72, -2.0], ["north", -24.7, 1.7, 6, 0.72, 2.0],
	["south", -36.2, 1.72, 5, 0.72, -1.5], ["south", -35.6, 1.78, 2, 0.72, 2.5], ["far_east", -3.25, 1.7, 1, 0.66, -3.0],
	["south", -11.2, 1.75, 4, 0.72, 1.0], ["south", -2.3, 1.7, 7, 0.66, -2.0], ["south", -1.7, 1.76, 0, 0.72, 1.5],
	["south", 2.5, 1.72, 2, 0.72, -1.0], ["south", 12.0, 1.75, 5, 0.72, 2.0], ["south", 12.75, 1.7, 6, 0.72, -2.0],
	["south", 25.6, 1.74, 1, 0.66, 2.0], ["south", 26.2, 1.70, 4, 0.72, -1.5],
	["west_alley", -11.9, 1.72, 0, 0.72, 2.0], ["west_alley", -16.6, 1.70, 3, 0.72, -2.0],
	["west_corner", -11.9, 1.75, 2, 0.72, -1.5], ["east_corner", -11.9, 1.74, 4, 0.72, 1.5],
	["far_east", 7.4, 1.74, 5, 0.72, -1.5], ["far_west", 1.7, 1.72, 6, 0.72, 2.0],
]

## Wall, position along it, centre height, atlas tag, width, tilt in degrees.
const GRAFFITI := [
	["west_alley", -21.25, 1.55, "LOOT", 2.2, 0.0], ["west_alley", -26.0, 1.5, "face", 1.2, 6.0],
	["west_corner", -16.5, 1.5, "crown", 1.2, -4.0], ["west_corner", -25.95, 1.55, "NO COPS", 2.2, 0.0],
	["east_corner", -16.7, 1.5, "diamond", 1.2, 5.0], ["east_corner", -21.5, 1.55, "RUN", 1.7, 0.0],
	["far_west", -12.85, 1.5, "crown", 1.2, 5.0], ["north", -30.05, 1.5, "face", 1.2, -5.0],
	["far_west", -8.4, 1.5, "RUN", 1.7, 0.0], ["far_east", -8.6, 1.5, "diamond", 1.1, 0.0],
]
const TAG_CELLS := {
	"LOOT": Rect2(0, 0, 0.5, 0.25), "NO COPS": Rect2(0.5, 0, 0.5, 0.25), "crown": Rect2(0, 0.25, 0.25, 0.25),
	"face": Rect2(0.25, 0.25, 0.25, 0.25), "diamond": Rect2(0.5, 0.25, 0.25, 0.25), "RUN": Rect2(0.75, 0.25, 0.25, 0.25),
}

## Kind, wall, position along it, distance from the wall. These block the way.
const SOLID_PROPS := [
	["hydrant", "north", -21.5, 6.2], ["hydrant", "south", 21.6, 6.2],
	["mailbox", "north", 20.0, 6.1], ["mailbox", "south", -23.0, 6.1],
	["news", "north", -19.9, 0.5], ["news", "south", -11.9, 0.5], ["news", "south", -12.5, 0.5],
	["vending", "south", -26.35, 0.62], ["vending", "south", 21.35, 0.62],
	["bin", "south", 2.2, 0.55], ["bin", "south", 2.9, 0.55], ["bin", "west_corner", -12.2, 0.55],
	["bin", "east_corner", -12.3, 0.55], ["dumpster", "west_corner", -30.7, 0.85], ["dumpster", "east_corner", -26.4, 0.85],
]
## Kind, wall, position along it, distance from the wall. Feet pass through these.
const LOOSE_PROPS := [
	["bags", "south", 3.7, 0.42], ["bags", "west_corner", -11.2, 0.42], ["bags", "east_corner", -24.6, 0.42],
	["bags", "north", -40.6, 0.42], ["boxes", "south", 11.5, 0.40], ["boxes", "south", -36.3, 0.40],
	["boxes", "west_corner", -28.9, 0.40], ["boxes", "north", 19.2, 0.40],
	["litter", "south", 4.9, 1.1], ["litter", "south", -12.9, 1.4], ["litter", "south", 24.8, 1.0],
	["litter", "north", -30.1, 1.0], ["litter", "north", -36.8, 1.3], ["litter", "west_corner", -10.4, 1.2],
	["litter", "east_corner", -22.9, 1.2],
]
const PROP_SIZES := {
	"hydrant": Vector3(0.42, 0.85, 0.42), "mailbox": Vector3(0.62, 1.25, 0.55), "news": Vector3(0.5, 1.15, 0.45),
	"vending": Vector3(0.95, 1.95, 0.8), "bin": Vector3(0.6, 1.05, 0.65), "dumpster": Vector3(2.1, 1.35, 1.15),
}

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 271
	for shop: Dictionary in SHOPS:
		_build_shop(shop)
	add_child(_build_wall_art())
	var clutter := PaintedMesh.new()
	for entry: Array in LOOSE_PROPS:
		call("_add_" + entry[0], clutter, wall_pose(entry[1], entry[2], 0.0, entry[3]))
	add_child(clutter.finish("LooseClutter"))
	_build_solid_props()


static func wall_pose(wall: String, along: float, height: float, out: float) -> Transform3D:
	var plane: float = WALLS[wall][0]
	var street: Vector3 = WALLS[wall][1]
	var origin := Vector3(along, SIDEWALK + height, plane) if absf(street.z) > 0.5 else Vector3(plane, SIDEWALK + height, along)
	return Transform3D(Basis(Vector3.UP.cross(street), Vector3.UP, street), origin + street * out)


static func _at(x: float, y: float, z: float, turn: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn), Vector3(x, y, z))


func _build_shop(shop: Dictionary) -> void:
	var front := PaintedMesh.new()
	var base := wall_pose(shop.wall, shop.at, 0.0, 0.0)
	var color: Color = shop.color
	var width: float = shop.width
	front.box(Vector3(width, 0.72, 0.26), base * _at(0, 3.14, 0.13), color)
	for edge: float in [-1.0, 1.0]:
		front.box(Vector3(width + 0.12, 0.07, 0.34), base * _at(0, 3.14 + edge * 0.39, 0.17), color.darkened(0.35))
	for window: float in shop.windows:
		_add_awning(front, wall_pose(shop.wall, window, 0.0, 0.0), color)
	if shop.get("door", false):
		_add_door(front, base, color)
	if shop.has("blade"):
		_add_blade(front, base * _at(width * 0.5 + 0.7, 0, 0), shop)
	var part := front.finish("Shop " + String(shop.name).capitalize())
	add_child(part)
	var letters := _letters(shop.name, 0.44, shop.text, width - 0.7)
	letters.transform = base * _at(0, 3.13, 0.28)
	part.add_child(letters)


func _letters(text: String, height: float, color: Color, max_width: float) -> MeshInstance3D:
	var type := TextMesh.new()
	type.font = FONT
	type.text = text
	type.font_size = 48
	type.pixel_size = height / 34.0
	type.depth = 0.06
	type.curve_step = 3.0
	var width := type.get_aabb().size.x
	if width > max_width:
		type.pixel_size *= max_width / width
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.6
	type.material = paint
	var part := MeshInstance3D.new()
	part.mesh = type
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func _add_awning(front: PaintedMesh, base: Transform3D, color: Color) -> void:
	const STRIPES := 7
	const WIDTH := 2.8
	var pale := CREAM if color != CREAM else RED
	for stripe: int in STRIPES:
		var x := (stripe - (STRIPES - 1) * 0.5) * WIDTH / STRIPES
		var tone := color if stripe % 2 == 0 else pale
		front.box(Vector3(WIDTH / STRIPES, 0.05, 1.02), base * _at(x, 2.50, 0.55, Vector3(0.42, 0, 0)), tone)
		front.box(Vector3(WIDTH / STRIPES, 0.17, 0.04), base * _at(x, 2.22, 1.0), tone.darkened(0.08))


func _add_door(front: PaintedMesh, base: Transform3D, color: Color) -> void:
	front.box(Vector3(1.35, 2.4, 0.24), base * _at(0, 1.2, 0.12), CHARCOAL)
	front.box(Vector3(1.05, 2.15, 0.05), base * _at(0, 1.09, 0.25), color if color != CHARCOAL else GREEN)
	front.box(Vector3(0.76, 1.15, 0.04), base * _at(0, 1.42, 0.28), GLASS)
	front.box(Vector3(0.05, 0.42, 0.07), base * _at(0.43, 1.05, 0.31), AMBER)
	front.box(Vector3(0.36, 0.2, 0.02), base * _at(0, 1.55, 0.31, Vector3(0, 0, 0.06)), CREAM)
	front.box(Vector3(1.5, 0.07, 0.45), base * _at(0, 0.035, 0.22), STEEL)


func _add_blade(front: PaintedMesh, base: Transform3D, shop: Dictionary) -> void:
	var word: String = shop.blade
	var tall := word.length() * 0.92 + 0.5
	var middle := 4.2 + tall * 0.5
	front.box(Vector3(0.24, tall, 1.15), base * _at(0, middle, 0.95), RED)
	front.box(Vector3(0.30, 0.1, 1.27), base * _at(0, middle + tall * 0.5, 0.95), CREAM)
	front.box(Vector3(0.30, 0.1, 1.27), base * _at(0, middle - tall * 0.5, 0.95), CREAM)
	for height: float in [middle - tall * 0.3, middle + tall * 0.3]:
		front.box(Vector3(0.08, 0.08, 0.5), base * _at(0, height, 0.2), CHARCOAL)
	for side: float in [-1.0, 1.0]:
		for index: int in word.length():
			var letter := _letters(word[index], 0.66, CREAM, 0.95)
			letter.transform = base * _at(side * 0.14, middle + tall * 0.5 - 0.72 - index * 0.92, 0.95, Vector3(0, side * PI * 0.5, 0))
			add_child(letter)


func _build_wall_art() -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for entry: Array in POSTERS:
		var index: int = entry[3]
		var cell := Rect2(index % 4 * 0.25 + 0.03125, 0.5 + index / 4 * 0.25, 0.1875, 0.25)
		_add_art(surface, entry, cell, 0.022)
	for entry: Array in GRAFFITI:
		_add_art(surface, entry, TAG_CELLS[entry[3]], 0.014)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = ART
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.alpha_scissor_threshold = 0.5
	paint.roughness = 0.9
	surface.set_material(paint)
	var part := MeshInstance3D.new()
	part.name = "WallArt"
	part.mesh = surface.commit()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func _add_art(surface: SurfaceTool, entry: Array, cell: Rect2, out: float) -> void:
	var pose := wall_pose(entry[0], entry[1], entry[2] - SIDEWALK, out) * _at(0, 0, 0, Vector3(0, 0, deg_to_rad(entry[5])))
	var half := Vector2(entry[4], entry[4] * cell.size.y / cell.size.x) * 0.5
	surface.set_normal(pose.basis.z)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		surface.set_uv(cell.position + cell.size * corner)
		surface.add_vertex(pose * Vector3((corner.x * 2.0 - 1.0) * half.x, (1.0 - corner.y * 2.0) * half.y, 0))


func _build_solid_props() -> void:
	var body := StaticBody3D.new()
	body.name = "SolidProps"
	body.collision_layer = 1
	body.collision_mask = 0
	var props := PaintedMesh.new()
	for entry: Array in SOLID_PROPS:
		var pose := wall_pose(entry[1], entry[2], 0.0, entry[3])
		call("_add_" + entry[0], props, pose)
		var shape := BoxShape3D.new()
		shape.size = PROP_SIZES[entry[0]]
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.transform = pose * _at(0, shape.size.y * 0.5, 0)
		body.add_child(collision)
	var part := props.finish("Props")
	body.add_child(part)
	body.set_meta(&"bullet_impact_visual_root", part)
	add_child(body)


func _add_hydrant(props: PaintedMesh, pose: Transform3D) -> void:
	props.cylinder(0.19, 0.21, 0.08, pose * _at(0, 0.04, 0), RED.darkened(0.3))
	props.cylinder(0.13, 0.14, 0.56, pose * _at(0, 0.34, 0), RED)
	props.cylinder(0.05, 0.17, 0.17, pose * _at(0, 0.70, 0), RED.lightened(0.08))
	props.cylinder(0.045, 0.045, 0.08, pose * _at(0, 0.81, 0), AMBER, 6)
	props.cylinder(0.065, 0.065, 0.42, pose * _at(0, 0.48, 0, Vector3(0, 0, PI * 0.5)), AMBER, 8)
	props.cylinder(0.085, 0.085, 0.12, pose * _at(0, 0.46, -0.16, Vector3(PI * 0.5, 0, 0)), AMBER, 8)


func _add_mailbox(props: PaintedMesh, pose: Transform3D) -> void:
	for x: float in [-0.22, 0.22]:
		for z: float in [-0.18, 0.18]:
			props.box(Vector3(0.07, 0.24, 0.07), pose * _at(x, 0.12, z), CHARCOAL)
	props.box(Vector3(0.58, 0.72, 0.5), pose * _at(0, 0.58, 0), BLUE)
	props.cylinder(0.25, 0.25, 0.58, pose * _at(0, 0.94, 0, Vector3(0, 0, PI * 0.5)), BLUE, 14)
	props.box(Vector3(0.4, 0.05, 0.03), pose * _at(0, 0.98, -0.25), CHARCOAL)
	props.box(Vector3(0.34, 0.24, 0.02), pose * _at(0, 0.62, -0.255), CREAM)


func _add_news(props: PaintedMesh, pose: Transform3D) -> void:
	props.box(Vector3(0.12, 0.45, 0.12), pose * _at(0, 0.22, 0), CHARCOAL)
	props.box(Vector3(0.46, 0.68, 0.4), pose * _at(0, 0.78, 0), AMBER)
	props.box(Vector3(0.36, 0.36, 0.02), pose * _at(0, 0.86, 0.205), GLASS)
	props.box(Vector3(0.28, 0.26, 0.02), pose * _at(0, 0.84, 0.215), CREAM)
	props.box(Vector3(0.22, 0.05, 0.02), pose * _at(0, 0.92, 0.23), CHARCOAL)
	props.box(Vector3(0.3, 0.05, 0.05), pose * _at(0, 0.55, 0.22), CHARCOAL)


func _add_vending(props: PaintedMesh, pose: Transform3D) -> void:
	props.box(Vector3(0.92, 1.86, 0.74), pose * _at(0, 0.99, 0), RED)
	props.box(Vector3(0.86, 0.08, 0.66), pose * _at(0, 0.04, 0), CHARCOAL)
	props.box(Vector3(0.58, 1.12, 0.03), pose * _at(-0.12, 1.2, 0.375), CHARCOAL)
	var cans: Array[Color] = [AMBER, GREEN, CREAM, BLUE, ROSE]
	for shelf: int in 4:
		for can: int in 4:
			props.cylinder(0.045, 0.045, 0.15, pose * _at(-0.33 + can * 0.14, 0.76 + shelf * 0.27, 0.40), cans[(shelf * 2 + can) % 5], 8)
	props.box(Vector3(0.14, 0.34, 0.03), pose * _at(0.33, 1.3, 0.38), STEEL)
	props.box(Vector3(0.52, 0.17, 0.03), pose * _at(-0.12, 0.42, 0.375), CHARCOAL)
	props.box(Vector3(0.8, 0.12, 0.03), pose * _at(0, 1.84, 0.375), CREAM)


func _add_bin(props: PaintedMesh, pose: Transform3D) -> void:
	props.box(Vector3(0.5, 0.82, 0.52), pose * _at(0, 0.5, 0.02), GREEN)
	props.box(Vector3(0.56, 0.07, 0.62), pose * _at(0, 0.95, 0.02, Vector3(0.07, 0, 0)), GREEN.darkened(0.3))
	props.box(Vector3(0.44, 0.05, 0.07), pose * _at(0, 0.88, -0.28), CHARCOAL)
	for x: float in [-0.24, 0.24]:
		props.cylinder(0.1, 0.1, 0.07, pose * _at(x, 0.1, -0.2, Vector3(0, 0, PI * 0.5)), CHARCOAL)


func _add_dumpster(props: PaintedMesh, pose: Transform3D) -> void:
	props.box(Vector3(2.0, 0.95, 1.0), pose * _at(0, 0.62, 0), GREEN)
	props.box(Vector3(2.1, 0.1, 1.1), pose * _at(0, 1.08, 0), GREEN.darkened(0.25))
	props.box(Vector3(1.0, 0.06, 1.08), pose * _at(-0.52, 1.18, 0, Vector3(0.05, 0, 0)), CHARCOAL)
	props.box(Vector3(1.0, 0.06, 1.08), pose * _at(0.52, 1.24, -0.02, Vector3(0.16, 0, 0.03)), CHARCOAL)
	for x: float in [-0.7, 0.0, 0.7]:
		props.box(Vector3(0.08, 0.82, 0.06), pose * _at(x, 0.62, 0.52), GREEN.darkened(0.2))
	for x: float in [-0.85, 0.85]:
		for z: float in [-0.38, 0.38]:
			props.cylinder(0.09, 0.09, 0.08, pose * _at(x, 0.09, z, Vector3(0, 0, PI * 0.5)), CHARCOAL)


func _add_bags(props: PaintedMesh, pose: Transform3D) -> void:
	for bag: int in 3:
		var size := Vector3(0.52, 0.56, 0.5) * _rng.randf_range(0.85, 1.1)
		var spot := pose * _at((bag - 1) * 0.46, size.y * 0.44, _rng.randf_range(-0.08, 0.1), Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.12, 0.12)))
		var tone := CHARCOAL.lightened(_rng.randf_range(0.0, 0.07))
		props.blob(size, spot, tone)
		props.cylinder(0.075, 0.03, 0.15, spot * _at(0, size.y * 0.53, 0), tone.lightened(0.08), 6)


func _add_boxes(props: PaintedMesh, pose: Transform3D) -> void:
	var tone := CARDBOARD
	for crate: Array in [[Vector3(0.56, 0.42, 0.44), Vector3(-0.16, 0.21, 0), 0.12], [Vector3(0.42, 0.30, 0.38), Vector3(-0.12, 0.57, 0.02), -0.25],
			[Vector3(0.4, 0.34, 0.4), Vector3(0.40, 0.17, 0.06), -0.4]]:
		var size: Vector3 = crate[0]
		var spot := pose * Transform3D(Basis(Vector3.UP, crate[2]), crate[1])
		props.box(size, spot, tone)
		props.box(Vector3(0.07, 0.012, size.z + 0.01), spot * _at(0, size.y * 0.5, 0), CREAM)
		tone = tone.darkened(0.08)


func _add_litter(props: PaintedMesh, pose: Transform3D) -> void:
	for piece: int in 7:
		var spot := pose * _at(_rng.randf_range(-1.1, 1.1), 0.012, _rng.randf_range(-0.6, 0.6), Vector3(0, _rng.randf() * TAU, 0))
		match piece % 3:
			0:
				props.box(Vector3(0.24, 0.012, 0.32), spot, CREAM.darkened(_rng.randf_range(0.0, 0.15)))
			1:
				props.cylinder(0.035, 0.035, 0.13, spot * _at(0, 0.03, 0, Vector3(0, 0, PI * 0.5)), [RED, AMBER, GREEN][_rng.randi() % 3], 7)
			2:
				props.blob(Vector3(0.12, 0.09, 0.11), spot * _at(0, 0.035, 0), CREAM)
