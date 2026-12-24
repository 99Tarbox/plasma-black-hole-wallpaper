//@include uniforms
layout(std140,binding=0) uniform buf{ mat4 qt_Matrix; float qt_Opacity; vec2 dir; float spread; };
layout(binding=1) uniform sampler2D src;
void main(){ vec3 s=vec3(0); float w=0.0;
    for(int i=-9;i<=9;i++){ float k=exp(-float(i*i)/32.0); s+=k*min(textureLod(src,qt_TexCoord0+dir*spread*float(i),0.0).rgb,vec3(40.0)); w+=k; }
    fragColor=vec4(s/w,1.0); }
