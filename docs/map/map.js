const $ = id => document.getElementById(id);
const esc = s => String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const RM = matchMedia('(prefers-reduced-motion: reduce)').matches;
const SK = '.agents/skills/';
let D, FILES = null, filesP = null, inbound = {};
const state = { deco: (() => { try { return localStorage.getItem('jmap-deco') || 'detailed'; } catch (e) { return 'detailed'; } })(), focus: null, lane: null, simp: false, tour: null };

const ease = t => t < .5 ? 4 * t * t * t : 1 - ((-2 * t + 2) ** 3) / 2;
const short = s => s.replace(/`/g, '').replace(/\*\*/g, '').split(/(?<=\.)\s|; /)[0];
const stepText = s => short(s).replace(/^\/[\w-]+[^—]*—\s*/, ''); // a lane step without the command it starts with
const base = p => p.split('/').pop();
const rel = p => p.startsWith(SK) ? p.slice(SK.length) : p;

async function loadFiles() {
  if (FILES) return FILES;
  filesP ||= (async () => {
    const r = await fetch('map-files.json');
    if (!r.ok) throw new Error('HTTP ' + r.status);
    const rd = r.body.getReader(); const parts = []; let got = 0;
    for (;;) { const { done, value } = await rd.read(); if (done) break; parts.push(value); got += value.length; $('tmeta').textContent = `loading ${(got / 1048576).toFixed(1)} MB`; }
    const buf = new Uint8Array(got); let o = 0; for (const p of parts) { buf.set(p, o); o += p.length; }
    FILES = JSON.parse(new TextDecoder().decode(buf)); return FILES;
  })().catch(e => { filesP = null; throw e; }); // a later click tries again
  return filesP;
}

/* ---------- model ---------- */
let lanesVia = {}, hubs = [], hubOf = {}, lanesThrough = {}, laneColor = {};
function model() {
  const ph = D.phases.map((p, i) => ({ ...p, kind: 'phase', i }));
  const rg = D.rings.map((p, i) => ({ ...p, kind: 'ring', i }));
  hubs = [{ id: 'core', name: 'Core', blurb: 'AGENTS.md, shared references, hooks, the task registry and the stores', kind: 'core', skills: D.core.skills }, ...ph, ...rg];
  for (const h of hubs) for (const s of h.skills) hubOf[s] = h;
  D.lanes.forEach((l, i) => {
    laneColor[l.name] = `hsl(${Math.round(i * 360 / D.lanes.length + 170) % 360}, 90%, 64%)`;
    const st = laneStart(l);
    for (const s of new Set((st ? [st] : []).concat(l.chain))) (lanesThrough[s] ||= []).push(l.name);
  });
  for (const l of D.lanes) for (const c of l.chain) for (const s of D.skills[c]?.calls || []) if (!l.chain.includes(s) && laneStart(l) !== s) { const a = (lanesVia[s] ||= []); if (!a.includes(l.name)) a.push(l.name); }
  for (const [p, outs] of Object.entries(D.links)) for (const o of outs) (inbound[o] ||= []).push(p);
}
function stepList(l, on) {
  const st = laneStart(l), rows = [];
  if (st === 'go') rows.push(['go', 'Reads your goal, matches it to this lane\'s cues and starts the route.']);
  for (const t of l.steps) { const m = t.match(/^`\/([\w-]+)/); rows.push([m && D.skills[m[1]] ? m[1] : null, stepText(t)]); }
  rows.push([null, 'Ends with: ' + l.ends]);
  return `<p class="note">Read top to bottom: each step starts when the one above it finishes. Click a skill to open it.</p><ol class="steps" style="--c:${laneColor[l.name]}">${rows.map(([sk, say], i) => `<li class="${on === sk ? 'on' : ''}"><em>${i + 1}</em><div>${sk ? `<button data-skill="${esc(sk)}">/${esc(sk)}</button>` : ''}<p>${esc(say)}</p></div></li>`).join('')}</ol>`;
}
const laneStart = l => l.cues && D.skills.go ? 'go' : null;

/* ---------- panel ---------- */
const P = $('panel');
function skillRow(s) {
  const k = D.skills[s];
  const n = (lanesThrough[s] || []).length, via = (lanesVia[s] || []).length, by = k.calledBy.length;
  const use = n ? (n === 1 ? '1 lane' : n + ' lanes') : by ? `used by ${by} skill${by === 1 ? '' : 's'}` : 'on request only';
  return `<button class="row" data-skill="${esc(s)}"><b>/${esc(s)}</b><i>${use}</i><small>${esc(short(k.description))}</small></button>`;
}
function fileRow(p, strip) {
  const sz = D.sizes[p] || 0;
  return `<button class="row" data-file="${esc(p)}"><b>${esc(strip ? p.replace(strip, '') : rel(p))}</b><i>${(sz / 1024).toFixed(1)} KB</i></button>`;
}
function overview() {
  const n = Object.keys(D.skills).length;
  P.innerHTML = `<p class="kicker">How it works</p><h2>${['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven'][D.phases.length] || D.phases.length} phases, ${D.lanes.length} lanes</h2>
  <p>Work enters through <b>/go</b> or a scheduled prompt, rides a lane outward through the phases and leaves as a pull request. Ideation circles closest to the core and Wrap up farthest, and a wider gap means the next phase carries more text. Light trails are lanes, and the bright junctions are the skills many lanes share.</p>
  <div class="figs">${[[n, 'skills', 'view:skills'], [D.lanes.length, 'lanes', 'view:lanes'], [D.stores.length, 'stores', 'view:stores'], [D.core.files.length, 'core files', 'hub:core']].map(([v, l, a]) => `<button data-crumb="${a}"><b>${v}</b><span>${l}</span></button>`).join('')}</div>
  <h3>Phases</h3><div class="rows">${D.phases.map((p, i) => `<button class="row" data-hub="${p.id}"><b>${i + 1}. ${esc(p.name)}</b><i>${p.skills.length} skills</i><small>${esc(p.blurb)}</small></button>`).join('')}</div>
  <h3>Outer ring</h3><div class="rows">${D.rings.map(p => `<button class="row" data-hub="${p.id}"><b>${esc(p.name)}</b><i>${p.skills.length} skills</i><small>${esc(p.blurb)}</small></button>`).join('')}
  <button class="row" data-hub="core"><b>Core</b><i>${D.core.files.length} files</i><small>AGENTS.md, references, hooks, stores and scaffolding</small></button></div>
  <p class="note">Snapshot of Jplugin ${esc(D.version)}, master at ${esc(D.commit[0])}, ${esc(new Date(D.commit[1]).toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' }))}.</p>`;
}
function storesPanel() {
  P.innerHTML = `<p class="kicker">Where the work is written down</p><h2>Stores</h2><p>The files and folders the phases write to and read back. They're how one session hands work to the next.</p>
  <div class="rows">${D.stores.map(x => `<details class="grp"${x.path === state.store ? ' open' : ''}><summary>${esc(x.path)}<i>${x.users.length} skills</i></summary><p><b>${esc(x.role)}.</b> ${esc(x.about)}</p><h3>Skills that read or write it</h3>${sChips(x.users)}</details>`).join('')}</div>`;
}
function skillsPanel() {
  P.innerHTML = `<p class="kicker">Everything on the map</p><h2>${Object.keys(D.skills).length} skills</h2><p>Grouped by phase, then the outer ring and the core.</p>
  ${hubs.slice(1).concat(hubs[0]).map(h => `<details class="grp"><summary>${esc(h.name)}<i>${h.skills.length}</i></summary><div class="rows">${h.skills.map(skillRow).join('')}</div></details>`).join('')}`;
}
function lanesPanel() {
  P.innerHTML = `<p class="kicker">Routes through the phases</p><h2>${D.lanes.length} lanes</h2><p>A lane is what an agent runs next: a fixed chain of skills from a starting point to a pull request or an answer. Pick one to see its route.</p>
  ${GROUPS.map(([k, t]) => `<h3>${t}</h3><div class="rows">${D.lanes.filter(l => l.kind === k).map(l => `<button class="row" data-lane="${esc(l.name)}" style="border-left:4px solid ${laneColor[l.name]}"><b>${esc(l.name)}</b><i>${l.chain.length} skills</i><small>Ends: ${esc(l.ends)}</small></button>`).join('')}</div>`).join('')}`;
}
function hubPanel(h) {
  if (h.kind === 'core') return corePanel();
  const lanes = [...new Set(h.skills.flatMap(s => lanesThrough[s] || []))];
  const meas = h.kind === 'phase' ? `<p class="note">Its skills hold ${phaseWords(h).toLocaleString()} words. That sets the gap before its orbit.</p>` : '';
  P.innerHTML = `<p class="kicker">${h.kind === 'phase' ? 'Phase ' + (h.i + 1) + ' of ' + D.phases.length : 'Outer ring'}</p><h2>${esc(h.name)}</h2><p>${esc(h.blurb)}</p>${meas}${h.id === 'routines' ? ROUTINE_NOTE : ''}
  <h3>Skills</h3><div class="rows">${h.skills.map(skillRow).join('')}</div>
  ${lanes.length ? `<h3>Lanes that pass through</h3><div class="chips">${lanes.map(laneChip).join('')}</div>` : ''}`;
}
function corePanel() {
  const by = g => D.core.files.filter(g);
  P.innerHTML = `<p class="kicker">The sun</p><h2>Core</h2><p>What every skill leans on: the agent instructions, shared contracts, session hooks, the task registry, and the stores the phases write to.</p>
  ${[['Instructions', by(p => !p.includes('/') || p.startsWith('docs/')).map(p => fileRow(p))],
     ['Shared references', by(p => p.startsWith('.agents/references/')).map(p => fileRow(p, '.agents/references/'))],
     ['Hooks', by(p => p.includes('hooks')).map(p => fileRow(p))],
     ['Task registry', [skillRow('task-registry')]],
     ['Stores', D.stores.map(s => `<button class="row" data-store="${esc(s.path)}"><b>${esc(s.path)}</b><i>${s.users.length} skills</i><small>${esc(s.role)}</small></button>`)],
     ['CI', by(p => p.startsWith('.github/')).map(p => fileRow(p, '.github/workflows/'))],
     ['Scaffolding', D.folders.map(f => `<div class="row"><b>${esc(f.path)}</b><i>${f.files} files</i><small>${esc(f.role)}</small></div>`)]
    ].map(([t, rows]) => `<details class="grp"><summary>${t}<i>${rows.length}</i></summary><div class="rows">${rows.join('')}</div></details>`).join('')}`;
}
const laneChip = n => `<button class="chip" style="--c:${laneColor[n]}" data-lane="${esc(n)}" aria-pressed="${state.lane === n}">${esc(n)}</button>`;
const sChips = list => list.length ? `<div class="chips">${list.map(s => `<button class="chip" data-skill="${esc(s)}">/${esc(s)}</button>`).join('')}</div>` : '<p>None</p>';
function skillPanel(s) {
  const k = D.skills[s], h = hubOf[s];
  const stores = D.stores.filter(x => x.users.includes(s)).map(x => x.path);
  P.innerHTML = `<p class="kicker">${esc(h.name)}</p><h2>/${esc(s)}</h2><p>${esc(k.description)}</p>
  <div class="figs"><div><b>${k.words}</b><span>words</span></div><div><b>${k.files.length}</b><span>files</span></div><div><b>${k.calledBy.length}</b><span>called by</span></div><div><b>${k.calls.length}</b><span>calls</span></div></div>
  <button class="act" data-file="${SK}${esc(s)}/SKILL.md" style="width:100%">Open SKILL.md</button>
  ${(lanesThrough[s] || []).length ? `<h3>Lanes through here</h3><div class="chips">${lanesThrough[s].map(laneChip).join('')}</div>` : ''}
  ${(lanesVia[s] || []).length ? `<h3>Reached from these lanes</h3><p class="note">Not a lane step itself, but a skill on the lane calls or mentions it (${esc(k.calledBy.filter(c => D.lanes.some(l => l.chain.includes(c))).map(c => '/' + c).join(', '))}).</p><div class="chips">${lanesVia[s].map(laneChip).join('')}</div>` : ''}
  <h3>Calls or mentions</h3>${sChips(k.calls)}<h3>Called or mentioned by</h3>${sChips(k.calledBy)}
  ${stores.length ? `<h3>Writes or reads</h3><div class="chips">${stores.map(x => `<button class="chip" data-store="${esc(x)}">${esc(x)}</button>`).join('')}</div>` : ''}
  <h3>Files</h3><div class="rows">${k.files.map(p => fileRow(p)).join('')}</div>`;
}
function lanePanel(n) {
  const l = D.lanes.find(x => x.name === n), c = laneColor[n], st = laneStart(l);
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
  if (state.simp && !state.focus && !state.lane) simpPanel();
  else if (state.lane && !state.focus) lanePanel(state.lane);
  else if (!state.focus && state.view) ({ stores: storesPanel, skills: skillsPanel, lanes: lanesPanel })[state.view]();
  else if (!state.focus) overview();
  else if (state.focus.t === 'hub') hubPanel(state.focus.h);
  else skillPanel(state.focus.s);
  P.scrollTop = 0; crumbs(); laneBar(); decoBar();
}
function crumbs() {
  // the list view shows the panel only while something is selected
  document.body.classList.toggle('detail', !!(state.focus || state.lane || state.view || state.simp || state.tour));
  const c = [['Map', 'home']];
  const f = state.focus;
  if (f) { const h = f.t === 'hub' ? f.h : hubOf[f.s]; c.push([h.name, 'hub:' + h.id]); if (f.t === 'skill') c.push(['/' + f.s, 'skill:' + f.s]); }
  else if (state.lane) c.push(['Lane ' + state.lane, 'lane:' + state.lane]);
  else if (state.view) c.push([state.view[0].toUpperCase() + state.view.slice(1), 'view:' + state.view]);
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
$('tclose').onclick = () => $('term').classList.remove('on');
$('tcopy').onclick = () => navigator.clipboard?.writeText($('tpath').textContent).then(() => { $('tcopy').textContent = 'Copied'; setTimeout(() => $('tcopy').textContent = 'Copy path', 1200); }, () => {});

/* ---------- list view ---------- */
function listView() {
  const sec = h => `<section><h2>${esc(h.name)}</h2><p>${esc(h.blurb)}</p>${h.skills.map(skillRow).join('')}</section>`;
  $('list').innerHTML = `<h2 style="margin:8px 0 12px">Phases</h2><div class="grid">${D.phases.map(sec).join('')}</div>
  <h2 style="margin:24px 0 12px">Outer ring and core</h2><div class="grid">${D.rings.map(sec).join('')}<section><h2>Core</h2><p>Instructions, references, hooks and CI</p>${D.core.skills.map(skillRow).join('')}${D.core.files.map(p => fileRow(p)).join('')}</section></div>
  <h2 style="margin:24px 0 12px">Lanes</h2><div class="grid">${D.lanes.map(l => `<section style="border-color:${laneColor[l.name]}"><h2><button class="lk" data-lane="${esc(l.name)}">${esc(l.name)}</button></h2><p>${esc(GROUPS.find(g => g[0] === l.kind)[1])}</p>${stepList(l)}</section>`).join('')}</div>`;
}

/* ---------- 3D ---------- */
let started = false, stars, orbitLabels = [], down = null, R, scene, cam, ctl, pick = [], nodes = {}, laneObjs = {}, moons = [], ships = [], edges, fly = null, last = performance.now(), idle = 0;
// made in init3D: this file must also load without three.js, for the list view
let ray, mv, tip, tmp;
const V = (x, y, z) => new THREE.Vector3(x, y, z);
/* one white halo, tinted per sprite; it fades like real light, fast at first and then slowly, and reaches zero at the edge */
let HALO;
function haloTex() {
  if (HALO) return HALO;
  const c = document.createElement('canvas'); c.width = c.height = 256; const g = c.getContext('2d'), im = g.createImageData(256, 256);
  for (let i = 0; i < 65536; i++) { const r = Math.min(1, Math.hypot(i % 256 - 127.5, (i >> 8) - 127.5) / 127.5), a = (1 / (1 + 40 * r * r) - 1 / 41) * (1 - r); im.data.fill(255, i * 4, i * 4 + 3); im.data[i * 4 + 3] = a * 255; }
  g.putImageData(im, 0, 0); return HALO = new THREE.CanvasTexture(c);
}
let DOT;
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
/* a lane: soft edges, about the same width on screen near and far, and layered rather than added, so crossing lanes keep their colours */
function beam(color) {
  const m = new THREE.ShaderMaterial({
    uniforms: { c: { value: color }, o: { value: .5 }, w: { value: 1 } }, transparent: true, depthWrite: false,
    vertexShader: 'uniform float w;varying float e,f;void main(){vec4 q=modelViewMatrix*vec4(position,1.);float r=clamp(-q.z*.0011,.035,.34)*w;vec4 v=modelViewMatrix*vec4(position+normal*(r-.16),1.);e=abs(dot(normalize(normalMatrix*normal),normalize(-v.xyz)));f=exp(-pow(v.z*.0016,2.));gl_Position=projectionMatrix*v;}',
    fragmentShader: 'uniform vec3 c;uniform float o;varying float e,f;void main(){gl_FragColor=vec4(c*(.8+.9*e*e),o*f*smoothstep(0.,.75,e));\n#include <encodings_fragment>\n}'
  });
  m.color = m.uniforms.c.value; return m;
}
/* a skill: a small glass bead with a lit side facing the sun, a dark side, a bright rim and a spark inside */
function bead(hex) {
  const m = new THREE.ShaderMaterial({
    uniforms: { c: { value: new THREE.Color(hex) } },
    vertexShader: 'varying vec3 n,w;void main(){n=mat3(modelMatrix)*normal;vec4 q=modelMatrix*vec4(position,1.);w=q.xyz;gl_Position=projectionMatrix*viewMatrix*q;}',
    fragmentShader: 'uniform vec3 c;varying vec3 n,w;void main(){vec3 N=normalize(n),E=normalize(cameraPosition-w),S=normalize(-w);float v=max(0.,dot(N,E)),k=max(0.,dot(N,S)*.6+.4),rim=pow(1.-v,3.),spec=pow(max(0.,dot(N,normalize(E+S))),60.);gl_FragColor=vec4(c*(.10+.75*k*k+.9*rim+.55*pow(v,6.))+vec3(1.,.95,.88)*(spec*1.6+1.5*pow(v,34.)),1.);\n#include <encodings_fragment>\n}'
  });
  m.color = m.uniforms.c.value; return m;
}
/* a planet's surface: the light wraps a little past the edge of the day side, so night starts gradually. It is matte, because a highlight past that edge would blow up. */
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
/* procedural planet surfaces: seeded value noise, banded gas giants, cratered rock, ice */
function rng(seed) { let x = seed * 9301 + 49297; return () => ((x = (x * 16807) % 2147483647) / 2147483647); }
function noiseField(seed) {
  const r = rng(seed), G = 64, g = Array.from({ length: G * G }, r);
  const at = (x, y) => g[((y % G + G) % G) * G + ((x % G + G) % G)];
  const sm = t => t * t * (3 - 2 * t);
  const n = (x, y) => { const xi = Math.floor(x), yi = Math.floor(y), u = sm(x - xi), v = sm(y - yi);
    return (at(xi, yi) * (1 - u) + at(xi + 1, yi) * u) * (1 - v) + (at(xi, yi + 1) * (1 - u) + at(xi + 1, yi + 1) * u) * v; };
  return (x, y, o = 5) => { let a = 0, f = 1, w = .5; for (let i = 0; i < o; i++) { a += n(x * f, y * f) * w; f *= 2; w *= .5; } return a; };
}
function surface(kind, hex, seed) {
  const W = 512, H = 256, c = document.createElement('canvas'); c.width = W; c.height = H;
  const g = c.getContext('2d'), img = g.createImageData(W, H), fb = noiseField(seed);
  const base = new THREE.Color(hex), hsl = {}; base.getHSL(hsl);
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
  if (kind === 'rock') { const r = rng(seed + 7); for (let k = 0; k < 70; k++) { const x = r() * W, y = H * .15 + r() * H * .7, rad = 2 + r() ** 3 * 18;
    const gr = g.createRadialGradient(x - rad * .2, y - rad * .2, 0, x, y, rad); gr.addColorStop(0, 'rgba(0,0,0,.35)'); gr.addColorStop(.8, 'rgba(0,0,0,.15)'); gr.addColorStop(.92, 'rgba(255,255,255,.18)'); gr.addColorStop(1, 'rgba(0,0,0,0)');
    g.fillStyle = gr; g.beginPath(); g.arc(x, y, rad, 0, 6.283); g.fill(); } }
  const t = new THREE.CanvasTexture(c); t.encoding = THREE.sRGBEncoding; t.anisotropy = 4; return t;
}
/* air around a planet: bright on the limb that faces the sun, gone on the night side. The sun itself passes lit = 0. */
function atmosphere(r, hex, power = 3, lit = 1) {
  const g = new THREE.Group(), shell = (k, side, body) => g.add(new THREE.Mesh(new THREE.SphereGeometry(r * k, 64, 40), new THREE.ShaderMaterial({
    uniforms: { c: { value: new THREE.Color(hex) }, p: { value: power }, lit: { value: lit } }, side, blending: THREE.AdditiveBlending, transparent: true, depthWrite: false,
    vertexShader: 'varying vec3 n,w;void main(){n=mat3(modelMatrix)*normal;vec4 q=modelMatrix*vec4(position,1.);w=q.xyz;gl_Position=projectionMatrix*viewMatrix*q;}',
    fragmentShader: 'uniform vec3 c;uniform float p,lit;varying vec3 n,w;void main(){vec3 N=normalize(n),E=normalize(cameraPosition-w);float v=dot(N,E),day=mix(1.,smoothstep(-.35,.75,dot(N,normalize(-w+vec3(0.,.001,0.)))),lit);float i=' + body + ';gl_FragColor=vec4(c*i*day,1.);\n#include <encodings_fragment>\n}'
  })));
  shell(1.13, THREE.BackSide, 'pow(clamp(-v/.47,0.,1.),p)*.8'); shell(1.004, THREE.FrontSide, 'pow(1.-max(0.,v),p+.5)*.9'); return g;
}
const spin = [];
/* the gap before each phase's orbit grows with the words in its skill folders */
const phaseWords = p => p.skills.reduce((a, s) => a + D.skills[s].folderWords, 0);
function orbitRadii() {
  const ms = D.phases.map(phaseWords), max = Math.max(...ms);
  let r = 24; return ms.map(m => (r += 8 + 26 * Math.sqrt(m / max)));
}
const KINDS = ['ice', 'rock', 'gas', 'gas', 'rock', 'gas'];
/* the camera: light is kept in high range, bright parts bloom, then everything is squeezed onto the screen without losing its hue (Khronos PBR Neutral) */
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
  scene?.traverse(o => { o.geometry?.dispose(); o.material?.dispose?.(); });
  $('labels').innerHTML = ''; pick = []; nodes = {}; laneObjs = {}; moons = []; ships = []; spin.length = 0; orbitLabels = [];
}
function build3D() {
  if (!R) init3D();
  reset3D();
  scene = new THREE.Scene(); scene.fog = new THREE.FogExp2(0x04060d, 0.0016);
  scene.add(new THREE.HemisphereLight(0x7f95d8, 0x3a2440, .42));
  const sunL = new THREE.PointLight(0xffe6c4, 1.05, 0); scene.add(sunL);

  // starfield and nebula
  const N = 5000, pos = new Float32Array(N * 3), lum = new Float32Array(N * 3);
  for (let i = 0; i < N; i++) { const r = 500 + Math.random() * 900, t = Math.random() * 6.283, u = Math.acos(2 * Math.random() - 1); pos.set([r * Math.sin(u) * Math.cos(t), r * Math.cos(u), r * Math.sin(u) * Math.sin(t)], i * 3); const b = .06 + 1.5 * Math.random() ** 9, w = Math.random(); lum.set([b * (.75 + w * .3), b * .88, b * (1.1 - w * .3)], i * 3); }
  const sg = new THREE.BufferGeometry(); sg.setAttribute('position', new THREE.BufferAttribute(pos, 3)); sg.setAttribute('color', new THREE.BufferAttribute(lum, 3)); // most stars are faint, a few are bright
  // The shell travels with the camera (see frame), so no star can come close and swell into a square.
  stars = new THREE.Points(sg, new THREE.PointsMaterial({ vertexColors: true, size: 2.3 * R.getPixelRatio(), sizeAttenuation: false, map: dotTex(), transparent: true, depthWrite: false, fog: false }));
  stars.frustumCulled = false; stars.renderOrder = -1; scene.add(stars);
  [['#1d6f86', -400, 60, -500, 700], ['#7a2350', 450, -80, -380, 620], ['#203a8a', 100, 200, -650, 800]].forEach(([c, x, y, z, s]) => { const g = glow(c, s, .35); g.material.fog = false; g.position.set(x, y, z); scene.add(g); });

  // sun / core
  const sun = new THREE.Mesh(new THREE.SphereGeometry(7, 64, 40), new THREE.MeshBasicMaterial({ map: surface('sun', '#ffb347', 3), color: new THREE.Color(1.25, 1.02, .8) }));
  scene.add(sun); spin.push(sun); const sa = atmosphere(7, '#ffb347', 2, 0); scene.add(sa); const sg2 = glow('#ffb765', 30, .05); scene.add(sg2);
  addHub(hubs[0], V(0, 0, 0), sun, 9);

  // orbit ring
  const ring = (r, y, op) => { const pts = []; for (let i = 0; i <= 128; i++) { const a = i / 128 * 6.283; pts.push(V(Math.cos(a) * r, y, Math.sin(a) * r)); } const l = new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: 0x3a4a8a, transparent: true, opacity: op })); scene.add(l); };
  const radii = orbitRadii(), ORB = i => radii[i];
  hubs.filter(h => h.kind === 'phase').forEach(h => { ring(ORB(h.i), 0, .5 - h.i * .04); const lb = label(String(h.i + 1), 'orb'); orbitLabels.push([lb, V(Math.cos(3.93) * ORB(h.i), 0, Math.sin(3.93) * ORB(h.i))]); });
  ring(180, 18, .16);

  hubs.filter(h => h.kind === 'phase').forEach(h => {
    const a = (-100 + h.i * 58) * Math.PI / 180, p = V(Math.cos(a) * ORB(h.i), 0, Math.sin(a) * ORB(h.i));
    const tex = surface(KINDS[h.i], PHASE_HUES[h.i], h.i * 13 + 5);
    const m = new THREE.Mesh(new THREE.SphereGeometry(4.2, 64, 40), ground(tex, KINDS[h.i] === 'rock' ? .12 : .03, .85));
    m.position.copy(p); m.rotation.z = .25 - h.i * .08; scene.add(m); spin.push(m);
    const at = atmosphere(4.2, PHASE_HUES[h.i]); at.position.copy(p); scene.add(at);
    if (h.id === 'gate') [[5.4, 6.3, .12], [6.4, 7.6, .22], [7.75, 8.1, .08], [8.3, 9.2, .06]].forEach(([a, b, o], k) => { const rg = new THREE.Mesh(new THREE.RingGeometry(a, b, 128), new THREE.MeshBasicMaterial({ color: new THREE.Color(PHASE_HUES[h.i]).lerp(new THREE.Color('#ffe9d6'), .4 + k * .12), side: THREE.DoubleSide, transparent: true, opacity: o, depthWrite: false })); rg.position.copy(p); rg.rotation.x = -1.25; rg.rotation.y = .3; scene.add(rg); });
    addHub(h, p, m, 5);
  });
  hubs.filter(h => h.kind === 'ring').forEach(h => {
    const a = (h.i * 120 + 150) * Math.PI / 180, p = V(Math.cos(a) * 180, 18, Math.sin(a) * 180);
    const tex = surface('rock', '#8aa0d8', 90 + h.i * 3);
    const m = new THREE.Mesh(new THREE.SphereGeometry(3.4, 48, 32), ground(tex, .15, .95));
    m.position.copy(p); scene.add(m); spin.push(m); const at = atmosphere(3.4, '#6f86ff', 4); at.position.copy(p); scene.add(at);
    addHub(h, p, m, 4.5);
  });
  // skills around hubs
  for (const h of hubs) {
    const n = h.skills.length, r = h.kind === 'core' ? 16 : n > 6 ? 17 : 12;
    h.skills.forEach((s, i) => {
      const a = i / n * 6.283 + h.pos.x * .01, p = h.pos.clone().add(V(Math.cos(a) * r, (i % 2 ? 1 : -1) * (2 + (i % 3) * 1.6), Math.sin(a) * r));
      if (h.kind === 'core') p.y += 8;
      const lanes = (lanesThrough[s] || []).length;
      const core = new THREE.Mesh(new THREE.SphereGeometry(.55 + lanes * .07, 32, 20), bead(PHASE_HUES[h.i] || '#ffd88a'));
      core.position.copy(p); scene.add(core);
      const g = glow(PHASE_HUES[h.i] || '#ffd88a', 6 + lanes * 2.6, .55 + lanes * .06); g.position.copy(p); scene.add(g);
      const hit = new THREE.Mesh(new THREE.SphereGeometry(2.2, 8, 6), new THREE.MeshBasicMaterial({ visible: false })); hit.position.copy(p); hit.userData = { skill: s }; scene.add(hit); pick.push(hit);
      const lb = label('/' + s); lb.dataset.skill = s;
      nodes[s] = { pos: p, core, g, lb, base: 6 + lanes * 2.6, size: 6, r: .55 + lanes * .07, hue: PHASE_HUES[h.i] || '#ffd88a', hub: h };
    });
  }
  // constellation lines: calls between skills
  const ep = [];
  for (const [s, k] of Object.entries(D.skills)) for (const c of k.calls) if (nodes[c] && nodes[s]) ep.push(nodes[s].pos, nodes[c].pos);
  edges = new THREE.LineSegments(new THREE.BufferGeometry().setFromPoints(ep), new THREE.LineBasicMaterial({ color: 0x8fa2ff, transparent: true, opacity: .07, depthWrite: false }));
  scene.add(edges);
  // lanes
  D.lanes.forEach((l, k) => {
    const st = laneStart(l), seq = (st ? [st] : []).concat(l.chain).filter(s => nodes[s]);
    if (!st && !seq.length) return;
    let pts = seq.map(s => nodes[s].pos.clone());
    if (st && l.name === 'investigate') pts = [nodes.go.pos.clone(), hubs.find(h => h.id === 'investigate').pos.clone()];
    if (pts.length < 2) return;
    const off = (k - D.lanes.length / 2) * .35, cp = [];
    pts.forEach((p, i) => { cp.push(p.clone().add(V(0, off, 0))); if (i < pts.length - 1) { const m = p.clone().lerp(pts[i + 1], .5); m.y += 7 + Math.abs(off) * 2; m.multiplyScalar(1 + off * .004); cp.push(m); } });
    const curve = new THREE.CatmullRomCurve3(cp, false, 'centripetal');
    const col = new THREE.Color(laneColor[l.name]);
    const mat = beam(col);
    const tube = new THREE.Mesh(new THREE.TubeGeometry(curve, 90 * pts.length, .16, 6, false), mat);
    tube.userData = { lane: l.name }; scene.add(tube); pick.push(tube);
    const sh = [0, .5].map(t0 => { const s = glow(laneColor[l.name], 3.2, .95); scene.add(s); return { s, t: t0, curve, lane: l.name }; });
    ships.push(...sh);
    laneObjs[l.name] = { tube, mat, curve, ships: sh };
  });
  (state.deco === 'simple' ? setPieces : setPiecesV2)();
  if (!started) { started = true; frame(); }
}
/* decorative set pieces: never pickable, kept outside the planet field */
const deco = [], decoAt = {};
/* Detailed set pieces, built after img2threejs's construction guidance (turned parts as lathes, parts seated on
   their mating faces, edges bevelled so light moves on them, materials told apart by roughness and metalness,
   repeats instanced). No reference image exists for these, so its gated forge was not run: these are prototypes. */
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
function setPiecesV2() {
  deco.length = 0;
  // asteroid belt: six sculpted rock shapes, instanced, plus a dust haze
  const rockMat = new THREE.MeshStandardMaterial({ map: surface('rock', '#857a6b', 77), roughness: 1, metalness: 0 }), r = rng(11), q = new THREE.Object3D(), belt = new THREE.Group();
  for (let k = 0; k < 6; k++) {
    const N = 120, im = new THREE.InstancedMesh(rockGeo(31 + k * 7), rockMat, N);
    for (let i = 0; i < N; i++) { const a = r() * 6.283, d = 212 + (r() - .5) * 30 + (r() - .5) * 10; q.position.set(Math.cos(a) * d, 14 + (r() - .5) * 9, Math.sin(a) * d); q.rotation.set(r() * 6, r() * 6, r() * 6); const sc = .3 + r() ** 4 * 3.4; q.scale.setScalar(sc); q.updateMatrix(); im.setMatrixAt(i, q.matrix); }
    belt.add(im);
  }
  const DN = 2500, dp = new Float32Array(DN * 3); for (let i = 0; i < DN; i++) { const a = r() * 6.283, d = 212 + (r() - .5) * 44; dp.set([Math.cos(a) * d, 14 + (r() - .5) * 6, Math.sin(a) * d], i * 3); }
  const dg = new THREE.BufferGeometry(); dg.setAttribute('position', new THREE.BufferAttribute(dp, 3));
  belt.add(new THREE.Points(dg, new THREE.PointsMaterial({ color: 0x9b8f80, size: .5, map: dotTex(), transparent: true, opacity: .35, depthWrite: false })));
  scene.add(belt); deco.push(dt => belt.rotation.y += dt * .004);

  // station: a turned core with a gold-foil module, a habitat ring seated on four spokes, a truss with solar wings
  const st = new THREE.Group(), metal = new THREE.MeshStandardMaterial({ color: 0x8f98aa, metalness: .55, roughness: .38 }), dark = new THREE.MeshStandardMaterial({ color: 0x5a6274, metalness: .7, roughness: .5 }),
    foil = new THREE.MeshStandardMaterial({ color: 0xc9a25a, metalness: .9, roughness: .42 }), cells = new THREE.MeshStandardMaterial({ map: panelTex(), metalness: .35, roughness: .3 }),
    glass = new THREE.MeshStandardMaterial({ color: 0x223044, emissive: 0xffd9a0, emissiveIntensity: .9, roughness: .2 });
  const prof = [[0, -6], [1.2, -6], [1.6, -5.6], [1.6, -3.2], [2.4, -2.8], [2.4, 2.8], [1.6, 3.2], [1.6, 5.2], [1.0, 5.6], [1.0, 6.4], [0, 6.4]].map(([x, y]) => new THREE.Vector2(x, y));
  const core = new THREE.Mesh(new THREE.LatheGeometry(prof, 40), metal); st.add(core);
  const mod = new THREE.Mesh(new THREE.CylinderGeometry(2.42, 2.42, 4.2, 40, 1, true), foil); st.add(mod);
  const dock = new THREE.Mesh(new THREE.LatheGeometry([[0, 0], [.7, 0], [.8, .15], [.8, .9], [.55, 1.1], [0, 1.1]].map(([x, y]) => new THREE.Vector2(x, y)), 24), dark); dock.position.y = 6.4; st.add(dock);
  const ringR = 9.5, ring = new THREE.Mesh(new THREE.TorusGeometry(ringR, 1.05, 18, 96), metal); ring.rotation.x = Math.PI / 2; st.add(ring);
  const win = new THREE.InstancedMesh(new THREE.BoxGeometry(.5, .32, .12), glass, 48);
  for (let i = 0; i < 48; i++) { const a = i / 48 * 6.283; q.position.set(Math.cos(a) * (ringR + 1.02), 0, Math.sin(a) * (ringR + 1.02)); q.rotation.set(0, -a + Math.PI / 2, 0); q.scale.setScalar(1); q.updateMatrix(); win.setMatrixAt(i, q.matrix); }
  st.add(win);
  for (let k = 0; k < 4; k++) { const a = k * Math.PI / 2 + .4, len = ringR - 2.4 - .5, sp = new THREE.Mesh(new THREE.CylinderGeometry(.22, .3, len, 8), dark); sp.position.set(Math.cos(a) * (2.4 + len / 2), 0, Math.sin(a) * (2.4 + len / 2)); sp.rotation.set(0, -a, Math.PI / 2); st.add(sp);
    const collar = new THREE.Mesh(new THREE.CylinderGeometry(.45, .45, .5, 12), metal); collar.position.set(Math.cos(a) * 2.55, 0, Math.sin(a) * 2.55); collar.rotation.set(0, -a, Math.PI / 2); st.add(collar); }
  const truss = new THREE.Mesh(new THREE.BoxGeometry(.5, .5, 30), dark); truss.position.y = -4.4; st.add(truss);
  for (const z of [-1, 1]) for (const yo of [-1.4, 1.4]) { const w = new THREE.Group(); const frame = new THREE.Mesh(new THREE.BoxGeometry(12.4, .26, 3.6), dark); const pn = new THREE.Mesh(new THREE.BoxGeometry(12, .3, 3.2), cells); w.add(frame, pn); w.position.set(0, -4.4, z * 13 + yo * 2.2); w.rotation.x = .25 * z; st.add(w); }
  const rad = new THREE.Mesh(new THREE.BoxGeometry(.12, 3.5, 6), new THREE.MeshStandardMaterial({ color: 0xeef1f6, roughness: .9 })); rad.position.set(0, -7, 0); st.add(rad);
  const navR = glow('#ff4d5e', 3, .9), navG = glow('#4dff9e', 3, .9); navR.position.set(0, -4.4, -19.5); navG.position.set(0, -4.4, 19.5); st.add(navR, navG);
  const strobe = glow('#ffffff', 5, 1); strobe.position.y = 7.8; st.add(strobe);
  const keyL = new THREE.DirectionalLight(0xfff1dc, .15); keyL.position.set(-1, .6, .8); st.add(keyL); keyL.target = core;
  st.position.set(205, 38, -150); st.rotation.set(.35, .7, .15); st.scale.setScalar(.85); scene.add(st); decoAt.station = st.position;
  deco.push((dt, t) => { ring.rotation.z += dt * .06; win.rotation.y -= dt * .06; strobe.material.opacity = (t % 2.4) < .08 ? 1 : 0; navR.material.opacity = navG.material.opacity = .5 + .5 * Math.sin(t * 1.3); });

  // black hole: a disk that is brighter on its approaching side, turbulent, with a sharp inner edge, a photon ring and a lensed arc
  const bh = new THREE.Group(), R0 = 26;
  bh.add(new THREE.Mesh(new THREE.SphereGeometry(R0, 48, 32), new THREE.MeshBasicMaterial({ color: 0x000000 })));
  const noiseGL = 'float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}float fb(vec2 p){float a=0.,w=.5;for(int i=0;i<5;i++){a+=n(p)*w;p*=2.03;w*=.5;}return a;}';
  const diskU = { t: { value: 0 } };
  const disk = new THREE.Mesh(new THREE.RingGeometry(R0 * 1.25, R0 * 4, 200, 1), new THREE.ShaderMaterial({ side: THREE.DoubleSide, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: diskU,
    vertexShader: 'varying vec2 p;void main(){p=position.xy;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: noiseGL + 'uniform float t;varying vec2 p;void main(){float r=length(p)/' + R0.toFixed(1) + ';float a=atan(p.y,p.x);float k=clamp((r-1.25)/2.75,0.,1.);float sw=a+t*.25/(r*r)*3.;float tur=fb(vec2(sw*3.,r*2.5))*1.4;float edge=smoothstep(1.25,1.4,r);float i=edge*pow(1.-k,2.4)*(.45+tur*.8);float dop=.55+.75*max(0.,cos(a-.6));vec3 c=mix(vec3(1.,.96,.88),vec3(1.,.48,.22),pow(k,.7));gl_FragColor=vec4(pow(c*i*dop*1.6,vec3(2.2)),1.);}' }));
  disk.rotation.x = -1.18; disk.rotation.y = .16; bh.add(disk);
  // camera-facing quad: photon ring plus the lensed far side of the disk arching over the shadow
  const halo = new THREE.Mesh(new THREE.PlaneGeometry(R0 * 7, R0 * 7), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: diskU,
    vertexShader: 'varying vec2 p;void main(){p=position.xy/' + R0.toFixed(1) + ';gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: noiseGL + 'uniform float t;varying vec2 p;void main(){float r=length(p);float a=atan(p.y,p.x);float ring=exp(-pow((r-1.08)*22.,2.))*1.2;float arc=exp(-pow((r-1.32)*5.,2.))*smoothstep(-.1,.6,sin(a))*(.5+fb(vec2(a*4.+t*.1,r*3.)));float glowv=exp(-(r-1.)*1.6)*.12*step(1.,r);float i=(ring+arc*.7+glowv)*step(.98,r);vec3 c=mix(vec3(1.,.93,.82),vec3(1.,.6,.32),clamp(r-1.,0.,1.));gl_FragColor=vec4(pow(c*i,vec3(2.2)),1.);}' }));
  bh.add(halo);
  bh.position.set(-260, -30, -860); bh.traverse(o => { if (o.material) o.material.fog = false; }); scene.add(bh); decoAt.blackhole = bh.position;
  deco.push((dt, t) => { diskU.t.value = t; halo.quaternion.copy(cam.quaternion); });

  // comets: a bright nucleus with a straight blue ion tail and a curved dust tail, both pointing away from the sun
  for (const [k, c] of [[0, '#c9f6ff'], [1, '#ffe6c9']]) {
    const head = glow('#ffffff', 5, 1), coma = glow(c, 16, .45), TN = 90;
    const ion = new Float32Array(TN * 3), dust = new Float32Array(TN * 3), r2 = rng(5 + k);
    const mk = (arr, color, size, op) => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(arr, 3)); const m = new THREE.Points(g, new THREE.PointsMaterial({ color, size, transparent: true, opacity: op, blending: THREE.AdditiveBlending, depthWrite: false, map: haloTex() })); scene.add(m); return g; };
    const gi = mk(ion, 0x8fd8ff, 3, .55), gd = mk(dust, 0xffe2b8, 4, .4); scene.add(head, coma);
    const jit = Array.from({ length: TN }, () => [r2() - .5, r2() - .5, r2() - .5]);
    const path = t => { const a = t * .05 + k * 3; return V(Math.cos(a) * (330 + k * 60), 90 + Math.sin(a * 2) * 40 - k * 120, Math.sin(a) * (230 + k * 40) - 120); };
    deco.push((dt, t) => { const p = path(t), anti = p.clone().normalize(), vel = path(t + .5).sub(p).normalize(); head.position.copy(p); coma.position.copy(p);
      for (let i = 0; i < TN; i++) { const f = i / TN, j = jit[i];
        ion.set([p.x + anti.x * f * 70 + j[0] * 2, p.y + anti.y * f * 70 + j[1] * 2, p.z + anti.z * f * 70 + j[2] * 2], i * 3);
        const cu = anti.clone().multiplyScalar(f * 50).addScaledVector(vel, -f * f * 30); dust.set([p.x + cu.x + j[0] * f * 9, p.y + cu.y + j[1] * f * 9, p.z + cu.z + j[2] * f * 9], i * 3); }
      gi.attributes.position.needsUpdate = gd.attributes.position.needsUpdate = true; });
  }
}
function setPieces() {
  deco.length = 0;
  // asteroid belt beyond the outer ring
  const N = 700, rock = new THREE.DodecahedronGeometry(1, 0), belt = new THREE.InstancedMesh(rock, new THREE.MeshStandardMaterial({ map: surface('rock', '#8b8172', 77), roughness: 1, flatShading: true }), N);
  const q = new THREE.Object3D(), r = rng(11);
  for (let i = 0; i < N; i++) { const a = r() * 6.283, d = 212 + (r() - .5) * 26 + (r() - .5) * 10; q.position.set(Math.cos(a) * d, 14 + (r() - .5) * 8, Math.sin(a) * d); q.rotation.set(r() * 6, r() * 6, r() * 6); const sc = .25 + r() ** 3 * 2.2; q.scale.set(sc, sc * (.6 + r() * .6), sc); q.updateMatrix(); belt.setMatrixAt(i, q.matrix); }
  const bg = new THREE.Group(); bg.add(belt); scene.add(bg); deco.push(dt => bg.rotation.y += dt * .004);
  // space station, high above the field
  const st = new THREE.Group(), metal = new THREE.MeshStandardMaterial({ color: 0x8d97ad, metalness: .6, roughness: .35 }), panel = new THREE.MeshStandardMaterial({ color: 0x1d3f8f, metalness: .3, roughness: .4, emissive: 0x0a1840, emissiveIntensity: .6 });
  st.add(new THREE.Mesh(new THREE.TorusGeometry(9, .9, 12, 64), metal));
  const hubM = new THREE.Mesh(new THREE.CylinderGeometry(1.6, 1.6, 8, 16), metal); hubM.rotation.x = Math.PI / 2; st.add(hubM);
  for (let k = 0; k < 4; k++) { const sp = new THREE.Mesh(new THREE.CylinderGeometry(.25, .25, 9, 6), metal); sp.rotation.z = k * Math.PI / 2; sp.position.set(Math.cos(k * Math.PI / 2 + Math.PI / 2) * 4.5, Math.sin(k * Math.PI / 2 + Math.PI / 2) * 4.5, 0); st.add(sp); }
  for (const z of [-7, 7]) { const pn = new THREE.Mesh(new THREE.BoxGeometry(14, .2, 4), panel); pn.position.z = z; pn.rotation.x = Math.PI / 2; st.add(pn); const arm = new THREE.Mesh(new THREE.CylinderGeometry(.2, .2, 4, 6), metal); arm.rotation.x = Math.PI / 2; arm.position.z = z / 1.6; st.add(arm); }
  const beacon = glow('#ff5a6e', 4, .9); beacon.position.set(0, 9.6, 0); st.add(beacon);
  st.position.set(205, 38, -150); st.rotation.set(.5, .6, .2); scene.add(st); decoAt.station = st.position;
  deco.push((dt, t) => { st.rotation.z += dt * .05; beacon.material.opacity = (Math.sin(t * 2.2) > .6) ? .95 : .1; });
  // black hole far behind the field
  const bh = new THREE.Group();
  bh.add(new THREE.Mesh(new THREE.SphereGeometry(26, 48, 32), new THREE.MeshBasicMaterial({ color: 0x000000, fog: false })));
  const disk = new THREE.Mesh(new THREE.RingGeometry(30, 92, 160, 1), new THREE.ShaderMaterial({ side: THREE.DoubleSide, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { t: { value: 0 } },
    vertexShader: 'varying vec2 p;void main(){p=position.xy;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: 'uniform float t;varying vec2 p;void main(){float r=length(p);float a=atan(p.y,p.x);float k=clamp((r-30.)/62.,0.,1.);float s=.55+.45*sin(a*7.+t*.4-r*.15)*sin(a*3.-t*.2+r*.05);float i=pow(1.-k,2.2)*s;vec3 c=mix(vec3(1.,.95,.85),vec3(1.,.42,.25),k);gl_FragColor=vec4(pow(c*i*1.5,vec3(2.2)),1.);}' }));
  disk.rotation.x = -1.12; disk.rotation.y = .18; bh.add(disk);
  const halo = glow('#ffb38a', 150, .35); halo.material.fog = false; bh.add(halo);
  const lens = new THREE.Mesh(new THREE.TorusGeometry(27.5, .7, 8, 96), new THREE.MeshBasicMaterial({ color: 0xffe2c4, transparent: true, opacity: .8, fog: false })); bh.add(lens);
  bh.position.set(-260, -30, -860); bh.traverse(o => { if (o.material) o.material.fog = false; }); scene.add(bh); decoAt.blackhole = bh.position;
  deco.push((dt, t) => { disk.material.uniforms.t.value = t; lens.lookAt(cam.position); });
  // comets on long slow paths
  for (const [k, c] of [[0, '#a9f3ff'], [1, '#ffd2f0']]) {
    const head = glow(c, 7, 1), tl = 40, pos = new Float32Array(tl * 3), col = new Float32Array(tl * 3), cc = new THREE.Color(c);
    for (let i = 0; i < tl; i++) { const f = 1 - i / tl; col.set([cc.r * f, cc.g * f, cc.b * f], i * 3); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    const line = new THREE.Line(g, new THREE.LineBasicMaterial({ vertexColors: true, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }));
    scene.add(head, line); const trail = [];
    const path = t => { const a = t * .05 + k * 3; return V(Math.cos(a) * (330 + k * 60), 90 + Math.sin(a * 2) * 40 - k * 120, Math.sin(a) * (230 + k * 40) - 120); };
    deco.push((dt, t) => { const p = path(t); head.position.copy(p); trail.unshift(p); if (trail.length > tl) trail.pop(); trail.forEach((q, i) => pos.set([q.x, q.y, q.z], i * 3)); for (let i = trail.length; i < tl; i++) pos.set([p.x, p.y, p.z], i * 3); g.attributes.position.needsUpdate = true; });
  }
}
function addHub(h, p, mesh, r) {
  h.pos = p; h.mesh = mesh; h.r = r;
  const hit = new THREE.Mesh(new THREE.SphereGeometry(r * 1.4, 10, 8), new THREE.MeshBasicMaterial({ visible: false }));
  hit.position.copy(p); hit.userData = { hub: h.id }; scene.add(hit); pick.push(hit);
  h.lb = label(h.name, 'hub', h.kind === 'phase' ? `Phase ${h.i + 1}` : h.kind === 'core' ? 'the sun' : 'outer ring'); h.lb.dataset.hub = h.id;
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
  return hs.find(x => x.object.userData.file || x.object.userData.skill) || hs[0];
}
function hover(e) {
  const h = hit(e), u = h?.object.userData, tip = $('tip');
  R.domElement.style.cursor = u ? 'pointer' : '';
  if (!u) { tip.style.display = 'none'; return; }
  let t = '';
  if (u.skill) t = `<b>/${esc(u.skill)}</b><br>${esc(short(D.skills[u.skill].description))}`;
  else if (u.lane) t = `<b>Lane ${esc(u.lane)}</b><br>${esc(D.lanes.find(l => l.name === u.lane).ends)}`;
  else if (u.hub) { const hb = hubs.find(x => x.id === u.hub); t = `<b>${esc(hb.name)}</b><br>${esc(hb.blurb)}`; }
  else if (u.file) t = `<b>${esc(rel(u.file))}</b>`;
  tip.innerHTML = t; tip.style.display = 'block';
  tip.style.left = Math.min(e.clientX + 14, innerWidth - 330) + 'px'; tip.style.top = (e.clientY + 14) + 'px';
}
function click(e) {
  const u = hit(e)?.object.userData; if (!u) return;
  if (u.file) openFile(u.file); else if (u.skill) go('skill:' + u.skill); else if (u.hub) go('hub:' + u.hub); else if (u.lane) go('lane:' + u.lane);
}
function flyTo(target, dist, dur = 2200, from) {
  if (!cam) return;
  const dir = from ? target.clone().sub(from).setY(0).normalize().add(V(0, .7, 0)) : cam.position.clone().sub(ctl.target).normalize();
  if (dir.y < .25) dir.y = .35; dir.normalize();
  const to = target.clone().add(dir.multiplyScalar(dist));
  if (RM) { cam.position.copy(to); ctl.target.copy(target); return; }
  fly = { p0: cam.position.clone(), t0: ctl.target.clone(), p1: to, t1: target.clone(), s: performance.now(), d: dur };
}
/* the whole-map view: centred on the phases, and far enough out that no phase sits under a side panel */
function flyHome(dur = 2200) {
  if (!cam) return;
  const ps = hubs.filter(h => h.kind === 'phase').map(h => h.pos), c = new THREE.Box3().setFromPoints(ps.concat(V(0, 0, 0))).getCenter(V(0, 0, 0));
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
    const mesh = new THREE.Mesh(new THREE.OctahedronGeometry(f.endsWith('SKILL.md') ? .6 : .35), new THREE.MeshBasicMaterial({ color: f.endsWith('.md') ? 0x5ef2d6 : 0xffd88a, wireframe: true }));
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
    const on = !L || L === n; o.mat.uniforms.o.value = on ? (L ? .95 : .6) : .035; o.mat.uniforms.w.value = L && on ? 1.7 : 1;
    o.ships.forEach(s => s.s.visible = on);
  }
  const laneSet = L ? new Set([laneStart(D.lanes.find(l => l.name === L)), ...D.lanes.find(l => l.name === L).chain]) : null;
  const maxW = Math.max(...Object.values(D.skills).map(k => k.folderWords));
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
  edges.material.opacity = state.simp ? .045 : foc ? .05 : .03;
  setMoons(foc?.t === 'skill' ? foc.s : null);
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
/* When two labels collide, the less important one hides (orbit numbers never hide each other). A hidden label needs a little extra room to
   come back, so labels don't flicker while the camera drifts. */
let shown = [];
function labelRank(el) {
  const f = state.focus, d = el.dataset;
  if (f && (f.t === 'skill' ? d.skill === f.s : d.hub === f.h.id)) return 1000;
  if (d.hub) return { phase: 900, core: 800, ring: 700 }[hubs.find(h => h.id === d.hub).kind];
  if (el.classList.contains('orb')) return 600;
  if (d.file) return d.file.endsWith('SKILL.md') ? 500 : 400;
  return (el.classList.contains('dim') ? 0 : 200) + (lanesThrough[d.skill] || []).length;
}
function declutter() {
  const kept = [];
  for (const a of shown) a.r = labelRank(a.el);
  shown.sort((a, b) => b.r - a.r);
  for (const a of shown) {
    const m = a.el._hid ? 6 : 0, hit = kept.some(b => !(a.r === 600 && b.r === 600) && Math.abs(a.x - b.x) < a.w + b.w + m && Math.abs(a.y - b.y) < a.h + b.h + m);
    if (!hit) kept.push(a);
    if (hit !== !!a.el._hid) { a.el._hid = hit; a.el.style.visibility = hit ? 'hidden' : ''; }
  }
  shown = [];
}
document.fonts?.ready.then(() => document.querySelectorAll('.lb').forEach(el => { el._w = 0; }));
function frame() {
  requestAnimationFrame(frame);
  const now = performance.now(), dt = Math.min(.05, (now - last) / 1000); last = now;
  if (fly) {
    const t = Math.min(1, (now - fly.s) / fly.d), e = ease(t);
    cam.position.lerpVectors(fly.p0, fly.p1, e); ctl.target.lerpVectors(fly.t0, fly.t1, e);
    if (t >= 1) fly = null;
  }
  idle += dt;
  ctl.autoRotate = !RM && !fly && idle > 15 && !state.focus && !$('term').classList.contains('on'); ctl.autoRotateSpeed = .12;
  ctl.update();
  if (!RM) for (const m of spin) m.rotation.y += dt * .02;
  { const tt = RM ? 0 : now / 1000; for (const f of deco) f(RM ? 0 : dt, tt); }
  if (!RM) for (const s of ships) { s.t = (s.t + dt * .03) % 1; s.s.position.copy(s.curve.getPointAt(s.t)); }
  else for (const s of ships) s.s.position.copy(s.curve.getPointAt(s.t));
  for (const m of moons) { if (!RM) { m.a += dt * .08; m.pos.set(m.c.x + Math.cos(m.a) * m.ring, m.pos.y, m.c.z + Math.sin(m.a) * m.ring); m.mesh.position.copy(m.pos); m.hit.position.copy(m.pos); m.mesh.rotation.y += dt * .4; } place(m.lb, m.pos, true); }
  const foc = state.focus, fh = foc ? (foc.t === 'hub' ? foc.h : hubOf[foc.s]) : null;
  for (const [lb, p] of orbitLabels) place(lb, p, true);
  for (const h of hubs) place(h.lb, h.pos.clone().add(V(0, h.r + 2, 0)), true);
  for (const [s, n] of Object.entries(nodes)) {
    const d = cam.position.distanceTo(n.pos), gs = Math.min(n.size, d * .3); n.g.scale.set(gs, gs, 1); // a halo never fills the view when you fly in
    place(n.lb, tip.copy(n.pos).addScaledVector(cam.up, n.r + .5), d < 95 || n.hub === fh || (state.lane && !n.lb.classList.contains('dim')) || (foc?.t === 'skill' && foc.s === s));
  }
  declutter();
  if (stars) stars.position.copy(cam.position);
  if (scene && film) { film.scenePass.scene = scene; film.render(); } else if (scene) R.render(scene, cam);
}

/* ---------- navigation ---------- */
const hist = [];
function here() { const f = state.focus; return f ? (f.t === 'hub' ? 'hub:' + f.h.id : 'skill:' + f.s) : state.lane ? 'lane:' + state.lane : state.view ? 'view:' + state.view : 'home'; }
function back() { const a = hist.pop(); if (a) go(a, true); }
function go(a, fromBack) {
  if (!fromBack && a !== here()) { hist.push(here()); if (hist.length > 50) hist.shift(); }
  const [t, v] = a.split(':');
  idle = 0;
  if (state.tour) { leaveTour(); state.lane = null; }
  if (t !== 'view') { state.view = null; state.store = null; }
  if (t === 'view') { state.focus = null; state.lane = null; state.view = v; }
  else if (t === 'home') { state.focus = null; state.lane = null; flyHome(); }
  else if (t === 'hub') { const h = hubs.find(x => x.id === v); state.focus = { t: 'hub', h }; if (h.pos) flyTo(h.pos, h.kind === 'core' ? 60 : 48); }
  else if (t === 'skill') { state.focus = { t: 'skill', s: v }; if (nodes[v]) flyTo(nodes[v].pos, 24, 1300, nodes[v].hub.pos); }
  else if (t === 'lane') { state.lane = state.lane === v && !state.focus ? null : v; state.focus = null; if (state.lane && laneObjs[v]) flyTo(laneObjs[v].curve.getPointAt(.5), 150); }
  render(); paint();
}
document.addEventListener('click', e => {
  if (e.target.closest('[data-back]')) { back(); return; }
  const dc = e.target.closest('[data-deco]');
  if (dc) { state.deco = dc.dataset.deco; try { localStorage.setItem('jmap-deco', state.deco); } catch (x) {} if (R) { build3D(); paint(); } decoBar(); return; }
  const vi = e.target.closest('[data-visit]');
  if (vi && cam) { const w = vi.dataset.visit; idle = 0; if (w === 'belt') flyTo(V(150, 14, 150), 40); else flyTo(decoAt[w].clone(), w === 'station' ? 45 : 380); return; }
  const so = e.target.closest('[data-store]');
  if (so) { go('view:stores'); state.store = so.dataset.store; render(); return; }
  const b = e.target.closest('[data-skill],[data-hub],[data-lane],[data-file],[data-crumb]'); if (!b || b.closest('#scene')) return;
  const d = b.dataset;
  if (d.file) openFile(d.file);
  else if (d.crumb) go(d.crumb);
  else if (d.lane) go('lane:' + d.lane);
  else if (d.skill) { if (b.closest('#term')) $('term').classList.remove('on'); go('skill:' + d.skill); }
  else if (d.hub) go('hub:' + d.hub);
});
addEventListener('keydown', e => {
  if (e.key !== 'Escape') return;
  if ($('term').classList.contains('on')) return $('term').classList.remove('on');
  if (state.tour) return endTour();
  if (hist.length) back(); else if (state.focus || state.lane || state.view) go('home');
});
$('simp').onclick = () => { leaveTour(); state.simp = !state.simp; $('simp').setAttribute('aria-pressed', state.simp); if (state.simp) { state.focus = null; state.lane = null; flyHome(); } render(); paint(); };
$('view').onclick = () => { const on = !document.body.classList.contains('list'); document.body.classList.toggle('list', on); $('view').setAttribute('aria-pressed', on); $('view').textContent = on ? '3D' : 'List'; if (on) listView(); };

/* ---------- tour ---------- */
function tourStops() {
  const l = D.lanes.find(x => x.name === 'improve');
  if (!l) return [];
  return [{ s: 'go', say: 'You give /go a goal in plain words. It matches the cues "add, change, support" and picks the improve lane.' }]
    .concat(l.chain.map((s, i) => ({ s, say: stepText(l.steps[i + (l.steps.length - l.chain.length)]) }))).filter(x => D.skills[x.s]);
}
function startTour() {
  state.tour = { stops: tourStops(), i: 0 }; state.lane = 'improve'; state.focus = null; paint(); tourStep();
}
function tourStep() {
  const T = state.tour, st = T.stops[T.i], c = laneColor.improve;
  if (nodes[st.s]) flyTo(nodes[st.s].pos, 30, 2600, nodes[st.s].hub.pos);
  P.innerHTML = `<p class="kicker" style="color:${c}">Tour · improve lane · stop ${T.i + 1} of ${T.stops.length}</p><h2>/${esc(st.s)}</h2><p>${esc(st.say)}</p>
  <ol class="steps" style="--c:${c}">${T.stops.map((x, i) => `<li class="${i === T.i ? 'on' : ''}"><em>${i + 1}</em><div><button data-tour="${i}">/${esc(x.s)}</button></div></li>`).join('')}</ol>
  <p style="color:var(--dim)">${esc(short(D.skills[st.s].description))}</p>
  <div class="chips" style="margin-top:14px"><button class="act" id="tprev" ${T.i ? '' : 'disabled'}>Back</button><button class="act" id="tnext">${T.i < T.stops.length - 1 ? 'Next stop' : 'Finish'}</button><button class="act" data-file="${SK}${esc(st.s)}/SKILL.md">Open SKILL.md</button></div>`;
  $('tprev').onclick = () => { T.i--; tourStep(); };
  $('tnext').onclick = () => { if (T.i < T.stops.length - 1) { T.i++; tourStep(); } else endTour(); };
  P.querySelectorAll('[data-tour]').forEach(b => b.onclick = () => { T.i = +b.dataset.tour; tourStep(); });
  crumbs();
}
function leaveTour() { state.tour = null; $('tour').setAttribute('aria-pressed', 'false'); }
function endTour() { leaveTour(); render(); paint(); }
$('tour').onclick = () => { if (state.tour) return endTour(); $('tour').setAttribute('aria-pressed', 'true'); if (document.body.classList.contains('list')) $('view').click(); startTour(); };

/* ---------- boot ---------- */
// the panel and the dock start below the header, however many rows it wraps to
new ResizeObserver(([e]) => document.documentElement.style.setProperty('--head', Math.max(64, e.target.offsetHeight) + 'px')).observe(document.querySelector('header'));
(async () => {
  try { D = await (await fetch('map-data.json')).json(); }
  catch (e) { $('load').textContent = 'Could not load the map data: ' + e.message; return; }
  model(); render();
  if (!tourStops().length) $('tour').style.display = 'none';
  let gl = false;
  try { gl = !!document.createElement('canvas').getContext('webgl2') && typeof THREE !== 'undefined'; } catch (e) {}
  if (gl) { try { build3D(); paint(); flyHome(1200); } catch (e) { console.error(e); gl = false; } }
  $('load').remove();
  if (!gl || innerWidth < 600) { $('view').click(); if (!gl) $('view').disabled = true; }
})();
