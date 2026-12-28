shader_type spatial;

uniform vec4 shallow : source_color = vec4(0.498, 0.655, 0.788, 1.0);
uniform vec4 foam : source_color = vec4(0.88, 0.94, 0.97, 1.0);
uniform float flow_time = 0.0;
uniform float flow_speed = 1.8;
uniform float foam_share : hint_range(0.0, 1.0) = 0.55;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float along = sin(local_position.x * 2.5 + flow_time * flow_speed);
	float across = sin(local_position.z * 4.0 + local_position.x * 1.5 + flow_time * flow_speed * 0.6);
	float streak = smoothstep(0.55, 0.95, 0.5 * along + 0.5 * across);
	ALBEDO = mix(shallow.rgb, foam.rgb, streak * foam_share);
	ROUGHNESS = 0.7;
	SPECULAR = 0.0;
}
