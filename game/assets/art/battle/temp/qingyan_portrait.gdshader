shader_type canvas_item;

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV);
	float lum = dot(tex_color.rgb, vec3(0.299, 0.587, 0.114));
	// 壓掉半透明、接近宣紙的白邊；袍內飛白維持不透明
	if (tex_color.a < 0.94 && lum > 0.74) {
		tex_color.a *= smoothstep(0.96, 0.68, lum);
	}
	if (tex_color.a < 0.04) {
		tex_color.a = 0.0;
	}
	COLOR = tex_color;
}
