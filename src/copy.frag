//@include uniforms
// exact copy; Qt's own image shader may round to 16 bits, which smears the stars
layout(std140,binding=0) uniform buf{ mat4 qt_Matrix; float qt_Opacity; };
layout(binding=1) uniform highp sampler2D src;
void main(){ fragColor=texelFetch(src,ivec2(qt_TexCoord0*vec2(textureSize(src,0))),0); }
