import { loadPilotMaterial, configureTexture, createBodyMaterial, applyRadialRing, updatePilotShaders } from './pilot-materials.js';

const $ = id => document.getElementById(id);
const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const RM = matchMedia('(prefers-reduced-motion: reduce)').matches;
const SK = '.agents/skills/';
let D, CEL = null, FILES = null, filesP = null, inbound = {};
const state = {
  deco: (() => { try { return localStorage.getItem('jmap-deco') || 'detailed'; } catch (e) { return 'detailed'; } })(),
  focus: null, lane: null, view: null, store: null, simp: false, tour: null,
};

const ease = t => t < .5 ? 4 * t * t * t : 1 - ((-2 * t + 2) ** 3) / 2;
const short = s => s.replace(/`/g, '').replace(/\*\*/g, '').split(/(?<=\.)\s|; /)[0];
const stepText = s => short(s).replace(/^\/[\w-]+[^—]*—\s*/, '');
const base = p => p.split('/').pop();
const rel = p => p.startsWith(SK) ? p.slice(SK.length) : p;

async function loadFiles() {
  if (FILES) return FILES;
  filesP ||= (async () => {
    const r = await fetch('map-files.json');
    if (!r.ok) throw new Error('HTTP ' + r.status);
    const rd = r.body.getReader(); const parts = []; let got = 0;
    for (;;) {
      const { done, value } = await rd.read();
      if (done) break;
      parts.push(value); got += value.length;
      $('tmeta').textContent = `loading ${(got / 1048576).toFixed(1)} MB`;
    }
    const buf = new Uint8Array(got); let o = 0;
    for (const p of parts) { buf.set(p, o); o += p.length; }
    FILES = JSON.parse(new TextDecoder().decode(buf));
    return FILES;
  })().catch(e => { filesP = null; throw e; });
  return filesP;
}

/* ---------- model ---------- */
const WORLD_ORDER = ['sun', 'mercury', 'venus', 'earth', 'mars', 'ceres', 'jupiter', 'saturn', 'uranus', 'neptune', 'pluto', 'haumea'];
const ORBIT_RATES = { mercury: .03, venus: .026, earth: .023, mars: .02, ceres: .017, jupiter: .015, saturn: .012, uranus: .01, neptune: .008, pluto: .006, haumea: .005 };
const WORLD_ANGLES = { mercury: -139, venus: -52, earth: -102, mars: -24, ceres: -11, jupiter: 11, saturn: 52, uranus: 78, neptune: 117, pluto: 226, haumea: 282 };
const WORLD_RADII = { mercury: 2.3, venus: 3.2, earth: 3.3, mars: 2.7, ceres: 2.15, jupiter: 5.8, saturn: 4.8, uranus: 3.4, neptune: 3.45, pluto: 2.1, haumea: 2.05 };
const ROUTE_ORDER = ['mercury', 'venus', 'earth', 'mars', 'jupiter', 'saturn', 'uranus', 'neptune'];

let lanesVia = {}, hubs = [], byId = {}, hubOf = {}, lanesThrough = {}, laneColor = {}, stableIdOf = {}, slugOfId = {};
const slugOf = id => slugOfId[id] || id;
const idOf = s => stableIdOf[s] || s;
const moonOf = s => CEL?.moons?.[idOf(s)] || null;
const isBorrowed = m => !!(m && m.status === 'named' && m.parent && m.parent.id !== m.host);
const moonGlyph = m => !m ? '' : m.status === 'provisional' ? '◇ ' : isBorrowed(m) ? '◌ ' : '● ';
const moonTitle = s => {
  const m = moonOf(s);
  if (!m) return '/' + s;
  return m.status === 'named' ? `${moonGlyph(m)}${m.name} · /${s}` : `◇ Provisional · /${s}`;
};
const kindText = k => String(k || '').replace(/_/g, ' ');
const findHub = id => byId[id] || hubs.find(h => h.group === id) || hubs.find(h => h.id === id);

function model() {
  CEL = D.celestial?.schema_version === 1 ? D.celestial : null;
  byId = {}; hubOf = {}; lanesThrough = {}; lanesVia = {}; laneColor = {}; inbound = {}; stableIdOf = {}; slugOfId = {};
  if (D.inventory?.skills) for (const [sid, rec] of Object.entries(D.inventory.skills)) { stableIdOf[rec.slug] = sid; slugOfId[sid] = rec.slug; }
  const ph = D.phases.map((p, i) => ({ ...p, kind: 'phase', i }));
  const rg = D.rings.map((p, i) => ({ ...p, kind: 'ring', i }));
  const coreMeta = { id: 'core', name: 'Core', blurb: 'AGENTS.md, shared references, hooks, the task registry and the stores', kind: 'core', skills: D.core.skills };
  const groups = { core: coreMeta, ...Object.fromEntries(ph.map(p => [p.id, p])), ...Object.fromEntries(rg.map(r => [r.id, r])) };

  if (CEL) {
    const placed = new Set([coreMeta, ...ph, ...rg].flatMap(g => g.skills));
    const byHost = {};
    for (const s of Object.keys(D.skills)) {
      if (!placed.has(s)) continue;
      const m = moonOf(s);
      const host = m && CEL.worlds[m.host] ? m.host : (D.core.skills.includes(s) ? 'sun' : 'haumea');
      (byHost[host] ||= []).push(s);
    }
    hubs = WORLD_ORDER.filter(wid => CEL.worlds[wid]).map(wid => {
      const w = CEL.worlds[wid], g = groups[w.group] || { name: w.group, blurb: w.rationale, kind: 'ring', i: 0 };
      const h = {
        id: wid, group: w.group, world: w, orbitId: w.orbit,
        kind: g.kind || (w.group === 'core' ? 'core' : 'ring'), i: g.i ?? 0,
        name: g.name, display: wid === 'sun' ? 'Sun · Core' : `${w.name} · ${g.name}`,
        blurb: g.blurb, skills: byHost[wid] || [],
      };
      byId[wid] = h;
      for (const s of h.skills) hubOf[s] = h;
      return h;
    });
  } else {
    hubs = [coreMeta, ...ph, ...rg].map(h => ({ ...h, group: h.id, display: h.name }));
    for (const h of hubs) { byId[h.id] = h; for (const s of h.skills) hubOf[s] = h; }
  }

  D.lanes.forEach((l, i) => {
    laneColor[l.name] = `hsl(${Math.round(i * 360 / D.lanes.length + 170) % 360}, 48%, 66%)`;
    const st = laneStart(l);
    for (const s of new Set((st ? [st] : []).concat(l.chain))) (lanesThrough[s] ||= []).push(l.name);
  });
  for (const l of D.lanes) for (const c of l.chain) for (const s of D.skills[c]?.calls || []) if (!l.chain.includes(s) && laneStart(l) !== s) {
    const a = (lanesVia[s] ||= []); if (!a.includes(l.name)) a.push(l.name);
  }
  for (const [p, outs] of Object.entries(D.links)) for (const o of outs) (inbound[o] ||= []).push(p);
}

const laneStart = l => { const s = slugOf('go'); return l.cues && D.skills[s] ? s : null; };
function stepList(l, on) {
  const st = laneStart(l), rows = [];
  if (st) rows.push([st, "Reads your goal, matches it to this lane's cues and starts the route."]);
  for (const t of l.steps) { const m = t.match(/^`\/([\w-]+)/); rows.push([m && D.skills[m[1]] ? m[1] : null, stepText(t)]); }
  rows.push([null, 'Ends with: ' + l.ends]);
  return `<p class="note">Read top to bottom: each step starts when the one above it finishes. Click a skill to open it.</p><ol class="steps" style="--c:${laneColor[l.name]}">${rows.map(([sk, say], i) => `<li class="${on === sk ? 'on' : ''}"><em>${i + 1}</em><div>${sk ? `<button data-skill="${esc(sk)}">${esc(moonTitle(sk))}</button>` : ''}<p>${esc(say)}</p></div></li>`).join('')}</ol>`;
}

/* ---------- pilot materials ---------- */
let pilotGen = 0, pilotStarted = false, pilotFirstSettled = false, pilotDeferredSettled = false, pilotDeferredPaused = false, pilotAbortedCount = 0;
let pilotResetCtrl = new AbortController(), pilotWakeResolve = null, residentInspection = null;
const texCache = new Map(), texPromiseCache = new Map(), bodyTargets = {}, bodySlots = {}, inspCtrls = {}, pilotRequests = [];

function pilotTimeoutMs() {
  if (location.search.includes('test')) {
    const m = /[?&]assetTimeout=(\d+)/.exec(location.search);
    if (m) return Math.max(50, Math.min(10000, +m[1]));
  }
  return 10000;
}
function activeSelectedBody() {
  const f = state.focus;
  if (!f) return null;
  if (f.t === 'hub') return D.pilotAssets?.bodies?.[f.h.id] ? f.h.id : null;
  return f.t === 'skill' && idOf(f.s) === 'tdd' && D.pilotAssets?.bodies?.europa ? 'europa' : null;
}
function bodyStatusText(id) {
  const sl = bodySlots[id];
  if (!R || document.body.classList.contains('list') || !sl) return '';
  if (sl.inspection === 'ready') return ' Globe map: ready (inspection 2K).';
  if (sl.inspection === 'loading') return ' Globe map: loading inspection tier…';
  if (sl.inspection === 'unavailable') return ' Globe map: inspection unavailable (retaining overview/fallback).';
  if (sl.overview === 'ready') return ' Globe map: ready (overview).';
  if (sl.overview === 'loading') return ' Globe map: loading overview…';
  if (sl.overview === 'unavailable') return ' Globe map: unavailable (procedural fallback).';
  return '';
}
function refreshBodyStatus(id) {
  const el = document.querySelector(`[data-asset-status="${id}"]`);
  if (el) el.textContent = bodyStatusText(id);
}
function assetMetaHtml(id) {
  const desc = D.pilotAssets?.bodies?.[id];
  if (!desc) return '';
  const active = bodySlots[id]?.inspection === 'ready' && desc.inspection ? desc.inspection.color : desc.overview;
  const proc = (active.transformations || []).join('; ');
  return `<p class="note surface-meta" data-asset-body="${esc(id)}">Surface data: <a href="${esc(active.source_url)}" target="_blank" rel="noopener">${esc(active.credit)}</a> · ${esc(active.depiction)} (${esc(active.license)}). ${esc(active.coverage_note)}${proc ? ' Processing: ' + esc(proc) + '.' : ''}<span data-asset-status="${esc(id)}">${esc(bodyStatusText(id))}</span></p>`;
}

/* ---------- photo inspection ---------- */
let photoPanelCtrl = null, lightboxCtrl = null, lightboxTrigger = null;
function revokeContainerBlobs(root) {
  root?.querySelectorAll('img[data-blob-url]').forEach(im => {
    try { URL.revokeObjectURL(im.dataset.blobUrl); } catch (x) {}
    delete im.dataset.blobUrl;
  });
}
async function defaultLoadImage(img, asset, signal) {
  if (!asset?.path) throw new Error('missing photo path');
  if (signal?.aborted) throw new DOMException('Aborted', 'AbortError');
  const resp = await fetch(asset.path, { signal });
  if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
  const blob = await resp.blob();
  const objUrl = URL.createObjectURL(blob);
  img.src = objUrl;
  try {
    await new Promise((resolve, reject) => {
      const onAbort = () => reject(new DOMException('Aborted', 'AbortError'));
      if (signal?.aborted) return onAbort();
      signal?.addEventListener('abort', onAbort, { once: true });
      img.onload = () => { signal?.removeEventListener('abort', onAbort); resolve(); };
      img.onerror = () => { signal?.removeEventListener('abort', onAbort); reject(new Error('image decode failed')); };
    });
    if (asset.width && img.naturalWidth !== asset.width) throw new Error(`width ${img.naturalWidth}`);
    if (asset.height && img.naturalHeight !== asset.height) throw new Error(`height ${img.naturalHeight}`);
  } catch (err) {
    URL.revokeObjectURL(objUrl);
    img.removeAttribute('src');
    throw err;
  }
  img.dataset.blobUrl = objUrl;
}
export function renderPhoto(card, intent, { document: doc = globalThis.document, loadImage = defaultLoadImage, signal } = {}) {
  const mode = intent === 'inspection' ? 'inspection' : 'preview';
  const asset = card?.[mode];
  const fig = doc.createElement('figure');
  fig.className = 'photo-card';
  fig.dataset.photoIntent = mode;
  fig.dataset.photoStatus = 'loading';
  const frame = doc.createElement('div');
  frame.className = 'photo-frame';
  const img = doc.createElement('img');
  img.alt = card?.alt || '';
  img.loading = 'lazy';
  frame.appendChild(img);
  const fallback = doc.createElement('div');
  fallback.className = 'photo-fallback';
  fallback.hidden = true;
  const fbHead = doc.createElement('b');
  fbHead.textContent = 'Photo unavailable';
  const fbAlt = doc.createElement('span');
  fbAlt.textContent = card?.alt || '';
  fallback.append(fbHead, fbAlt);
  frame.appendChild(fallback);
  const cap = doc.createElement('figcaption');
  cap.className = 'note';
  cap.textContent = `${card?.caption || ''} `;
  if (asset?.source_url) {
    const a = doc.createElement('a');
    a.href = asset.source_url;
    a.target = '_blank';
    a.rel = 'noopener';
    a.textContent = asset.license ? `Source (${asset.license})` : 'Photo source';
    cap.appendChild(a);
  }
  fig.append(frame, cap);

  const outcome = (async () => {
    if (signal?.aborted) {
      fig.dataset.photoStatus = 'canceled';
      img.hidden = true; fallback.hidden = false;
      return { status: 'canceled' };
    }
    if (!asset || typeof loadImage !== 'function') {
      fig.dataset.photoStatus = 'unavailable';
      img.hidden = true; fallback.hidden = false;
      return { status: 'unavailable', reason: 'missing asset or loader' };
    }
    try {
      await loadImage(img, asset, signal);
      if (signal?.aborted) {
        fig.dataset.photoStatus = 'canceled';
        img.hidden = true; fallback.hidden = false;
        return { status: 'canceled' };
      }
      fig.dataset.photoStatus = 'ready';
      return { status: 'ready' };
    } catch (err) {
      if (signal?.aborted) {
        fig.dataset.photoStatus = 'canceled';
        img.hidden = true; fallback.hidden = false;
        return { status: 'canceled' };
      }
      fig.dataset.photoStatus = 'unavailable';
      img.hidden = true;
      fallback.hidden = false;
      return { status: 'unavailable', reason: err?.message || 'load failed' };
    }
  })();
  return { element: fig, outcome };
}
function photoSectionHtml(bodyId) {
  const entries = Object.entries(D.pilotAssets?.photos || {}).filter(([, c]) => c.body === bodyId);
  if (!entries.length) return '';
  return `<h3>Mission imagery</h3><div class="photo-cards" data-photo-body="${esc(bodyId)}">${entries.map(([cid]) => `<div class="photo-slot" data-photo-id="${esc(cid)}"></div>`).join('')}</div>`;
}
function clearPhotoSlots() {
  photoPanelCtrl?.abort();
  photoPanelCtrl = null;
  revokeContainerBlobs(P);
}
function mountPanelPhotos() {
  const wrap = P.querySelector('[data-photo-body]');
  if (!wrap) return;
  if (document.body.classList.contains('list') && !document.body.classList.contains('detail')) return;
  photoPanelCtrl = new AbortController();
  const sig = photoPanelCtrl.signal;
  wrap.querySelectorAll('[data-photo-id]').forEach(slot => {
    const cid = slot.dataset.photoId, card = D.pilotAssets?.photos?.[cid];
    if (!card) return;
    const { element } = renderPhoto(card, 'preview', { document, signal: sig });
    element.dataset.cardId = cid;
    if (card.inspection) {
      const actions = document.createElement('div');
      actions.className = 'photo-actions';
      const btn = document.createElement('button');
      btn.type = 'button'; btn.className = 'act photo-inspect';
      btn.dataset.inspectPhoto = cid;
      btn.textContent = `Inspect high-res (${card.inspection.width}×${card.inspection.height})`;
      actions.appendChild(btn);
      element.appendChild(actions);
    }
    slot.replaceWith(element);
  });
}
function closeLightbox() {
  const lb = $('lightbox');
  if (!lb || lb.hidden) return;
  lightboxCtrl?.abort();
  lightboxCtrl = null;
  revokeContainerBlobs($('lb-body'));
  $('lb-body').innerHTML = '';
  lb.hidden = true;
  if (lightboxTrigger && document.contains(lightboxTrigger)) lightboxTrigger.focus();
  lightboxTrigger = null;
}
function openPhotoInspection(cid, trigger) {
  const card = D.pilotAssets?.photos?.[cid];
  if (!card) return;
  closeLightbox();
  lightboxTrigger = trigger || document.activeElement;
  $('lb-title').textContent = card.caption || cid;
  const lb = $('lightbox');
  lb.hidden = false;
  lightboxCtrl = new AbortController();
  const { element } = renderPhoto(card, 'inspection', { document, signal: lightboxCtrl.signal });
  $('lb-body').innerHTML = '';
  $('lb-body').appendChild(element);
  $('lb-close')?.focus();
}
function is3DVisible() { return !!R && !document.body.classList.contains('list') && !document.hidden; }
function wakePilotQueue() {
  if (!is3DVisible()) { pilotDeferredPaused = true; return; }
  pilotDeferredPaused = false;
  if (pilotWakeResolve) { const r = pilotWakeResolve; pilotWakeResolve = null; r(); }
  if (R && !pilotStarted && D?.pilotAssets?.bodies) startPilotPipeline();
}
function waitVisible3D(gen) {
  if (gen !== pilotGen) return Promise.resolve(false);
  if (is3DVisible()) { pilotDeferredPaused = false; return Promise.resolve(true); }
  pilotDeferredPaused = true;
  return new Promise(resolve => { pilotWakeResolve = () => resolve(gen === pilotGen); });
}
const nextFrame = () => new Promise(r => requestAnimationFrame(() => r()));

function fetchDecodedTexture(bodyId, tier, asset, signal, shared) {
  const rec = { bodyId, tier, path: asset.path, status: 'loading', t0: Math.round(performance.now()) };
  pilotRequests.push(rec);
  return (async () => {
    const resp = await fetch(asset.path, { signal });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const blob = await resp.blob();
    const url = URL.createObjectURL(blob);
    try {
      const img = await new Promise((resolve, reject) => {
        const im = new Image();
        const abort = () => reject(new DOMException('Aborted', 'AbortError'));
        if (signal?.aborted) return abort();
        signal?.addEventListener('abort', abort, { once: true });
        im.onload = () => { signal?.removeEventListener('abort', abort); resolve(im); };
        im.onerror = () => { signal?.removeEventListener('abort', abort); reject(new Error('decode failed')); };
        im.src = url;
      });
      if (asset.width && img.naturalWidth !== asset.width) throw new Error(`width ${img.naturalWidth}`);
      if (asset.height && img.naturalHeight !== asset.height) throw new Error(`height ${img.naturalHeight}`);
      const tex = new THREE.Texture(img);
      configureTexture(tex, asset, { three: THREE, anisotropy: Math.min(8, R?.capabilities?.getMaxAnisotropy?.() || 4) });
      if (shared) tex.__pilotShared = true;
      rec.status = 'ready';
      return tex;
    } catch (e) {
      rec.status = signal?.aborted ? 'canceled' : 'unavailable';
      throw e;
    } finally {
      URL.revokeObjectURL(url);
    }
  })();
}

function loadOverviewAsset(bodyId, asset) {
  if (texCache.has(asset.path)) return Promise.resolve(texCache.get(asset.path));
  if (texPromiseCache.has(asset.path)) return texPromiseCache.get(asset.path);
  const p = fetchDecodedTexture(bodyId, 'overview', asset, pilotResetCtrl.signal, true)
    .then(tex => { texCache.set(asset.path, tex); texPromiseCache.delete(asset.path); return tex; })
    .catch(e => { texPromiseCache.delete(asset.path); throw e; });
  texPromiseCache.set(asset.path, p);
  return p;
}

function applyMeshMaterial(target, profile, textures) {
  const prev = target.mesh.material;
  target.mesh.material = createBodyMaterial(profile, textures, { three: THREE, anisotropy: Math.min(8, R?.capabilities?.getMaxAnisotropy?.() || 4) });
  if (prev && prev !== target.fallbackMat) prev.dispose?.();
}

function evictResidentInspection(exceptId) {
  if (!residentInspection || residentInspection.bodyId === exceptId) return;
  const { bodyId, colorTex, detailTex } = residentInspection;
  residentInspection = null;
  const desc = D.pilotAssets?.bodies?.[bodyId], tgt = bodyTargets[bodyId], sl = bodySlots[bodyId];
  if (tgt && desc && sl) {
    if (sl.overviewTexs?.color) {
      applyMeshMaterial(tgt, desc.profile, { color: sl.overviewTexs.color });
      sl.resident = 'overview';
    } else if (tgt.fallbackMat) {
      const prev = tgt.mesh.material;
      tgt.mesh.material = tgt.fallbackMat;
      if (prev && prev !== tgt.fallbackMat) prev.dispose?.();
      sl.resident = 'procedural';
    }
    sl.inspection = 'idle';
    refreshBodyStatus(bodyId);
  }
  colorTex?.dispose?.();
  detailTex?.dispose?.();
}

async function ensureOverview(id, gen = pilotGen) {
  const desc = D.pilotAssets?.bodies?.[id], tgt = bodyTargets[id], sl = bodySlots[id];
  if (!desc || !tgt || !sl || sl.overview === 'ready' || sl.overview === 'loading') return sl?.overview;
  sl.overview = 'loading';
  refreshBodyStatus(id);
  const out = await loadPilotMaterial(desc, 'overview', {
    loadTexture: asset => loadOverviewAsset(id, asset),
    signal: pilotResetCtrl.signal,
    timeoutMs: pilotTimeoutMs(),
  });
  if (gen !== pilotGen || out.status === 'canceled') { sl.overview = 'idle'; return 'canceled'; }
  if (out.status !== 'ready') { sl.overview = 'unavailable'; sl.reason = out.reason || ''; refreshBodyStatus(id); return 'unavailable'; }
  sl.overview = 'ready'; sl.overviewTexs = out.textures;
  if (sl.inspection !== 'ready') {
    applyMeshMaterial(tgt, desc.profile, { color: out.textures.color });
    sl.resident = 'overview';
  }
  if (out.textures.ring && tgt.ringMesh) applyRadialRing(tgt.ringMesh, tgt.ringInner, tgt.ringOuter, out.textures.ring, { three: THREE });
  refreshBodyStatus(id);
  return 'ready';
}

async function requestInspection(id, gen = pilotGen) {
  const desc = D.pilotAssets?.bodies?.[id], tgt = bodyTargets[id], sl = bodySlots[id];
  if (!desc?.inspection || !tgt || !sl) return;
  if (sl.inspection === 'ready' || sl.inspection === 'loading') return;
  inspCtrls[id]?.abort();
  const ctrl = new AbortController();
  inspCtrls[id] = ctrl;
  const onReset = () => ctrl.abort();
  pilotResetCtrl.signal.addEventListener('abort', onReset, { once: true });
  sl.inspection = 'loading';
  refreshBodyStatus(id);
  const out = await loadPilotMaterial(desc, 'inspection', {
    loadTexture: (asset, sig) => fetchDecodedTexture(id, 'inspection', asset, sig, false),
    signal: ctrl.signal,
    timeoutMs: pilotTimeoutMs(),
  });
  pilotResetCtrl.signal.removeEventListener('abort', onReset);
  if (inspCtrls[id] === ctrl) delete inspCtrls[id];
  if (gen !== pilotGen || out.status === 'canceled' || activeSelectedBody() !== id) {
    if (out.status === 'ready') { pilotAbortedCount++; out.textures.color?.dispose?.(); out.textures.detail?.dispose?.(); }
    else if (out.status === 'canceled') pilotAbortedCount++;
    if (sl.inspection === 'loading') { sl.inspection = 'idle'; refreshBodyStatus(id); }
    return;
  }
  if (out.status !== 'ready') { sl.inspection = 'unavailable'; sl.reason = out.reason || ''; refreshBodyStatus(id); return; }
  evictResidentInspection(id);
  applyMeshMaterial(tgt, desc.profile, out.textures);
  residentInspection = { bodyId: id, colorTex: out.textures.color, detailTex: out.textures.detail };
  sl.inspection = 'ready'; sl.resident = 'inspection';
  refreshBodyStatus(id);
}

function syncPilotSelection() {
  const sel = activeSelectedBody();
  for (const [id, ctrl] of Object.entries(inspCtrls)) {
    if (id !== sel) { ctrl.abort(); delete inspCtrls[id]; if (bodySlots[id]?.inspection === 'loading') { bodySlots[id].inspection = 'idle'; refreshBodyStatus(id); } }
  }
  if (!sel || !is3DVisible()) return;
  if (bodySlots[sel]?.overview !== 'ready') ensureOverview(sel, pilotGen);
  if (D.pilotAssets?.bodies?.[sel]?.inspection) requestInspection(sel, pilotGen);
}

function initPilotTargets() {
  const bodies = D?.pilotAssets?.bodies;
  if (!bodies) return;
  for (const [id, desc] of Object.entries(bodies)) {
    const mesh = id === 'europa' ? nodes[slugOf('tdd')]?.core : byId[id]?.mesh;
    if (!mesh) continue;
    const satRing = id === 'saturn' ? byId.saturn?.orbit?.satRing : null;
    const r = WORLD_RADII.saturn ?? 4.6;
    bodyTargets[id] = { mesh, fallbackMat: mesh.material, ringMesh: satRing, ringInner: r * 1.32, ringOuter: r * 2.15 };
    bodySlots[id] = { overview: 'idle', inspection: desc.inspection ? 'idle' : null, resident: 'procedural', overviewTexs: null, reason: '' };
  }
}

async function startPilotPipeline() {
  const bodies = D?.pilotAssets?.bodies;
  if (!bodies || pilotStarted || !is3DVisible()) return;
  pilotStarted = true;
  const gen = pilotGen;
  const firstIds = Object.entries(bodies).filter(([, d]) => d.inspection || d.ring).map(([id]) => id);
  const deferredIds = Object.entries(bodies).filter(([, d]) => !d.inspection && !d.ring).map(([id]) => id);
  await Promise.all(firstIds.map(id => ensureOverview(id, gen)));
  if (gen !== pilotGen) return;
  pilotFirstSettled = true;
  syncPilotSelection();
  for (const id of deferredIds) {
    if (!(await waitVisible3D(gen))) return;
    await nextFrame();
    if (gen !== pilotGen) return;
    await ensureOverview(id, gen);
  }
  if (gen === pilotGen) pilotDeferredSettled = true;
}

function resetPilotPipeline() {
  pilotGen++;
  pilotResetCtrl.abort();
  pilotResetCtrl = new AbortController();
  for (const ctrl of Object.values(inspCtrls)) ctrl.abort();
  for (const k of Object.keys(inspCtrls)) delete inspCtrls[k];
  if (pilotWakeResolve) { const r = pilotWakeResolve; pilotWakeResolve = null; r(); }
  evictResidentInspection(null);
  for (const tex of texCache.values()) tex?.dispose?.();
  texCache.clear(); texPromiseCache.clear();
  for (const k of Object.keys(bodyTargets)) delete bodyTargets[k];
  for (const k of Object.keys(bodySlots)) delete bodySlots[k];
  pilotStarted = pilotFirstSettled = pilotDeferredSettled = pilotDeferredPaused = false;
  pilotRequests.length = 0;
}

function pilotTelemetry() {
  const gpuReady = t => !!(t && R?.properties?.get(t)?.__webglTexture);
  const meshes = Object.fromEntries(Object.entries(bodyTargets).map(([id, tgt]) => {
    const m = tgt.mesh?.material, map = m?.map || null, det = m?.userData?.pilotDetailTex || null;
    return [id, {
      hasMap: !!map,
      name: map?.name || null,
      width: map?.image?.width || 0,
      height: map?.image?.height || 0,
      gpuBound: gpuReady(map),
      detailBound: gpuReady(det),
      profile: m?.userData?.pilotProfile || null,
      resident: bodySlots[id]?.resident || 'procedural',
    }];
  }));
  const satRing = bodyTargets.saturn?.ringMesh;
  const ringUv = satRing?.geometry?.attributes?.uv;
  return {
    startup: { firstGroupSettled: pilotFirstSettled, deferredSettled: pilotDeferredSettled, deferredPaused: pilotDeferredPaused, abortedCount: pilotAbortedCount },
    requests: pilotRequests.map(r => ({ ...r })),
    slots: Object.fromEntries(Object.entries(bodySlots).map(([id, s]) => [id, { overview: s.overview, inspection: s.inspection, resident: s.resident, reason: s.reason }])),
    meshes,
    residentInspection: residentInspection?.bodyId || null,
    ring: satRing ? {
      hasMap: !!satRing.material?.map,
      width: satRing.material?.map?.image?.width || 0,
      height: satRing.material?.map?.image?.height || 0,
      transparent: !!satRing.material?.transparent,
      gpuBound: gpuReady(satRing.material?.map),
      uvSample: ringUv ? [ringUv.getX(0), ringUv.getX(ringUv.count - 1)] : null,
    } : null,
  };
}

/* ---------- panel ---------- */
const P = $('panel');
function skillBadge(m) {
  if (!m) return '';
  if (m.status === 'provisional') return '<span class="moon-tag badge-provisional">◇ Provisional satellite</span>';
  return isBorrowed(m) ? '<span class="moon-tag badge-borrowed">◌ Borrowed moon</span>' : '<span class="moon-tag badge-natural">● Natural moon</span>';
}
function skillRow(s) {
  const k = D.skills[s], m = moonOf(s), sid = stableIdOf[s] || s;
  const n = (lanesThrough[s] || []).length, by = k.calledBy.length;
  const use = n ? (n === 1 ? '1 lane' : n + ' lanes') : by ? `used by ${by} skill${by === 1 ? '' : 's'}` : 'on request only';
  const kind = m ? (m.status === 'provisional' ? 'Provisional satellite' : isBorrowed(m) ? `Borrowed moon · Orbits ${m.parent.name}` : `Natural moon · Orbits ${m.parent.name}`) : use;
  const aria = m ? `${moonTitle(s)} (${kind}, shown at ${hubOf[s]?.display || ''})` : `/${s}`;
  return `<button class="row" data-skill="${esc(s)}" data-stable-id="${esc(sid)}" data-moon-status="${esc(m?.status || '')}" aria-label="${esc(aria)}"><b>${esc(moonTitle(s))}</b><i>${esc(m ? (m.status === 'provisional' ? 'Provisional' : isBorrowed(m) ? 'Borrowed moon' : 'Natural moon') : use)}</i><small>${esc(short(k.description))}</small></button>`;
}
function fileRow(p, strip) {
  const sz = D.sizes[p] || 0;
  return `<button class="row" data-file="${esc(p)}"><b>${esc(strip ? p.replace(strip, '') : rel(p))}</b><i>${(sz / 1024).toFixed(1)} KB</i></button>`;
}
function aliasChipHtml(id, a) {
  const tSlug = slugOf(a.target);
  const aria = `${a.name} shortcut: Opens ${moonOf(tSlug)?.name || tSlug} · /${tSlug} · ${hubOf[tSlug]?.name || 'Core'}`;
  return `<button class="chip badge-shortcut" data-alias="${esc(id)}" data-target="${esc(a.target)}" aria-label="${esc(aria)}">↗ ${esc(a.name)} · Shortcut</button>`;
}

function overview() {
  const n = Object.keys(D.skills).length;
  const phaseHubs = hubs.filter(h => h.kind === 'phase');
  const ringHubs = hubs.filter(h => h.kind === 'ring');
  P.innerHTML = `<p class="kicker">How it works</p><h2>${['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven'][D.phases.length] || D.phases.length} phases, ${D.lanes.length} lanes</h2>
  <p>Work enters through <b>/go</b> or a scheduled prompt, rides a lane outward through the orbits and leaves as a pull request. Ideation circles closest to the Sun and Wrap up farthest; phase gaps scale with folder text. Thin arrows show the principal route, and focusing a world or moon reveals its local inputs and outputs.</p>
  <div class="figs">${[[n, 'skills', 'view:skills'], [D.lanes.length, 'lanes', 'view:lanes'], [D.stores.length, 'stores', 'view:stores'], [D.core.files.length, 'core files', 'hub:' + (byId.sun ? 'sun' : 'core')]].map(([v, l, a]) => `<button data-crumb="${a}"><b>${v}</b><span>${l}</span></button>`).join('')}</div>
  <h3>Phases</h3><div class="rows">${phaseHubs.map(p => `<button class="row" data-hub="${esc(p.id)}"><b>${esc(p.display)}</b><i>${p.skills.length} skills</i><small>${esc(p.blurb)}</small></button>`).join('')}</div>
  <h3>Outer belt and auxiliary</h3><div class="rows">${ringHubs.map(p => `<button class="row" data-hub="${esc(p.id)}"><b>${esc(p.display)}</b><i>${p.skills.length} skills</i><small>${esc(p.blurb)}</small></button>`).join('')}
  <button class="row" data-hub="${byId.sun ? 'sun' : 'core'}"><b>${esc(byId.sun ? byId.sun.display : 'Core')}</b><i>${D.core.files.length} files</i><small>AGENTS.md, references, hooks, stores and scaffolding</small></button></div>
  <p class="note">Snapshot of Jplugin ${esc(D.version)}, master at ${esc(D.commit[0])}, ${esc(new Date(D.commit[1]).toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' }))}.</p>`;
}
function storesPanel() {
  P.innerHTML = `<p class="kicker">Where the work is written down</p><h2>Stores</h2><p>The files and folders the phases write to and read back. They're how one session hands work to the next.</p>
  <div class="rows">${D.stores.map(x => `<details class="grp"${x.path === state.store ? ' open' : ''}><summary>${esc(x.path)}<i>${x.users.length} skills</i></summary><p><b>${esc(x.role)}.</b> ${esc(x.about)}</p><h3>Skills that read or write it</h3>${sChips(x.users)}</details>`).join('')}</div>`;
}
function skillsPanel() {
  P.innerHTML = `<p class="kicker">Everything on the map</p><h2>${Object.keys(D.skills).length} skills</h2><p>Grouped by world, then the auxiliary track and the core.</p>
  ${hubs.slice(1).concat(hubs[0]).map(h => `<details class="grp"><summary>${esc(h.display)}<i>${h.skills.length}</i></summary><div class="rows">${h.skills.map(skillRow).join('')}</div></details>`).join('')}`;
}
function lanesPanel() {
  P.innerHTML = `<p class="kicker">Routes through the phases</p><h2>${D.lanes.length} lanes</h2><p>A lane is what an agent runs next: a fixed chain of skills from a starting point to a pull request or an answer. Pick one to see its route.</p>
  ${GROUPS.map(([k, t]) => `<h3>${t}</h3><div class="rows">${D.lanes.filter(l => l.kind === k).map(l => `<button class="row" data-lane="${esc(l.name)}" style="border-left:4px solid ${laneColor[l.name]}"><b>${esc(l.name)}</b><i>${l.chain.length} skills</i><small>Ends: ${esc(l.ends)}</small></button>`).join('')}</div>`).join('')}`;
}
function hubPanel(h) {
  if (h.kind === 'core') return corePanel();
  const lanes = [...new Set(h.skills.flatMap(s => lanesThrough[s] || []))];
  const meas = h.kind === 'phase' ? `<p class="note">Its phase skills hold ${phaseWords(h).toLocaleString()} words. That sets the gap before its orbit.</p>` : '';
  const w = h.world;
  const worldMeta = w ? `<p>${esc(w.rationale)}</p><p class="note">Astronomy source: <a href="${esc(w.source_url)}" target="_blank" rel="noopener">${esc(w.name)} (${esc(kindText(w.kind))})</a></p>` : '';
  const hostAliases = CEL ? Object.entries(CEL.aliases || {}).filter(([, a]) => a.host === h.id) : [];
  P.innerHTML = `<p class="kicker">${h.kind === 'phase' ? 'Phase ' + (h.i + 1) + ' of ' + D.phases.length : 'Outer ring'}</p><h2>${esc(h.display)}</h2><p>${esc(h.blurb)}</p>${worldMeta}${assetMetaHtml(h.id)}${meas}
  ${hostAliases.length ? `<div class="chips" style="margin:8px 0">${hostAliases.map(([id, a]) => aliasChipHtml(id, a)).join('')}</div>` : ''}
  ${h.group === 'routines' ? ROUTINE_NOTE : ''}
  ${photoSectionHtml(h.id)}
  <h3>Skills</h3><div class="rows">${h.skills.map(skillRow).join('')}</div>
  ${lanes.length ? `<h3>Lanes that pass through</h3><div class="chips">${lanes.map(laneChip).join('')}</div>` : ''}`;
}
function corePanel() {
  const by = g => D.core.files.filter(g);
  const sun = CEL?.worlds?.sun;
  P.innerHTML = `<p class="kicker">The sun</p><h2>${esc(sun ? 'Sun · Core' : 'Core')}</h2>${sun ? `<p>${esc(sun.rationale)}</p><p class="note">Astronomy source: <a href="${esc(sun.source_url)}" target="_blank" rel="noopener">Sun (star)</a></p>` : ''}
  <p>What every skill leans on: the agent instructions, shared contracts, session hooks, the task registry, and the stores the phases write to.</p>
  ${[['Instructions', by(p => !p.includes('/') || p.startsWith('docs/')).map(p => fileRow(p))],
     ['Shared references', by(p => p.startsWith('.agents/references/')).map(p => fileRow(p, '.agents/references/'))],
     ['Hooks', by(p => p.includes('hooks')).map(p => fileRow(p))],
     ['Task registry', D.core.skills.map(skillRow)],
     ['Stores', D.stores.map(s => `<button class="row" data-store="${esc(s.path)}"><b>${esc(s.path)}</b><i>${s.users.length} skills</i><small>${esc(s.role)}</small></button>`)],
     ['CI', by(p => p.startsWith('.github/')).map(p => fileRow(p, '.github/workflows/'))],
     ['Scaffolding', D.folders.map(f => `<div class="row"><b>${esc(f.path)}</b><i>${f.files} files</i><small>${esc(f.role)}</small></div>`)]
    ].map(([t, rows]) => `<details class="grp"><summary>${t}<i>${rows.length}</i></summary><div class="rows">${rows.join('')}</div></details>`).join('')}`;
}
const laneChip = n => `<button class="chip" style="--c:${laneColor[n]}" data-lane="${esc(n)}" aria-pressed="${state.lane === n}">${esc(n)}</button>`;
const sChips = list => list.length ? `<div class="chips">${list.map(s => `<button class="chip" data-skill="${esc(s)}">${esc(moonTitle(s))}</button>`).join('')}</div>` : '<p>None</p>';

function moonPanel(s) {
  const m = moonOf(s);
  if (!m) return '';
  const h = hubOf[s];
  if (m.status === 'provisional') {
    return `<div class="moon-card"><p>${skillBadge(m)}</p><p>Shown at ${esc(h?.display || m.host)}. ${esc(m.rationale)}</p><p class="note">Provisional placeholder until a reviewed, sourced catalog moon link is recorded.</p></div>`;
  }
  const parentLine = `Orbits ${m.parent.name} · ${kindText(m.parent.kind)}`;
  const hostLine = `Shown at ${h?.display || m.host}`;
  let html = `<div class="moon-card"><p>${skillBadge(m)} <strong>${esc(m.name)}</strong><br>${esc(parentLine)}<br>${esc(hostLine)}</p><p>${esc(m.rationale)}</p><p class="note">Astronomy source: <a href="${esc(m.source_url)}" target="_blank" rel="noopener">${esc(m.name)}</a> · <a href="${esc(m.parent.source_url)}" target="_blank" rel="noopener">${esc(m.parent.name)}</a></p></div>${idOf(s) === 'tdd' ? assetMetaHtml('europa') + photoSectionHtml('europa') : ''}`;
  if (idOf(s) === 'spec-review') {
    html += `<div class="dysnomia-card"><h3>Elephant &amp; Goldfish review</h3>
    <ol class="review-blocks">
      <li><div><b>1. Elephant · author with context</b><p>Write the spec from the repository and decisions, then start a review run when the trigger calls for one.</p></div></li>
      <li><div><b>2. Goldfish · independent reading</b><p>One reviewer in a fresh context receives the spec and brief without the author's conversation or conclusions. It reports comprehension, zoom-out, readiness and design findings.</p></div></li>
      <li><div><b>3. Elephant · answer and record</b><p>Compare the paraphrases, edit for applied findings and record one answer per finding. An applied answer does not itself start another review.</p></div></li>
      <li><div><b>4. Return and continue</b><p>An open finding or unrun review goes back to planning and its decision table. A material change can warrant a new independent run. Refresh /slice after recording so blockers stay visible. Readiness unlocks the fresh build handoff.</p></div></li>
    </ol>
    <p class="note">Workflow source: <button class="lk" data-file="${SK}${esc(s)}/SKILL.md">${esc(s)}/SKILL.md</button></p>
    <button class="act" id="return-plan" type="button">Return to planning</button></div>`;
  }
  return html;
}

function skillPanel(s) {
  const k = D.skills[s], h = hubOf[s];
  const stores = D.stores.filter(x => x.users.includes(s)).map(x => x.path);
  P.innerHTML = `<p class="kicker">${esc(h.display || h.name)}</p><h2>/${esc(s)}</h2>${moonPanel(s)}<p>${esc(k.description)}</p>
  <div class="figs"><div><b>${k.words}</b><span>words</span></div><div><b>${k.files.length}</b><span>files</span></div><div><b>${k.calledBy.length}</b><span>called by</span></div><div><b>${k.calls.length}</b><span>calls</span></div></div>
  <button class="act" data-file="${SK}${esc(s)}/SKILL.md" style="width:100%">Open SKILL.md</button>
  ${(lanesThrough[s] || []).length ? `<h3>Lanes through here</h3><div class="chips">${lanesThrough[s].map(laneChip).join('')}</div>` : ''}
  ${(lanesVia[s] || []).length ? `<h3>Reached from these lanes</h3><p class="note">Not a lane step itself, but a skill on the lane calls or mentions it (${esc(k.calledBy.filter(c => D.lanes.some(l => l.chain.includes(c))).map(c => '/' + c).join(', '))}).</p><div class="chips">${lanesVia[s].map(laneChip).join('')}</div>` : ''}
  <h3>Calls or mentions</h3>${sChips(k.calls)}<h3>Called or mentioned by</h3>${sChips(k.calledBy)}
  ${stores.length ? `<h3>Writes or reads</h3><div class="chips">${stores.map(x => `<button class="chip" data-store="${esc(x)}">${esc(x)}</button>`).join('')}</div>` : ''}
  <h3>Files</h3><div class="rows">${k.files.map(p => fileRow(p)).join('')}</div>`;
}
function aliasPanel(id) {
  const a = CEL?.aliases?.[id];
  if (!a) return overview();
  const tSlug = slugOf(a.target), targetMoon = moonOf(tSlug);
  const labelText = `Opens ${targetMoon?.name || tSlug} · /${tSlug} · ${hubOf[tSlug]?.name || 'Core'}`;
  P.innerHTML = `<p class="kicker">Main Asteroid Belt · <span class="moon-tag badge-shortcut">↗ Shortcut</span></p><h2>${esc(a.name)}</h2>
  <p><b>${esc(labelText)}</b></p><p>${esc(a.rationale)}</p>
  <p class="note">Astronomy source: <a href="${esc(a.source_url)}" target="_blank" rel="noopener">${esc(a.name)}</a></p>
  <div class="rows"><button class="row" data-skill="${esc(tSlug)}" data-target="${esc(a.target)}" aria-label="${esc(a.name + ' shortcut: ' + labelText)}"><b>${esc(moonTitle(tSlug))}</b><i>Go to Core</i><small>${esc(labelText)}</small></button></div>`;
}
function lanePanel(n) {
  const l = D.lanes.find(x => x.name === n), c = laneColor[n];
  P.innerHTML = `<p class="kicker" style="color:${c}">${esc(GROUPS.find(g => g[0] === l.kind)[1])}</p><h2>${esc(n)}</h2>
  ${l.cues ? `<p><b>Cues:</b> ${esc(l.cues)}</p>` : ''}
  <h3>The route</h3>${stepList(l)}
  ${l.kind === 'sweep' ? ROUTINE_NOTE : ''}
  <button class="act" data-file="${esc(l.file)}" style="width:100%;margin-top:12px">Open lane file</button>`;
}
function simpPanel() {
  const sk = Object.values(D.skills);
  const top = (arr, f, n = 8) => { const a = [...arr].sort((x, y) => f(y) - f(x)).slice(0, n), m = f(a[0]) || 1; return a.map(x => [x, f(x), f(x) / m]); };
  const bars = (rows, lab) => rows.map(([x, v, w]) => `<button class="bar" data-${lab.k}="${esc(lab.id(x))}"><span>${esc(lab.n(x))}</span><div style="width:${Math.max(4, w * 100)}%"></div><em>${v}</em></button>`).join('');
  const S = { k: 'skill', id: x => x.name, n: x => '/' + x.name };
  const orphans = sk.filter(x => !x.calledBy.length && !(lanesThrough[x.name] || []).length).map(x => x.name);
  P.innerHTML = `<p class="kicker" style="color:var(--hot)">Simplify overlay</p><h2>Where to unhobble</h2>
  <p>Stars now glow by size, cold blue for lean and rose for heavy, and swell with how many files point at them. Everything here is read from the repository.</p>
  <h3>Heaviest skill folders (words)</h3>${bars(top(sk, x => x.folderWords), S)}
  <h3>Most depended on (called by)</h3>${bars(top(sk, x => x.calledBy.length), S)}
  <h3>Longest lanes (hops)</h3>${bars(top(D.lanes, x => x.chain.length, 6), { k: 'lane', id: x => x.name, n: x => x.name })}
  <h3>Nothing calls these, and no lane runs through them</h3>${sChips(orphans)}`;
}
function render() {
  if (state.tour) return;
  clearPhotoSlots();
  if (state.simp && !state.focus && !state.lane) simpPanel();
  else if (state.lane && !state.focus) lanePanel(state.lane);
  else if (!state.focus && state.view) {
    if (state.view.startsWith('alias:')) aliasPanel(state.view.slice(6));
    else ({ stores: storesPanel, skills: skillsPanel, lanes: lanesPanel })[state.view]?.();
  } else if (!state.focus) overview();
  else if (state.focus.t === 'hub') hubPanel(state.focus.h);
  else skillPanel(state.focus.s);
  P.scrollTop = 0; crumbs(); laneBar(); decoBar(); drawGuide(); mountPanelPhotos();
}
function crumbs() {
  document.body.classList.toggle('detail', !!(state.focus || state.lane || state.view || state.simp || state.tour));
  const c = [['Map', 'home']];
  const f = state.focus;
  if (f) {
    const h = f.t === 'hub' ? f.h : hubOf[f.s];
    c.push([h.display || h.name, 'hub:' + h.id]);
    if (f.t === 'skill') c.push([moonTitle(f.s), 'skill:' + f.s]);
  } else if (state.lane) c.push(['Lane ' + state.lane, 'lane:' + state.lane]);
  else if (state.view) {
    const labelName = state.view.startsWith('alias:') ? (CEL?.aliases?.[state.view.slice(6)]?.name || 'Shortcut') : state.view[0].toUpperCase() + state.view.slice(1);
    c.push([labelName, 'view:' + state.view]);
  }
  $('crumbs').innerHTML = (hist.length ? '<button data-back="1" aria-label="Back">‹ Back</button><span>|</span>' : '') + c.map(([n, a]) => `<button data-crumb="${esc(a)}">${esc(n)}</button>`).join('<span>›</span>');
}
const ROUTINE_NOTE = '<p class="note">A routine is a prompt that calls a skill. Your harness decides when to run it.</p>';
const GROUPS = [['go', 'You start it with /go'], ['sweep', 'A scheduled prompt runs /sweep']];
function decoBar() { $('decoSeg').innerHTML = [['simple', 'Simple'], ['detailed', 'Detailed']].map(([k, n]) => `<button role="radio" data-deco="${k}" aria-checked="${state.deco === k}">${n}</button>`).join(''); }
function laneBar() {
  $('lanes').innerHTML = GROUPS.map(([k, t]) => `<h4>${t}</h4>` + D.lanes.filter(l => l.kind === k).map(l => `<button class="ln" style="--c:${laneColor[l.name]}" data-lane="${esc(l.name)}" aria-pressed="${state.lane === l.name}"><span></span><b>${esc(l.name)}</b><i>${l.chain.length ? l.chain.length + (l.chain.length === 1 ? ' skill' : ' skills') : 'no chain'}</i></button>`).join('')).join('');
}

/* ---------- terminal ---------- */
const md = s => { const r = new marked.Renderer(); r.html = h => esc(h); return marked.parse(s, { renderer: r, mangle: false, headerIds: false }); };
async function openFile(p) {
  $('term').classList.add('on'); $('tpath').textContent = p; $('tmeta').textContent = '';
  $('tgh').href = `https://github.com/${D.repo}/blob/master/${p}`;
  $('tbody').textContent = 'connecting…';
  const outs = D.links[p] || [], ins = inbound[p] || [];
  $('tside').innerHTML = `<h4>points to (${outs.length})</h4>${outs.map(x => `<button data-file="${esc(x)}">${esc(rel(x))}</button>`).join('') || '<p>none</p>'}<h4>pointed at by (${ins.length})</h4>${ins.map(x => `<button data-file="${esc(x)}">${esc(rel(x))}</button>`).join('') || '<p>none</p>'}`;
  let t;
  try { t = (await loadFiles())[p]; } catch (e) { $('tbody').textContent = 'Could not load the file snapshot: ' + e.message; return; }
  if (t == null) { $('tbody').textContent = 'This file is too large to embed. Open it on GitHub.'; $('tmeta').textContent = ''; return; }
  $('tmeta').textContent = `${t.split(/\s+/).filter(Boolean).length} words`;
  const b = $('tbody');
  if (p.endsWith('.md') && typeof marked !== 'undefined') b.innerHTML = md(t.replace(/^---\n([\s\S]*?)\n---\n/, (m, fm) => '```yaml\n' + fm + '\n```\n'));
  else { b.innerHTML = '<pre></pre>'; b.firstChild.textContent = t; }
  b.scrollTop = 0; $('tclose').focus();
}
$('tclose').onclick = () => { $('term').classList.remove('on'); last = performance.now(); };
$('tcopy').onclick = () => navigator.clipboard?.writeText($('tpath').textContent).then(() => { $('tcopy').textContent = 'Copied'; setTimeout(() => $('tcopy').textContent = 'Copy path', 1200); }, () => {});

/* ---------- list view ---------- */
function listView() {
  const sec = h => `<section><h2><button class="lk" data-hub="${esc(h.id)}">${esc(h.display)}</button></h2><p>${esc(h.blurb)}</p>${h.world ? `<p class="note">${esc(h.world.rationale)} <a href="${esc(h.world.source_url)}" target="_blank" rel="noopener">Source</a></p>` : ''}${h.skills.map(skillRow).join('')}</section>`;
  const phaseHubs = hubs.filter(h => h.kind === 'phase');
  const ringHubs = hubs.filter(h => h.kind === 'ring');
  const coreHub = hubs[0];
  const aliasHtml = CEL && Object.keys(CEL.aliases || {}).length
    ? `<h2 style="margin:24px 0 12px">Shortcuts</h2><div class="rows">${Object.entries(CEL.aliases).map(([id, a]) => {
      const tSlug = slugOf(a.target);
      const text = `Opens ${moonOf(tSlug)?.name || tSlug} · /${tSlug} · ${hubOf[tSlug]?.name || 'Core'}`;
      return `<button class="row" data-alias="${esc(id)}" data-target="${esc(a.target)}" aria-label="${esc(a.name + ' shortcut: ' + text)}"><b>↗ ${esc(a.name)} → ${esc(moonOf(tSlug)?.name || tSlug)} · /${esc(tSlug)}</b><i>Shortcut</i><small>${esc(text)}</small></button>`;
    }).join('')}</div>` : '';
  const legendHtml = `<section style="margin-top:24px"><h2>Legend and scale</h2><p class="note">Orbits advance outward from Ideation through Wrap up; gaps scale with folder word counts. <span class="moon-tag badge-natural">● Natural moon</span> orbits its displayed world; <span class="moon-tag badge-borrowed">◌ Borrowed moon</span> preserves its real astronomical parent alongside its workflow host; <span class="moon-tag badge-shortcut">↗ Shortcut</span> opens its target without adding a duplicate skill.</p></section>`;
  $('list').innerHTML = `<h2 style="margin:8px 0 12px">Phases</h2><div class="grid">${phaseHubs.map(sec).join('')}</div>
  <h2 style="margin:24px 0 12px">Outer ring and core</h2><div class="grid">${ringHubs.map(sec).join('')}<section><h2><button class="lk" data-hub="${esc(coreHub.id)}">${esc(coreHub.display)}</button></h2><p>Instructions, references, hooks and CI</p>${coreHub.skills.map(skillRow).join('')}${D.core.files.map(p => fileRow(p)).join('')}</section></div>
  ${aliasHtml}
  <h2 style="margin:24px 0 12px">Lanes</h2><div class="grid">${D.lanes.map(l => `<section style="border-color:${laneColor[l.name]}"><h2><button class="lk" data-lane="${esc(l.name)}">${esc(l.name)}</button></h2><p>${esc(GROUPS.find(g => g[0] === l.kind)[1])}</p>${stepList(l)}</section>`).join('')}</div>
  ${legendHtml}`;
}

/* ---------- 3D ---------- */
let started = false, stars, orbitLabels = [], down = null, R, scene, cam, ctl, pick = [], nodes = {}, laneObjs = {}, moons = [], ships = [], edges, fly = null, last = performance.now(), idle = 0;
let routes3D = null, orbitPaused = false, orbitClock = 0, diagramMode = 'main', hoverRoute = '', edgeStamp = '', drawAt = 0;
let trackRadii = {}, vestaState = null, vestaLabel = null;
let ray, mv, tip, tmp;
const V = (x, y, z) => new THREE.Vector3(x, y, z);
const polar = (r, a) => V(Math.cos(a) * r, 0, Math.sin(a) * r);
const RING_ANGLE = Math.PI / 180;

let HALO, DOT;
function haloTex() {
  if (HALO) return HALO;
  const c = document.createElement('canvas'); c.width = c.height = 256; const g = c.getContext('2d'), im = g.createImageData(256, 256);
  for (let i = 0; i < 65536; i++) { const r = Math.min(1, Math.hypot(i % 256 - 127.5, (i >> 8) - 127.5) / 127.5), a = (1 / (1 + 40 * r * r) - 1 / 41) * (1 - r); im.data.fill(255, i * 4, i * 4 + 3); im.data[i * 4 + 3] = a * 255; }
  g.putImageData(im, 0, 0); return HALO = new THREE.CanvasTexture(c);
}
function dotTex() {
  if (DOT) return DOT;
  const c = document.createElement('canvas'); c.width = c.height = 32; const g = c.getContext('2d');
  const gr = g.createRadialGradient(16, 16, 0, 16, 16, 16); gr.addColorStop(0, '#fff'); gr.addColorStop(.55, '#fff'); gr.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = gr; g.fillRect(0, 0, 32, 32); return DOT = new THREE.CanvasTexture(c);
}
function glow(color, size, op = 1) {
  const m = new THREE.SpriteMaterial({ map: haloTex(), color, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, opacity: op });
  const s = new THREE.Sprite(m); s.scale.set(size, size, 1); return s;
}
function beam(color) {
  const m = new THREE.ShaderMaterial({
    uniforms: { c: { value: color }, o: { value: .5 }, w: { value: 1 } }, transparent: true, depthWrite: false,
    vertexShader: 'uniform float w;varying float e,f;void main(){vec4 q=modelViewMatrix*vec4(position,1.);float r=clamp(-q.z*.0011,.035,.34)*w;vec4 v=modelViewMatrix*vec4(position+normal*(r-.16),1.);e=abs(dot(normalize(normalMatrix*normal),normalize(-v.xyz)));f=exp(-pow(v.z*.0016,2.));gl_Position=projectionMatrix*v;}',
    fragmentShader: 'uniform vec3 c;uniform float o;varying float e,f;void main(){gl_FragColor=vec4(c*(.8+.9*e*e),o*f*smoothstep(0.,.75,e));\n#include <encodings_fragment>\n}'
  });
  m.color = m.uniforms.c.value; return m;
}
function bead(hex) {
  const m = new THREE.ShaderMaterial({
    uniforms: { c: { value: new THREE.Color(hex) } },
    vertexShader: 'varying vec3 n,w;void main(){n=mat3(modelMatrix)*normal;vec4 q=modelMatrix*vec4(position,1.);w=q.xyz;gl_Position=projectionMatrix*viewMatrix*q;}',
    fragmentShader: 'uniform vec3 c;varying vec3 n,w;void main(){vec3 N=normalize(n),E=normalize(cameraPosition-w),S=normalize(-w);float v=max(0.,dot(N,E)),k=max(0.,dot(N,S)*.6+.4),rim=pow(1.-v,3.),spec=pow(max(0.,dot(N,normalize(E+S))),60.);gl_FragColor=vec4(c*(.10+.75*k*k+.9*rim+.55*pow(v,6.))+vec3(1.,.95,.88)*(spec*1.6+1.5*pow(v,34.)),1.);\n#include <encodings_fragment>\n}'
  });
  m.color = m.uniforms.c.value; return m;
}
function ground(map, bumpScale, roughness) {
  const m = new THREE.MeshStandardMaterial({ map, bumpMap: map, bumpScale, roughness });
  m.onBeforeCompile = s => { s.fragmentShader = s.fragmentShader.replace('#include <lights_physical_pars_fragment>', THREE.ShaderChunk.lights_physical_pars_fragment.replace('float dotNL = saturate( dot( geometry.normal, directLight.direction ) );', 'float dotNL = pow( saturate( dot( geometry.normal, directLight.direction ) * .72 + .28 ), 1.7 );').replace(/reflectedLight\.directSpecular \+= irradiance[^;]*;/g, '')); };
  return m;
}
function label(text, cls, sub) {
  const b = document.createElement('button'); b.className = 'lb ' + (cls || ''); b.textContent = text;
  if (sub) { const s = document.createElement('small'); s.textContent = sub; b.append(s); }
  $('labels').append(b); return b;
}
const PHASE_HUES = ['#7cc7ff', '#5ef2d6', '#ffb86b', '#ff7aa8', '#9dff8a', '#b8a6ff'];
function rng(seed) { let x = seed * 9301 + 49297; return () => ((x = (x * 16807) % 2147483647) / 2147483647); }
function noiseField(seed) {
  const r = rng(seed), G = 64, g = Array.from({ length: G * G }, r);
  const at = (x, y) => g[((y % G + G) % G) * G + ((x % G + G) % G)];
  const sm = t => t * t * (3 - 2 * t);
  const n = (x, y) => {
    const xi = Math.floor(x), yi = Math.floor(y), u = sm(x - xi), v = sm(y - yi);
    return (at(xi, yi) * (1 - u) + at(xi + 1, yi) * u) * (1 - v) + (at(xi, yi + 1) * (1 - u) + at(xi + 1, yi + 1) * u) * v;
  };
  return (x, y, o = 5) => { let a = 0, f = 1, w = .5; for (let i = 0; i < o; i++) { a += n(x * f, y * f) * w; f *= 2; w *= .5; } return a; };
}
function surface(kind, hex, seed) {
  const W = 512, H = 256, c = document.createElement('canvas'); c.width = W; c.height = H;
  const g = c.getContext('2d'), img = g.createImageData(W, H), fb = noiseField(seed);
  const baseC = new THREE.Color(hex), hsl = {}; baseC.getHSL(hsl);
  const col = new THREE.Color();
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const u = x / W * 8, v = y / H * 4; let l, h = hsl.h, sat = hsl.s * .7;
    if (kind === 'gas') { const t = Math.sin(v * 9 + fb(u * .6, v * 1.2) * 6); l = .32 + t * .12 + fb(u * 2, v * 6, 3) * .18; h += t * .025; }
    else if (kind === 'ice') { l = .55 + fb(u * 1.5, v * 1.5) * .3 - Math.abs(y / H - .5) * .1; sat *= .45; if (Math.abs(y / H - .5) > .4) l = .9; }
    else if (kind === 'sun') { l = .62 + fb(u * 3, v * 3) * .3; sat = .95; }
    else { l = .18 + fb(u * 1.4, v * 1.4) * .45; sat *= .5; }
    col.setHSL((h + 1) % 1, Math.min(1, sat), Math.min(.95, l));
    const i = (y * W + x) * 4; img.data[i] = col.r * 255; img.data[i + 1] = col.g * 255; img.data[i + 2] = col.b * 255; img.data[i + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  if (kind === 'rock') {
    const r = rng(seed + 7);
    for (let k = 0; k < 70; k++) {
      const x = r() * W, y = H * .15 + r() * H * .7, rad = 2 + r() ** 3 * 18;
      const gr = g.createRadialGradient(x - rad * .2, y - rad * .2, 0, x, y, rad);
      gr.addColorStop(0, 'rgba(0,0,0,.35)'); gr.addColorStop(.8, 'rgba(0,0,0,.15)'); gr.addColorStop(.92, 'rgba(255,255,255,.18)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
      g.fillStyle = gr; g.beginPath(); g.arc(x, y, rad, 0, 6.283); g.fill();
    }
  }
  const t = new THREE.CanvasTexture(c); t.encoding = THREE.sRGBEncoding; t.anisotropy = 4; return t;
}
function atmosphere(r, hex, power = 3, lit = 1) {
  const g = new THREE.Group(), shell = (k, side, body) => g.add(new THREE.Mesh(new THREE.SphereGeometry(r * k, 64, 40), new THREE.ShaderMaterial({
    uniforms: { c: { value: new THREE.Color(hex) }, p: { value: power }, lit: { value: lit } }, side, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false,
    vertexShader: 'varying vec3 n,w;void main(){n=mat3(modelMatrix)*normal;vec4 q=modelMatrix*vec4(position,1.);w=q.xyz;gl_Position=projectionMatrix*viewMatrix*q;}',
    fragmentShader: 'uniform vec3 c;uniform float p,lit;varying vec3 n,w;void main(){vec3 N=normalize(n),E=normalize(cameraPosition-w);float v=dot(N,E),day=mix(1.,smoothstep(-.35,.75,dot(N,normalize(-w+vec3(0.,.001,0.)))),lit);float i=' + body + ';gl_FragColor=vec4(c*i*day,1.);\n#include <encodings_fragment>\n}'
  })));
  shell(1.13, THREE.BackSide, 'pow(clamp(-v/.47,0.,1.),p)*.8'); shell(1.004, THREE.FrontSide, 'pow(1.-max(0.,v),p+.5)*.9'); return g;
}
const spin = [];
const phaseWords = p => p.skills.reduce((a, s) => a + (D.skills[s]?.folderWords || 0), 0);
function orbitRadii() {
  const ms = D.phases.map(phaseWords), max = Math.max(1, ...ms);
  let r = 24; return ms.map(m => (r += 8 + 26 * Math.sqrt(m / max)));
}
function computeTrackRadii() {
  const R = orbitRadii().map(x => x * 1.37);
  if (R.length < 5) {
    return {
      mercury: (R[0] || 40) * .68, venus: R[0] || 56, earth: R[1] || 75, mars: R[1] || 90,
      belt: (R[1] || 90) + 12, jupiter: R[2] || 115, saturn: R[3] || 140,
      uranus: (R[3] || 140) + 15, neptune: R[4] || 170, auxiliary: (R[4] || 170) + 21,
    };
  }
  const [R1, R2, R3, R4, R5] = R;
  const mercury = 0.68 * R1;
  const earth = (R1 + R2) * 0.5 > R1 && (R1 + R2) * 0.5 < R2 ? (R1 + R2) * 0.5 : (R1 + R2) * 0.5;
  const beltRaw = (R2 + R3) * 0.52;
  const belt = beltRaw > R2 && beltRaw < R3 ? beltRaw : (R2 + R3) * 0.5;
  const uranusRaw = (R4 + R5) * 0.52;
  const uranus = uranusRaw > R4 && uranusRaw < R5 ? uranusRaw : (R4 + R5) * 0.5;
  return { mercury, venus: R1, earth, mars: R2, belt, jupiter: R3, saturn: R4, uranus, neptune: R5, auxiliary: R5 + 21 };
}
const KINDS = ['ice', 'rock', 'gas', 'gas', 'rock', 'gas'];
let film, bloom;
function initFilm() {
  if (!THREE.EffectComposer || !R.capabilities.isWebGL2) return;
  film = new THREE.EffectComposer(R, new THREE.WebGLRenderTarget(innerWidth, innerHeight, { type: THREE.HalfFloatType, samples: 4 }));
  film.setPixelRatio(R.getPixelRatio());
  film.addPass(film.scenePass = new THREE.RenderPass(null, cam));
  film.addPass(bloom = new THREE.UnrealBloomPass(new THREE.Vector2(innerWidth, innerHeight), .3, .35, .9));
  [bloom.renderTargetBright, ...bloom.renderTargetsHorizontal, ...bloom.renderTargetsVertical].forEach(x => { x.texture.type = THREE.HalfFloatType; });
  film.addPass(new THREE.ShaderPass({
    uniforms: { tDiffuse: { value: null } },
    vertexShader: 'varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}',
    fragmentShader: `uniform sampler2D tDiffuse;varying vec2 u;
      vec3 neutral(vec3 c){float x=min(c.r,min(c.g,c.b)),o=x<.08?x-6.25*x*x:.04;c-=o;float p=max(c.r,max(c.g,c.b));if(p<.76)return c;float d=.24,q=1.-d*d/(p+d-.76);c*=q/p;return mix(c,vec3(q),1.-1./(.15*(p-q)+1.));}
      void main(){vec3 c=neutral(max(vec3(0.),min(vec3(40.),texture2D(tDiffuse,u).rgb)));
      vec2 q=u-.5;c*=1.-.55*smoothstep(.25,.95,length(q)*1.25);
      gl_FragColor=LinearTosRGB(vec4(c,1.));
      gl_FragColor.rgb+=(fract(sin(dot(gl_FragCoord.xy,vec2(12.9898,78.233)))*43758.5453)-.5)/160.;
      }`
  }));
}
function init3D() {
  ray = new THREE.Raycaster(); mv = new THREE.Vector2(); tip = new THREE.Vector3(); tmp = new THREE.Vector3();
  R = new THREE.WebGLRenderer({ canvas: $('scene'), antialias: true });
  R.setPixelRatio(Math.min(devicePixelRatio, 2)); R.outputEncoding = THREE.sRGBEncoding;
  cam = new THREE.PerspectiveCamera(55, 1, 0.1, 3000); cam.position.set(0, 200, 300);
  ctl = new THREE.OrbitControls(cam, R.domElement); ctl.enableDamping = true; ctl.dampingFactor = .08; ctl.rotateSpeed = .5; ctl.panSpeed = .9; ctl.zoomSpeed = .7; ctl.maxDistance = 520; ctl.minDistance = 6;
  ctl.screenSpacePanning = false; ctl.mouseButtons = { LEFT: THREE.MOUSE.PAN, MIDDLE: THREE.MOUSE.DOLLY, RIGHT: THREE.MOUSE.ROTATE }; ctl.touches = { ONE: THREE.TOUCH.PAN, TWO: THREE.TOUCH.DOLLY_ROTATE };
  ctl.maxPolarAngle = Math.PI * .49;
  ctl.addEventListener('start', () => { idle = 0; fly = null; });
  initFilm(); addEventListener('resize', size); size();
  R.domElement.addEventListener('pointermove', hover);
  R.domElement.addEventListener('pointerdown', e => { down = [e.clientX, e.clientY]; });
  R.domElement.addEventListener('click', e => { if (down && Math.hypot(e.clientX - down[0], e.clientY - down[1]) > 6) return; click(e); });
}
function reset3D() {
  resetPilotPipeline();
  scene?.traverse(o => { o.geometry?.dispose(); o.material?.dispose?.(); });
  $('labels').innerHTML = ''; pick = []; nodes = {}; laneObjs = {}; moons = []; ships = []; spin.length = 0; orbitLabels = [];
  vestaState = null; vestaLabel = null; routes3D = null;
}
function appendOrbit(radius, y, opacity, ink = 0x5c6975) {
  const pts = Array.from({ length: 161 }, (_, i) => V(Math.cos(i / 160 * Math.PI * 2) * radius, y, Math.sin(i / 160 * Math.PI * 2) * radius));
  scene.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: ink, transparent: true, opacity, depthWrite: false })));
}
const WORLD_STYLE = {
  mercury: ['rock', '#b3a38c'], venus: ['gas', '#d7be95'], earth: ['ice', '#7ca9d6'], mars: ['rock', '#c47555'],
  ceres: ['rock', '#9a8e7c'], jupiter: ['gas', '#d4ad83'], saturn: ['gas', '#dbc395'], uranus: ['ice', '#9ed1d7'],
  neptune: ['gas', '#698ec9'], pluto: ['rock', '#bfa997'], haumea: ['rock', '#c4ccd6'],
};
function build3D() {
  if (!R) init3D();
  reset3D();
  scene = new THREE.Scene(); scene.fog = new THREE.FogExp2(new THREE.Color(.012, .017, .024), 0.0012);
  scene.add(new THREE.HemisphereLight(0xc7d1e2, 0x302a25, .59));
  scene.background = new THREE.Color(.012, .017, .024);
  scene.add(new THREE.PointLight(0xfff1df, 1.12, 0));

  const N = 5000, pos = new Float32Array(N * 3), lum = new Float32Array(N * 3);
  for (let i = 0; i < N; i++) {
    const r = 500 + Math.random() * 900, t = Math.random() * 6.283, u = Math.acos(2 * Math.random() - 1);
    pos.set([r * Math.sin(u) * Math.cos(t), r * Math.cos(u), r * Math.sin(u) * Math.sin(t)], i * 3);
    const b = .06 + 1.5 * Math.random() ** 9, w = Math.random();
    lum.set([b * (.75 + w * .3), b * .88, b * (1.1 - w * .3)], i * 3);
  }
  const sg = new THREE.BufferGeometry(); sg.setAttribute('position', new THREE.BufferAttribute(pos, 3)); sg.setAttribute('color', new THREE.BufferAttribute(lum, 3));
  stars = new THREE.Points(sg, new THREE.PointsMaterial({ vertexColors: true, size: 2.3 * R.getPixelRatio(), sizeAttenuation: false, map: dotTex(), transparent: true, depthWrite: false, fog: false }));
  stars.frustumCulled = false; stars.renderOrder = -1; scene.add(stars);
  [['#314657', -400, 60, -500, 700], ['#473832', 450, -80, -380, 620], ['#343f52', 100, 200, -650, 800]].forEach(([c, x, y, z, s]) => {
    const g = glow(c, s, .35); g.material.fog = false; g.position.set(x, y, z); scene.add(g);
  });

  const sun = new THREE.Mesh(new THREE.SphereGeometry(7, 64, 40), new THREE.MeshBasicMaterial({ map: surface('sun', '#ffb347', 3), color: new THREE.Color(1.04, .88, .68) }));
  scene.add(sun); spin.push(sun); scene.add(atmosphere(7, '#ffb347', 2, 0)); scene.add(glow('#ffb765', 30, .05));
  addHub(hubs[0], V(0, 0, 0), sun, 9);

  trackRadii = computeTrackRadii();
  if (CEL) {
    const drawn = new Set();
    const phaseIdx = { ideation: 1, plan: 2, build: 3, gate: 4, wrap: 5 };
    for (const h of hubs) {
      if (h.kind === 'core') continue;
      const oid = h.orbitId, range = trackRadii[oid] || 120, deg = WORLD_ANGLES[h.id] ?? 0, rate = ORBIT_RATES[h.id] ?? .01, radius = WORLD_RADII[h.id] ?? 3.2;
      if (!drawn.has(oid) && oid !== 'belt') {
        appendOrbit(range, 0, oid === 'auxiliary' ? .18 : .29);
        drawn.add(oid);
        const orb = CEL.orbits[oid];
        if (orb?.phase && phaseIdx[orb.phase]) {
          const lb = label(String(phaseIdx[orb.phase]), 'orb');
          orbitLabels.push([lb, polar(range, 3.93)]);
        }
      }
      const angle = deg * RING_ANGLE, p = polar(range, angle + orbitClock * rate * .16);
      const [skind, shex] = WORLD_STYLE[h.id] || ['rock', '#9aa8b8'];
      const tex = surface(skind, shex, h.id.length * 17 + 9);
      const geo = h.id === 'haumea' ? new THREE.SphereGeometry(radius, 36, 24) : new THREE.SphereGeometry(radius, 64, 40);
      const m = new THREE.Mesh(geo, h.id === 'haumea' ? new THREE.MeshBasicMaterial({ color: 0xb7c2cc, wireframe: true }) : ground(tex, skind === 'rock' ? .09 : .02, .85));
      if (h.id === 'haumea') m.scale.set(1.45, .82, 1.05);
      m.position.copy(p); m.rotation.z = h.id === 'uranus' ? 1.4 : h.id === 'saturn' ? .26 : .11;
      scene.add(m); spin.push(m);
      const at = ['earth', 'jupiter', 'saturn', 'uranus', 'neptune', 'venus'].includes(h.id) ? atmosphere(radius, '#a5b2ba', 4, .82) : null;
      if (at) { at.position.copy(p); scene.add(at); }
      let satRing = null;
      if (h.id === 'saturn') {
        satRing = new THREE.Mesh(new THREE.RingGeometry(radius * 1.32, radius * 2.15, 96), new THREE.MeshBasicMaterial({ color: 0xdccaa6, side: THREE.DoubleSide, transparent: true, opacity: .34, depthWrite: false }));
        satRing.position.copy(p); satRing.rotation.x = -1.25; satRing.rotation.y = .3; scene.add(satRing);
      }
      addHub(h, p, m, radius + .5);
      h.orbit = { range, angle, rate, at, satRing };
    }
    const beltHalf = Math.min(4, Math.max(1.2, (trackRadii.jupiter - trackRadii.mars) * .28));
    appendOrbit(trackRadii.belt - beltHalf, 0, .17, 0xb09875);
    appendOrbit(trackRadii.belt + beltHalf, 0, .17, 0xb09875);
    addVesta(beltHalf);
  } else {
    const radii = orbitRadii();
    hubs.filter(h => h.kind === 'phase').forEach(h => {
      const r = radii[h.i];
      appendOrbit(r, 0, .5 - h.i * .04);
      orbitLabels.push([label(String(h.i + 1), 'orb'), polar(r, 3.93)]);
      const a = (-100 + h.i * 58) * RING_ANGLE, p = polar(r, a);
      const m = new THREE.Mesh(new THREE.SphereGeometry(4.2, 64, 40), ground(surface(KINDS[h.i] || 'rock', PHASE_HUES[h.i], h.i * 13 + 5), .06, .85));
      m.position.copy(p); scene.add(m); spin.push(m);
      addHub(h, p, m, 5);
    });
    appendOrbit(180, 18, .16);
    hubs.filter(h => h.kind === 'ring').forEach(h => {
      const p = V(Math.cos((h.i * 120 + 150) * RING_ANGLE) * 180, 18, Math.sin((h.i * 120 + 150) * RING_ANGLE) * 180);
      const m = new THREE.Mesh(new THREE.SphereGeometry(3.4, 48, 32), ground(surface('rock', '#8aa0d8', 90 + h.i * 3), .12, .92));
      m.position.copy(p); scene.add(m); spin.push(m);
      addHub(h, p, m, 4.5);
    });
  }

  for (const h of hubs) {
    const n = Math.max(1, h.skills.length), r = h.kind === 'core' ? 16 : n > 6 ? 17 : 12;
    h.skills.forEach((s, i) => {
      const a = i / n * 6.283 + h.pos.x * .01, p = h.pos.clone().add(V(Math.cos(a) * r, (i % 2 ? 1 : -1) * (2 + (i % 3) * 1.6), Math.sin(a) * r));
      if (h.kind === 'core') p.y += 8;
      const lanes = (lanesThrough[s] || []).length;
      const radius = idOf(s) === 'tdd' ? 1.15 : .55 + lanes * .07;
      const hue = h.kind === 'core' ? '#f1d49c' : PHASE_HUES[h.i % PHASE_HUES.length] || '#bdd9b0';
      const core = new THREE.Mesh(new THREE.SphereGeometry(radius, 32, 20), bead(hue));
      core.position.copy(p); scene.add(core);
      const g = glow(hue, 6 + lanes * 2.6, .55 + lanes * .06); g.position.copy(p); scene.add(g);
      const hit = new THREE.Mesh(new THREE.SphereGeometry(2.2, 8, 6), new THREE.MeshBasicMaterial({ visible: false }));
      hit.position.copy(p); hit.userData = { skill: s }; scene.add(hit); pick.push(hit);
      const lb = label(moonTitle(s)); lb.dataset.skill = s;
      const mInfo = moonOf(s);
      lb.dataset.stableId = stableIdOf[s] || s;
      lb.dataset.moonStatus = mInfo?.status || '';
      if (mInfo?.status === 'provisional') lb.classList.add('badge-provisional');
      nodes[s] = { pos: p, core, g, lb, hit, base: 6 + lanes * 2.6, size: 6, r: radius, hue, hub: h };
    });
  }

  const ep = [];
  for (const [s, k] of Object.entries(D.skills)) for (const c of k.calls) if (nodes[c] && nodes[s]) ep.push(nodes[s].pos, nodes[c].pos);
  edges = new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(ep), new THREE.LineBasicMaterial({ color: 0x8fa2ff, transparent: true, opacity: .07, depthWrite: false }));
  scene.add(edges);

  D.lanes.forEach((l, k) => {
    const st = laneStart(l), seq = (st ? [st] : []).concat(l.chain).filter(s => nodes[s]);
    if (!st && !seq.length) return;
    let pts = seq.map(s => nodes[s].pos.clone());
    if (st && l.name === 'investigate') {
      const invHub = findHub('investigate');
      if (invHub) pts = [nodes.go.pos.clone(), invHub.pos.clone()];
    }
    if (pts.length < 2) return;
    const off = (k - D.lanes.length / 2) * .35, cp = [];
    pts.forEach((p, i) => { cp.push(p.clone().add(V(0, off, 0))); if (i < pts.length - 1) { const m = p.clone().lerp(pts[i + 1], .5); m.y += 7 + Math.abs(off) * 2; m.multiplyScalar(1 + off * .004); cp.push(m); } });
    const curve = new THREE.CatmullRomCurve3(cp, false, 'centripetal');
    const mat = beam(new THREE.Color(laneColor[l.name]));
    const tube = new THREE.Mesh(new THREE.TubeGeometry(curve, 90 * pts.length, .16, 6, false), mat);
    tube.userData = { lane: l.name }; scene.add(tube); pick.push(tube);
    const sh = [0, .5].map(t0 => { const s = glow(laneColor[l.name], 3.2, .95); scene.add(s); return { s, t: t0, curve, lane: l.name }; });
    ships.push(...sh);
    laneObjs[l.name] = { tube, mat, curve, ships: sh };
  });

  setupDiagram();
  (state.deco === 'simple' ? setPieces : setPiecesV2)();
  initPilotTargets();
  if (!started) { started = true; frame(); }
}

function addVesta(beltHalf) {
  if (!CEL?.aliases?.vesta) return;
  const angle = 42 * RING_ANGLE, range = trackRadii.belt + beltHalf * .2, rate = ORBIT_RATES.ceres;
  const pos = polar(range, angle + orbitClock * rate * .16);
  const mesh = new THREE.Mesh(new THREE.DodecahedronGeometry(1.15, 0), new THREE.MeshStandardMaterial({ map: surface('rock', '#b6a791', 41), roughness: .9 }));
  mesh.position.copy(pos); scene.add(mesh); spin.push(mesh);
  const hit = new THREE.Mesh(new THREE.SphereGeometry(2.6, 8, 6), new THREE.MeshBasicMaterial({ visible: false }));
  hit.position.copy(pos); hit.userData = { alias: 'vesta' }; scene.add(hit); pick.push(hit);
  vestaLabel = label('↗ Vesta · Shortcut', 'lb');
  vestaLabel.dataset.alias = 'vesta';
  vestaLabel.dataset.target = CEL.aliases.vesta.target;
  vestaLabel.setAttribute('aria-label', 'Vesta shortcut: Opens Pan · /task-registry · Core');
  vestaState = { range, angle, rate, pos, mesh, hit };
}

const deco = [], decoAt = {};
function seeded3(seed) { const f = noiseField(seed); return (x, y, z) => f(x + z * .37 + 11, y - z * .61 + 7, 3); }
function rockGeo(seed) {
  const g = new THREE.IcosahedronGeometry(1, 3), p = g.attributes.position, n = seeded3(seed), v = new THREE.Vector3(), r = rng(seed);
  const sx = .7 + r() * .6, sy = .55 + r() * .4, sz = .7 + r() * .6;
  for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i).normalize(); const d = .72 + n(v.x * 2.2 + 3, v.y * 2.2 + 3, v.z * 2.2) * .55 + n(v.x * 6, v.y * 6, v.z * 6) * .08; p.setXYZ(i, v.x * d * sx, v.y * d * sy, v.z * d * sz); }
  g.computeVertexNormals(); return g;
}
function panelTex() {
  const c = document.createElement('canvas'); c.width = 256; c.height = 64; const g = c.getContext('2d');
  g.fillStyle = '#0d1b3d'; g.fillRect(0, 0, 256, 64);
  for (let x = 0; x < 16; x++) for (let y = 0; y < 4; y++) { const gr = g.createLinearGradient(x * 16, y * 16, x * 16 + 16, y * 16 + 16); gr.addColorStop(0, '#1d3f86'); gr.addColorStop(1, '#122a5c'); g.fillStyle = gr; g.fillRect(x * 16 + 1, y * 16 + 1, 14, 14); }
  g.fillStyle = '#9aa6bf'; g.fillRect(0, 31, 256, 2); const t = new THREE.CanvasTexture(c); t.encoding = THREE.sRGBEncoding; return t;
}
function beltGeometrySpec() {
  const center = trackRadii.belt || 110;
  const half = Math.min(4, Math.max(1.2, ((trackRadii.jupiter || center + 10) - (trackRadii.mars || center - 10)) * .28));
  return { center, half };
}
function setPiecesV2() {
  deco.length = 0;
  const { center, half } = beltGeometrySpec();
  const rockMat = new THREE.MeshStandardMaterial({ map: surface('rock', '#857a6b', 77), roughness: 1, metalness: 0 }), r = rng(11), q = new THREE.Object3D(), belt = new THREE.Group();
  for (let k = 0; k < 6; k++) {
    const N = 120, im = new THREE.InstancedMesh(rockGeo(31 + k * 7), rockMat, N);
    for (let i = 0; i < N; i++) { const a = r() * 6.283, d = center + (r() - .5) * half * 2; q.position.set(Math.cos(a) * d, (r() - .5) * 3.2, Math.sin(a) * d); q.rotation.set(r() * 6, r() * 6, r() * 6); q.scale.setScalar(.3 + r() ** 4 * 2.8); q.updateMatrix(); im.setMatrixAt(i, q.matrix); }
    belt.add(im);
  }
  const DN = 2000, dp = new Float32Array(DN * 3); for (let i = 0; i < DN; i++) { const a = r() * 6.283, d = center + (r() - .5) * half * 2.2; dp.set([Math.cos(a) * d, (r() - .5) * 2.4, Math.sin(a) * d], i * 3); }
  const dg = new THREE.BufferGeometry(); dg.setAttribute('position', new THREE.BufferAttribute(dp, 3));
  belt.add(new THREE.Points(dg, new THREE.PointsMaterial({ color: 0x9b8f80, size: .5, map: dotTex(), transparent: true, opacity: .35, depthWrite: false })));
  scene.add(belt); deco.push(dt => belt.rotation.y += dt * .004);

  const st = new THREE.Group(), metal = new THREE.MeshStandardMaterial({ color: 0x8f98aa, metalness: .55, roughness: .38 }), dark = new THREE.MeshStandardMaterial({ color: 0x5a6274, metalness: .7, roughness: .5 }),
    foil = new THREE.MeshStandardMaterial({ color: 0xc9a25a, metalness: .9, roughness: .42 }), cells = new THREE.MeshStandardMaterial({ map: panelTex(), metalness: .35, roughness: .3 }),
    glass = new THREE.MeshStandardMaterial({ color: 0x223044, emissive: 0xffd9a0, emissiveIntensity: .9, roughness: .2 });
  const prof = [[0, -6], [1.2, -6], [1.6, -5.6], [1.6, -3.2], [2.4, -2.8], [2.4, 2.8], [1.6, 3.2], [1.6, 5.2], [1.0, 5.6], [1.0, 6.4], [0, 6.4]].map(([x, y]) => new THREE.Vector2(x, y));
  const core = new THREE.Mesh(new THREE.LatheGeometry(prof, 40), metal); st.add(core);
  st.add(new THREE.Mesh(new THREE.CylinderGeometry(2.42, 2.42, 4.2, 40, 1, true), foil));
  const dock = new THREE.Mesh(new THREE.LatheGeometry([[0, 0], [.7, 0], [.8, .15], [.8, .9], [.55, 1.1], [0, 1.1]].map(([x, y]) => new THREE.Vector2(x, y)), 24), dark); dock.position.y = 6.4; st.add(dock);
  const ringR = 9.5, ring = new THREE.Mesh(new THREE.TorusGeometry(ringR, 1.05, 18, 96), metal); ring.rotation.x = Math.PI / 2; st.add(ring);
  const win = new THREE.InstancedMesh(new THREE.BoxGeometry(.5, .32, .12), glass, 48);
  for (let i = 0; i < 48; i++) { const a = i / 48 * 6.283; q.position.set(Math.cos(a) * (ringR + 1.02), 0, Math.sin(a) * (ringR + 1.02)); q.rotation.set(0, -a + Math.PI / 2, 0); q.scale.setScalar(1); q.updateMatrix(); win.setMatrixAt(i, q.matrix); }
  st.add(win);
  for (let k = 0; k < 4; k++) { const a = k * Math.PI / 2 + .4, len = ringR - 2.9, sp = new THREE.Mesh(new THREE.CylinderGeometry(.22, .3, len, 8), dark); sp.position.set(Math.cos(a) * (2.4 + len / 2), 0, Math.sin(a) * (2.4 + len / 2)); sp.rotation.set(0, -a, Math.PI / 2); st.add(sp); }
  const truss = new THREE.Mesh(new THREE.BoxGeometry(.5, .5, 30), dark); truss.position.y = -4.4; st.add(truss);
  for (const z of [-1, 1]) for (const yo of [-1.4, 1.4]) { const w = new THREE.Group(); w.add(new THREE.Mesh(new THREE.BoxGeometry(12.4, .26, 3.6), dark), new THREE.Mesh(new THREE.BoxGeometry(12, .3, 3.2), cells)); w.position.set(0, -4.4, z * 13 + yo * 2.2); w.rotation.x = .25 * z; st.add(w); }
  const navR = glow('#ff4d5e', 3, .9), navG = glow('#4dff9e', 3, .9); navR.position.set(0, -4.4, -19.5); navG.position.set(0, -4.4, 19.5); st.add(navR, navG);
  const strobe = glow('#ffffff', 5, 1); strobe.position.y = 7.8; st.add(strobe);
  st.position.set(205, 38, -150); st.rotation.set(.35, .7, .15); st.scale.setScalar(.85); scene.add(st); decoAt.station = st.position;
  deco.push((dt, t) => { ring.rotation.z += dt * .06; win.rotation.y -= dt * .06; strobe.material.opacity = (t % 2.4) < .08 ? 1 : 0; navR.material.opacity = navG.material.opacity = .5 + .5 * Math.sin(t * 1.3); });

  const bh = new THREE.Group(), R0 = 26;
  bh.add(new THREE.Mesh(new THREE.SphereGeometry(R0, 48, 32), new THREE.MeshBasicMaterial({ color: 0x000000 })));
  const noiseGL = 'float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}float fb(vec2 p){float a=0.,w=.5;for(int i=0;i<5;i++){a+=n(p)*w;p*=2.03;w*=.5;}return a;}';
  const diskU = { t: { value: 0 } };
  const disk = new THREE.Mesh(new THREE.RingGeometry(R0 * 1.25, R0 * 4, 200, 1), new THREE.ShaderMaterial({
    side: THREE.DoubleSide, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: diskU,
    vertexShader: 'varying vec2 p;void main(){p=position.xy;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: noiseGL + 'uniform float t;varying vec2 p;void main(){float r=length(p)/26.0;float a=atan(p.y,p.x);float k=clamp((r-1.25)/2.75,0.,1.);float sw=a+t*.25/(r*r)*3.;float tur=fb(vec2(sw*3.,r*2.5))*1.4;float edge=smoothstep(1.25,1.4,r);float i=edge*pow(1.-k,2.4)*(.45+tur*.8);float dop=.55+.75*max(0.,cos(a-.6));vec3 c=mix(vec3(1.,.96,.88),vec3(1.,.48,.22),pow(k,.7));gl_FragColor=vec4(pow(c*i*dop*1.6,vec3(2.2)),1.);}',
  }));
  disk.rotation.x = -1.18; disk.rotation.y = .16; bh.add(disk);
  const halo = new THREE.Mesh(new THREE.PlaneGeometry(R0 * 7, R0 * 7), new THREE.ShaderMaterial({
    transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: diskU,
    vertexShader: 'varying vec2 p;void main(){p=position.xy/26.0;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: noiseGL + 'uniform float t;varying vec2 p;void main(){float r=length(p);float a=atan(p.y,p.x);float ring=exp(-pow((r-1.08)*22.,2.))*1.2;float arc=exp(-pow((r-1.32)*5.,2.))*smoothstep(-.1,.6,sin(a))*(.5+fb(vec2(a*4.+t*.1,r*3.)));float glowv=exp(-(r-1.)*1.6)*.12*step(1.,r);float i=(ring+arc*.7+glowv)*step(.98,r);vec3 c=mix(vec3(1.,.93,.82),vec3(1.,.6,.32),clamp(r-1.,0.,1.));gl_FragColor=vec4(pow(c*i,vec3(2.2)),1.);}',
  }));
  bh.add(halo);
  bh.position.set(-260, -30, -860); bh.traverse(o => { if (o.material) o.material.fog = false; }); scene.add(bh); decoAt.blackhole = bh.position;
  deco.push((dt, t) => { diskU.t.value = t; halo.quaternion.copy(cam.quaternion); });

  for (const [k, c] of [[0, '#c9f6ff'], [1, '#ffe6c9']]) {
    const head = glow('#ffffff', 5, 1), coma = glow(c, 16, .45), TN = 90;
    const ion = new Float32Array(TN * 3), dust = new Float32Array(TN * 3), r2 = rng(5 + k);
    const mk = (arr, color, size, op) => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(arr, 3)); scene.add(new THREE.Points(g, new THREE.PointsMaterial({ color, size, transparent: true, opacity: op, blending: THREE.AdditiveBlending, depthWrite: false, map: haloTex() }))); return g; };
    const gi = mk(ion, 0x8fd8ff, 3, .55), gd = mk(dust, 0xffe2b8, 4, .4); scene.add(head, coma);
    const jit = Array.from({ length: TN }, () => [r2() - .5, r2() - .5, r2() - .5]);
    const path = t => { const a = t * .05 + k * 3; return V(Math.cos(a) * (330 + k * 60), 90 + Math.sin(a * 2) * 40 - k * 120, Math.sin(a) * (230 + k * 40) - 120); };
    deco.push((dt, t) => {
      const p = path(t), anti = p.clone().normalize(), vel = path(t + .5).sub(p).normalize(); head.position.copy(p); coma.position.copy(p);
      for (let i = 0; i < TN; i++) {
        const f = i / TN, j = jit[i];
        ion.set([p.x + anti.x * f * 70 + j[0] * 2, p.y + anti.y * f * 70 + j[1] * 2, p.z + anti.z * f * 70 + j[2] * 2], i * 3);
        const cu = anti.clone().multiplyScalar(f * 50).addScaledVector(vel, -f * f * 30);
        dust.set([p.x + cu.x + j[0] * f * 9, p.y + cu.y + j[1] * f * 9, p.z + cu.z + j[2] * f * 9], i * 3);
      }
      gi.attributes.position.needsUpdate = gd.attributes.position.needsUpdate = true;
    });
  }
}
function setPieces() {
  deco.length = 0;
  const { center, half } = beltGeometrySpec();
  const N = 500, rock = new THREE.DodecahedronGeometry(1, 0), belt = new THREE.InstancedMesh(rock, new THREE.MeshStandardMaterial({ map: surface('rock', '#8b8172', 77), roughness: 1, flatShading: true }), N);
  const q = new THREE.Object3D(), r = rng(11);
  for (let i = 0; i < N; i++) { const a = r() * 6.283, d = center + (r() - .5) * half * 2; q.position.set(Math.cos(a) * d, (r() - .5) * 3, Math.sin(a) * d); q.rotation.set(r() * 6, r() * 6, r() * 6); const sc = .25 + r() ** 3 * 2.0; q.scale.set(sc, sc * (.6 + r() * .6), sc); q.updateMatrix(); belt.setMatrixAt(i, q.matrix); }
  const bg = new THREE.Group(); bg.add(belt); scene.add(bg); deco.push(dt => bg.rotation.y += dt * .004);
  const st = new THREE.Group(), metal = new THREE.MeshStandardMaterial({ color: 0x8d97ad, metalness: .6, roughness: .35 }), panel = new THREE.MeshStandardMaterial({ color: 0x1d3f8f, metalness: .3, roughness: .4, emissive: 0x0a1840, emissiveIntensity: .6 });
  st.add(new THREE.Mesh(new THREE.TorusGeometry(9, .9, 12, 64), metal));
  const hubM = new THREE.Mesh(new THREE.CylinderGeometry(1.6, 1.6, 8, 16), metal); hubM.rotation.x = Math.PI / 2; st.add(hubM);
  for (let k = 0; k < 4; k++) { const sp = new THREE.Mesh(new THREE.CylinderGeometry(.25, .25, 9, 6), metal); sp.rotation.z = k * Math.PI / 2; sp.position.set(Math.cos(k * Math.PI / 2 + Math.PI / 2) * 4.5, Math.sin(k * Math.PI / 2 + Math.PI / 2) * 4.5, 0); st.add(sp); }
  for (const z of [-7, 7]) { const pn = new THREE.Mesh(new THREE.BoxGeometry(14, .2, 4), panel); pn.position.z = z; pn.rotation.x = Math.PI / 2; st.add(pn); }
  const beacon = glow('#ff5a6e', 4, .9); beacon.position.set(0, 9.6, 0); st.add(beacon);
  st.position.set(205, 38, -150); st.rotation.set(.5, .6, .2); scene.add(st); decoAt.station = st.position;
  deco.push((dt, t) => { st.rotation.z += dt * .05; beacon.material.opacity = (Math.sin(t * 2.2) > .6) ? .95 : .1; });
  const bh = new THREE.Group();
  bh.add(new THREE.Mesh(new THREE.SphereGeometry(26, 48, 32), new THREE.MeshBasicMaterial({ color: 0x000000, fog: false })));
  const disk = new THREE.Mesh(new THREE.RingGeometry(30, 92, 160, 1), new THREE.ShaderMaterial({ side: THREE.DoubleSide, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { t: { value: 0 } }, vertexShader: 'varying vec2 p;void main(){p=position.xy;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: 'uniform float t;varying vec2 p;void main(){float r=length(p);float a=atan(p.y,p.x);float k=clamp((r-30.)/62.,0.,1.);float s=.55+.45*sin(a*7.+t*.4-r*.15)*sin(a*3.-t*.2+r*.05);float i=pow(1.-k,2.2)*s;vec3 c=mix(vec3(1.,.95,.85),vec3(1.,.42,.25),k);gl_FragColor=vec4(pow(c*i*1.5,vec3(2.2)),1.);}' }));
  disk.rotation.x = -1.12; disk.rotation.y = .18; bh.add(disk);
  bh.position.set(-260, -30, -860); bh.traverse(o => { if (o.material) o.material.fog = false; }); scene.add(bh); decoAt.blackhole = bh.position;
  deco.push((dt, t) => { disk.material.uniforms.t.value = t; });
}

function addHub(h, p, mesh, r) {
  h.pos = p; h.mesh = mesh; h.r = r;
  const hit = new THREE.Mesh(new THREE.SphereGeometry(r * 1.4, 10, 8), new THREE.MeshBasicMaterial({ visible: false }));
  hit.position.copy(p); h.hit = hit; hit.userData = { hub: h.id }; scene.add(hit); pick.push(hit);
  const sub = h.kind === 'phase' ? `Phase ${h.i + 1}` : h.kind === 'core' ? 'the sun' : 'outer ring';
  h.lb = label(h.world ? h.world.name : h.name, 'hub', sub);
  h.lb.dataset.hub = h.id; h.lb.title = h.display;
}
function size() {
  const w = innerWidth, h = innerHeight, wide = w > 700, sh = wide ? ($('dock').offsetWidth - P.offsetWidth) / 2 : 0, a = Math.abs(sh);
  R.setSize(w, h, false); film?.setSize(w, h); cam.aspect = (w + 2 * a) / h;
  if (a) cam.setViewOffset(w + 2 * a, h, a - sh, 0, w, h); else cam.clearViewOffset();
  cam.updateProjectionMatrix();
}
function hit(e) {
  mv.set(e.clientX / innerWidth * 2 - 1, -(e.clientY / innerHeight) * 2 + 1); ray.setFromCamera(mv, cam);
  const hs = ray.intersectObjects(pick.concat(moons.map(m => m.hit)), false);
  return hs.find(x => x.object.userData.file || x.object.userData.skill || x.object.userData.alias) || hs[0];
}
function hover(e) {
  const h = hit(e), u = h?.object.userData, tipEl = $('tip');
  R.domElement.style.cursor = u ? 'pointer' : '';
  if (!u) { hoverRoute = ''; tipEl.style.display = 'none'; return; }
  let t = '';
  if (u.skill) t = `<b>${esc(moonTitle(u.skill))}</b><br>${esc(short(D.skills[u.skill].description))}`;
  else if (u.alias) t = `<b>↗ ${esc(CEL.aliases[u.alias]?.name || u.alias)} · Shortcut</b><br>Opens /${esc(slugOf(CEL.aliases[u.alias]?.target || 'task-registry'))}`;
  else if (u.lane) t = `<b>Lane ${esc(u.lane)}</b><br>${esc(D.lanes.find(l => l.name === u.lane).ends)}`;
  else if (u.hub) { const hb = findHub(u.hub); t = `<b>${esc(hb.display)}</b><br>${esc(hb.blurb)}`; }
  else if (u.file) t = `<b>${esc(rel(u.file))}</b>`;
  hoverRoute = u.skill || u.hub || '';
  tipEl.innerHTML = t; tipEl.style.display = 'block';
  tipEl.style.left = Math.min(e.clientX + 14, innerWidth - 330) + 'px'; tipEl.style.top = (e.clientY + 14) + 'px';
}
function click(e) {
  const u = hit(e)?.object.userData; if (!u) return;
  if (u.file) openFile(u.file);
  else if (u.alias) go('view:alias:' + u.alias);
  else if (u.skill) go('skill:' + u.skill);
  else if (u.hub) go('hub:' + u.hub);
  else if (u.lane) go('lane:' + u.lane);
}
function flyTo(target, dist, dur = 2200, from) {
  if (!cam) return;
  const dir = from ? target.clone().sub(from).setY(0).normalize().add(V(0, .7, 0)) : cam.position.clone().sub(ctl.target).normalize();
  if (dir.y < .25) dir.y = .35; dir.normalize();
  const to = target.clone().add(dir.multiplyScalar(dist));
  if (RM) { cam.position.copy(to); ctl.target.copy(target); return; }
  fly = { p0: cam.position.clone(), t0: ctl.target.clone(), p1: to, t1: target.clone(), s: performance.now(), d: dur };
}
function flyHome(dur = 2200) {
  if (!cam) return;
  const ps = hubs.filter(h => h.kind !== 'core').map(h => h.pos);
  const c = new THREE.Box3().setFromPoints(ps.concat(V(0, 0, 0))).getCenter(V(0, 0, 0));
  const wide = innerWidth > 700, lo = (wide ? $('dock').getBoundingClientRect().right : 0) + 50, hi = (wide ? P.getBoundingClientRect().left : innerWidth) - 50;
  const dir = cam.position.clone().sub(ctl.target).normalize(), probe = cam.clone(); let d = 280;
  if (dir.y < .25) dir.y = .35; dir.normalize();
  for (; d < 510; d += 10) {
    probe.position.copy(c).addScaledVector(dir, d); probe.lookAt(c); probe.updateMatrixWorld();
    if (ps.every(p => { const q = p.clone().project(probe), x = (q.x + 1) / 2 * innerWidth, y = (1 - q.y) / 2 * innerHeight; return x > lo && x < hi && y > 110 && y < innerHeight - 60; })) break;
  }
  flyTo(c, d, dur);
}
function setMoons(s) {
  for (const m of moons) { scene.remove(m.mesh, m.hit); m.lb.remove(); }
  moons = [];
  if (!s || !nodes[s]) return;
  const files = D.skills[s].files.slice(0, 28), c = nodes[s].pos;
  files.forEach((f, i) => {
    const a = i / files.length * 6.283, ring = 5 + (i % 3) * 1.8, p = c.clone().add(V(Math.cos(a) * ring, Math.sin(i * 1.7) * 1.6, Math.sin(a) * ring));
    const mesh = new THREE.Mesh(new THREE.OctahedronGeometry(f.endsWith('SKILL.md') ? .6 : .35), new THREE.MeshBasicMaterial({ color: f.endsWith('.md') ? 0xbdd9b0 : 0xf1d49c, wireframe: true }));
    mesh.position.copy(p); scene.add(mesh);
    const hm = new THREE.Mesh(new THREE.SphereGeometry(.7, 6, 4), new THREE.MeshBasicMaterial({ visible: false })); hm.position.copy(p); hm.userData = { file: f }; scene.add(hm);
    const lb = label(base(f), 'file'); lb.dataset.file = f;
    moons.push({ mesh, hit: hm, lb, pos: p, a, ring, i, c });
  });
}
function paint() {
  if (!scene) return;
  const L = state.lane, foc = state.focus;
  for (const [n, o] of Object.entries(laneObjs)) {
    const on = !L || L === n;
    o.tube.visible = CEL ? false : true;
    o.mat.uniforms.o.value = CEL ? 0 : (on ? (L ? .95 : .6) : .035);
    o.mat.uniforms.w.value = L && on ? 1.7 : 1;
    o.ships.forEach(s => s.s.visible = CEL ? (on && !!L) : on);
  }
  const laneObj = L ? D.lanes.find(l => l.name === L) : null;
  const laneSet = laneObj ? new Set([laneStart(laneObj), ...laneObj.chain]) : null;
  const maxW = Math.max(1, ...Object.values(D.skills).map(k => k.folderWords));
  for (const [s, n] of Object.entries(nodes)) {
    const k = D.skills[s], dim = laneSet && !laneSet.has(s);
    if (state.simp) {
      const t = Math.sqrt(k.folderWords / maxW);
      n.g.material.color.setHSL(.62 - t * .64, .9, .6); n.core.material.color.setHSL(.62 - t * .64, .9, .75);
      n.size = 4 + k.calledBy.length * 1.3;
    } else { n.g.material.color.set(n.hue); n.core.material.color.set(n.hue); n.size = n.base; }
    n.g.material.opacity = dim ? .08 : .7; n.core.visible = !dim;
    n.lb.classList.toggle('dim', !!dim);
  }
  edges.visible = !CEL;
  if (!CEL) edges.material.opacity = state.simp ? .045 : foc ? .05 : .03;
  setMoons(foc?.t === 'skill' ? foc.s : null);
  edgeStamp = '';
}

function setupDiagram() {
  routes3D = new THREE.LineSegments(new THREE.BufferGeometry(), new THREE.LineBasicMaterial({ vertexColors: true, transparent: true, opacity: .73, depthWrite: false }));
  routes3D.frustumCulled = false;
  scene.add(routes3D);
  edgeStamp = ''; drawAt = 0;
}
function drawDiagram(now) {
  if (!routes3D || !CEL) return;
  const f = state.focus;
  const selectedSkill = f?.s || (guide && guidedStops[guide.step]) || (state.tour && state.tour.stops[state.tour.i]?.s) || '';
  const focused = selectedSkill || f?.h?.id || hoverRoute || '';
  const stamp = [diagramMode, focused, state.lane, orbitClock.toFixed(2), state.simp].join('/');
  if (stamp === edgeStamp || now - drawAt < 130) return;
  edgeStamp = stamp; drawAt = now;
  const pairs = [];
  const addr = (a, b, col, arc) => { if (a && b && a.distanceTo(b) > .01) pairs.push([a.clone(), b.clone(), col, arc]); };
  const hpos = id => byId[id]?.pos.clone().add(V(0, 1.5, 0));
  ROUTE_ORDER.slice(1).forEach((k, i) => {
    const a = hpos(ROUTE_ORDER[i]), b = hpos(k);
    if (a && b) {
      const offsets = [2, 0, 3, 7, 6, 5, 4];
      addr(a, b, (f?.h?.id === k || nodes[selectedSkill]?.hub.id === k) ? 0xe8c387 : 0x8b9f98, offsets[i]);
    }
  });
  const edgeKeys = new Set();
  const skillEdge = (a, b, col) => {
    const x = nodes[a], y = nodes[b]; if (!x || !y) return;
    const key = a + '>' + b;
    if (edgeKeys.has(key)) return;
    edgeKeys.add(key); addr(x.pos, y.pos, col, 4);
  };
  if (diagramMode === 'all' || state.simp) {
    for (const s of Object.keys(D.skills).sort()) for (const t of [...D.skills[s].calls].sort()) skillEdge(s, t, 0x697b89);
  } else if (focused) {
    const keys = nodes[focused] ? [focused] : [...(byId[focused]?.skills || [])].sort();
    const outPairs = [], inPairs = [];
    for (const name of keys) {
      for (const t of [...(D.skills[name]?.calls || [])].sort()) outPairs.push([name, t]);
      for (const s of Object.keys(D.skills).sort()) if (D.skills[s].calls.includes(name)) inPairs.push([s, name]);
    }
    outPairs.sort((a, b) => (a[0] + '>' + a[1]).localeCompare(b[0] + '>' + b[1])).slice(0, 4).forEach(([a, b]) => skillEdge(a, b, 0xcbb17d));
    inPairs.sort((a, b) => (a[0] + '>' + a[1]).localeCompare(b[0] + '>' + b[1])).slice(0, 4).forEach(([a, b]) => skillEdge(a, b, 0x98b6a6));
  }
  if (state.lane) {
    const lane = D.lanes.find(l => l.name === state.lane);
    if (lane) {
      const seq = [laneStart(lane), ...lane.chain].filter(s => nodes[s]);
      for (let i = 1; i < seq.length; i++) skillEdge(seq[i - 1], seq[i], 0xe2c592);
      if (lane.name === 'investigate' && nodes.go && findHub('investigate')) addr(nodes.go.pos, findHub('investigate').pos, 0xe2c592, 7);
    }
  }
  const pos = [], colors = [];
  const add = (a, b, c) => { pos.push(...a.toArray(), ...b.toArray()); colors.push(c.r, c.g, c.b, c.r, c.g, c.b); };
  for (const [a, b, hex, arc] of pairs) {
    const col = new THREE.Color(hex), mid = a.clone().lerp(b, .5).add(V(0, arc, 0));
    const curve = new THREE.QuadraticBezierCurve3(a, mid, b);
    let prev = curve.getPoint(.08);
    for (let i = 1; i <= 14; i++) { const next = curve.getPoint(.08 + .78 * i / 14); add(prev, next, col); prev = next; }
    const tipPt = prev, tangent = curve.getTangent(.86), basePt = tipPt.clone().addScaledVector(tangent, -1.5);
    const wing = V(-tangent.z, 0, tangent.x).normalize().multiplyScalar(.57);
    add(basePt.clone().add(wing), tipPt, col); add(basePt.clone().sub(wing), tipPt, col);
  }
  const g = routes3D.geometry, n = pos.length;
  if (!g.attributes.position || g.attributes.position.array.length < n) {
    const cap = Math.max(n, 360);
    g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(cap), 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(cap), 3).setUsage(THREE.DynamicDrawUsage));
  }
  g.attributes.position.array.set(pos); g.attributes.color.array.set(colors);
  g.attributes.position.needsUpdate = g.attributes.color.needsUpdate = true;
  g.setDrawRange(0, n / 3);
}

const isExploreUnpaused = () => !RM && !orbitPaused && !hoverRoute && !state.focus && !state.view && !state.lane && !state.tour && !guide && !fly && !$('term').classList.contains('on') && !document.body.classList.contains('list');
function updateOrbits(dt) {
  if (!CEL || !isExploreUnpaused()) return;
  orbitClock += dt;
  for (const h of hubs) {
    if (!h.orbit) continue;
    const { range, angle, rate, at, satRing } = h.orbit;
    const p = polar(range, angle + orbitClock * rate * .16);
    const delta = p.clone().sub(h.pos);
    h.pos.copy(p); h.mesh.position.copy(p); h.hit.position.copy(p); at?.position.copy(p); satRing?.position.copy(p);
    for (const s of h.skills) if (nodes[s]) {
      const n = nodes[s];
      n.pos.add(delta); n.core.position.copy(n.pos); n.g.position.copy(n.pos); n.hit.position.copy(n.pos);
    }
  }
  if (vestaState) {
    const vp = polar(vestaState.range, vestaState.angle + orbitClock * vestaState.rate * .16);
    vestaState.pos.copy(vp); vestaState.mesh.position.copy(vp); vestaState.hit.position.copy(vp);
  }
}

function place(el, p, show) {
  tmp.copy(p).project(cam);
  const vis = show && tmp.z < 1 && Math.abs(tmp.x) < 1.1 && Math.abs(tmp.y) < 1.1;
  el.style.display = vis ? '' : 'none';
  if (!vis) return;
  const x = (tmp.x + 1) / 2 * innerWidth, y = (1 - tmp.y) / 2 * innerHeight, orb = el.classList.contains('orb');
  el.style.transform = `translate(${x}px,${y}px) translate(-50%,${orb ? '-50%' : '-150%'})`;
  if (!el._w) { el._w = el.offsetWidth; el._h = el.offsetHeight; }
  shown.push({ el, x, y: orb ? y : y - el._h, w: el._w / 2, h: el._h / 2 });
}
let shown = [];
function labelRank(el) {
  const f = state.focus, d = el.dataset;
  if (f && (f.t === 'skill' ? d.skill === f.s : d.hub === f.h.id)) return 1000;
  if (guide && d.skill === guidedStops[guide.step]) return 990;
  if (d.alias) return state.view === 'alias:' + d.alias ? 980 : 650;
  if (d.hub) { const hb = findHub(d.hub); return { phase: 900, core: 800, ring: 700 }[hb?.kind] || 700; }
  if (el.classList.contains('orb')) return 600;
  if (d.file) return d.file.endsWith('SKILL.md') ? 500 : 400;
  return (el.classList.contains('dim') ? 0 : 200) + (lanesThrough[d.skill] || []).length;
}
function declutter() {
  const kept = [];
  for (const a of shown) a.r = labelRank(a.el);
  shown.sort((a, b) => b.r - a.r);
  for (const a of shown) {
    const m = a.el._hid ? 6 : 0, hitBox = kept.some(b => !(a.r === 600 && b.r === 600) && Math.abs(a.x - b.x) < a.w + b.w + m && Math.abs(a.y - b.y) < a.h + b.h + m);
    if (!hitBox) kept.push(a);
    if (hitBox !== !!a.el._hid) { a.el._hid = hitBox; a.el.style.visibility = hitBox ? 'hidden' : ''; }
  }
  shown = [];
}
document.fonts?.ready.then(() => document.querySelectorAll('.lb').forEach(el => { el._w = 0; }));
function frame() {
  requestAnimationFrame(frame);
  const now = performance.now(), dt = Math.min(.05, (now - last) / 1000); last = now;
  updateOrbits(dt); drawDiagram(now);
  if (fly) {
    const t = Math.min(1, (now - fly.s) / fly.d), e = ease(t);
    cam.position.lerpVectors(fly.p0, fly.p1, e); ctl.target.lerpVectors(fly.t0, fly.t1, e);
    if (t >= 1) fly = null;
  }
  idle += dt;
  ctl.autoRotate = !RM && !fly && idle > 15 && !state.focus && !guide && !$('term').classList.contains('on'); ctl.autoRotateSpeed = .12;
  ctl.update();
  if (!RM) for (const m of spin) m.rotation.y += dt * .02;
  { const tt = RM ? 0 : now / 1000; for (const f of deco) f(RM ? 0 : dt, tt); }
  updatePilotShaders(Object.values(bodyTargets).map(t => t.mesh?.material), (RM || orbitPaused) ? 0 : now / 1000);
  if (!RM) for (const s of ships) { s.t = (s.t + dt * .03) % 1; s.s.position.copy(s.curve.getPointAt(s.t)); }
  else for (const s of ships) s.s.position.copy(s.curve.getPointAt(s.t));
  for (const m of moons) { if (!RM) { m.a += dt * .08; m.pos.set(m.c.x + Math.cos(m.a) * m.ring, m.pos.y, m.c.z + Math.sin(m.a) * m.ring); m.mesh.position.copy(m.pos); m.hit.position.copy(m.pos); m.mesh.rotation.y += dt * .4; } place(m.lb, m.pos, true); }
  const foc = state.focus, fh = foc ? (foc.t === 'hub' ? foc.h : hubOf[foc.s]) : null;
  for (const [lb, p] of orbitLabels) place(lb, p, true);
  const far = !state.focus && !guide && !state.tour;
  for (const h of hubs) {
    h.lb.classList.toggle('overview-tag', far && !!CEL);
    const lift = far && CEL ? (h.i % 2 === 0 ? 15 : 0) : h.r + 2;
    place(h.lb, h.pos.clone().add(V(0, lift, 0)), true);
  }
  if (vestaLabel && vestaState) place(vestaLabel, vestaState.pos.clone().add(V(0, 2.5, 0)), state.view === 'alias:vesta' || cam.position.distanceTo(vestaState.pos) < 85);
  for (const [s, n] of Object.entries(nodes)) {
    const d = cam.position.distanceTo(n.pos), gs = Math.min(n.size, d * .3); n.g.scale.set(gs, gs, 1);
    place(n.lb, tip.copy(n.pos).addScaledVector(cam.up, n.r + .5), d < 95 || n.hub === fh || (state.lane && !n.lb.classList.contains('dim')) || (foc?.t === 'skill' && foc.s === s));
  }
  declutter();
  if (stars) stars.position.copy(cam.position);
  if (scene && film) { film.scenePass.scene = scene; film.render(); } else if (scene) R.render(scene, cam);
}

/* ---------- navigation ---------- */
const hist = [];
function here() { const f = state.focus; return f ? (f.t === 'hub' ? 'hub:' + f.h.id : 'skill:' + f.s) : state.lane ? 'lane:' + state.lane : state.view ? 'view:' + state.view : 'home'; }
function takeCamera() { return cam && ctl ? [cam.position.clone(), ctl.target.clone()] : null; }
function restoreCamera(saved) {
  if (!saved || !cam) return;
  fly = null;
  const damping = ctl.enableDamping;
  ctl.enableDamping = false;
  ctl.update();
  cam.position.copy(saved[0]);
  ctl.target.copy(saved[1]);
  ctl.update();
  ctl.enableDamping = damping;
}
function back() {
  const a = hist.pop();
  if (!a) return;
  go(a.route, true);
  restoreCamera(a.camera);
}
function go(a, fromBack) {
  if (!fromBack && a !== here()) { hist.push({ route: here(), camera: takeCamera() }); if (hist.length > 50) hist.shift(); }
  $('tip').style.display = 'none';
  const idx = a.indexOf(':');
  const t = idx < 0 ? a : a.slice(0, idx), v = idx < 0 ? '' : a.slice(idx + 1);
  idle = 0; last = performance.now();
  if (state.tour && !fromBack) { leaveTour(); state.lane = null; }
  if (t !== 'view') { state.view = null; state.store = null; }
  if (t === 'view') {
    state.focus = null; state.lane = null; state.view = v;
    if (v === 'alias:vesta' && vestaState) flyTo(vestaState.pos, 14);
  } else if (t === 'home') { state.focus = null; state.lane = null; flyHome(); }
  else if (t === 'hub') { const h = findHub(v); if (h) { state.focus = { t: 'hub', h }; if (h.pos) flyTo(h.pos, h.kind === 'core' ? 40 : 24); } }
  else if (t === 'skill') { state.focus = { t: 'skill', s: v }; if (nodes[v]) flyTo(nodes[v].pos, idOf(v) === 'tdd' ? 10 : 24, 1300, nodes[v].hub.pos); }
  else if (t === 'lane') { state.lane = state.lane === v && !state.focus ? null : v; state.focus = null; if (state.lane && laneObjs[v]) flyTo(laneObjs[v].curve.getPointAt(.5), 150); }
  render(); paint(); syncPilotSelection();
}
document.addEventListener('click', e => {
  const ins = e.target.closest('[data-inspect-photo]');
  if (ins) { openPhotoInspection(ins.dataset.inspectPhoto, ins); return; }
  if (e.target.closest('#lb-close')) { closeLightbox(); return; }
  if (e.target.closest('[data-back]')) { back(); return; }
  if (e.target.closest('#return-plan')) {
    if (guide) { guide.returned = true; guide.paused = true; scheduleGuide(); }
    go('skill:' + slugOf('plan'), !!guide);
    if (guide) $('g-next')?.focus();
    return;
  }
  const dc = e.target.closest('[data-deco]');
  if (dc) { state.deco = dc.dataset.deco; try { localStorage.setItem('jmap-deco', state.deco); } catch (x) {} if (R) { build3D(); paint(); } decoBar(); return; }
  const vi = e.target.closest('[data-visit]');
  if (vi && cam) {
    const w = vi.dataset.visit; idle = 0;
    if (w === 'belt') {
      const ceres = findHub('ceres') || findHub('routines');
      if (ceres) go('hub:' + ceres.id);
      else if (vestaState) flyTo(vestaState.pos, 40);
    } else if (decoAt[w]) flyTo(decoAt[w].clone(), w === 'station' ? 45 : 380);
    return;
  }
  const so = e.target.closest('[data-store]');
  if (so) { go('view:stores'); state.store = so.dataset.store; render(); return; }
  const b = e.target.closest('[data-skill],[data-hub],[data-lane],[data-file],[data-crumb],[data-alias]'); if (!b || b.closest('#scene')) return;
  const d = b.dataset;
  if (d.file) openFile(d.file);
  else if (d.alias) go('view:alias:' + d.alias);
  else if (d.crumb) go(d.crumb);
  else if (d.lane) go('lane:' + d.lane);
  else if (d.skill) { if (b.closest('#term')) $('term').classList.remove('on'); go('skill:' + d.skill); }
  else if (d.hub) go('hub:' + d.hub);
});
addEventListener('keydown', e => {
  if (e.key !== 'Escape') return;
  if ($('lightbox') && !$('lightbox').hidden) { closeLightbox(); return; }
  if ($('term').classList.contains('on')) { $('term').classList.remove('on'); last = performance.now(); return; }
  if (state.tour) return endTour();
  if (guide) return exitGuide();
  if (hist.length) back(); else if (state.focus || state.lane || state.view) go('home');
});
$('simp').onclick = () => { leaveTour(); if (guide) exitGuide(); state.simp = !state.simp; $('simp').setAttribute('aria-pressed', state.simp); if (state.simp) { state.focus = null; state.lane = null; flyHome(); } render(); paint(); };
$('view').onclick = () => {
  const on = !document.body.classList.contains('list');
  document.body.classList.toggle('list', on);
  $('view').setAttribute('aria-pressed', on);
  $('view').textContent = on ? '3D' : 'List';
  if (on) listView();
  if (guide) { if (on) guide.paused = true; scheduleGuide(); render(); }
  last = performance.now();
  wakePilotQueue(); syncPilotSelection();
};
document.addEventListener('visibilitychange', () => wakePilotQueue());
$('orbit-pause').onclick = () => {
  orbitPaused = !orbitPaused;
  $('orbit-pause').setAttribute('aria-pressed', String(orbitPaused));
  $('orbit-pause').textContent = orbitPaused ? 'Resume orbit' : 'Pause orbit';
  last = performance.now();
};
$('orbit-pause').disabled = RM;
$('diagram-mode').onclick = () => {
  diagramMode = diagramMode === 'main' ? 'all' : 'main';
  $('diagram-mode').setAttribute('aria-pressed', String(diagramMode === 'all'));
  $('diagram-mode').textContent = diagramMode === 'all' ? 'Main route' : 'All connections';
  edgeStamp = '';
};
document.querySelector('#labels').addEventListener('focusin', e => { hoverRoute = e.target.dataset.skill || e.target.dataset.hub || ''; edgeStamp = ''; });
document.querySelector('#labels').addEventListener('focusout', () => { hoverRoute = ''; edgeStamp = ''; });

/* ---------- guided tour & improve tour ---------- */
let guide = null, guideTimer = null;
const GUIDED_STOPS = ['go', 'grilling', 'plan', 'spec-review', 'slice', 'build', 'quality-gate', 'wrap-up-session'];
let guidedStops = [];
function scheduleGuide() {
  clearTimeout(guideTimer);
  if (guide && !guide.paused && !RM) guideTimer = setTimeout(() => guideStep(1), 13000);
}
function guideStep(delta, restoreFocusId) {
  if (!guide || !guidedStops.length) return;
  if (guide.step + delta >= guidedStops.length) { exitGuide(!!restoreFocusId); return; }
  guide.step = Math.max(0, guide.step + delta);
  guide.returned = false;
  const skill = guidedStops[guide.step];
  if (idOf(skill) === 'spec-review') guide.paused = true;
  go('skill:' + skill, true);
  scheduleGuide();
  if (restoreFocusId) {
    const t = $(restoreFocusId);
    if (t && !t.disabled) t.focus();
    else $('g-next')?.focus();
  }
}
function exitGuide(restoreBtn) {
  const prev = guide;
  guide = null;
  clearTimeout(guideTimer);
  $('guide').setAttribute('aria-pressed', 'false');
  if (prev) {
    go(prev.route, true);
    restoreCamera(prev.camera);
  }
  if (restoreBtn) $('guide')?.focus();
}
function drawGuide() {
  if (!guide) return;
  const st = guidedStops[guide.step];
  const head = document.createElement('section');
  head.id = 'guide-bar';
  head.innerHTML = `<p class="kicker">Guided tour · ${guide.step + 1} / ${guidedStops.length}</p>
  <p>${guide.returned ? 'Planning restored. Advance after the decision.' : 'Active step: /' + esc(st) + ' · ' + esc(moonOf(st)?.name || '')}</p>
  <div class="chips"><button class="act" id="g-prev" type="button" ${guide.step ? '' : 'disabled'}>Previous</button><button class="act" id="g-pause" type="button">${guide.paused ? 'Resume' : 'Pause'}</button><button class="act" id="g-next" type="button">${guide.step + 1 === guidedStops.length ? 'Finish' : 'Next'}</button><button class="act" id="g-exit" type="button">Exit</button></div>`;
  P.prepend(head);
  $('g-prev').onclick = () => guideStep(-1, 'g-prev');
  $('g-pause').onclick = () => { guide.paused = !guide.paused; render(); scheduleGuide(); $('g-pause')?.focus(); };
  $('g-next').onclick = () => guideStep(1, 'g-next');
  $('g-exit').onclick = () => exitGuide(true);
}
$('guide').onclick = () => {
  if (guide) { exitGuide(true); return; }
  if (state.tour) leaveTour();
  guidedStops = GUIDED_STOPS.map(slugOf).filter(s => D.skills[s]);
  if (!guidedStops.length) return;
  guide = { route: here(), camera: takeCamera(), step: 0, paused: RM || document.body.classList.contains('list'), returned: false };
  $('guide').setAttribute('aria-pressed', 'true');
  guideStep(0);
};

function tourStops() {
  const l = D.lanes.find(x => x.name === 'improve'), goSlug = slugOf('go');
  if (!l) return [];
  return [{ s: goSlug, say: 'You give /go a goal in plain words. It matches the cues "add, change, support" and picks the improve lane.' }]
    .concat(l.chain.map((s, i) => ({ s, say: stepText(l.steps[i + (l.steps.length - l.chain.length)]) }))).filter(x => D.skills[x.s]);
}
function startTour() {
  if (guide) exitGuide();
  state.tour = { stops: tourStops(), i: 0 }; state.lane = 'improve'; state.focus = null; paint(); tourStep();
}
function tourStep() {
  const T = state.tour, st = T.stops[T.i], c = laneColor.improve;
  if (nodes[st.s]) flyTo(nodes[st.s].pos, 30, 2600, nodes[st.s].hub.pos);
  P.innerHTML = `<p class="kicker" style="color:${c}">Tour · improve lane · stop ${T.i + 1} of ${T.stops.length}</p><h2>/${esc(st.s)}</h2><p>${esc(st.say)}</p>
  <ol class="steps" style="--c:${c}">${T.stops.map((x, i) => `<li class="${i === T.i ? 'on' : ''}"><em>${i + 1}</em><div><button data-tour="${i}">${esc(moonTitle(x.s))}</button></div></li>`).join('')}</ol>
  <p style="color:var(--dim)">${esc(short(D.skills[st.s].description))}</p>
  <div class="chips" style="margin-top:14px"><button class="act" id="tprev" ${T.i ? '' : 'disabled'}>Back</button><button class="act" id="tnext">${T.i < T.stops.length - 1 ? 'Next stop' : 'Finish'}</button><button class="act" data-file="${SK}${esc(st.s)}/SKILL.md">Open SKILL.md</button></div>`;
  $('tprev').onclick = () => { T.i--; tourStep(); };
  $('tnext').onclick = () => { if (T.i < T.stops.length - 1) { T.i++; tourStep(); } else endTour(); };
  P.querySelectorAll('[data-tour]').forEach(b => b.onclick = () => { T.i = +b.dataset.tour; tourStep(); });
  crumbs();
}
function leaveTour() { state.tour = null; $('tour').setAttribute('aria-pressed', 'false'); }
function endTour() { leaveTour(); render(); paint(); }
$('tour').onclick = () => { if (guide) exitGuide(); if (state.tour) return endTour(); $('tour').setAttribute('aria-pressed', 'true'); if (document.body.classList.contains('list')) $('view').click(); startTour(); };

/* ---------- boot ---------- */
new ResizeObserver(([e]) => document.documentElement.style.setProperty('--head', Math.max(64, e.target.offsetHeight) + 'px')).observe(document.querySelector('header'));
(async () => {
  try { D = await (await fetch('map-data.json')).json(); }
  catch (e) { $('load').textContent = 'Could not load the map data: ' + e.message; return; }
  model(); render();
  if (!tourStops().length) $('tour').style.display = 'none';
  if (!GUIDED_STOPS.some(sid => D.skills[slugOf(sid)])) $('guide').style.display = 'none';
  let gl = false;
  try { gl = !!document.createElement('canvas').getContext('webgl2') && typeof THREE !== 'undefined'; } catch (e) {}
  if (gl) { try { build3D(); paint(); flyHome(1200); } catch (e) { console.error(e); gl = false; } }
  $('load').remove();
  if (!gl || innerWidth < 600) { $('view').click(); if (!gl) $('view').disabled = true; }
  if (gl) requestAnimationFrame(() => startPilotPipeline());
  if (location.search.includes('test')) {
    window.pilotRenderPhoto = renderPhoto;
    window.__pilotInspectFrame = (bodyId, yaw, pitch = 0) => {
      const tgt = bodyTargets[bodyId];
      if (!tgt?.mesh || !R || !scene || !cam) return null;
      const m = tgt.mesh, savedCam = takeCamera(), savedRot = m.rotation.clone(), savedUp = cam.up.clone(), savedFly = fly;
      fly = null;
      const pos = m.getWorldPosition(new THREE.Vector3());
      const r = bodyId === 'europa' ? (nodes[slugOf('tdd')]?.r || 1.15) : (WORLD_RADII[bodyId] || 3.2);
      const toSun = pos.lengthSq() > 1e-4 ? pos.clone().negate().normalize() : V(0, 0, 1);
      const dir = V(toSun.x * Math.cos(pitch), Math.sin(pitch), toSun.z * Math.cos(pitch)).normalize();
      m.rotation.set(0, Math.atan2(toSun.x, toSun.z) + yaw, 0);
      m.updateMatrixWorld(true);
      cam.up.copy(Math.abs(Math.cos(pitch)) < 0.15 ? toSun.clone().negate() : V(0, 1, 0));
      cam.clearViewOffset(); cam.aspect = (R.domElement.width || innerWidth) / Math.max(1, R.domElement.height || innerHeight);
      cam.position.copy(pos).addScaledVector(dir, r * 2.7);
      cam.lookAt(pos); cam.updateProjectionMatrix(); cam.updateMatrixWorld(true);
      const pr = R.getPixelRatio ? R.getPixelRatio() : 1;
      const cw = Math.max(1, (R.domElement.width || innerWidth) / pr), ch = Math.max(1, (R.domElement.height || innerHeight) / pr);
      const sz = 24, pad = Math.ceil(sz / pr) + 8;
      R.setScissorTest(true);
      R.setScissor(Math.max(0, Math.floor(cw / 2 - pad / 2)), Math.max(0, Math.floor(ch / 2 - pad / 2)), pad, pad);
      R.render(scene, cam);
      R.setScissorTest(false);
      const glCtx = R.getContext();
      const dw = glCtx.drawingBufferWidth, dh = glCtx.drawingBufferHeight;
      const x0 = Math.max(0, Math.floor(dw / 2 - sz / 2)), y0 = Math.max(0, Math.floor(dh / 2 - sz / 2));
      const buf = new Uint8Array(sz * sz * 4);
      glCtx.readPixels(x0, y0, sz, sz, glCtx.RGBA, glCtx.UNSIGNED_BYTE, buf);
      m.rotation.copy(savedRot); m.updateMatrixWorld(true);
      cam.up.copy(savedUp); size(); restoreCamera(savedCam); fly = savedFly;
      return { w: sz, h: sz, rgba: Array.from(buf) };
    };
    window.pilotEvidence = () => ({
      worldCount: hubs.length,
      tracks: Object.fromEntries(hubs.filter(h => h.orbitId).map(h => [h.id, { orbit: h.orbitId, radius: trackRadii[h.orbitId] }])),
      positions: Object.fromEntries(hubs.map(h => [h.id, h.pos?.toArray() || [0, 0, 0]])),
      camera: takeCamera()?.map(x => x.toArray()) || null,
      savedCamera: hist.at(-1)?.camera?.map(x => x.toArray()) || null,
      skills: Object.keys(D.skills).length,
      lanes: D.lanes.length,
      revision: typeof THREE !== 'undefined' ? THREE.REVISION : null,
      renderer: R?.capabilities?.isWebGL2 ?? false,
      mode: diagramMode,
      paused: orbitPaused,
      flying: !!fly,
      links: routes3D?.geometry?.drawRange?.count || 0,
      guide: guide ? { step: guide.step, paused: guide.paused, returned: guide.returned } : null,
      inventoryParity: {
        skills: Object.fromEntries(Object.entries(nodes).map(([s]) => [stableIdOf[s] || s, { slug: s, status: moonOf(s)?.status || null, host: hubOf[s]?.id || null }])),
        aliases: Object.fromEntries(Object.entries(CEL?.aliases || {}).map(([id, a]) => [id, { target: a.target, host: a.host }])),
      },
      ...pilotTelemetry(),
    });
  }
})();
