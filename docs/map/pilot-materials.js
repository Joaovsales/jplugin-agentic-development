// Generic Three.js body material loader and shader builder keyed by material profile.
const DEFAULT_TIMEOUT_MS = 10000;
let NEUTRAL_DETAIL_TEX = null;

function neutralDetailTexture(three) {
  if (NEUTRAL_DETAIL_TEX) return NEUTRAL_DETAIL_TEX;
  const data = new Uint8Array([128, 200, 128, 255]);
  const tex = new three.DataTexture(data, 1, 1, three.RGBAFormat);
  tex.needsUpdate = true;
  NEUTRAL_DETAIL_TEX = tex;
  return tex;
}

function tierAssets(descriptor, tier) {
  if (!descriptor) return null;
  if (tier === 'overview') {
    if (!descriptor.overview) return null;
    const out = { color: descriptor.overview };
    if (descriptor.ring) out.ring = descriptor.ring;
    return out;
  }
  if (tier === 'inspection') {
    if (!descriptor.inspection?.color || !descriptor.inspection?.detail) return null;
    return { color: descriptor.inspection.color, detail: descriptor.inspection.detail };
  }
  return null;
}

function disposePartial(textures) {
  for (const tex of Object.values(textures)) {
    if (tex && !tex.__pilotShared && typeof tex.dispose === 'function') tex.dispose();
  }
}

export async function loadPilotMaterial(descriptor, tier, { loadTexture, signal, timeoutMs = DEFAULT_TIMEOUT_MS } = {}) {
  if (signal?.aborted) return { status: 'canceled' };
  if (typeof loadTexture !== 'function') return { status: 'unavailable', reason: 'missing loadTexture adapter' };
  const assets = tierAssets(descriptor, tier);
  if (!assets) return { status: 'unavailable', reason: `missing ${tier} tier descriptor` };

  const ctrl = new AbortController();
  let timedOut = false;
  const onAbort = () => ctrl.abort();
  signal?.addEventListener('abort', onAbort, { once: true });
  const timer = setTimeout(() => {
    timedOut = true;
    ctrl.abort();
  }, Math.max(10, Number(timeoutMs) || DEFAULT_TIMEOUT_MS));

  const loaded = {};
  try {
    await Promise.all(Object.entries(assets).map(async ([key, asset]) => {
      const tex = await loadTexture(asset, ctrl.signal);
      if (!tex || typeof tex !== 'object') throw new Error(`empty texture for ${key}`);
      loaded[key] = tex;
    }));
    if (signal?.aborted) {
      disposePartial(loaded);
      return { status: 'canceled' };
    }
    if (timedOut || ctrl.signal.aborted) {
      disposePartial(loaded);
      return { status: 'unavailable', reason: timedOut ? 'texture load timed out' : 'aborted' };
    }
    return { status: 'ready', textures: loaded };
  } catch (err) {
    disposePartial(loaded);
    if (signal?.aborted) return { status: 'canceled' };
    return { status: 'unavailable', reason: timedOut ? 'texture load timed out' : (err?.message || 'texture load failed') };
  } finally {
    clearTimeout(timer);
    signal?.removeEventListener('abort', onAbort);
  }
}

export function configureTexture(tex, asset, { three = globalThis.THREE, anisotropy = 4 } = {}) {
  if (!tex || !three) return tex;
  if (asset?.color_space === 'linear' && three.LinearEncoding !== undefined) {
    tex.encoding = three.LinearEncoding;
  } else if (three.sRGBEncoding !== undefined) {
    tex.encoding = three.sRGBEncoding;
  }
  if (asset?.projection === 'equirectangular') {
    tex.wrapS = three.RepeatWrapping;
    tex.wrapT = three.ClampToEdgeWrapping;
  } else {
    tex.wrapS = three.ClampToEdgeWrapping;
    tex.wrapT = three.ClampToEdgeWrapping;
  }
  tex.anisotropy = anisotropy;
  if (asset?.id) tex.name = asset.id;
  tex.needsUpdate = true;
  return tex;
}

export function createBodyMaterial(profile, textures, { three = globalThis.THREE, anisotropy = 4 } = {}) {
  const colorTex = textures?.color || null;
  const detailTex = textures?.detail || null;
  const roughness = profile === 'icy_rock' ? 0.62 : profile === 'gas_giant' ? 0.84 : 0.88;
  const mat = new three.MeshStandardMaterial({
    map: colorTex,
    roughness,
    metalness: 0.03,
  });

  const uniforms = {
    uDetailMap: { value: detailTex || neutralDetailTexture(three) },
    uHasDetail: { value: detailTex ? 1.0 : 0.0 },
    uTime: { value: 0.0 },
  };
  mat.userData.pilotProfile = profile;
  mat.userData.pilotUniforms = uniforms;
  mat.userData.pilotDetailTex = detailTex;

  if (profile === 'gas_giant' || profile === 'icy_rock') {
    mat.customProgramCacheKey = () => `pilot-${profile}-v1`;
    mat.onBeforeCompile = shader => {
      shader.uniforms.uDetailMap = uniforms.uDetailMap;
      shader.uniforms.uHasDetail = uniforms.uHasDetail;
      shader.uniforms.uTime = uniforms.uTime;
      shader.fragmentShader = `uniform sampler2D uDetailMap;\nuniform float uHasDetail;\nuniform float uTime;\n` + shader.fragmentShader;

      if (profile === 'gas_giant') {
        shader.fragmentShader = shader.fragmentShader.replace(
          '#include <map_fragment>',
          `#include <map_fragment>
          #ifdef USE_UV
            vec4 gDetail = texture2D(uDetailMap, vec2(fract(vUv.x + uTime * 0.0028), vUv.y));
            diffuseColor.rgb *= 1.0 + (gDetail.r - 0.5) * 0.16 * uHasDetail;
          #endif`,
        );
        shader.fragmentShader = shader.fragmentShader.replace(
          '#include <roughnessmap_fragment>',
          `#include <roughnessmap_fragment>
          #ifdef USE_UV
            vec4 gRough = texture2D(uDetailMap, vec2(fract(vUv.x + uTime * 0.0028), vUv.y));
            roughnessFactor = mix(roughnessFactor, clamp(gRough.g, 0.35, 0.96), 0.65 * uHasDetail);
          #endif`,
        );
        shader.fragmentShader = shader.fragmentShader.replace(
          '#include <dithering_fragment>',
          `float limb = pow(1.0 - clamp(dot(normalize(vViewPosition), normal), 0.0, 1.0), 2.4);
          gl_FragColor.rgb += vec3(0.18, 0.14, 0.09) * limb * 0.42;
          #include <dithering_fragment>`,
        );
      } else {
        shader.fragmentShader = shader.fragmentShader.replace(
          '#include <normal_fragment_maps>',
          `#include <normal_fragment_maps>
          #ifdef USE_UV
            float bL = texture2D(uDetailMap, vUv + vec2(-0.001, 0.0)).b;
            float bR = texture2D(uDetailMap, vUv + vec2(0.001, 0.0)).b;
            float bD = texture2D(uDetailMap, vUv + vec2(0.0, -0.001)).b;
            float bU = texture2D(uDetailMap, vUv + vec2(0.0, 0.001)).b;
            normal = normalize(normal + vec3((bL - bR), (bD - bU), 0.0) * (1.25 * uHasDetail));
          #endif`,
        );
        shader.fragmentShader = shader.fragmentShader.replace(
          '#include <roughnessmap_fragment>',
          `#include <roughnessmap_fragment>
          #ifdef USE_UV
            vec4 iRough = texture2D(uDetailMap, vUv);
            roughnessFactor = mix(roughnessFactor, clamp(iRough.g, 0.28, 0.92), 0.72 * uHasDetail);
          #endif`,
        );
        shader.fragmentShader = shader.fragmentShader.replace(
          '#include <dithering_fragment>',
          `float icyLimb = pow(1.0 - clamp(dot(normalize(vViewPosition), normal), 0.0, 1.0), 4.0);
          gl_FragColor.rgb += vec3(0.11, 0.15, 0.20) * icyLimb * 0.24;
          #include <dithering_fragment>`,
        );
      }
    };
  }
  return mat;
}

export function applyRadialRing(mesh, innerR, outerR, ringTex, { three = globalThis.THREE } = {}) {
  if (!mesh || !three || !ringTex) return;
  const g = new three.RingGeometry(innerR, outerR, 192, 8);
  const uv = g.attributes.uv;
  const pos = g.attributes.position;
  const span = Math.max(1e-4, outerR - innerR);
  for (let i = 0; i < uv.count; i++) {
    uv.setXY(i, (Math.hypot(pos.getX(i), pos.getY(i)) - innerR) / span, 0.5);
  }
  uv.needsUpdate = true;
  mesh.geometry?.dispose?.();
  mesh.material?.dispose?.();
  mesh.geometry = g;
  mesh.material = new three.MeshStandardMaterial({
    map: ringTex,
    side: three.DoubleSide,
    transparent: true,
    alphaTest: 0.02,
    roughness: 0.85,
    metalness: 0.0,
    depthWrite: false,
  });
}

export function updatePilotShaders(materials, tSeconds) {
  for (const m of materials) {
    if (m?.userData?.pilotUniforms?.uTime) m.userData.pilotUniforms.uTime.value = tSeconds;
  }
}
