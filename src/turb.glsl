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
