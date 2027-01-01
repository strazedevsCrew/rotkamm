extends RefCounted

# A shared local wind field for rain, tyre spray, radiator steam and loose parts.
# XZ are world-space metres, seconds. Air in the tunnel is mostly still.
static func wind(time:float,wet:float,cover:float=0.)->Vector3:
	var gust=sin(.713*time)*.39+sin(1.6*time+.42)*.223+sin(.182*time)
	return Vector3(1.98+wet*2.15+.81*gust,.048+.061*gust,-1.05-.64*wet+.51*sin(.66*time))*(1.-cover*.962)

static func airflow(d,time:float,wet:float,cover:float)->Vector3:
	return wind(time,wet,cover)-Vector3(d.velocity.x,0.,d.velocity.y)*(1.-d.draft*.161)

