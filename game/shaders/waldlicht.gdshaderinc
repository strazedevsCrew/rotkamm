// Light of the wood, baked once by build/eifel/waldlicht.py because the sun stands still:
// red = open sky above the ground, green = sun on the ground, blue = sun on the crowns.
// Without the map (Silbersee) everything stays fully lit.
uniform sampler2D waldlicht : hint_default_white,filter_linear_mipmap,repeat_disable;
uniform vec4 waldlicht_lage=vec4(4003.025,3502.647,8006.05,7005.294);
// Where the real shadow of the sun ends. The baked one takes over there.
uniform vec2 schattenende=vec2(270.,340.);
vec3 wood_light(vec2 p){
	vec3 c=textureLod(waldlicht,(p+waldlicht_lage.xy)/waldlicht_lage.zw,0.).rgb;
	// Sunlit leaves and ground nearby brighten even the deepest wood a little.
	c.r=.22+.78*c.r;
	return c;
}
// Share of the colour that stays in the baked shadow. Clouds and rain take the sun away anyway.
float far_shade(float sun,float dist,float gloom){
	return 1.-.60*(1.-sun)*smoothstep(schattenende.x,schattenende.y,dist)*(1.-.75*gloom);
}
