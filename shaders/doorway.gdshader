shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D beyond : source_color, filter_linear, repeat_disable;

void fragment() {
	ALBEDO = texture(beyond, SCREEN_UV).rgb;
}
