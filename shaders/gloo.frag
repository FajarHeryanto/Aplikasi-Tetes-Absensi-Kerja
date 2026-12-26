// Bentuk cair Tetes.
//
// Dua kumpulan tetesan digabung menjadi satu permukaan: badan (gumpalan besar
// dan air bah) yang sangat lengket, dan tetesan kecil yang lebih lepas.
// Warnanya dibaca dari arah permukaan, seperti pantulan pada cairan kental.
#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec4 uParams; // x: waktu, y: kelengketan badan, z: opasitas, w: kelengketan tetesan
uniform vec4 uFlood;  // x: tepi atas air, y: tepi bawah air, z: tinggi ombak, w: lebar layar
uniform vec4 uEdge;   // warna tepi
uniform vec4 uSkin;   // warna badan
uniform vec4 uCore;   // warna lipatan

// Metal di iPhone hanya menerima 31 uniform per shader. Satu mat4 dihitung satu
// dan memuat empat vec4, jadi 24 tetesan cukup memakai sembilan uniform.
// Jangan diubah menjadi vec4 satu per satu: di iPhone animasinya akan hilang.
uniform mat4 uBallA; // tiap kolom satu tetesan: x, y, radius, lonjong
uniform mat4 uBallB;
uniform mat4 uBallC;
uniform mat4 uBallD;
uniform mat4 uBallE;
uniform mat4 uBallF;
uniform mat4 uLongA; // arah memanjang, dua tetesan per kolom
uniform mat4 uLongB;
uniform mat4 uLongC;

out vec4 fragColor;

// xy = arah permukaan, z = bobot, w = bobot * radius.
// Bentuknya campuran kapsul (lonjong = 0) dan telur (lonjong = 1).
vec4 drop(vec4 b, vec2 h, vec2 p, float k) {
  if (b.z < 0.4) return vec4(0.0);
  vec2 d = p - b.xy;
  float r = b.z;
  float hl = length(h);
  // Tetesan yang diam tidak punya arah, jadi dipakai sumbu mendatar.
  vec2 ax = hl > 0.01 ? h / max(hl, 0.01) : vec2(1.0, 0.0);
  float along = dot(d, ax);
  float side = dot(d, vec2(-ax.y, ax.x));

  vec2 q = vec2(along - clamp(along, -hl, hl), side);
  float l = length(q);
  float sd = l - r;
  vec2 n = q / max(l, r);

  float ra = r + hl;
  vec2 u = vec2(along / ra, side / r);
  float k0 = length(u);
  float k1 = length(vec2(u.x / ra, u.y / r));
  float egg = (k0 + 0.001) * (k0 - 1.0) / (k1 + 0.001 / r);
  sd = mix(sd, egg, b.w);
  n = mix(n, u / max(k0, 1.0), b.w);

  float w = exp(clamp(-sd / k, -60.0, 30.0));
  return vec4((ax * n.x + vec2(-ax.y, ax.x) * n.y) * w, w, w * r);
}

// Kilau bertepi tegas, seperti pantulan jendela pada cairan.
float glint(vec2 n, vec2 at, vec2 size) {
  vec2 d = (n - at) / size;
  return 1.0 - smoothstep(0.62, 1.0, length(d));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float t = uParams.x;
  float ka = uParams.y;
  float kb = uParams.w;

  // Permukaan badan digoyang supaya siluetnya tidak seperti lingkaran.
  vec2 p = frag;
  p.x += 3.0 * sin(frag.y * 0.034 + t * 1.7) + 1.6 * sin(frag.y * 0.071 - t * 1.3);
  p.y += 3.0 * sin(frag.x * 0.031 - t * 1.5) + 1.6 * sin(frag.x * 0.066 + t * 1.9);

  vec4 a = drop(uBallA[0], uLongA[0].xy, p, ka) + drop(uBallA[1], uLongA[0].zw, p, ka)
         + drop(uBallA[2], uLongA[1].xy, p, ka) + drop(uBallA[3], uLongA[1].zw, p, ka)
         + drop(uBallB[0], uLongA[2].xy, p, ka) + drop(uBallB[1], uLongA[2].zw, p, ka)
         + drop(uBallB[2], uLongA[3].xy, p, ka) + drop(uBallB[3], uLongA[3].zw, p, ka);

  // Air bah yang menutup layar saat pindah halaman.
  float inFlood = 0.0;
  float window = 0.0;
  if (uFlood.y > uFlood.x) {
    float x = frag.x;
    float wave = uFlood.z * (0.62 * sin(x * 0.0165 + t * 2.6)
               + 0.40 * sin(x * 0.0390 - t * 3.7)
               + 0.16 * sin(x * 0.0800 + t * 5.1));
    float over = uFlood.x + wave - frag.y;
    float under = frag.y - uFlood.y - wave;
    float df = max(over, under) * 0.88;
    float w = exp(clamp(-df / ka, -60.0, 30.0));

    // Pantulan besar yang miring dan mengalir di dalam air.
    vec2 g = vec2(frag.x + frag.y * 0.30, frag.y - frag.x * 0.24);
    g += 24.0 * vec2(sin(g.y * 0.013 + t * 1.4), sin(g.x * 0.017 - t * 1.2));
    float s1 = sin(g.x * 0.0205 + 0.4);
    float s2 = sin(g.y * 0.0125 - t * 0.9 + 0.5 * sin(g.x * 0.011));
    float lift = 0.62 * s1 + 0.42 * s2;
    vec2 inner = vec2(0.10 + 0.34 * s2, clamp(0.44 * lift + 0.04, -0.5, 0.47));
    window = smoothstep(0.50, 0.58, 0.5 * (-s1 - s2) + 0.10 * sin(g.y * 0.03));
    // Dekat permukaan air membulat seperti bibir gelombang.
    float lip = exp(-max(-df, 0.0) / 34.0);
    vec2 up = vec2(0.10 * sin(x * 0.03 + t * 3.0), over > under ? -1.0 : 1.0);
    a += vec4(mix(inner, up, lip) * w, w, w * 60.0);
    inFlood = 1.0 - lip;
  }

  vec4 b = drop(uBallC[0], uLongB[0].xy, frag, kb) + drop(uBallC[1], uLongB[0].zw, frag, kb)
         + drop(uBallC[2], uLongB[1].xy, frag, kb) + drop(uBallC[3], uLongB[1].zw, frag, kb)
         + drop(uBallD[0], uLongB[2].xy, frag, kb) + drop(uBallD[1], uLongB[2].zw, frag, kb)
         + drop(uBallD[2], uLongB[3].xy, frag, kb) + drop(uBallD[3], uLongB[3].zw, frag, kb)
         + drop(uBallE[0], uLongC[0].xy, frag, kb) + drop(uBallE[1], uLongC[0].zw, frag, kb)
         + drop(uBallE[2], uLongC[1].xy, frag, kb) + drop(uBallE[3], uLongC[1].zw, frag, kb)
         + drop(uBallF[0], uLongC[2].xy, frag, kb) + drop(uBallF[1], uLongC[2].zw, frag, kb)
         + drop(uBallF[2], uLongC[3].xy, frag, kb) + drop(uBallF[3], uLongC[3].zw, frag, kb);

  if (a.z + b.z < 0.0000001) {
    fragColor = vec4(0.0);
    return;
  }

  // Jarak ke tepi, negatif di dalam bentuk.
  float da = a.z > 0.0 ? -ka * log(a.z) : 10000.0;
  float db = b.z > 0.0 ? -kb * log(b.z) : 10000.0;
  float mixAB = clamp(0.5 + 0.5 * (db - da) / 9.0, 0.0, 1.0);
  float dist = mix(db, da, mixAB) - 9.0 * mixAB * (1.0 - mixAB);
  vec3 na = a.z > 0.0 ? a.xyw / a.z : vec3(0.0);
  vec3 nb = b.z > 0.0 ? b.xyw / b.z : vec3(0.0);
  vec3 nr = mix(nb, na, mixAB);
  float r = max(nr.z, 1.0);

  float cover = clamp(0.5 - dist, 0.0, 1.0);
  float glow = exp(-max(dist, 0.0) / (r * 0.16 + 3.0)) * 0.36;

  // Arah permukaan. Pada bentuk besar diberi riak supaya pantulannya hidup.
  vec2 n = nr.xy;
  float big = smoothstep(22.0, 48.0, r) * mixAB * (1.0 - inFlood);
  n += big * 0.26 * vec2(sin(frag.y * 0.047 + frag.x * 0.019 + t * 1.2),
                         sin(frag.x * 0.043 - frag.y * 0.021 - t * 1.0));
  float len = length(n);
  n *= min(1.0, 0.995 / max(len, 0.001));
  len = min(len, 1.0);

  // ---- Warna ----
  float fall = dot(n, vec2(0.30, 0.954));   // ke bawah
  float side = dot(n, vec2(0.954, -0.30));  // ke kanan
  vec3 deep = uCore.rgb * 0.34 + uSkin.rgb * 0.07;
  vec3 pale = mix(uSkin.rgb, vec3(1.0), 0.34);

  vec3 col = uSkin.rgb;
  float fold = fall + 0.16 * side;
  col = mix(col, uCore.rgb, smoothstep(-0.02, 0.24, fold));
  col = mix(col, deep, smoothstep(0.26, 0.52, fold));
  col = mix(col, mix(uSkin.rgb, uCore.rgb, 0.35), smoothstep(0.58, 0.76, fold));
  col = mix(col, pale, smoothstep(0.70, 0.86, fold) * (1.0 - smoothstep(0.88, 0.97, len)) * 0.55);
  // Sisi kanan atas mengambil warna tepi.
  col = mix(col, uEdge.rgb, smoothstep(0.34, 0.86, side - 0.35 * fall) * 0.88);

  // Lingkar tepi yang tipis dan menyala.
  float rim = smoothstep(0.76, 0.99, len) * (1.0 - inFlood);
  float thin = exp(min(dist, 0.0) / 2.6);
  col = mix(col, uEdge.rgb, clamp(rim * 0.80 + thin * 0.55, 0.0, 1.0));

  // Kilau putih.
  float g1 = glint(n, vec2(-0.20, -0.55), vec2(0.27, 0.13));
  float g2 = glint(n, vec2(0.17, -0.66), vec2(0.10, 0.075));
  float g3 = glint(n, vec2(-0.50, -0.36), vec2(0.075, 0.09)) * 0.75;
  float gf = window * inFlood;
  float shine = clamp(max(max(g1, g2), max(g3, gf)), 0.0, 1.0);
  col = mix(col, vec3(1.0, 0.985, 0.995), shine);

  col = clamp(col, 0.0, 1.0);

  // Keluaran premultiplied alpha.
  float alpha = cover + (1.0 - cover) * glow;
  vec3 rgb = col * cover + uEdge.rgb * (1.0 - cover) * glow;
  fragColor = vec4(rgb, alpha) * uParams.z;
}
