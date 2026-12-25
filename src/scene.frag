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
    vec4 star;        // visiting star: time since it appeared (M), starting azimuth, on/off, peak flux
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
// ---- visiting star -------------------------------------------------------------------------------
// It moves in the disk plane on circular Kerr orbits that shrink as r^2 = R0^2 (1 - t/TT). The shrinking is
// sped up; the orbital rate at each radius is exact. Gas it sheds at radius r stays there and orbits at that
// radius' own rate, so the streamer winds up by itself. Size, brightness and the break-up are artistic.
const float R0=17.0, TT=600.0, REND=3.2, RTEAR=10.0, PULL=0.22;
float omega(float r){ return 1.0/(r*sqrt(r)+spin); }
float phaseInt(float r){ return 2.0*sqrt(r)+spin/r-spin*spin/(2.5*r*r*sqrt(r)); }       // integral of r*omega, to 1%
float starPhase(float r){ return star.y+2.0*TT/(R0*R0)*(phaseInt(R0)-phaseInt(r)); }    // azimuth when the star is at r
float starWhen(float r){ return TT*(1.0-r*r/(R0*R0)); }
float wrapPi(float a){ return a-6.2831853*round(a/6.2831853); }
float gasT(float r){            // Page-Thorne temperature, 1 at the hottest ring
    float a=spin,x=sqrt(r),x0=sqrt(rIn),k=acos(a);
    float x1=2.0*cos((k-3.14159265)/3.0),x2=2.0*cos((k+3.14159265)/3.0),x3=-2.0*cos(k/3.0);
    float b=x-x0-1.5*a*log(x/x0)
      -3.0*(x1-a)*(x1-a)/(x1*(x1-x2)*(x1-x3))*log((x-x1)/(x0-x1))
      -3.0*(x2-a)*(x2-a)/(x2*(x2-x1)*(x2-x3))*log((x-x2)/(x0-x2))
      -3.0*(x3-a)*(x3-a)/(x3*(x3-x1)*(x3-x2))*log((x-x3)/(x0-x3));
    return pow(max(max(1.5*b/(x*x*(x*x*x-3.0*x+2.0*a)),0.0)/r/star.w,1e-4),0.25);
}
float flare(float r){           // extra heat as the debris lands, moving outward and fading
    float s=star.x-starWhen(REND); if(s<-60.0) return 0.0;
    float feed=0.25*smoothstep(-60.0,0.0,s)*exp(-max(s,0.0)/40.0), burst=smoothstep(-4.0,6.0,s)*exp(-max(s,0.0)/38.0);
    float q=(r-(3.0+0.10*max(s,0.0)))/(1.6+0.04*max(s,0.0));
    return (feed+burst)*exp(-q*q);
}
vec4 visitor(vec4 h,float ph,vec4 fp,int n,float g,float noise){     // light, cover
    float r=h.x, t=star.x, rs=max(R0*sqrt(max(1.0-t/TT,0.0)),REND), tend=starWhen(REND);
    vec3 light=vec3(0); float cover=0.0;
    float torn=smoothstep(RTEAR,4.5,rs);
    // streamer left behind, outside the star
    float when=starWhen(r), age=t-when;
    if(r<RTEAR&&age>0.0){
        float d=wrapPi(ph-starPhase(r)-omega(r)*age)*r, wid=0.34+0.014*age;
        float s=smoothstep(RTEAR,5.0,r)*smoothstep(REND-0.5,REND+0.5,r)*exp(-age/75.0)*0.62/wid*exp(-0.5*d*d/(wid*wid));
        light+=s*max(1.0+1.6*noise,0.15)*blackbody(tempK*1.55*g)*1.5;
    }
    // Gas drawn off the side facing the hole. Each parcel leaves the star, turns at its radius' orbital rate and drifts
    // inward at PULL times its orbital speed, so the stream is a spiral that is always falling, clumps and all.
    if(r<13.0&&r<=rs+0.01||t>tend&&r<REND){
        float te=t, re=rs;                                 // when and where the gas now at r left the star
        for(int i=0;i<7;i++){ te=t-((r<re?re*sqrt(re)-r*sqrt(r):0.0)*0.6667+spin*log(max(re/r,1.0)))/PULL; re=max(R0*sqrt(clamp(1.0-te/TT,0.0,1.0)),REND); }
        float feed=smoothstep(13.0,7.0,re)*(1.0-smoothstep(tend-6.0,tend+8.0,te));
        if(feed>0.0){
            float per=PULL/sqrt(1.0+PULL*PULL), e=wrapPi(ph-starPhase(re)-log(max(re/r,1.0))/PULL)*r*per;
            float w0=0.035+0.013*r, gx=(r*fp.y+fp.x/PULL)*per, gy=(r*fp.w+fp.z/PULL)*per, w=sqrt(w0*w0+0.25*min(gx*gx+gy*gy,1.0));
            float clump=0.6*vn(vec2(te*0.17,0.5),8,77)+0.4*vn(vec2(te*0.45,0.5),8,78);
            float s=feed*(t<tend?smoothstep(0.05,0.45,rs-r):1.0)*w0/w*exp(-0.5*e*e/(w*w))*mix(0.40,1.65,clump*clump*1.6);
            light+=s*blackbody(tempK*mix(1.75,1.45,smoothstep(2.5,9.0,r))*g)*1.3; cover=clamp(s*0.6,0.0,0.7);
        }
    }
    if(t<tend+12.0){
        float alive=smoothstep(0.0,30.0,t)*(1.0-smoothstep(tend-14.0,tend+10.0,t));
        float phs=starPhase(rs)+omega(rs)*max(t-tend,0.0);
        // the star. Follow the light-path map to its centre on screen, then use the map's slope there: the outline
        // of a ball comes out right (not a flat spot), and lensed images are stretched the way the map stretches them.
        float dph=wrapPi(ph-phs); vec2 d=vec2(r*cos(dph)-rs,r*sin(dph));
        if(dot(d,d)<150.0){
        vec2 arc=vec2(r-rs,dph*rs), e1=vec2(0,1); float c=1.0, last=1e9; bool found=true;
        vec2 p=vec2(ivec2(qt_TexCoord0*res)), here=p; mat2 J=mat2(1.0);
        if(n==1){                                          // second image: thin and strongly bent, so read the map right here
            float co=cos(dph), si=sin(dph);
            J=mat2(co*fp.x-si*r*fp.y,si*fp.x+co*r*fp.y, co*fp.z-si*r*fp.w,si*fp.z+co*r*fp.w); last=0.0;
        } else for(int i=0;i<7;i++){
            ivec2 ip=clamp(ivec2(floor(p+0.5)),ivec2(0),ivec2(res)-1);
            vec4 hh=n==0?texelFetch(hit0,ip,0):texelFetch(hit1,ip,0); if(hh.w<=0.0){ found=false; break; }
            vec4 f=n==0?foot(hit0,ip,hh,ivec2(res)-1):foot(hit1,ip,hh,ivec2(res)-1);
            float da=wrapPi(hh.y+orbit-phs), co=cos(da), si=sin(da);
            J=mat2(co*f.x-si*hh.x*f.y,si*f.x+co*hh.x*f.y, co*f.z-si*hh.x*f.w,si*f.z+co*hh.x*f.w);
            if(abs(determinant(J))<1e-9){ found=false; break; }
            vec2 st=inverse(J)*vec2(hh.x*co-rs,hh.x*si); float L=length(st), most=0.05*res.x;
            p=vec2(ip)-(L>most?st*most/L:st); last=L; if(L<1.5) break;
        }
        found=found&&last<3.0;                             // the search settled
        if(found&&distance(p,here)<0.2*res.x){
            vec2 plane=d; if(n==0) d=J*(here-p);
            mat2 M=J*transpose(J); float m=0.5*(M[0][0]+M[1][1]), q=sqrt(max(0.25*(M[0][0]-M[1][1])*(M[0][0]-M[1][1])+M[0][1]*M[0][1],1e-14));
            float hi=m+q, lo=max(m-q,1e-10); vec2 ev=vec2(M[0][1],hi-M[0][0]);
            e1=dot(ev,ev)>1e-16?normalize(ev):vec2(1,0); // a lens stretches the image sideways only: never let it grow taller than about its true size
            float seen=0.78*2.0*tanHalf*60.0/res.x;
            d=mix(d,plane,smoothstep(2.0,4.0,seen/sqrt(lo)));   // strongly lensed: follow the bend of the arc
            c=clamp(max(sqrt(lo),seen)/sqrt(hi),n==0?0.05:0.35,1.0);
        }
        d=mix(d,arc,torn); c=mix(c,max(c,0.45),torn);      // as it tears it lies down along its orbit
        float along=mix(1.0,5.0,torn*torn), size=0.42*mix(1.0,0.62,torn);
        d.y+=0.12*torn*d.x*along;
        vec2 k=vec2(d.x,d.y/along); float kk=dot(k,e1), dist=sqrt(max(dot(k,k)-(1.0-c*c)*kk*kk,0.0))/size;
        float body=1.0-smoothstep(0.86,1.06,dist), limb=0.55+0.45*sqrt(max(1.0-dist*dist,0.0));
        float edge=smoothstep(rOut,rOut-1.5,r);
        body=mix(body,exp(-1.6*dist*dist),torn)*alive*edge*(found?1.0:torn*torn);
        vec3 hot=blackbody(tempK*mix(1.6,1.55,torn)*g);
        light+=hot*body*limb*mix(0.45,0.8,torn)+hot*(found?0.02:0.0)*(1.0-torn)*alive*edge*exp(-0.8*dist*dist);
        cover=max(cover,clamp(body*mix(1.0,0.5,torn),0.0,1.0));
        }
    }
    return vec4(light,cover);
}
vec4 disk(vec4 h,int oct,vec4 fp){
    float r=h.x, ph=h.y+orbit;
    float n=(layA.z*turb(r,ph,layA,oct,fp)+layB.z*turb(r,ph,layB,oct,fp))/sqrt(layA.z*layA.z+layB.z*layB.z);
    float edge=smoothstep(rOut,rOut*0.50,r-n*rOut*0.30);
    float g=h.z;                                         // star on: the shift alone; off: shift times temperature
    bool visit=star.z>0.5&&oct>3;                        // not in the third image, which is thinner than a pixel
    if(visit) h.z*=r>rIn?gasT(r):0.0;
    float T=tempK*h.z*(1.0+0.35*n);
    float dens=clamp(0.80+2.6*n,0.05,1.6);
    float al=(1.0-exp(-3.2*dens))*edge*smoothstep(rIn,rIn*1.04,r);
    if(visit){
        float fade=1.0-smoothstep(780.0,890.0,star.x);   // nothing left over when the next visit begins
        T*=1.0+0.55*fade*flare(r);
        vec4 v=fade*visitor(h,ph,fp,oct==6?0:1,g,n);
        return vec4(blackbody(T)*dens*al*(1.0-v.a)+v.rgb,max(al,v.a))*h.w;
    }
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
