# include <flutter/runtime_effect.glsl>

precision mediump float;

// inputs 
uniform vec2 uResolution;
uniform float uTime;
uniform vec4 uColor;

// Outputs 
out vec4 fragColor;

void main() {
    vec2 st = FlutterFragCoord().xy / uResolution; 
    float denom = 2.0;
    float red = 1 - (st.x*st.y) * uTime / denom; 
    float green = st.y * uTime / denom; 
    float blue = st.x * uTime / denom; 

    vec4 col = vec4(red, green, blue, 1.0);

    fragColor = mix(uColor, col, st.y);
}