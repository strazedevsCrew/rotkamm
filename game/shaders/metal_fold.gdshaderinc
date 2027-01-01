// Localised finishing dents shared between base paint and abrasion overlays.
// Points are relative to the body, even while the suspension and car move.
uniform vec4 dents[10];
uniform vec3 impact_dirs[10];
uniform int dent_count=0;
vec3 finish_fold(vec3 p){
	vec3 delta=vec3(0.);
	for(int i=0;i<dent_count;i++){
		vec4 d=dents[i];
		vec3 n=impact_dirs[i];
		vec3 v=p-d.xyz;
		vec3 tangent=vec3(n.z,0.,-n.x);
		float u=dot(v,tangent);
		float h=v.y+.05*sin(u*3.1+d.z*.4);
		vec3 q=vec3(u/(.178+.27*d.w),h/(.103+.177*d.w),dot(v,n)/(.36+d.w*.415));
		float r=dot(q,q);
		float bowl=1.-smoothstep(.0,1.1,r);
		float rim=1.-smoothstep(.0,.36,abs(r-.866));
		float ridge=(1.-smoothstep(.0,.085,abs(h-.087*u)))*bowl;
		vec3 fold=-n*d.w*(.034*bowl-.008*rim+.019*ridge);
		fold.y-=.012*h*d.w*bowl;
		if(dot(fold,fold)>dot(delta,delta))delta=fold;
	}
	return delta;
}

