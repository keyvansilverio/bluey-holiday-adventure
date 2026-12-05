shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear;
uniform vec4 tint_color : source_color = vec4(1.0);
uniform float u_walk_phase = 0.0;
uniform float u_speed = 0.0;
uniform float u_airborne = 0.0;
uniform float u_talk_amount = 0.0;
uniform float u_idle_phase = 0.0;
uniform float u_facing = 1.0;

void vertex() {
	float stride_amp = smoothstep(0.05, 0.35, u_speed) * (1.0 - clamp(u_airborne, 0.0, 1.0));

	// Bottom 26%: alternating left/right leg stride swing
	float foot_mask = smoothstep(0.74, 0.90, UV.y);
	float leg_side = (UV.x < 0.5) ? 1.0 : -1.0;
	float stride_x = sin(u_walk_phase) * leg_side * 0.095 * stride_amp * foot_mask;
	float stride_y = max(0.0, cos(u_walk_phase) * leg_side) * 0.085 * stride_amp * foot_mask;
	VERTEX.x += stride_x;
	VERTEX.y += stride_y;

	// Top 30%: delayed head/ear sway + bouncy run/talk bob
	float head_mask = smoothstep(0.30, 0.06, UV.y);
	VERTEX.x += sin(u_walk_phase - 0.75) * 0.045 * stride_amp * head_mask * u_facing;
	float head_talk_bob = abs(sin(u_idle_phase * 5.2)) * 0.04 * u_talk_amount;
	float head_run_bob = abs(sin(u_walk_phase * 2.0)) * 0.032 * stride_amp;
	VERTEX.y += (head_talk_bob + head_run_bob) * head_mask;

	// Idle warm breathing & talk squash/stretch
	float breath = sin(u_idle_phase) * 0.014 * (1.0 - stride_amp * 0.6);
	float talk_sq = abs(sin(u_idle_phase * 4.5)) * 0.045 * u_talk_amount;
	float stretch_y = 1.0 + breath + talk_sq;
	float squash_x = 1.0 - (breath + talk_sq) * 0.5;
	VERTEX.y *= stretch_y;
	VERTEX.x *= squash_x;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALBEDO = tex.rgb * tint_color.rgb;
	ALPHA = tex.a * tint_color.a;
	if (ALPHA < 0.05) {
		discard;
	}
}
