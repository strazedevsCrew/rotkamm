shader_type canvas_item;
render_mode unshaded;
// Contrast adaptive sharpening of the 3D picture, below all menus. Flat areas
// and hard edges stay as they are, fine texture gains most.
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float amount : hint_range(0.,1.)=.6;
void fragment(){
	vec2 d=SCREEN_PIXEL_SIZE;
	vec3 e=textureLod(picture,SCREEN_UV,0.).rgb;
	vec3 b=textureLod(picture,SCREEN_UV+vec2(0.,-d.y),0.).rgb;
	vec3 f=textureLod(picture,SCREEN_UV+vec2(d.x,0.),0.).rgb;
	vec3 h=textureLod(picture,SCREEN_UV+vec2(0.,d.y),0.).rgb;
	vec3 g=textureLod(picture,SCREEN_UV+vec2(-d.x,0.),0.).rgb;
	vec3 lo=min(e,min(min(b,f),min(h,g)));
	vec3 hi=max(e,max(max(b,f),max(h,g)));
	vec3 room=clamp(min(lo,1.-hi)/max(hi,vec3(.001)),0.,1.);
	vec3 w=-sqrt(room)*mix(.07,.2,amount);
	COLOR=vec4(clamp((e+(b+f+g+h)*w)/(1.+4.*w),0.,1.),1.);
}
