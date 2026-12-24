shader_type spatial;
// Projects a painted tile onto untextured city geometry from world space. The
// faces are flat, so one axis per pixel is enough and avoids triplanar blending.

uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness_base : hint_range(0.0, 1.0) = 0.85;
uniform sampler2D surface : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;
uniform float tile_size = 4.0;
uniform vec2 tile_offset = vec2(0.0);
// Divides out the tile's average so the model's palette keeps its brightness.
uniform float surface_mean = 1.0;
uniform float strength : hint_range(0.0, 1.5) = 1.0;
uniform float grime_strength : hint_range(0.0, 1.0) = 0.2;
// Dirt splashed up walls from the pavement, in metres above it.
uniform float splash_height = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 facing = abs(world_normal);
	vec3 across = dFdx(world_position);
	vec3 down = dFdy(world_position);
	vec2 point;
	vec2 step_x;
	vec2 step_y;
	bool level = facing.y > 0.6;
	if (level) {
		point = world_position.xz;
		step_x = across.xz;
		step_y = down.xz;
	} else if (facing.x > facing.z) {
		point = vec2(world_position.z, -world_position.y);
		step_x = vec2(across.z, -across.y);
		step_y = vec2(down.z, -down.y);
	} else {
		point = vec2(world_position.x, -world_position.y);
		step_x = vec2(across.x, -across.y);
		step_y = vec2(down.x, -down.y);
	}
	vec3 paint = textureGrad(surface, (point + tile_offset) / tile_size, step_x / tile_size, step_y / tile_size).rgb / surface_mean;
	// Broad stains at a scale unrelated to the tile hide its repetition.
	float stain = textureGrad(grime, point / 23.0, step_x / 23.0, step_y / 23.0).r;
	vec3 color = tint * mix(vec3(1.0), paint, strength);
	color *= 1.0 + (stain - 0.5) * 2.0 * grime_strength;
	if (splash_height > 0.0 && !level) {
		float reach = splash_height * (0.45 + 1.1 * stain);
		float splash = 1.0 - smoothstep(0.0, reach, world_position.y - 0.1);
		color *= mix(vec3(1.0), vec3(0.66, 0.62, 0.57), splash * 0.75);
	}
	ALBEDO = clamp(color, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(roughness_base + (stain - 0.5) * 0.12, 0.0, 1.0);
	SPECULAR = 0.35;
}
