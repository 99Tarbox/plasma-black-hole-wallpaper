//@include uniforms
//@include lowmem_uniforms
//@include lowmem_tables
//@include noise
//@include blackbody
//@include turb
//@include lowmem_scene
// The picture before glow and tone mapping: small, as the source of the glow, or the whole scene on Medium and Light
void main(){ fragColor=vec4(shade(qt_TexCoord0*res),1.0); }
