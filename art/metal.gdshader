shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 n_local;
varying vec3 v_local;
void vertex() {
	n_local = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_local = normalize(INV_VIEW_MATRIX[2].xyz);
}
void fragment() {
	vec3 n = normalize(n_local);
	vec3 v = normalize(v_local);
	vec3 reflected = reflect(-v,n);
	float facing = max(dot(n,v),0.);
	float key = max(dot(n,normalize(vec3(-.62,.69,.42))),0.);
	float rim = pow(1.-facing,2.15);
	float stripe = pow(max(dot(reflected,normalize(vec3(-.32,.34,-.86))),0.),11.);
	float soft = pow(max(dot(reflected,normalize(vec3(.70,.65,.32))),0.),4.8);
	vec3 base = vec3(.37,.345,.405) * (.65 + .48 * COLOR.r);
	ALBEDO = base * (.57+.80*key+.16*(n.y*.5+.5)) + vec3(.23,.25,.32)*rim + vec3(.25,.23,.22)*soft + vec3(.32,.35,.43)*stripe;
}
