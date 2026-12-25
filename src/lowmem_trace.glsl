// w = tangent-plane position. slot 0-2: (x, y, delay, hit) of that disk-plane crossing; 3: (direction, Lz); 4: escaped?
vec4 trace(vec2 w,int slot){
    float a=-spin, si=sin(incl), ci=cos(incl);
    vec3 x=camR*vec3(si,0,ci);
    vec3 fw=-vec3(si,0,ci), rt=vec3(0,1,0), up=vec3(-ci,0,si);
    vec3 n=normalize(fw+w.x*rt+w.y*up);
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
            if(cross_==slot&&slot<3){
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
                return vec4(c,mix(t,nt,s)-camR,1.0);
            }
            cross_++;
        }
        x=nx;p=np;t=nt;
        r=ksRadius(x,a);
        // crossings are followed on inside the horizon: never seen, but table cells next to the disk need all corners
        if(r<(slot<3?0.7:1.01)*rh) return vec4(0,0,0,slot==3?Lz:0.0);
        if(r>camR*1.3&&dot(x,d4)>0.0){
            if(slot<3) return vec4(0);
            return vec4(normalize(d4),slot==4?1.0:Lz);
        }
    }
    return vec4(0,0,0,slot==3?Lz:0.0);
}
