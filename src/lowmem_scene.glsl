// Stars sit in the cells of a cube map, one per cell at most.
void cell(vec3 d,out int face,out vec2 uv,out float a){
    vec3 b=abs(d); float m;
    if(b.x>=b.y&&b.x>=b.z){m=d.x;uv=d.yz/b.x;face=0;a=b.x;} else if(b.y>=b.z){m=d.y;uv=d.xz/b.y;face=1;a=b.y;} else {m=d.z;uv=d.xy/b.z;face=2;a=b.z;}
    if(m<0.0)face+=3;
}
bool near(int face,vec2 uv,float reach,float N,float dens,int seed){      // could a star light this pixel?
    vec2 g=uv*N, c=floor(g); vec3 h=hash3(ivec3(ivec2(c),face*16+seed)); vec2 away=abs(0.1+0.8*h.xy-g+c);
    return h.z<=dens&&max(away.x,away.y)<reach*N;
}
vec3 stars(vec3 d,int face,vec2 uv,vec3 dx,vec3 dy,float pix,float N,float dens,float gain,int seed){
    ivec2 c=ivec2(floor(uv*N)); vec3 h=hash3(ivec3(c,face*16+seed));
    if(h.z>dens) return vec3(0);
    vec2 s=(vec2(c)+0.1+0.8*h.xy)/N; float sg=face>2?-1.0:1.0;
    vec3 sd=face%3==0?vec3(sg,s):(face%3==1?vec3(s.x,sg,s.y):vec3(s,sg));
    vec3 del=normalize(sd)-d;
    // offset of the star in SCREEN pixels, through the lens mapping
    float A=dot(dx,dx),B=dot(dx,dy),C=dot(dy,dy),det=A*C-B*B;
    if(det<=0.0) return vec3(0);
    float u=dot(del,dx),v=dot(del,dy); vec2 q=vec2(C*u-B*v,A*v-B*u)/det;
    float sig=0.70*max(min(res.x/2560.0,res.y/1440.0),1.0), e=0.5*dot(q,q)/(sig*sig);
    if(e>15.0) return vec3(0);                    // far below one display step
    vec3 h2=hash3(ivec3(c,face*16+seed+7));
    float area=sqrt(det), mag=min(pix*pix/area,12.0);     // gravitational magnification
    float fade=1.0-smoothstep(0.02,0.09,sqrt(max(A,C))*N);
    fade*=smoothstep(0.004,0.03,det/(A*C));       // at a caustic the linear lens map breaks down
    float flux=gain*0.050/pow(h2.x+0.012,1.35);           // few bright, many faint
    vec3 tint=blackbody(mix(3300.0,14000.0,h2.y*h2.y));
    return tint/max(dot(tint,vec3(0.2126,0.7152,0.0722)),1e-6)*flux*mag*fade*exp(-e);
}
vec3 rot(vec3 d){ float c=cos(orbit),s=sin(orbit); return vec3(c*d.x-s*d.y,s*d.x+c*d.y,d.z); }
struct Tap{ ivec2 x,y; vec2 f; };
struct Val{ vec4 v,dc,dr; bool ok; };          // value, d/dcolumn, d/drow
Tap tapAt(int cols,float col,float row,int lo,int hi){
    Tap t; float x=floor(col),y=clamp(floor(row),float(lo),float(hi)-1.0);
    t.x=(ivec2(0,1)+int(x))&(cols-1); t.y=ivec2(0,1)+int(y); t.f=vec2(col-x,clamp(row-y,0.0,1.0)); return t;
}
Val blend(sampler2D m,Tap t){
    Val o; vec4 a=texelFetch(m,ivec2(t.x.x,t.y.x),0),b=texelFetch(m,ivec2(t.x.y,t.y.x),0),c=texelFetch(m,ivec2(t.x.x,t.y.y),0),d=texelFetch(m,ivec2(t.x.y,t.y.y),0);
    vec4 p=b-a,q=d-c; o.dc=mix(p,q,t.f.y); a+=p*t.f.x; c+=q*t.f.x; o.dr=c-a; o.v=a+o.dr*t.f.y;
    o.ok=o.v.w>0.9999; return o;               // for disk crossings w is 1 only if all four are hits
}
float pageThorne(float r){                     // Page & Thorne 1974, eq. 15n, relative to its peak
    float x=sqrt(r); vec3 k=ptC.xyz*log((x-ptX.xyz)/(ptX.w-ptX.xyz));
    return max(1.5*(x-ptX.w-1.5*spin*log(x/ptX.w)-k.x-k.y-k.z)/(x*x*(x*x*x-3.0*x+2.0*spin)),0.0)/r*ptC.w;
}
struct Hit{ vec4 h,fp; };                      // sums of (r, phase, g*T/Tpeak, weight) and of their change per pixel
// add one sample; gc, gr: change of table column / row per screen pixel; sub: sample size in pixels
void gather(inout Hit o,Val v,float Lz,vec2 gc,vec2 gr,float sub){
    vec2 c=v.v.xy; float c2=dot(c,c), r=sqrt(max(c2-spin*spin,0.0));
    if(r<=rIn||r>rOut*1.2) return;
    vec4 X=v.dc*gc.x+v.dr*gr.x, Y=v.dc*gc.y+v.dr*gr.y;
    float sq=r*sqrt(r), Om=1.0/(sq+spin), tau=v.v.z, dOm=-1.5*sqrt(r)*Om*Om*tau;
    vec2 dr=vec2(dot(c,X.xy),dot(c,Y.xy))/r, dph=vec2(c.x*X.y-c.y*X.x,c.x*Y.y-c.y*Y.x)/c2+dOm*dr+Om*vec2(X.z,Y.z);
    float w=clamp((rOut-r)/max(length(dr)*sub,1e-5)+0.5,0.0,1.0)*sub; if(w<=0.0) return;
    // gas on circular Kerr orbits: exact Doppler + gravitational shift
    float ut=(sq+spin)/sqrt(r*r*r-3.0*r*r+2.0*spin*sq), gT=pow(pageThorne(r),0.25)/(ut*(energy-Om*Lz));
    float ph=atan(c.y,c.x)+Om*tau;
    if(o.h.w>0.0){ float ref=o.h.y/o.h.w; ph=ref+mod(ph-ref+0.5*TAU,TAU)-0.5*TAU; }
    o.h+=vec4(r,ph,gT,1.0)*w; o.fp+=vec4(dr.x,dph.x,dr.y,dph.y)*w;
}
void addSample(inout Hit s0,inout Hit s1,inout Hit s2,float rho,float edgeR,float col,int cols,vec2 gc,vec2 gq,float sub){
    float d=rho/edgeR-1.0, m=max(abs(d),DMIN), u=log(m)-UMIN; bool outside=d>0.0;
    Tap t=tapAt(cols,col,outside?u/HE:IA*u+IB*m+float(NE),outside?0:NE,outside?NE-1:NE+NI-1);
    vec2 gr=outside?gq/(m*HE):-gq*(IA/m+IB);
    float Lz=blend(rays,t).v.w;
    Val h=blend(hit0,t); if(h.ok) gather(s0,h,Lz,gc,gr,sub);
    if(m<1.5){ h=blend(hit1,t); if(h.ok) gather(s1,h,Lz,gc,gr,sub); }      // the repeat images hug the shadow
    if(m<0.25){ h=blend(hit2,t); if(h.ok) gather(s2,h,Lz,gc,gr,sub); }
}
vec4 disk(Hit s,int oct){
    if(s.h.w<=0.0) return vec4(0);
    float r=s.h.x/s.h.w, ph=s.h.y/s.h.w+orbit, gT=s.h.z/s.h.w; vec4 fp=s.fp/s.h.w;
    // no fine detail where the next pixel already misses the disk
    if(r+fp.x<=rIn||r+fp.x>=rOut) fp.xy=vec2(r);
    if(r+fp.z<=rIn||r+fp.z>=rOut) fp.zw=vec2(r);
    float n=(layA.z*turb(r,ph,layA,oct,fp)+layB.z*turb(r,ph,layB,oct,fp))/sqrt(layA.z*layA.z+layB.z*layB.z);
    float edge=1.0-smoothstep(rOut*0.50,rOut,r-n*rOut*0.30);
    float T=tempK*gT*(1.0+0.35*n);
    float dens=clamp(0.80+2.6*n,0.05,1.6);
    float al=(1.0-exp(-3.2*dens))*edge*smoothstep(rIn,rIn*1.04,r);
    return vec4(blackbody(T)*dens*al,al)*s.h.w;
}
vec3 shade(vec2 pos){                          // pos in full-resolution pixels
    float px=2.0*tanHalf/res.x, cr=cos(roll), sr=sin(roll);
    vec2 uv=vec2(pos.x/res.x*2.0-1.0,(1.0-2.0*pos.y/res.y)*res.y/res.x)-shift;
    vec2 p=tanHalf*vec2(cr*uv.x+sr*uv.y,cr*uv.y-sr*uv.x)-vec2(centre,0), wx=px*vec2(cr,-sr), wy=px*vec2(-sr,-cr);
    if(dot(p,p)<1e-14) p=vec2(1e-7,0);         // the angle has no value at the exact centre
    float rho=length(p), ncol=float(textureSize(hit0,0).x);
    vec2 gRho=vec2(dot(p,wx),dot(p,wy))/rho;
    float y=p.y/flat_, tq=atan(y,p.x), tk=1.0/(flat_*(p.x*p.x+y*y)); vec2 gT=vec2(p.x*wx.y-p.y*wx.x,p.x*wy.y-p.y*wy.x)*tk;
    float col=fract(tq/TAU)*ncol-0.5; vec2 gc=gT*ncol/TAU;
    int cols=int(ncol), c0=int(floor(col)); float e0=texelFetch(edgeMap,ivec2(c0&(cols-1),0),0).x, e1=texelFetch(edgeMap,ivec2((c0+1)&(cols-1),0),0).x;
    float edgeR=mix(e0,e1,col-floor(col)); vec2 gq=gRho/edgeR-rho*(e1-e0)*gc/(edgeR*edgeR);
    // near the shadow edge the image folds up within a pixel: take several samples across it
    float off=(rho-edgeR)/px;
    Hit s0,s1,s2; s0.h=s0.fp=s1.h=s1.fp=s2.h=s2.fp=vec4(0);
    if(abs(off)<6.0){
        for(int s=0;s<6;s++) addSample(s0,s1,s2,rho+((float(s)+0.5)/6.0-0.5)*px,edgeR,col,cols,gc,gq,1.0/6.0);
    } else addSample(s0,s1,s2,rho,edgeR,col,cols,gc,gq,1.0);
    vec4 o=disk(s0,6);
    if(o.a<0.999) o+=(1.0-o.a)*disk(s1,5);
    if(o.a<0.999) o+=(1.0-o.a)*disk(s2,3);
    vec3 c=o.rgb*exposure/dot(blackbody(tempK),vec3(0.2126,0.7152,0.0722));
    float open=clamp(off+0.5,0.0,1.0);         // part of the pixel outside the shadow
    if(open>0.0&&o.a<0.995){
        float d=max(rho/edgeR-1.0,DMIN); vec2 gr=gq/(d*HE);
        Tap t=tapAt(cols,col,(log(d)-UMIN)/HE,0,NE-1);
        Val v=blend(rays,t); vec3 dir=rot(normalize(v.v.xyz)), dx=rot(v.dc.xyz*gc.x+v.dr.xyz*gr.x), dy=rot(v.dc.xyz*gc.y+v.dr.xyz*gr.y);
        int face; vec2 cuv; float a; cell(dir,face,cuv,a);
        // most of the sky is empty
        float reach=5.6*0.70*max(min(res.x/2560.0,res.y/1440.0),1.0)*sqrt(dot(dx,dx)+dot(dy,dy))/(a*a);
        if(oled<0.5||oled>1.5||near(face,cuv,reach,26.0,0.55,1)||near(face,cuv,reach,61.0,0.6,2)||near(face,cuv,reach,113.0,0.6,3)){
            vec3 k=stars(dir,face,cuv,dx,dy,px,26.0,0.55,1.0,1)+stars(dir,face,cuv,dx,dy,px,61.0,0.6,0.30,2)+stars(dir,face,cuv,dx,dy,px,113.0,0.6,0.12,3);
            if(oled<0.5||oled>1.5){
                float lod=log2(max(max(length(dx),length(dy)),1e-9)*float(textureSize(skyMap,0).x)*0.5/6.2831853);
                vec2 suv=vec2(atan(dir.y,dir.x)/6.2831853+0.5,acos(clamp(dir.z,-1.0,1.0))/3.14159265);
                vec3 cloud=pow(max(textureLod(skyMap,suv,clamp(lod,0.0,8.0)).rgb,vec3(0)),vec3(1.7))*0.045;
                if(oled>1.5) cloud*=smoothstep(0.06,0.18,pow(max(max(cloud.r,cloud.g),cloud.b),1.0/2.2));     // only the brighter ones
                k+=cloud;
            }
            c+=k*open*(1.0-o.a);
        }
    }
    return min(c,vec3(200.0));
}
