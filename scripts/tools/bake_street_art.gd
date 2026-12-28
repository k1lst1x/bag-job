extends SceneTree
## Paints the poster and graffiti atlas for Auirel's walls. Needs a window:
## godot --path . --script res://scripts/tools/bake_street_art.gd

const FONT := preload("res://assets/third_party/bungee/Bungee-Regular.ttf")
const OUTPUT := "res://assets/levels/jewelry_district/street_art/street_art.png"
const SIZE := Vector2i(2048, 2048)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.size = SIZE
	view.transparent_bg = true
	view.msaa_2d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(Painter.new())
	for frame: int in 4:
		await process_frame
		RenderingServer.force_draw(false)
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.fix_alpha_edges()
	print("Saved: ", error_string(image.save_png(OUTPUT)))
	quit()


class Painter extends Node2D:
	const INK := Color("23282c")
	const CREAM := Color("e4d9bd")
	const GREEN := Color("2f5a4c")
	const AMBER := Color("d99a3a")
	const RED := Color("a8402f")
	const BLUE := Color("4d7480")
	const PINK := Color("c98283")

	func _draw() -> void:
		# Two wide pieces, four small tags, then eight posters.
		_piece(Vector2(512, 256), "LOOT", 250, AMBER, RED, -0.07)
		_piece(Vector2(1536, 256), "NO COPS", 190, Color("8fc4b0"), GREEN, 0.05)
		_crown(Vector2(256, 768))
		_face(Vector2(768, 768))
		_diamond(Vector2(1280, 768))
		_piece(Vector2(1792, 768), "RUN!", 170, PINK, INK, -0.16)
		for index: int in 8:
			var corner := Vector2(index % 4 * 512 + 64, 1024 + index / 4 * 512)
			draw_set_transform(corner, 0.0, Vector2.ONE)
			_poster(index)
		draw_set_transform(Vector2.ZERO)

	func _piece(center: Vector2, text: String, size: int, fill: Color, shade: Color, tilt: float) -> void:
		var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_set_transform_matrix(Transform2D(tilt, Vector2.ONE, 0.18, center))
		var at := Vector2(-width * 0.5, size * 0.36)
		for depth: int in 14:
			draw_string_outline(FONT, at + Vector2(depth, depth) * 1.6, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 34, shade)
		draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 34, INK)
		draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 12, fill)
		draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fill)
		draw_string(FONT, at - Vector2(5, 8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(fill.lightened(0.35), 0.55))
		# Paint that ran before it dried.
		for drip: int in 5:
			var x := lerpf(-width * 0.42, width * 0.42, drip / 4.0) + sin(drip * 7.0) * 14.0
			var length := 26.0 + 22.0 * absf(sin(drip * 3.1))
			draw_line(Vector2(x, size * 0.40), Vector2(x, size * 0.40 + length), shade, 8.0, true)
			draw_circle(Vector2(x, size * 0.40 + length), 6.0, shade)
		draw_set_transform(Vector2.ZERO)

	func _stroke(points: PackedVector2Array, color: Color, width: float) -> void:
		draw_polyline(points, color, width, true)
		for point: Vector2 in points:
			draw_circle(point, width * 0.5, color, true, -1.0, true)

	func _crown(center: Vector2) -> void:
		draw_set_transform(center, -0.12)
		_stroke([Vector2(-150, 90), Vector2(-170, -90), Vector2(-75, 10), Vector2(0, -130), Vector2(75, 10),
			Vector2(170, -90), Vector2(150, 90), Vector2(-150, 90)], AMBER, 30.0)
		_stroke([Vector2(-140, 145), Vector2(145, 140)], AMBER, 26.0)

	func _face(center: Vector2) -> void:
		draw_set_transform(center, 0.08)
		var ring := PackedVector2Array()
		for step: int in 41:
			ring.append(Vector2.from_angle(step * TAU / 40.0 + 0.3) * (165.0 + 7.0 * sin(step * 1.7)))
		_stroke(ring, CREAM, 24.0)
		# A robber's mask instead of eyes.
		draw_colored_polygon([Vector2(-140, -70), Vector2(140, -70), Vector2(128, 10), Vector2(40, 14), Vector2(0, -12),
			Vector2(-40, 14), Vector2(-128, 10)], CREAM)
		draw_circle(Vector2(-62, -30), 22.0, INK)
		draw_circle(Vector2(62, -30), 22.0, INK)
		_stroke([Vector2(-80, 62), Vector2(-40, 98), Vector2(20, 104), Vector2(85, 58)], CREAM, 22.0)

	func _diamond(center: Vector2) -> void:
		draw_set_transform(center, 0.06)
		var teal := Color("7fb7b0")
		_stroke([Vector2(-170, -40), Vector2(-95, -130), Vector2(95, -130), Vector2(170, -40), Vector2(0, 160), Vector2(-170, -40),
			Vector2(170, -40)], teal, 22.0)
		_stroke([Vector2(-95, -130), Vector2(-55, -40), Vector2(0, 160), Vector2(55, -40), Vector2(95, -130)], teal, 16.0)

	func _line(text: String, y: float, size: int, color: Color) -> void:
		draw_string(FONT, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, 384, size, color)

	func _sheet(paper: Color, border: Color) -> void:
		var torn := PackedVector2Array([Vector2(6, 10), Vector2(200, 4), Vector2(376, 8), Vector2(380, 250), Vector2(374, 470),
			Vector2(330, 506), Vector2(180, 500), Vector2(8, 504), Vector2(4, 260)])
		draw_colored_polygon(torn, paper)
		draw_rect(Rect2(22, 26, 340, 452), border, false, 8.0)

	func _poster(index: int) -> void:
		match index:
			0:
				_sheet(CREAM, INK)
				_line("WANTED", 92, 66, INK)
				draw_rect(Rect2(82, 116, 220, 230), Color("b9ad8e"))
				draw_circle(Vector2(192, 220), 76, INK)
				draw_colored_polygon([Vector2(92, 346), Vector2(120, 290), Vector2(264, 290), Vector2(292, 346)], INK)
				for side: float in [-1.0, 1.0]:
					draw_circle(Vector2(192 + side * 30, 208), 17, CREAM)
					draw_circle(Vector2(192 + side * 30, 210), 7, INK)
				_line("BAG THIEF", 392, 42, RED)
				_line("REWARD $500", 446, 38, INK)
			1:
				_sheet(Color("efe7d2"), BLUE)
				_line("LOST CAT", 88, 56, BLUE)
				draw_circle(Vector2(192, 240), 84, AMBER)
				for side: float in [-1.0, 1.0]:
					draw_colored_polygon([Vector2(192 + side * 82, 218), Vector2(192 + side * 78, 122), Vector2(192 + side * 20, 166)], AMBER)
					draw_circle(Vector2(192 + side * 34, 226), 13, INK)
					draw_line(Vector2(192 + side * 24, 266), Vector2(192 + side * 100, 256), INK, 5)
					draw_line(Vector2(192 + side * 24, 272), Vector2(192 + side * 98, 284), INK, 5)
				draw_circle(Vector2(192, 260), 10, PINK)
				_line("MR. BISCUIT", 390, 42, INK)
				_line("BITES", 444, 40, RED)
			2:
				_sheet(RED, CREAM)
				_line("FIGHT", 108, 84, CREAM)
				_line("NIGHT", 186, 84, CREAM)
				for side: float in [-1.0, 1.0]:
					draw_circle(Vector2(192 + side * 62, 272), 56, AMBER if side > 0.0 else CREAM)
					draw_circle(Vector2(192 + side * 22, 292), 24, AMBER if side > 0.0 else CREAM)
					draw_rect(Rect2(192 + side * 62 - 34, 318, 68, 36), INK)
				_line("SATURDAY 9 PM", 412, 36, CREAM)
				_line("DOCK 7", 456, 36, AMBER)
			3:
				_sheet(AMBER, INK)
				_line("WE BUY", 102, 64, INK)
				_line("GOLD", 208, 112, INK)
				for ring: int in 3:
					draw_arc(Vector2(112 + ring * 80, 300), 40, 0, TAU, 40, CREAM, 15, true)
				_line("NO QUESTIONS", 412, 39, RED)
				_line("GOLDEN GOOSE", 456, 32, INK)
			4:
				_sheet(BLUE, CREAM)
				draw_circle(Vector2(192, 176), 92, CREAM)
				draw_circle(Vector2(192, 174), 56, Color("d3a283"))
				draw_rect(Rect2(132, 104, 120, 34), INK)
				draw_rect(Rect2(112, 134, 160, 12), INK)
				draw_colored_polygon([Vector2(150, 196), Vector2(192, 184), Vector2(234, 196), Vector2(192, 210)], INK)
				_line("VOTE", 346, 82, CREAM)
				_line("FITCH", 412, 66, AMBER)
				_line("MOSTLY HONEST", 456, 32, CREAM)
			5:
				_sheet(INK, AMBER)
				_line("JAZZ", 122, 98, AMBER)
				for bar: int in 7:
					var height := 60.0 + 80.0 * absf(sin(bar * 1.3 + 0.6))
					draw_rect(Rect2(66 + bar * 38, 330 - height, 24, height), [PINK, AMBER, BLUE][bar % 3])
				_line("BLUE LANTERN", 400, 38, CREAM)
				_line("EVERY FRIDAY", 450, 36, PINK)
			6:
				_sheet(GREEN, CREAM)
				_line("MISSING", 96, 62, CREAM)
				draw_rect(Rect2(82, 206, 220, 112), INK)
				draw_circle(Vector2(84, 262), 54, INK)
				draw_circle(Vector2(300, 262), 54, INK)
				draw_arc(Vector2(192, 208), 56, PI, TAU, 30, INK, 15, true)
				draw_rect(Rect2(82, 254, 220, 9), AMBER)
				_line("ONE HEAVY BAG", 392, 37, AMBER)
				_line("DO NOT OPEN", 444, 38, CREAM)
			7:
				_sheet(Color("d9d2c2"), GREEN)
				_line("ROOM", 104, 82, GREEN)
				_line("TO RENT", 166, 58, GREEN)
				draw_colored_polygon([Vector2(92, 262), Vector2(192, 184), Vector2(292, 262)], RED)
				draw_rect(Rect2(112, 262, 160, 92), INK)
				draw_rect(Rect2(172, 292, 40, 62), AMBER)
				_line("NO WINDOWS", 410, 40, INK)
				_line("ASK UPSTAIRS", 456, 34, INK)
