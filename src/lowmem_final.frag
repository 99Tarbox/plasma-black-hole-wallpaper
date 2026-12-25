//@include uniforms
//@include lowmem_uniforms
layout(binding=7) uniform sampler2D glowS;
layout(binding=8) uniform sampler2D glowL;
//@include lowmem_tables
//@include noise
//@include blackbody
//@include turb
//@include lowmem_scene
void main(){
    vec3 c=shade(floor(qt_TexCoord0*res)+0.5);
    vec3 glow=0.14*texture(glowS,qt_TexCoord0).rgb+0.06*texture(glowL,qt_TexCoord0).rgb;
    if(oled>0.5&&oled<1.5){
        if(c==vec3(0)){ fragColor=vec4(0,0,0,1)*qt_Opacity; return; }
        glow=min(glow,c);     // fade the glow with the scene at the edge of the disk
    }
    if(oled>1.5){             // softer: the glow fades to true black away from the light, never dimmer than in true-black mode
        float m=pow(max(max(glow.r,glow.g),glow.b),1.0/2.2);
        glow=max(glow*smoothstep(0.06,0.18,m),min(glow,c));
        vec3 sum=c+glow; if(max(max(sum.r,sum.g),sum.b)<0.00015){ fragColor=vec4(0,0,0,1)*qt_Opacity; return; }
    }
    c+=glow;
    // compress luminance, let only the very brightest gas drift toward white
    float L=dot(c,vec3(0.2126,0.7152,0.0722)), k=L/(1.0+L);
    vec3 t=c/max(L,1e-6)*k; t=mix(t,c/(1.0+c),0.30);
    float over=max(max(t.r,t.g),t.b); if(over>1.0) t=mix(vec3(k),t,(1.0-k)/max(over-k,1e-5));
    t=mix(12.92*t,1.055*pow(max(t,vec3(0)),vec3(1.0/2.4))-0.055,step(0.0031308,t));
    t+=(hash3(ivec3(gl_FragCoord.xy,3)).x-0.5)/255.0;      // dither, no banding in the dark sky
    fragColor=vec4(t,1.0)*qt_Opacity;
}
