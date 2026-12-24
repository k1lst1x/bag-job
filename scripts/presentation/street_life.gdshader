shader_type spatial;
// Baked street life. Vertex alpha marks the parts that take the instance tint;
// INSTANCE_CUSTOM is (animation phase, tint r, tint g, tint b).

uniform bool animated = false;
uniform float frames = 20.0;
uniform float gloss : hint_range(0.0, 1.0) = 0.15;
uniform sampler2D positions : repeat_enable, filter_linear;
uniform sampler2D normals : repeat_enable, filter_linear;

varying vec3 base_color;

void vertex() {
	if (animated) {
		vec2 pose = vec2(UV.x, INSTANCE_CUSTOM.x + 0.5 / frames);
		VERTEX = textureLod(positions, pose, 0.0).xyz;
		NORMAL = normalize(textureLod(normals, pose, 0.0).xyz * 2.0 - 1.0);
	}
	base_color = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), pow(INSTANCE_CUSTOM.yzw, vec3(2.2)), COLOR.a);
}

void fragment() {
	ALBEDO = base_color;
	ROUGHNESS = 1.0 - gloss;
}
