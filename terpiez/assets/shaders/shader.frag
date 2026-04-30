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
    float pct = 0.0;

    pct = distance(st,vec2(0.5 * uTime));

    vec3 color = vec3(sin(st.x * uTime), pct, st.y);

	fragColor = vec4( color, 1.0 );
}
