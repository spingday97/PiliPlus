//!HOOK MAIN
//!BIND HOOKED
//!DESC PiliPlus Film Linear CAS + Dark Edge-Preserving Deband

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float peak3(vec3 v) {
    return max(v.r, max(v.g, v.b));
}

vec4 hook() {
    vec2 pos = HOOKED_pos;
    vec2 pt = HOOKED_pt;
    vec3 e = HOOKED_tex(pos).rgb;
    vec3 b = HOOKED_tex(pos + vec2(0.0, -pt.y)).rgb;
    vec3 d = HOOKED_tex(pos + vec2(-pt.x, 0.0)).rgb;
    vec3 f = HOOKED_tex(pos + vec2(pt.x, 0.0)).rgb;
    vec3 h = HOOKED_tex(pos + vec2(0.0, pt.y)).rgb;

    float ye = dot(e, vec3(0.2126, 0.7152, 0.0722));
    float darkMask = 1.0 - smoothstep(0.04, 0.22, ye);
    vec3 recon = e;

    float n1 = 0.0;
    float n2 = 0.0;
    if (darkMask > 0.01) {
        vec2 px = pos * HOOKED_size;
        n1 = hash12(px);
        n2 = hash12(px + vec2(17.3, 31.7));
        vec2 off = vec2(floor(2.0 + 4.0 * n1), floor(2.0 + 4.0 * n2)) * pt;
        vec3 t1 = HOOKED_tex(pos + off).rgb;
        vec3 t2 = HOOKED_tex(pos - off).rgb;
        vec3 t3 = HOOKED_tex(pos + vec2(off.x, -off.y)).rgb;
        vec3 t4 = HOOKED_tex(pos + vec2(-off.x, off.y)).rgb;
        vec3 avg4 = (t1 + t2 + t3 + t4) * 0.25;
        float mDiff = max(
            max(peak3(abs(t1 - recon)), peak3(abs(t2 - recon))),
            max(peak3(abs(t3 - recon)), peak3(abs(t4 - recon)))
        );
        float dbW = (1.0 - smoothstep(0.012, 0.032, mDiff)) * darkMask * 0.75;
        recon = mix(recon, avg4, dbW);
    }

    vec3 eL = recon * recon;
    vec3 bL = b * b;
    vec3 dL = d * d;
    vec3 fL = f * f;
    vec3 hL = h * h;
    vec3 mn = min(min(min(dL, eL), min(fL, bL)), hL);
    vec3 mx = max(max(max(dL, eL), max(fL, bL)), hL);
    vec3 rcpMx = 1.0 / max(mx, vec3(1e-5));
    vec3 amp = sqrt(clamp(min(mn, 2.0 - mx) * rcpMx, 0.0, 1.0));
    float peak = -1.0 / 6.5;
    vec3 w = amp * peak;
    vec3 rcpW = 1.0 / (1.0 + 4.0 * w);
    float shadowGuard = smoothstep(0.03, 0.14, ye);
    vec3 sharpL = clamp((eL + (bL + dL + fL + hL) * w) * rcpW, 0.0, 1.0);
    vec3 outCol = mix(recon, sqrt(sharpL), 0.38 + 0.62 * shadowGuard);

    if (darkMask > 0.01) {
        float tri = (n1 + n2 - 1.0) / 255.0;
        outCol = clamp(outCol + tri * (0.65 * darkMask), 0.0, 1.0);
    }
    return vec4(outCol, 1.0);
}
