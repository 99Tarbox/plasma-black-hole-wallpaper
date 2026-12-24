//@include uniforms
layout(std140,binding=0) uniform buf{ mat4 qt_Matrix; float qt_Opacity; };
//@include noise
float n3(vec3 p){ ivec3 i=ivec3(floor(p)); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
    #define H(a,b,c) hash3(i+ivec3(a,b,c)).x
    return mix(mix(mix(H(0,0,0),H(1,0,0),f.x),mix(H(0,1,0),H(1,1,0),f.x),f.y),
               mix(mix(H(0,0,1),H(1,0,1),f.x),mix(H(0,1,1),H(1,1,1),f.x),f.y),f.z); }
float fbm(vec3 p){ float s=0.0,w=0.5; for(int i=0;i<7;i++){ s+=w*n3(p); p=p*2.03+17.1; w*=0.52; } return s; }
void main(){
    float ph=(qt_TexCoord0.x-0.5)*6.2831853, th=qt_TexCoord0.y*3.14159265;
    vec3 d=vec3(sin(th)*cos(ph),sin(th)*sin(ph),cos(th));
    vec3 pole=normalize(vec3(0.35,-0.45,0.82));       // galactic pole, tilted to the disk
    float b=dot(d,pole)+0.10*(fbm(d*2.5)-0.5);
    float band=exp(-b*b/0.030), core=exp(-b*b/0.006);
    float cl=fbm(d*4.0+3.0), dust=smoothstep(0.42,0.68,fbm(d*6.5+vec3(9,2,5)))*exp(-b*b/0.012);
    float lon=0.55+0.45*dot(d,normalize(cross(pole,vec3(0.3,1.0,0.1))));
    vec3 col=mix(vec3(0.55,0.68,1.0),vec3(1.0,0.80,0.60),core*0.8)*(band*0.55+core*0.55)*(0.25+1.5*cl*cl)*lon;
    col*=mix(vec3(1),vec3(0.20,0.13,0.10),dust);
    col+=vec3(0.9,0.25,0.35)*pow(max(fbm(d*9.0+31.0)-0.50,0.0)*3.0,2.0)*band*0.30;
    col+=vec3(0.05,0.07,0.12)*(0.3+cl);
    fragColor=vec4(col,1.0);
}
