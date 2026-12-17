// shd_golden_fire_world.fsh (GMS2 GLSL ES — pairs with v_vPos + u_rect vertex shader)
// Tuned Defaults: spread=1.08, world_inten=0.95, world_falloff=0.85, world_speed=0.42

        precision highp float;
        varying vec2 v_vPos;
        uniform vec4  u_rect;

        uniform vec2  u_resolution;
        uniform vec2  u_origin;
        uniform float u_time;
        uniform float u_spread;
        uniform float u_world_inten;
        uniform float u_world_falloff;
        uniform float u_world_speed;
        uniform float u_pixel_res;

        const float TWO_PI = 6.28318530718;

        float phash(vec2 p, float perX) {
          float wx = mod(mod(p.x, perX) + perX, perX);
          return fract(sin(dot(vec2(wx, p.y), vec2(127.1, 311.7))) * 43758.5453123);
        }

        float pnoise(vec2 p, float perX) {
          vec2 i = floor(p);
          vec2 f = fract(p);
          vec2 u = f * f * (3.0 - 2.0 * f);
          float a = phash(i, perX);
          float b = phash(i + vec2(1.0, 0.0), perX);
          float c = phash(i + vec2(0.0, 1.0), perX);
          float d = phash(i + vec2(1.0, 1.0), perX);
          return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
        }

        float pfbm(vec2 p, float basePer) {
          float v = 0.0;
          float a = 0.5;
          float per = basePer;
          for (int i = 0; i < 4; i++) {
            v += a * pnoise(p, per);
            p = p * 2.0 + vec2(0.0, 3.7);
            per *= 2.0;
            a *= 0.5;
          }
          return v;
        }

        vec3 divinePalette(float d) {
          vec3 c0 = vec3(0.58, 0.24, 0.02); // Deep warm amber
          vec3 c1 = vec3(0.92, 0.52, 0.06); // Rich molten gold
          vec3 c2 = vec3(1.00, 0.78, 0.20); // Luminous honey gold
          vec3 c3 = vec3(1.00, 0.94, 0.58); // Radiant pale gold
          vec3 c4 = vec3(1.00, 0.99, 0.92); // Blinding ivory core
          vec3 col = mix(c0, c1, smoothstep(0.04, 0.28, d));
          col      = mix(col, c2, smoothstep(0.24, 0.54, d));
          col      = mix(col, c3, smoothstep(0.50, 0.78, d));
          col      = mix(col, c4, smoothstep(0.74, 0.98, d));
          return col;
        }

        void main() {
          if (u_spread <= 0.002 || u_world_inten <= 0.002) {
            gl_FragColor = vec4(0.0);
            return;
          }

          vec2 uv = (v_vPos - u_rect.xy) / max(u_rect.zw, vec2(1.0));
          vec2 aspect = vec2(u_resolution.x / u_resolution.y, 1.0);
          if (u_pixel_res > 0.5) {
            vec2 grid = vec2(u_pixel_res * aspect.x, u_pixel_res);
            uv = (floor(uv * grid) + 0.5) / grid;
          }

          vec2 d = (uv - u_origin) * aspect;
          float r = length(d);
          float ang01 = atan(d.y, d.x + 0.000001) / TWO_PI + 0.5;
          float t = u_time * u_world_speed;

          float basePer = 10.0;
          float rFlow = pow(r + 0.03, 0.74) * 3.5 - t * 1.15;

          float warpN = pfbm(vec2(ang01 * basePer, r * 2.2 - t * 0.75), basePer) - 0.5;
          float sway = sin(r * 8.5 - t * 2.4) * 0.018;
          float angW = ang01 + (warpN * 0.13 + sway) * smoothstep(0.02, 0.22, r);

          float f1 = pfbm(vec2(angW * basePer, rFlow), basePer);
          float f2 = pfbm(vec2((ang01 - warpN * 0.08) * (basePer * 2.0), rFlow * 1.4 - t * 0.55), basePer * 2.0);

          float tongues = smoothstep(0.24, 0.80, f1 * 0.65 + f2 * 0.35);
          float ribbons = smoothstep(0.45, 0.86, f2 * 0.7 + f1 * 0.3);

          // Ragged outward fiery spread wave
          float frontEdge = u_spread * 1.12 + ((f1 - 0.42) * 0.40 + (f2 - 0.45) * 0.18) * min(1.0, u_spread * 1.3);
          float expandMask = 1.0 - smoothstep(frontEdge - 0.28, frontEdge + 0.06, r);

          // Radial opacity falloff from origin outward
          float radialDecay = exp(-pow(r * u_world_falloff, 1.32));
          float veil = radialDecay * (0.58 + 0.52 * tongues);
          float coreLock = exp(-r * r * 12.0);
          float alpha = clamp(max(veil, coreLock * 0.94) * expandMask * min(1.0, u_world_inten * 0.95), 0.0, 0.96);

          // Subtle Byzantine radiant core + breathing ring behind Joshua
          float breathe = 1.0 + 0.035 * sin(t * 2.2);
          float coreDisc = exp(-r * 5.8) * 0.85;
          float haloRing = exp(-pow((r - 0.15 * breathe) / 0.025, 2.0)) * 0.45;
          float colorT = clamp(tongues * 0.50 + ribbons * 0.26 + radialDecay * 0.32 + coreDisc + haloRing, 0.0, 1.0);

          vec3 col = divinePalette(colorT) * (0.76 + 0.30 * u_world_inten);
          gl_FragColor = vec4(col, alpha);
        }
      