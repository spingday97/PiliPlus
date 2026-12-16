//!HOOK MAIN
//!BIND HOOKED
//!DESC PiliPlus AMD FSR 1.0 EASU (12-tap Edge-Adaptive Upscale)
//!WHEN OUTPUT.w HOOKED.w / 1.05 > OUTPUT.h HOOKED.h / 1.05 > + HOOKED.h 1080 <= *
//!WIDTH OUTPUT.w
//!HEIGHT OUTPUT.h

float fsrLuma(vec3 c) {
    return c.g + 0.5 * (c.r + c.b);
}

void fsrDir(
    inout vec2 dir, inout float len,
    vec2 pp, bool biS, bool biT, bool biU, bool biV,
    float lA, float lB, float lC, float lD, float lE
) {
    float w = 0.0;
    if (biS) w = (1.0 - pp.x) * (1.0 - pp.y);
    if (biT) w = pp.x * (1.0 - pp.y);
    if (biU) w = (1.0 - pp.x) * pp.y;
    if (biV) w = pp.x * pp.y;

    float dc = lD - lC;
    float cb = lC - lB;
    float lenX = max(abs(dc), abs(cb));
    lenX = 1.0 / max(lenX, 1e-5);
    float dirX = lD - lB;
    dir.x += dirX * w;
    lenX = clamp(abs(dirX) * lenX, 0.0, 1.0);
    lenX *= lenX;
    len += lenX * w;

    float ec = lE - lC;
    float ca = lC - lA;
    float lenY = max(abs(ec), abs(ca));
    lenY = 1.0 / max(lenY, 1e-5);
    float dirY = lE - lA;
    dir.y += dirY * w;
    lenY = clamp(abs(dirY) * lenY, 0.0, 1.0);
    lenY *= lenY;
    len += lenY * w;
}

void fsrTap(
    inout vec3 aC, inout float aW,
    vec2 off, vec2 dir, vec2 len, float lob, float clp, vec3 c
) {
    vec2 v;
    v.x = (off.x * dir.x) + (off.y * dir.y);
    v.y = (off.x * (-dir.y)) + (off.y * dir.x);
    v *= len;
    float d2 = min(dot(v, v), clp);
    float wB = 0.4 * d2 - 1.0;
    float wA = lob * d2 - 1.0;
    wB *= wB;
    wA *= wA;
    wB = 1.5625 * wB - 0.5625;
    float w = wB * wA;
    aC += c * w;
    aW += w;
}

vec4 hook() {
    vec2 pp = HOOKED_pos * HOOKED_size - vec2(0.5);
    vec2 fp = floor(pp);
    pp -= fp;
    vec2 base = (fp + vec2(0.5)) * HOOKED_pt;
    vec2 pt = HOOKED_pt;

    vec3 b = HOOKED_tex(base + vec2( 0.0, -1.0) * pt).rgb;
    vec3 c = HOOKED_tex(base + vec2( 1.0, -1.0) * pt).rgb;
    vec3 e = HOOKED_tex(base + vec2(-1.0,  0.0) * pt).rgb;
    vec3 f = HOOKED_tex(base + vec2( 0.0,  0.0) * pt).rgb;
    vec3 g = HOOKED_tex(base + vec2( 1.0,  0.0) * pt).rgb;
    vec3 h = HOOKED_tex(base + vec2( 2.0,  0.0) * pt).rgb;
    vec3 i = HOOKED_tex(base + vec2(-1.0,  1.0) * pt).rgb;
    vec3 j = HOOKED_tex(base + vec2( 0.0,  1.0) * pt).rgb;
    vec3 k = HOOKED_tex(base + vec2( 1.0,  1.0) * pt).rgb;
    vec3 l = HOOKED_tex(base + vec2( 2.0,  1.0) * pt).rgb;
    vec3 n = HOOKED_tex(base + vec2( 0.0,  2.0) * pt).rgb;
    vec3 o = HOOKED_tex(base + vec2( 1.0,  2.0) * pt).rgb;

    float bL = fsrLuma(b), cL = fsrLuma(c);
    float eL = fsrLuma(e), fL = fsrLuma(f), gL = fsrLuma(g), hL = fsrLuma(h);
    float iL = fsrLuma(i), jL = fsrLuma(j), kL = fsrLuma(k), lL = fsrLuma(l);
    float nL = fsrLuma(n), oL = fsrLuma(o);

    vec2 dir = vec2(0.0);
    float len = 0.0;
    fsrDir(dir, len, pp, true,  false, false, false, bL, eL, fL, gL, jL);
    fsrDir(dir, len, pp, false, true,  false, false, cL, fL, gL, hL, kL);
    fsrDir(dir, len, pp, false, false, true,  false, fL, iL, jL, kL, nL);
    fsrDir(dir, len, pp, false, false, false, true,  gL, jL, kL, lL, oL);

    float dirR = dot(dir, dir);
    bool zro = dirR < (1.0 / 32768.0);
    dirR = inversesqrt(max(dirR, 1.0 / 32768.0));
    dir = zro ? vec2(1.0, 0.0) : (dir * dirR);

    len = len * 0.5;
    len *= len;
    float stretch = 1.0 / max(abs(dir.x), abs(dir.y));
    vec2 len2 = vec2(1.0 + (stretch - 1.0) * len, 1.0 - 0.5 * len);
    float lob = 0.5 + ((1.0 / 4.0 - 0.04) - 0.5) * len;
    float clp = 1.0 / lob;

    vec3 min4 = min(min(f, g), min(j, k));
    vec3 max4 = max(max(f, g), max(j, k));

    vec3 aC = vec3(0.0);
    float aW = 0.0;
    fsrTap(aC, aW, vec2( 0.0, -1.0) - pp, dir, len2, lob, clp, b);
    fsrTap(aC, aW, vec2( 1.0, -1.0) - pp, dir, len2, lob, clp, c);
    fsrTap(aC, aW, vec2(-1.0,  0.0) - pp, dir, len2, lob, clp, e);
    fsrTap(aC, aW, vec2( 0.0,  0.0) - pp, dir, len2, lob, clp, f);
    fsrTap(aC, aW, vec2( 1.0,  0.0) - pp, dir, len2, lob, clp, g);
    fsrTap(aC, aW, vec2( 2.0,  0.0) - pp, dir, len2, lob, clp, h);
    fsrTap(aC, aW, vec2(-1.0,  1.0) - pp, dir, len2, lob, clp, i);
    fsrTap(aC, aW, vec2( 0.0,  1.0) - pp, dir, len2, lob, clp, j);
    fsrTap(aC, aW, vec2( 1.0,  1.0) - pp, dir, len2, lob, clp, k);
    fsrTap(aC, aW, vec2( 2.0,  1.0) - pp, dir, len2, lob, clp, l);
    fsrTap(aC, aW, vec2( 0.0,  2.0) - pp, dir, len2, lob, clp, n);
    fsrTap(aC, aW, vec2( 1.0,  2.0) - pp, dir, len2, lob, clp, o);

    vec3 col = clamp(aC / max(aW, 1e-5), min4, max4);
    return vec4(col, 1.0);
}

//!HOOK MAIN
//!BIND HOOKED
//!DESC PiliPlus FSR RCAS + Dark Edge-Preserving Deband

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p.y) * p3.z);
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
    float peak = -1.0 / 5.5;
    vec3 w = amp * peak;
    vec3 rcpW = 1.0 / (1.0 + 4.0 * w);
    float shadowGuard = smoothstep(0.03, 0.14, ye);
    vec3 sharpL = clamp((eL + (bL + dL + fL + hL) * w) * rcpW, 0.0, 1.0);
    vec3 outCol = mix(recon, sqrt(sharpL), 0.35 + 0.65 * shadowGuard);

    if (darkMask > 0.01) {
        float tri = (n1 + n2 - 1.0) / 255.0;
        outCol = clamp(outCol + tri * (0.65 * darkMask), 0.0, 1.0);
    }
    return vec4(outCol, 1.0);
}
