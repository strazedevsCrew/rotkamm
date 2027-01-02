shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Houses and halls of the survey. UV = metres along the wall and above the ground,
// UV2 = width of the wall and height of its eaves, COLOR.a = 1 house, .6 hall, .45 stone ruin, .15 flat roof, 0 tiled roof.
// Windows sit back in the wall, with sills, shutters, curtains and a dark room behind the glass.
#include "res://shaders/boden.gdshaderinc"
uniform sampler2D variation : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet=0.;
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
float dice(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
	vec3 material=min(COLOR.rgb,vec3(.56,.55,.52));
	float wall=step(.3,COLOR.a);
	float hall=wall*step(COLOR.a,.8);
	// Frame of the surface from its own metres, for relief and depth.
	vec3 nn=normalize(NORMAL);
	vec3 px=dFdx(VERTEX);
	vec3 py=dFdy(VERTEX);
	vec2 ux=dFdx(UV);
	vec2 uy=dFdy(UV);
	vec3 a1=cross(py,nn);
	vec3 a2=cross(nn,px);
	float hand=dot(px,a1)<0.?-1.:1.;
	vec3 tx=normalize((a1*ux.x+a2*uy.x)*hand+vec3(1e-9));
	vec3 ty=normalize((a1*ux.y+a2*uy.y)*hand+vec3(1e-9));
	vec3 eye=vec3(dot(VIEW,tx),dot(VIEW,ty),max(abs(dot(VIEW,nn)),.16));
	vec2 into=eye.xy/eye.z;
	vec3 q=texture(variation,UV*vec2(.165,.228)).rgb;
	vec3 wide=texture(variation,UV*vec2(.031,.043)+point.xz*.0007).rgb;
	float aa=max(.006,length(fwidth(UV))*.6);
	float away=smoothstep(.25,1.4,aa);
	float near=1.-smoothstep(.02,.12,aa);
	vec3 base=material*mix(.806+.39*q.g,1.,.35);
	float rough=.89;
	float glass=0.;
	float shade=1.;
	float spec=.3;
	float metal=0.;
	vec2 tilt=vec2(0.);
	vec3 pane=vec3(0.);
	if(wall>.5 && COLOR.a<.52){
		// Rubble masonry of the castle: photo of the rock on every stone, mortar set back.
		vec2 s=vec2(UV.x+point.x*.31+point.z*.27,UV.y)*vec2(1.7,3.1);
		float row=floor(s.y);
		s.x+=.5*mod(row,2.)+.3*sin(row*7.3);
		vec2 c=vec2(floor(s.x),row);
		float h=dice(c);
		vec2 f=fract(s)-.5;
		vec2 e=abs(f);
		float joint=max(smoothstep(.41,.49,e.x),smoothstep(.36,.48,e.y))*(1.-away);
		vec2 rp=UV*.6+h*3.7;
		Scan r=scan_plain(GRANIT,rp,ux*.6,uy*.6);
		base=material*(r.c/scan_mean(GRANIT))*(.70+.5*mix(h,.5,away))*(.8+.4*q.r);
		base=mix(base,material*.5,joint*.7);
		base=mix(base,vec3(.10,.115,.06),smoothstep(.55,.8,q.g)*.35);
		tilt=r.n*.9+sign(f)*smoothstep(vec2(.34,.28),vec2(.47),e)*.7*near;
		shade=r.a*(1.-.4*joint);
		rough=.92;
	}else if(wall>.5){
		// Render with fine grain from the scan, darker where water runs and splashes.
		Scan r=scan_plain(BETON,UV*.45,ux*.45,uy*.45);
		base=material*mix(vec3(1.),r.c/scan_mean(BETON),.42)*(.86+.24*q.g);
		tilt=r.n*mix(.32,.18,hall);
		// Whole windows only, evenly spread over the wall, one row for each full storey.
		float cell_h=hall>.5?3.6:2.75;
		float rows=floor((size.y+.15)/cell_h);
		float cols=floor((size.x-.5)/(hall>.5?4.4:2.7));
		float cw=size.x/max(cols,1.);
		vec2 id=floor(UV/vec2(cw,cell_h));
		float yes=step(1.,cols)*step(id.y,rows-.5)*step(0.,UV.y);
		float chance=texture(variation,id*.137+floor(point.xz*.02)*.071+.03).r;
		float light=texture(variation,id*.235+point.xz*.0005).r;
		float luck=dice(id+floor(size*3.1));
		if(hall>.5)yes*=step(.5,chance)*step(rows-1.5,id.y);
		vec2 p=UV-(id+vec2(.5,hall>.5?.62:.57))*vec2(cw,cell_h);
		vec2 h=hall>.5?vec2(1.35,.5):vec2(.56,.66);
		// Ground floor: one door per house front.
		float door=(1.-hall)*yes*step(id.y,.5)*step(.72,chance)*step(2.5,cols);
		if(door>.5){p=UV-vec2((id.x+.5)*cw,1.06);h=vec2(.52,1.06);}
		float hole=box(p,h,aa)*yes;
		float trim=box(p,h+.11,aa)*yes*(1.-hole);
		float sill=(1.-door)*yes*box(p+vec2(0.,h.y+.045),vec2(h.x+.13,.045),aa);
		float under=(1.-door)*yes*box(p+vec2(0.,h.y+.17),vec2(h.x+.11,.085),aa)*(1.-sill);
		// The frame lies eleven centimetres behind the wall, the room far behind the glass.
		vec2 deep=p-into*.11;
		vec2 room=p-into*.75;
		float inside=box(deep,h,aa);
		vec2 f=abs(deep);
		float leaf=max(smoothstep(h.x-.065-aa,h.x-.065+aa,f.x),smoothstep(h.y-.065-aa,h.y-.065+aa,f.y));
		leaf=max(leaf,1.-smoothstep(.034-aa*.3,.034+aa,f.x));
		if(hall<.5)leaf=max(leaf,(1.-smoothstep(.02-aa*.3,.02+aa,abs(deep.y-.24)))*step(.5,luck));
		vec3 wood=mix(vec3(.70,.70,.68),vec3(.115,.062,.030),step(.66,luck));
		wood=mix(wood,vec3(.085,.09,.095),step(.88,luck));
		// Curtains left and right, a dim room with a bright far wall.
		float folds=.72+.28*sin(room.x*58.+sin(room.y*3.)*1.3);
		float cloth=smoothstep(h.x*.35,h.x*.44,abs(room.x)+.10*sin(room.y*4.+luck*6.))*step(.35,light)*(1.-hall);
		pane=mix(vec3(.010,.012,.013),vec3(.060,.052,.040),light*smoothstep(-h.y,h.y,room.y));
		pane=mix(pane,vec3(.34,.33,.30)*folds*(.5+.5*smoothstep(h.y,-h.y,deep.y)),cloth);
		// Some roller shutters are half down.
		float drop=h.y-2.*h.y*step(.62,dice(id.yx+7.))*fract(luck*5.3)*.85;
		float blind=(1.-door)*(1.-hall)*smoothstep(drop-aa,drop+aa,deep.y);
		vec3 slat=vec3(.50,.50,.47)*(.72+.28*smoothstep(.05,.35,abs(fract(deep.y*20.)-.5)));
		pane=mix(pane,wood,leaf*(1.-.75*away));
		pane=mix(pane,slat,blind);
		float solid=max(leaf,blind);
		if(door>.5){
			vec2 panel=abs(fract(vec2(deep.x/.52*.5+.5,deep.y/.72+.4))-.5);
			vec3 d=mix(vec3(.10,.055,.028),vec3(.17,.18,.19),step(.5,light));
			pane=d*(.72+.38*smoothstep(.34,.40,max(panel.x,panel.y)));
			float eye_=box(deep-vec2(0.,.55),vec2(.20,.27),aa);
			pane=mix(pane,vec3(.02,.025,.03),eye_);
			solid=1.-eye_;
		}
		// Side of the opening where the frame is hidden.
		vec3 reveal=base*.62;
		pane=mix(reveal,pane,inside);
		solid=mix(1.,solid,inside);
		glass=hole*(1.-solid)*(1.-.35*away);
		shade=mix(1.,mix(.55,.86,smoothstep(0.,.22,min(h.x-f.x,h.y-deep.y))),hole*(1.-away));
		base=mix(base,mix(vec3(.58,.58,.55),base*.60,step(.55,light)),trim*.75*(1.-hall));
		base*=1.-.38*under*(1.-away);
		base=mix(base,vec3(.40,.39,.37)*(.8+.3*q.r),sill);
		base=mix(base,pane,hole);
		tilt*=1.-hole;
		rough=mix(rough,mix(.05,.42,solid),hole);
		spec=mix(spec,mix(.75,.35,solid),hole);
		// Plinth, splash water, streaks below sills and eaves, sheet metal ribs on halls.
		float ground=1.-smoothstep(.42-aa,.42+aa,UV.y);
		base*=mix(1.,.50+.16*q.r,ground*(1.-hall)*(1.-hole));
		base*=mix(1.,.72+.28*smoothstep(.0,.55,UV.y+.5*(q.b-.5)),.8);
		float run=texture(variation,vec2(UV.x*.83,UV.y*.05)).g;
		base*=1.-.13*smoothstep(.45,.80,run)*(1.-hole)*(.4+.6*wide.b);
		float eaves=size.y-UV.y;
		shade*=mix(1.,.62,(1.-smoothstep(.05,.75,eaves))*step(0.,eaves)*(1.-hall));
		base=mix(base,base*vec3(.72,.80,.60),smoothstep(.52,.8,wide.g)*.35*(1.-smoothstep(.3,2.4,UV.y)));
		if(hall>.5){
			float rib=sin(UV.x*21.);
			base*=1.-.16*(1.-away)*smoothstep(.3,.9,rib);
			tilt.x+=.55*cos(UV.x*21.)*near*(1.-hole);
			rough=mix(.52+.2*q.r,rough,hole);
			metal=.25*(1.-hole);
		}
	}else if(COLOR.a>.07){
		// Flat roofs and sheet metal: long seams, stains.
		Scan r=scan_plain(BETON,UV*.3,ux*.3,uy*.3);
		base*=(.80+.34*q.r)*mix(vec3(1.),r.c/scan_mean(BETON),.5);
		float seam=cos(UV.x*9.);
		base*=1.-.18*(1.-away)*smoothstep(.9,.985,seam);
		tilt=r.n*.4+vec2(sin(UV.x*9.)*smoothstep(.75,.95,seam)*near,0.);
		rough=.62+.2*q.g;
	}else{
		// Curved pantiles: every row overlaps the next, moss and lichen in the lee.
		vec2 t=vec2(UV.x*3.6,UV.y*3.1);
		float row=floor(t.y);
		vec2 f=vec2(fract(t.x),fract(t.y));
		float luck=dice(vec2(floor(t.x),row));
		float lap=1.-smoothstep(.0,.16,f.y);
		float valley=1.-smoothstep(.0,.20,abs(f.x-.06));
		tilt.x=(-.46*cos(f.x*6.2832)+.14*cos(f.x*12.566))*near;
		tilt.y=(.95*lap-.12)*near;
		base*=mix(1.,.74+.46*luck,1.-away);
		base*=1.-(.50*lap+.34*valley)*(1.-away)*.9;
		base*=.84+.34*wide.r;
		float moss=smoothstep(.50,.78,.55*wide.g+.45*q.g+.10*lap);
		base=mix(base,vec3(.062,.070,.030)*(.7+.6*q.b),moss*.55);
		shade=1.-.45*max(lap,valley*.7)*(1.-away);
		rough=mix(.64,.92,moss)+.1*q.r;
	}
	float damp=wet*(1.-glass);
	ALBEDO=base*mix(1.,.66,damp);
	METALLIC=metal;
	SPECULAR=spec;
	ROUGHNESS=clamp(mix(rough,rough*.55,damp),.04,1.);
	AO=shade;
	AO_LIGHT_AFFECT=.55;
	NORMAL=normalize(nn+(tx*tilt.x+ty*tilt.y)*(1.-.8*away));
}
