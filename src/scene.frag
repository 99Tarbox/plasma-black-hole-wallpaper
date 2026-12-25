//@include uniforms
layout(std140,binding=0) uniform buf{
    mat4 qt_Matrix; float qt_Opacity;
    vec2 res;
    float tanHalf; float rIn; float rOut; float spin;
    float tempK;      // peak disk temperature
    float exposure;
    float orbit;      // camera azimuth, wrapped
    vec4 layA;        // age, seed, weight, - : two generations of turbulence
    vec4 layB;
    float skyGain;
    float oled;       // 0 = off, 1 = true black, 2 = softer
    float dbg;        // tests only
};
layout(binding=1) uniform sampler2D hit0;
layout(binding=2) uniform sampler2D hit1;
layout(binding=3) uniform sampler2D hit2;
layout(binding=4) uniform sampler2D rays;
layout(binding=5) uniform sampler2D skyMap;
//@include noise
//@include blackbody
float vn(vec2 p,int per,int seed){     // value noise, periodic in y
    vec2 fl=floor(p),f=p-fl; f=f*f*(3.0-2.0*f); ivec2 i=ivec2(fl);
    int y0=((i.y%per)+per)%per, y1=(y0+1)%per;
    return mix(mix(hash3(ivec3(i.x,y0,seed)).x,hash3(ivec3(i.x+1,y0,seed)).x,f.x),
               mix(hash3(ivec3(i.x,y1,seed)).x,hash3(ivec3(i.x+1,y1,seed)).x,f.x),f.y);
}
float turb(float r,float ph,vec4 L,int oct,vec4 fp){
    // each radius turns at its own Kerr orbital rate, so blobs shear into spirals
    float Om=1.0/(r*sqrt(r)+spin), y=fract((ph-Om*L.x)/6.2831853), x=log(r)*7.0;
    float s=0.0,w=0.5,tot=0.0; int per=9;
    // pixel footprint in noise space, including the shear, so fine detail fades instead of flickering
    float dOm=-1.5*sqrt(r)*Om*Om; vec2 dph=fp.yw-dOm*L.x*fp.xz;
    float fx=length(fp.xz)*7.0/r, fy=length(dph)/6.2831853;
    for(int i=0;i<oct;i++){ float k=1.0-smoothstep(0.35,1.0,max(fx,fy*float(per))); if(k>0.0) s+=w*k*(vn(vec2(x,y*float(per)),per,int(L.y)*8+i)-0.5); tot+=w; x=x*2.1+5.3; fx*=2.1; per*=2; w*=0.62; }
    return s/tot;
}
vec4 foot(sampler2D m,ivec2 p,vec4 h,ivec2 mx){
    vec4 u=texelFetch(m,p.x<mx.x?p+ivec2(1,0):p-ivec2(1,0),0), v=texelFetch(m,p.y<mx.y?p+ivec2(0,1):p-ivec2(0,1),0);
    vec2 a=u.w>0.0?u.xy-h.xy:vec2(h.x), b=v.w>0.0?v.xy-h.xy:vec2(h.x);
    a.y-=6.2831853*round(a.y/6.2831853); b.y-=6.2831853*round(b.y/6.2831853);
    return vec4(a,b);
}
vec4 disk(vec4 h,int oct,vec4 fp){
    float r=h.x, ph=h.y+orbit;
    float n=(layA.z*turb(r,ph,layA,oct,fp)+layB.z*turb(r,ph,layB,oct,fp))/sqrt(layA.z*layA.z+layB.z*layB.z);
    float edge=smoothstep(rOut,rOut*0.50,r-n*rOut*0.30);
    float T=tempK*h.z*(1.0+0.35*n);
    float dens=clamp(0.80+2.6*n,0.05,1.6);
    float al=(1.0-exp(-3.2*dens))*edge*smoothstep(rIn,rIn*1.04,r);
    return vec4(blackbody(T)*dens*al,al)*h.w;
}
vec3 stars(vec3 d,vec3 dx,vec3 dy,float pix,float N,float dens,float gain,int seed){
    vec3 a=abs(d); int face; vec2 uv; float m;
    if(a.x>=a.y&&a.x>=a.z){m=d.x;uv=d.yz/a.x;face=0;} else if(a.y>=a.z){m=d.y;uv=d.xz/a.y;face=1;} else {m=d.z;uv=d.xy/a.z;face=2;}
    if(m<0.0)face+=3;
    ivec2 c=ivec2(floor(uv*N)); vec3 h=hash3(ivec3(c,face*16+seed)), h2=hash3(ivec3(c,face*16+seed+7));
    if(h.z>dens) return vec3(0);
    vec2 s=(vec2(c)+0.1+0.8*h.xy)/N; float sg=m<0.0?-1.0:1.0;
    vec3 sd=face%3==0?vec3(sg,s):(face%3==1?vec3(s.x,sg,s.y):vec3(s,sg));
    vec3 del=normalize(sd)-d;
    // offset of the star in SCREEN pixels, through the lens mapping
    float A=dot(dx,dx),B=dot(dx,dy),C=dot(dy,dy),det=A*C-B*B;
    if(det<=0.0) return vec3(0);
    float u=dot(del,dx),v=dot(del,dy); vec2 q=vec2(C*u-B*v,A*v-B*u)/det;
    float area=sqrt(det), mag=min(pix*pix/area,12.0);     // gravitational magnification
    float fade=1.0-smoothstep(0.02,0.09,sqrt(max(A,C))*N);
    fade*=smoothstep(0.004,0.03,det/(A*C));       // at a caustic the linear lens map breaks down
    float flux=gain*0.050/pow(h2.x+0.012,1.35);           // few bright, many faint
    float sig=0.70*max(min(res.x/2560.0,res.y/1440.0),1.0);
    return blackbody(mix(3300.0,14000.0,h2.y*h2.y))/max(dot(blackbody(mix(3300.0,14000.0,h2.y*h2.y)),vec3(0.2126,0.7152,0.0722)),1e-6)
          *flux*mag*fade*exp(-0.5*dot(q,q)/(sig*sig));
}
vec3 rot(vec3 d){ float c=cos(orbit),s=sin(orbit); return vec3(c*d.x-s*d.y,s*d.x+c*d.y,d.z); }
void main(){
    ivec2 px=ivec2(qt_TexCoord0*res), mx=ivec2(res)-1;
    vec4 a=texelFetch(hit0,px,0),b=texelFetch(hit1,px,0),c=texelFetch(hit2,px,0),s=texelFetch(rays,px,0);
    if(dbg>0.5){ vec4 q=dbg<1.5?s:(dbg<2.5?a:b);
        fragColor=dbg<1.5?vec4(s.xyz*0.5+0.5,1.0)*vec4(vec3(s.w>0.5),1):vec4(q.x/rOut,q.z/2.0,q.w,1); return; }
    vec4 o=vec4(0);
    if(a.w>0.0) o=disk(a,6,foot(hit0,px,a,mx));
    if(b.w>0.0) o+=(1.0-o.a)*disk(b,5,foot(hit1,px,b,mx));
    if(c.w>0.0) o+=(1.0-o.a)*disk(c,3,foot(hit2,px,c,mx));
    vec3 col=o.rgb*exposure/dot(blackbody(tempK),vec3(0.2126,0.7152,0.0722));
    if(s.w>0.0&&o.a<0.995){
        #define NB(v) texelFetch(rays,clamp(px+v,ivec2(0),mx),0)
        vec4 xr=NB(ivec2(1,0)),xl=NB(ivec2(-1,0)),yr=NB(ivec2(0,1)),yl=NB(ivec2(0,-1));
        vec3 dx=xr.w>0.0?xr.xyz-s.xyz:s.xyz-xl.xyz, dy=yr.w>0.0?yr.xyz-s.xyz:s.xyz-yl.xyz;
        vec3 d=rot(s.xyz); dx=rot(dx); dy=rot(dy);
        float pix=2.0*tanHalf/res.x;
        vec3 k=stars(d,dx,dy,pix,26.0,0.55,1.0,1)+stars(d,dx,dy,pix,61.0,0.6,0.30,2)+stars(d,dx,dy,pix,113.0,0.6,0.12,3);
        if(oled<0.5||oled>1.5){
            float lod=log2(max(length(dx),length(dy))*float(textureSize(skyMap,0).x)*0.5/6.2831853);
            vec2 uv=vec2(atan(d.y,d.x)/6.2831853+0.5,acos(clamp(d.z,-1.0,1.0))/3.14159265);
            vec3 cloud=pow(max(textureLod(skyMap,uv,clamp(lod,0.0,8.0)).rgb,vec3(0)),vec3(1.7))*0.045;
            if(oled>1.5) cloud*=smoothstep(0.06,0.18,pow(max(max(cloud.r,cloud.g),cloud.b),1.0/2.2));     // only the brighter ones
            k+=cloud;
        }
        col+=k*s.w*(1.0-o.a)*skyGain;
    }
    fragColor=vec4(min(col,vec3(200.0)),1.0);
}
