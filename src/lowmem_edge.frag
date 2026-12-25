//@include uniforms
layout(std140,binding=0) uniform buf{ mat4 qt_Matrix; float qt_Opacity; float spin; float camR; float incl; float centre; float flat_; };
//@include kerr
//@include lowmem_trace
void main(){                       // distance of the shadow edge from the centre, by bisection
    float t=qt_TexCoord0.x*6.28318530718, lo=0.0, hi=0.2; vec2 d=normalize(vec2(cos(t),flat_*sin(t)));
    for(int i=0;i<23;i++){ float m=0.5*(lo+hi); if(trace(vec2(centre,0)+m*d,4).w>0.5) hi=m; else lo=m; }
    fragColor=vec4(0.5*(lo+hi),0,0,1);
}
