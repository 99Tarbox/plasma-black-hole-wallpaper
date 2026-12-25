//@include uniforms
layout(std140,binding=0) uniform buf{ mat4 qt_Matrix; float qt_Opacity; int slot; float spin; float camR; float incl; float centre; vec2 size; float flat_; };
layout(binding=1) uniform sampler2D edgeMap;
//@include lowmem_tables
//@include kerr
//@include lowmem_trace
void main(){
    ivec2 p=ivec2(qt_TexCoord0*size);
    float t=(float(p.x)+0.5)/size.x*TAU, e=texelFetch(edgeMap,ivec2(p.x,0),0).x;
    float rho=p.y<NE?e*(1.0+exp(UMIN+HE*float(p.y))):e*(1.0-insideDelta(float(p.y-NE)));
    fragColor=trace(vec2(centre,0)+rho*normalize(vec2(cos(t),flat_*sin(t))),slot);
}
