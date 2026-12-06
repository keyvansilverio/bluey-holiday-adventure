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
uniform float u_tail_side = 1.0;
uniform float u_pushing = 0.0;

void vertex() {
	float air = clamp(u_airborne, 0.0, 1.0);
	float stride_amp = smoothstep(0.05, 0.35, u_speed) * (1.0 - air);

	// Isolate tail region on the back side of the raw sprite so leg stride does not shear the tail
	float in_tail_x = (u_tail_side > 0.0) ? smoothstep(0.58, 0.70, UV.x) : smoothstep(0.42, 0.30, UV.x);
	float tail_mask = in_tail_x * smoothstep(0.46, 0.58, UV.y) * smoothstep(0.88, 0.74, UV.y);

	// Bottom 30% (excluding tail): clear alternating left/right leg stride & foot lift
	float leg_mask = smoothstep(0.68, 0.82, UV.y) * (1.0 - tail_mask);
	float leg_side = (UV.x < 0.47) ? 1.0 : -1.0;
	VERTEX.x += sin(u_walk_phase) * leg_side * 0.17 * stride_amp * leg_mask;
	VERTEX.y += max(0.0, cos(u_walk_phase) * leg_side) * 0.14 * stride_amp * leg_mask;

	// Airborne jump pose: tuck legs up and trail them slightly back
	VERTEX.y += 0.08 * leg_mask * air;
	VERTEX.x += -0.06 * leg_mask * u_tail_side * air;

	// Tail wag: gentle idle wag + lively walk/talk wag
	float idle_wag = sin(u_idle_phase * 2.8) * 0.045 * tail_mask;
	float active_wag = sin(u_walk_phase * 1.5) * 0.095 * tail_mask * max(stride_amp, u_talk_amount * 0.75);
	VERTEX.y += idle_wag + active_wag;
	VERTEX.x += cos(u_idle_phase * 2.8 + u_walk_phase * 1.5) * 0.03 * tail_mask * u_tail_side;

	// Arm / torso opposite swing
	float arm_mask = smoothstep(0.46, 0.56, UV.y) * smoothstep(0.74, 0.62, UV.y) * (1.0 - tail_mask);
	VERTEX.x += sin(u_walk_phase) * -0.06 * stride_amp * arm_mask;

	// Head / ear lively walk bounce, forward/back sway, talk bob, and jump ear sweep
	float head_mask = smoothstep(0.36, 0.08, UV.y);
	VERTEX.x += sin(u_walk_phase - 0.7) * 0.05 * stride_amp * head_mask;
	VERTEX.x += -0.04 * head_mask * u_tail_side * air;
	float head_talk_bob = abs(sin(u_idle_phase * 5.2)) * 0.045 * u_talk_amount;
	float head_run_bob = abs(sin(u_walk_phase * 2.0)) * 0.045 * stride_amp;
	VERTEX.y += (head_talk_bob + head_run_bob) * head_mask;

	// Pushing lean: upper body leans forward toward nose (-u_tail_side)
	float push_mask = smoothstep(0.72, 0.16, UV.y);
	VERTEX.x += -0.095 * u_tail_side * clamp(u_pushing, 0.0, 1.0) * push_mask;

	// Idle warm breathing & talk squash/stretch
	float breath = sin(u_idle_phase) * 0.014 * (1.0 - stride_amp * 0.6);
	float talk_sq = abs(sin(u_idle_phase * 4.5)) * 0.04 * u_talk_amount;
	VERTEX.y *= (1.0 + breath + talk_sq);
	VERTEX.x *= (1.0 - (breath + talk_sq) * 0.5);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a * tint_color.a < 0.15) {
		discard;
	}
	ALBEDO = tex.rgb * tint_color.rgb;
}
