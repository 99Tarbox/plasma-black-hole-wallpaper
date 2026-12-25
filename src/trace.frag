//@include uniforms
layout(std140,binding=0) uniform buf{
    mat4 qt_Matrix; float qt_Opacity;
    int  slot;        // 0,1,2 = nth crossing of the disk plane; 3 = sky
    float spin;       // a/M
    float camR;       // camera distance, M
    float incl;       // angle from the spin axis, rad
    float roll;       // camera roll, rad
    float tanHalf;    // tan(half horizontal field of view)
    float rIn;        // ISCO
    float rOut;
    float fMax;       // peak Page-Thorne flux, for normalising
    vec2 res;
    vec2 shift;       // hole position offset, in half-widths
    int  aa;          // rays per pixel side
    int  aaEdge;      // the same on thin rings and edges
    float row0;       // this strip: first row, number of rows
    float rows;
    float inner;      // 1 = also keep the zone between the disk and the horizon (for the visiting star)
};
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

float pageThorne(float r,float a){          // Page & Thorne 1974, eq. 15n, over r
    float x=sqrt(r),x0=sqrt(rIn),k=acos(a);
    float x1=2.0*cos((k-3.14159265)/3.0),x2=2.0*cos((k+3.14159265)/3.0),x3=-2.0*cos(k/3.0);
    float b=x-x0-1.5*a*log(x/x0)
      -3.0*(x1-a)*(x1-a)/(x1*(x1-x2)*(x1-x3))*log((x-x1)/(x0-x1))
      -3.0*(x2-a)*(x2-a)/(x2*(x2-x1)*(x2-x3))*log((x-x2)/(x0-x2))
      -3.0*(x3-a)*(x3-a)/(x3*(x3-x1)*(x3-x2))*log((x-x3)/(x0-x3));
    return max(1.5*b/(x*x*(x*x*x-3.0*x+2.0*a)),0.0)/r;
}
// Energy, in its own frame, of light meeting gas that slid off the disk's inner edge and falls freely: it keeps
// the energy and spin of the last stable orbit. kr = dr/dlambda of the traced (time-reversed) ray.
float plunge(float r,float E,float Lz,float kr){
    float s0=sqrt(rIn), i15=spin/(rIn*s0), q=1.0/sqrt(1.0-3.0/rIn+2.0*i15);
    float E0=(1.0-2.0/rIn+i15)*q, L0=s0*(1.0-2.0*i15+spin*spin/(rIn*rIn))*q, a2=spin*spin, D=r*r-2.0*r+a2;
    float ut=((r*r+a2+2.0*a2/r)*E0-2.0*spin/r*L0)/D, up=((1.0-2.0/r)*L0+2.0*spin/r*E0)/D, m=L0-spin*E0;
    float ur=sqrt(max(E0*E0-1.0+2.0/r-(L0*L0-a2*(E0*E0-1.0))/(r*r)+2.0*m*m/(r*r*r),0.0));
    return E*ut-Lz*up-r*r/D*kr*ur;
}
// returns: slot<3 -> (r, phi+Omega*delay, g*T/Tpeak, hit) ; slot 3 -> (direction, escaped)
vec4 trace(vec2 uv){
    float a=-spin, si=sin(incl), ci=cos(incl);
    vec3 x=camR*vec3(si,0,ci);
    vec3 fw=-vec3(si,0,ci), rt=vec3(0,1,0), up=vec3(-ci,0,si);
    float cr=cos(roll),sr=sin(roll); uv=vec2(cr*uv.x+sr*uv.y,cr*uv.y-sr*uv.x);
    vec3 n=normalize(fw+tanHalf*(uv.x*rt+uv.y*up));
    // orthonormal frame of a static observer
    float r,f; vec3 lv; ksField(x,a,r,f,lv); vec4 l=vec4(1.0,lv);
    vec4 e0=vec4(1.0/sqrt(1.0-f),0,0,0);
    vec4 e1=vec4(0,fw),e2=vec4(0,rt),e3=vec4(0,up);
    e1+=gdot(e1,e0,f,l)*e0; e1/=sqrt(gdot(e1,e1,f,l));
    e2+=gdot(e2,e0,f,l)*e0; e2-=gdot(e2,e1,f,l)*e1; e2/=sqrt(gdot(e2,e2,f,l));
    e3+=gdot(e3,e0,f,l)*e0; e3-=gdot(e3,e1,f,l)*e1; e3-=gdot(e3,e2,f,l)*e2; e3/=sqrt(gdot(e3,e3,f,l));
    vec4 k=e0+dot(n,fw)*e1+dot(n,rt)*e2+dot(n,up)*e3;
    float kl=dot(l,k);
    vec3 p=k.yzw+f*kl*lv; float E=k.x-f*kl;
    float Lz=-(x.x*p.y-x.y*p.x);            // of the real, incoming photon
    float rh=1.0+sqrt(1.0-a*a), t=0.0; int cross_=0;
    for(int i=0;i<700;i++){
        vec3 d1,d2,d3,d4,q1,q2,q3,q4; float t1,t2,t3,t4;
        r=ksRadius(x,a);
        float h=min(0.045*r,0.35+0.045*max(r-6.0,0.0))*(r<5.0?0.6:1.0);
        deriv(x,p,E,a,d1,q1,t1);
        deriv(x+0.5*h*d1,p+0.5*h*q1,E,a,d2,q2,t2);
        deriv(x+0.5*h*d2,p+0.5*h*q2,E,a,d3,q3,t3);
        deriv(x+h*d3,p+h*q3,E,a,d4,q4,t4);
        vec3 nx=x+h/6.0*(d1+2.0*d2+2.0*d3+d4), np=p+h/6.0*(q1+2.0*q2+2.0*q3+q4);
        float nt=t+h/6.0*(t1+2.0*t2+2.0*t3+t4);
        if(x.z*nx.z<0.0||(nx.z==0.0&&x.z!=0.0)){
            if(cross_==slot){
                vec3 v1; vec3 dum; float tt; deriv(nx,np,E,a,v1,dum,tt);
                float s=x.z/(x.z-nx.z);     // Hermite root for z=0
                for(int j=0;j<4;j++){
                    float s2=s*s,s3=s2*s;
                    float z=(2.*s3-3.*s2+1.)*x.z+(s3-2.*s2+s)*h*d1.z+(3.*s2-2.*s3)*nx.z+(s3-s2)*h*v1.z;
                    float dz=(6.*s2-6.*s)*(x.z-nx.z)+(3.*s2-4.*s+1.)*h*d1.z+(3.*s2-2.*s)*h*v1.z;
                    s=clamp(s-z/dz,0.0,1.0);
                }
                float s2=s*s,s3=s2*s;
                vec2 c=(2.*s3-3.*s2+1.)*x.xy+(s3-2.*s2+s)*h*d1.xy+(3.*s2-2.*s3)*nx.xy+(s3-s2)*h*v1.xy;
                float rc=sqrt(max(dot(c,c)-a*a,0.0));
                if(rc>=rOut||rc<=(inner>0.5?rh*1.02:rIn)) return vec4(0);
                // gas on circular Kerr orbits: exact Doppler + gravitational shift
                float sq=rc*sqrt(rc), Om=1.0/(sq+spin);
                float ut=(sq+spin)/sqrt(rc*rc*rc-3.0*rc*rc+2.0*spin*sq);
                float g, T=1.0;                 // with inner on, only the shift g is stored
                if(rc>rIn){ g=1.0/(ut*(E-Om*Lz)); if(inner<0.5) T=pow(pageThorne(rc,spin)/fMax,0.25); }
                else { vec3 w=mix(d1,v1,s); g=1.0/max(plunge(rc,E,Lz,dot(c,w.xy)/rc),0.2); }
                return vec4(rc,atan(c.y,c.x)+Om*(mix(t,nt,s)-camR),g*T,1.0);
            }
            cross_++;
        }
        x=nx;p=np;t=nt;
        r=ksRadius(x,a);
        if(r<rh*1.01) return vec4(0);
        if(r>camR*1.3&&dot(x,d4)>0.0){
            if(slot<3) return vec4(0);
            return vec4(normalize(d4),1.0);
        }
    }
    return vec4(0);
}
float spread;         // how much the radius varies within the pixel
vec4 sampleGrid(vec2 px,int AA){
    vec4 acc=vec4(0); float ref=0.0, lo=1e9, hi=0.0;
    for(int j=0;j<AA;j++)for(int i=0;i<AA;i++){
        vec2 q=(px+(vec2(i,j)+0.5)/float(AA))/res;
        vec2 uv=vec2(q.x*2.0-1.0,(1.0-2.0*q.y)*res.y/res.x)-shift;
        vec4 v=trace(uv);
        if(v.w>0.0){
            if(slot<3){ if(acc.w==0.0)ref=v.y; v.y=ref+mod(v.y-ref+3.14159265,6.2831853)-3.14159265; }
            acc+=v; lo=min(lo,v.x); hi=max(hi,v.x);
        }
    }
    if(acc.w>0.0) acc=vec4(slot<3?acc.xyz/acc.w:normalize(acc.xyz),acc.w/float(AA*AA));
    spread=hi-lo;
    return acc;
}
void main(){
    vec2 px=floor(vec2(qt_TexCoord0.x*res.x,row0+qt_TexCoord0.y*rows));
    vec4 v=sampleGrid(px,aa);
    if(v.w>0.0&&(v.w<1.0||(inner>0.5&&slot<3&&spread>0.6))) v=sampleGrid(px,aaEdge);  // thin rings and edges
    fragColor=v;
}
