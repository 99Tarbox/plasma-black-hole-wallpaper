// Kerr metric, ingoing Kerr-Schild coordinates: g = eta + f l l.
// Light reaching the camera is traced as a FUTURE-directed ray in the time-reversed
// hole (spin -> -a): same path in space, and regular all the way through the horizon.
float ksRadius(vec3 x,float a){
    float b=dot(x,x)-a*a;
    return sqrt(max(0.5*(b+sqrt(b*b+4.0*a*a*x.z*x.z)),1e-6));
}
void ksField(vec3 x,float a,out float r,out float f,out vec3 l){
    r=ksRadius(x,a); float W=r*r+a*a;
    f=2.0*r*r*r/(r*r*r*r+a*a*x.z*x.z);
    l=vec3((r*x.x+a*x.y)/W,(r*x.y-a*x.x)/W,x.z/r);
}
// Hamilton's equations for H = 1/2 g^{mn} p_m p_n, energy E = -p_t
void deriv(vec3 x,vec3 p,float E,float a,out vec3 dx,out vec3 dp,out float dt){
    float r=ksRadius(x,a), r2=r*r, a2=a*a, W=r2+a2, D=r2*r2+a2*x.z*x.z, S=D/r2;
    float f=2.0*r*r2/D;
    vec3 l=vec3((r*x.x+a*x.y)/W,(r*x.y-a*x.x)/W,x.z/r);
    vec3 dr=vec3(r*x.x/S,r*x.y/S,W*x.z/(r*S));
    vec3 df=6.0*r2*dr/D-2.0*r*r2*(4.0*r*r2*dr+vec3(0,0,2.0*a2*x.z))/(D*D);
    float q=x.x*p.x+x.y*p.y, N=r*q+a*(x.y*p.x-x.x*p.y);
    vec3 dlp=(q*dr+vec3(r*p.x-a*p.y,r*p.y+a*p.x,0.0))/W-N*2.0*r*dr/(W*W)
            +vec3(0,0,p.z/r)-x.z*p.z*dr/r2;
    float P=E+dot(l,p);
    dx=p-f*P*l; dp=0.5*P*P*df+f*P*dlp; dt=E+f*P;
}
float gdot(vec4 u,vec4 v,float f,vec4 l){ return dot(u.yzw,v.yzw)-u.x*v.x+f*dot(l,u)*dot(l,v); }
