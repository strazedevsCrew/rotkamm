shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D zweig_c : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D zweig_n : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 local_pos;

void vertex() {
    local_pos = VERTEX;
}

float rect(vec2 p, vec2 h, float radius) {
    vec2 d = abs(p)-h+radius;
    return 1.0-smoothstep(radius-.013, radius+.013, length(max(d,vec2(0.)))+min(max(d.x,d.y),0.));
}

// Additional distant horizon for stretches with no local reflection probe.
vec3 horizon(vec3 r) {
    float a = atan(r.x,r.z);
    float h = .07+.038*sin(7.*a)+.022*sin(26.*a)+.014*sin(61.*a)+.009*cos(137.*a);
    float sky = smoothstep(h-.028,h+.018,r.y);
    vec3 light = mix(vec3(.85,.96,1.),vec3(.19,.38,.69),smoothstep(.0,.73,r.y));
    light += .42*smoothstep(.35,.76,sin(a*4.+r.y*8.)*.55+.25*sin(19.*a)+.21*cos(33.*r.y));
    return mix(mix(vec3(.13,.129,.114),vec3(.028,.057,.046),smoothstep(-.19,.02,r.y)),light,sky);
}

void fragment() {
    int id = int(UV2.x+.5);
    vec2 st = UV;
    vec3 n = normalize(NORMAL);
    vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
    float grazing = pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),3.);
    vec3 col = vec3(.024,.027,.031);
    float rough = .63;
    float spec = .32;
    float metal = 0.;
    float coat = 0.;
    if (id==0) {
        col = COLOR.rgb;
        col *= mix(.36,.95,smoothstep(.04,.77,local_pos.y));
        col += horizon(r)*(.047+.152*grazing);
        coat = .83;
        rough = .275;
        metal = .23;
        spec = .39;
    } else if (id==1 || id==12 || id==13 || id==27) {
        vec2 p = st-.5;
        float glass = rect(p,vec2(.49,.455),id==1?.105:.066);
        vec2 q = vec2(id==1 ? p.x-.19 : abs(p.x)-.238,p.y);
        float seat = max(rect(q+vec2(.0,.300),vec2(.143,.205),.075),
                         rect(q+vec2(.0,.014),vec2(.072,.093),.039));
        float inside = .53+.47*smoothstep(-.48,.21,p.y);
        if (id==27) { seat = 0.; }
        col = mix(vec3(.007,.009,.012),vec3(.013,.023,.029)*inside*(1.-seat*.52)
            +horizon(r)*( .042+.142*grazing+.021*st.y)*(1.-seat*.105),glass);
        spec = .46;
        rough = .127;
        metal = .27;
    } else if (id==2) {
        col = vec3(.019,.020,.022)*(.52+.48*smoothstep(0.,.32,local_pos.y));
        rough = .8;
        spec = .19;
    } else if (id==3 || id==7 || id==15) {
        col = vec3(.56,.59,.63)*(id==15?.47:1.);
        metal = id==7?.96:.61;
        rough = id==7?.117:(id==3?.29:.48);
        if (id==7) { col += horizon(r)*.29; }
    } else if (id==4 || id==5) {
        vec2 p = st-.5;
        float inside = rect(p,vec2(.488,.47),.13);
        float stripe = rect(p-vec2(.01,.275),vec2(.45,.056),.054);
        float edge = rect(p-vec2(.411,.095),vec2(.04,.211),.04);
        float flutes = .83+.17*cos(157.*st.x);
        if (id==4) {
            float lens = length((p+vec2(.091,.059))*vec2(2.94,1.));
            float rim = smoothstep(.184,.212,lens)*(1.-smoothstep(.242,.27,lens));
            col = mix(vec3(.026,.039,.056),vec3(.25,.32,.38),smoothstep(-.35,.32,-p.y)*flutes);
            col += vec3(.59,.68,.77)*(rim+.35*step(lens,.155));
            col += vec3(.85,.94,1.)*max(stripe,edge);
        } else {
            col = vec3(.46,.005,.009)*flutes*(.59+.42*sin(st.y*14.));
            col += vec3(.54,.022,.008)*max(stripe,edge);
            col += vec3(.48,.4,.32)*rect(p+vec2(.25,.187),vec2(.208,.067),.03);
        }
        col = mix(vec3(.009,.011,.014),col,inside);
        rough = .17;
        coat = .77;
    } else if (id==8) {
        col = vec3(.781,.79,.78);
        rough = .39;
    } else if (id==9 || id==25) {
        col = vec3(.007,.008,.010);
        spec = .11;
    } else if (id==10) {
        col = st.x<.065 ? vec3(.014,.036,.204) : vec3(.8,.805,.76);
    } else if (id==11) {
        float slat = smoothstep(.66,.93,cos(local_pos.y*213.));
        col = vec3(.006,.008,.011)+vec3(.036)*slat;
        spec = .17;
    } else if (id==14) {
        col = vec3(.54,.59,.63);
        rough = .21;
    } else if (id==16) {
        float u = local_pos.z*158.+local_pos.x*3.4+local_pos.y*128.;
        col = vec3(.29,.156,.068)*(.95+.092*sin(u+sin(u*.15)*1.7)+.073*cos(3.2*u));
    } else if (id==17) {
        col = vec3(.62,.018,.011);
    } else if (id==18) {
        col = vec3(.98,.55,.013);
    } else if (id==19) {
        col = vec3(.026,.22,.46);
    } else if (id==20) {
        col = vec3(.042,.114,.024);
    } else if (id==21) {
        vec4 leaf = texture(zweig_c,st);
        if (leaf.a<.36) { discard; }
        vec3 detail = texture(zweig_n,st).rgb;
        n = normalize(n+vec3((detail.xy-.5)*.81,0.));
        col = leaf.rgb;
        BACKLIGHT = col*detail.b*.53;
        rough = .91;
        spec = .13;
    } else if (id==22) {
        vec2 d = vec2(st.x+st.y,st.x-st.y)*16.;
        vec2 line = abs(fract(d)-.5);
        if (min(line.x,line.y)>.05) { discard; }
        col = vec3(.148,.18,.159);
    } else if (id==23) {
        float straw = fract(sin(dot(floor(st*vec2(78.,210.)),vec2(71.37,11.31)))*3547.);
        col = vec3(.55,.356,.127)*(.69+.57*straw);
        rough = .92;
    } else if (id==24) {
        col = vec3(.96,.18,.012);
    } else if (id==26) {
        col = vec3(.039,.108,.125);
    } else if (id==28) {
        col = fract(local_pos.x*2.01)<.48 ? vec3(.72,.012,.008):vec3(.86);
    } else if (id==30 || id==31) {
        vec2 p = (st-.5)*(id==31 ? 3.21 : 2.);
        float d = length(p);
        float spoke = smoothstep(.12,.38,cos(atan(p.y,p.x)*7.+.38*d));
        float rim = max(spoke,max(1.-smoothstep(.19,.32,d),smoothstep(.81,.914,d)));
        col = mix(vec3(.047),vec3(.436,.46,.49),rim);
        col = mix(col,vec3(.016),smoothstep(.93,1.,d));
        rough = .44;
        metal = .44;
    } else if (id==29) {
        col = vec3(.247,.292,.142);
    }
    NORMAL = n;
    ALBEDO = col*UV2.y*(1.-wet*.16);
    ROUGHNESS = mix(rough,max(.105,rough*.51),wet);
    SPECULAR = mix(spec,.54,wet);
    METALLIC = metal;
    CLEARCOAT = max(coat,wet*.51);
    CLEARCOAT_ROUGHNESS = .18-wet*.074;
}
