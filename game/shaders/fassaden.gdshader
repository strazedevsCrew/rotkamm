shader_type spatial;
render_mode cull_disabled;
// Houses and halls of the survey. UV = metres along the wall and above the ground,
// UV2 = width of the wall and height of its eaves, COLOR.a = 1 house, .6 hall, .45 stone ruin, .15 flat roof, 0 tiled roof.
uniform sampler2D variation : filter_linear_mipmap, repeat_enable;
varying vec3 point;
varying flat vec2 size;
void vertex(){
	point=VERTEX;
	size=UV2;
}
float box(vec2 p,vec2 h,float aa){
	vec2 d=abs(p)-h;
	return (1.-smoothstep(-aa,aa,d.x))*(1.-smoothstep(-aa,aa,d.y));
}
void fragment(){
	vec3 material=COLOR.rgb;
	float wall=step(.3,COLOR.a);
	float hall=wall*step(COLOR.a,.8);
	vec3 q=texture(variation,UV*vec2(.165,.228)).rgb;
	float aa=max(.008,length(fwidth(UV))*.6);
	float away=smoothstep(.25,1.4,aa);
	vec3 base=material*mix(.806+.39*q.g,1.,.35);
	float rough=.89;
	float glass=0.;
	vec3 pane=vec3(0.);
	if(wall>.5 && COLOR.a<.52){
		// Rubble masonry of the castle.
		vec2 s=vec2(UV.x+point.x*.31+point.z*.27,UV.y)*vec2(1.7,3.1);
		float row=floor(s.y);
		s.x+=.5*mod(row,2.)+.3*sin(row*7.3);
		vec2 c=vec2(floor(s.x),row);
		float h=fract(sin(dot(c,vec2(127.1,311.7)))*43758.5);
		vec2 e=abs(fract(s)-.5);
		float joint=max(smoothstep(.41,.49,e.x),smoothstep(.36,.48,e.y))*(1.-away);
		base=material*(.72+.5*mix(h,.5,away))*(.8+.4*q.r);
		base=mix(base,material*.5,joint*.7);
		base=mix(base,vec3(.10,.115,.06),smoothstep(.55,.8,q.g)*.35);
	}else if(wall>.5){
		// Whole windows only, evenly spread over the wall, one row for each full storey.
		float cell_h=hall>.5?3.6:2.75;
		float rows=floor((size.y+.15)/cell_h);
		float cols=floor((size.x-.5)/(hall>.5?4.4:2.7));
		float cw=size.x/max(cols,1.);
		vec2 id=floor(UV/vec2(cw,cell_h));
		float yes=step(1.,cols)*step(id.y,rows-.5)*step(0.,UV.y);
		float chance=texture(variation,id*.137+floor(point.xz*.02)*.071+.03).r;
		if(hall>.5)yes*=step(.5,chance)*step(rows-1.5,id.y);
		vec2 p=UV-(id+vec2(.5,hall>.5?.62:.57))*vec2(cw,cell_h);
		vec2 h=hall>.5?vec2(1.35,.5):vec2(.56,.66);
		// Ground floor: one door per house front.
		float door=(1.-hall)*yes*step(id.y,.5)*step(.72,chance)*step(2.5,cols);
		if(door>.5){p=UV-vec2((id.x+.5)*cw,1.06);h=vec2(.52,1.06);}
		float frame=box(p,h+.075,aa)*yes;
		glass=box(p,h,aa)*yes;
		float bars=smoothstep(.022-aa*.4,.03+aa,abs(p.x))*mix(1.,smoothstep(.022-aa*.4,.03+aa,abs(p.y-.22)),1.-hall);
		float light=texture(variation,id*.235+point.xz*.0005).r;
		pane=mix(vec3(.018,.028,.036),vec3(.10,.135,.155),light);
		pane=mix(vec3(.62,.62,.60),pane,mix(bars,.86,away));
		if(door>.5)pane=mix(vec3(.12,.07,.04),vec3(.20,.21,.22),step(.5,light));
		base=mix(base,mix(vec3(.66,.66,.64),base*.55,step(.55,light)*.6),frame*(1.-glass));
		// Plinth, rain marks below the eaves, sheet metal ribs on halls.
		base*=mix(1.,.55+.12*q.r,(1.-smoothstep(.42-aa,.42+aa,UV.y))*(1.-hall));
		base*=.80+.20*smoothstep(-.1,2.2,UV.y);
		base*=1.-hall*.16*(1.-away)*smoothstep(.3,.9,sin(UV.x*21.));
		glass*=1.-.35*away;
	}else if(COLOR.a>.07){
		// Flat roofs and sheet metal: long seams, stains.
		base*=.84+.3*q.r;
		base*=1.-.18*(1.-away)*smoothstep(.9,.985,cos(UV.x*9.));
		rough=.66;
	}else{
		// Rows of tiles, staggered, and moss in the lee.
		float row=UV.y*3.1;
		float tile_x=abs(fract(UV.x*3.6+.5*mod(floor(row),2.))-.5);
		float groove=max(1.-smoothstep(.02,.10,abs(fract(row)-.08)),.55*(1.-smoothstep(.02,.07,.5-tile_x)));
		base*=1.-.34*groove*(1.-away);
		base*=.86+.28*fract(sin(dot(floor(vec2(UV.x*3.6,row)),vec2(12.99,78.23)))*437.5)*(1.-away)+.14*away;
		rough=.78;
	}
	ALBEDO=mix(base,pane,glass);
	METALLIC=.25*glass;
	SPECULAR=mix(.3,.6,glass);
	ROUGHNESS=mix(rough,.13,glass);
}
