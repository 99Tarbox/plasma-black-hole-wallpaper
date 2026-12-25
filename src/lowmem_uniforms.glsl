layout(std140,binding=0) uniform buf{
    mat4 qt_Matrix; float qt_Opacity;
    float tanHalf; vec2 res;
    vec2 shift;       // hole position offset, in half-widths
    float roll; float centre; float flat_;
    float rIn; float rOut; float spin; float energy;
    vec4 ptX;         // Page-Thorne constants: x1, x2, x3, x0
    vec4 ptC;         // c1, c2, c3, 1/peak flux
    vec4 layA;        // age, seed, weight, - : two generations of turbulence
    vec4 layB;
    float tempK;      // peak disk temperature
    float exposure;
    float orbit;      // camera azimuth, wrapped
    float oled;       // 0 = off, 1 = true black, 2 = softer
};
layout(binding=1) uniform sampler2D edgeMap;
layout(binding=2) uniform sampler2D hit0;
layout(binding=3) uniform sampler2D hit1;
layout(binding=4) uniform sampler2D hit2;
layout(binding=5) uniform sampler2D rays;
layout(binding=6) uniform sampler2D skyMap;
