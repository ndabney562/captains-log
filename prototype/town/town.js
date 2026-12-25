// PROTOTYPE, throwaway. Question: is an open town with many reasons to need a bathroom fun? See README.md.
import * as T from './three.module.min.js';
const $ = i => document.getElementById(i), R = Math.random, rnd = (a, b) => a + R() * (b - a), pick = a => a[R() * a.length | 0];
const clamp = (v, a, b) => Math.max(a, Math.min(b, v)), mix = a => a.map(v => [R(), v]).sort((x, y) => x[0] - y[0]).map(v => v[1]);
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const calm = matchMedia('(prefers-reduced-motion:reduce)').matches;

/* ---------- sound: all made here ---------- */
let ac;
const wake = () => { try { ac ??= new (window.AudioContext || window.webkitAudioContext)(); ac.resume(); } catch { } };
function tone(f, d, type = 'square', v = .08, to = f, at = 0) {
  if (!ac) return; const o = ac.createOscillator(), g = ac.createGain(), t = ac.currentTime + at;
  o.type = type; o.frequency.setValueAtTime(f, t); o.frequency.exponentialRampToValueAtTime(Math.max(20, to), t + d);
  g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(.001, t + d); o.connect(g).connect(ac.destination); o.start(t); o.stop(t + d);
}
const sfx = {
  cash: () => { tone(880, .08); tone(1320, .18, 'square', .07, 1320, .08); }, knock: () => [0, .16, .32].forEach(a => tone(130, .09, 'triangle', .5, 60, a)),
  toot: (n = 1) => { for (let i = 0; i < 4 * n; i++) tone(rnd(70, 130), rnd(.05, .12), 'sawtooth', .16, rnd(50, 90), i * .07); },
  groan: () => tone(95, .7, 'sawtooth', .07, 48), hey: () => { tone(420, .12, 'square', .1, 620); tone(620, .25, 'square', .1, 300, .12); },
  step: () => tone(rnd(90, 120), .04, 'triangle', .06, 60), flush: () => { for (let i = 0; i < 14; i++) tone(rnd(200, 700), .12, 'sawtooth', .02, 120, i * .06); }, grab: () => tone(500, .15, 'square', .08, 1200),
};

/* ---------- scene ---------- */
const rd = new T.WebGLRenderer({ canvas: $('c'), antialias: true, powerPreference: 'high-performance' });
rd.shadowMap.enabled = true; rd.shadowMap.type = T.PCFSoftShadowMap;
const sc = new T.Scene(), cam = new T.PerspectiveCamera(60, 1, .1, 260), DAY = new T.Color('#8fc7e8'), DUSK = new T.Color('#f0a05c');
sc.background = DAY.clone(); sc.fog = new T.Fog(DAY.clone(), 70, 170);
const hemi = new T.HemisphereLight('#dff0ff', '#7a8a5a', 1.5), sun = new T.DirectionalLight('#fff1d6', 2.4); sc.add(hemi, sun, sun.target);
sun.castShadow = true; sun.shadow.mapSize.set(1024, 1024); Object.assign(sun.shadow.camera, { left: -34, right: 34, top: 34, bottom: -34, near: 1, far: 140 }); sun.shadow.bias = -.0008; sun.shadow.normalBias = .04;
const mats = {}, mat = c => mats[c] ??= new T.MeshLambertMaterial({ color: c });
const boxG = new T.BoxGeometry(1, 1, 1), cylG = new T.CylinderGeometry(1, 1, 1, 14), sphG = new T.SphereGeometry(1, 14, 10), coneG = new T.ConeGeometry(1, 1, 8);
function put(g, c, x, y, z, sx, sy, sz, to = sc, sh = true) { const m = new T.Mesh(g, mat(c)); m.position.set(x, y, z); m.scale.set(sx, sy, sz); m.castShadow = sh; m.receiveShadow = true; to.add(m); return m; }
const box = (c, x, y, z, sx, sy, sz, to, sh) => put(boxG, c, x, y, z, sx, sy, sz, to, sh);
const walls = []; const wall = (x, z, w, d, h) => walls.push({ x0: x - w / 2, x1: x + w / 2, z0: z - d / 2, z1: z + d / 2, h });
function sign(text, bg, fg, w, h, x, y, z, ry = 0) {
  const c = document.createElement('canvas'); c.width = 512; c.height = 512 * h / w | 0; const k = c.getContext('2d'); k.fillStyle = bg; k.fillRect(0, 0, 512, c.height); k.fillStyle = fg; k.textAlign = 'center'; k.textBaseline = 'middle';
  let s = c.height * .62; do { k.font = `${s}px Anton, Impact, sans-serif`; s *= .92; } while (k.measureText(text).width > 470); k.fillText(text, 256, c.height * .53);
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; const m = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ map: t })); m.position.set(x, y, z); m.rotation.y = ry; sc.add(m);
}
const W = 62, D = 46;
function world() {
  box('#7fae55', 0, -.55, 0, 260, 1, 260, sc, false);
  box('#4a4f57', 0, -.04, 0, W * 2, .1, 9, sc, false); for (const x of [-17, 17]) box('#4a4f57', x, -.03, 0, 9, .1, D * 2, sc, false);
  for (let x = -58; x < 60; x += 6) if (Math.abs(Math.abs(x) - 17) > 6) box('#f3e3a0', x, .02, 0, 2.4, .02, .22, sc, false);
  for (const s of [-1, 1]) for (const [x, w] of [[-41.7, 40.6], [0, 25], [41.7, 40.6]]) box('#cfc8b8', x, .03, s * 6, w, .12, 3, sc, false);
  const bld = (n, x, z, w, d, h, c, roof, sb, sf) => {
    box(c, x, h / 2, z, w, h, d); box(roof, x, h + .2, z, w + .8, .5, d + .8); wall(x, z, w, d, h); const f = z < 0 ? 1 : -1, fz = z + f * d / 2;
    box('#3b2a20', x, 1.25, fz + f * .05, 1.8, 2.5, .12); for (const k of [-1, 1]) box('#bfe3f2', x + k * w * .3, 2, fz + f * .05, w * .24, 1.6, .12);
    box('#cfc8b8', x, .02, (fz + f * 7.5) / 2 + (f * 0), 5, .1, Math.abs(fz - f * 7.5), sc, false); sign(n, sb, sf, w * .72, 1.5, x, h - .9, fz + f * .12, f > 0 ? 0 : Math.PI);
  };
  bld("FLO'S DINER", -36, -21, 18, 12, 5.4, '#e9584a', '#f4efe6', '#fff6df', '#c2281d');
  bld('GAS & GULP', 0, -23, 15, 9, 4.6, '#f5f1e4', '#2a8f6a', '#2a8f6a', '#ffffff');
  bld('OPEN HOUSE', 37, -21, 14, 11, 5.6, '#f3cf73', '#8a4b38', '#ffffff', '#1d2430');
  bld('ST. AGNES', -37, 22, 13, 15, 7.5, '#f7f4ec', '#59616e', '#59616e', '#ffffff');
  bld('WING BARN', 38, 21, 17, 12, 5.4, '#a8432b', '#33261f', '#ffc22e', '#1d2430');
  put(coneG, '#59616e', -37, 12.4, 19, 2.6, 9, 2.6); box('#ffffff', -37, 17.6, 19, .2, 1.8, .2); box('#ffffff', -37, 17.9, 19, 1, .2, .2);
  // gas pumps and canopy
  box('#2a8f6a', 0, 6.4, -11.5, 12, .5, 5); for (const x of [-5, 5]) { box('#e8e2d2', x, 3.1, -11.5, .4, 6.2, .4); box('#e2382f', x * .55, .9, -11.5, .9, 1.8, .7); wall(x * .55, -11.5, .9, .7, 1.8); }
  // park
  box('#93c365', 0, .0, 27, 25, .12, 34, sc, false); put(cylG, '#5fa9cf', -3, .08, 35, 5, .08, 4, sc, false);
  for (const [x, z] of [[-10, 14], [10, 15], [-11, 24], [11, 38], [-9, 41], [3, 42], [11, 25]]) tree(x, z);
  for (const [x, z] of [[-55, -12], [-52, 12], [-50, 33], [-24, 34], [25, -34], [52, -33], [55, 12], [52, 36], [24, 36], [-24, -33], [-54, -36], [10, -36], [-9, -35], [54, -10]]) tree(x, z);
  box('#2f77b8', 8, 1.35, 31, 1.9, 2.7, 1.9); box('#e8eef4', 8, 2.8, 31, 2.1, .25, 2.1); box('#24598a', 7.02, 1.2, 31, .06, 2.2, 1.2); wall(8, 31, 1.9, 1.9, 2.8);
  for (let i = 0; i < 7; i++) put(sphG, i % 2 ? '#4d7d35' : '#5b9040', -9 + Math.cos(i) * 1.7, .8, 32 + Math.sin(i * 1.7) * 1.6, 1.3, 1.1, 1.3);
  box('#8a5f3a', -3, .55, 19, 2.6, .14, .8); box('#8a5f3a', -3, 1, 19.4, 2.6, .6, .1); // bench
  box('#fff', -28, .9, -11, 2, .1, 1.3); box('#888', -28, .45, -11, .2, .9, .2); box('#fff', 29, .9, 12, 2.2, .1, 1); box('#6b4a30', 29, .45, 12, 2, .9, .8);
  box('#7a5a3c', -28.5, .8, 12.5, 1.6, 1.6, .5); box('#d9d9d9', 28.5, 1, -12, .1, 2, .1); box('#e2382f', 28.5, 1.8, -12, 1.4, .8, .1);
  for (const [x, z, c, r] of [[-20.2, -16, '#3a6fb0', 0], [13.8, -30, '#d9d3c4', 0], [20.2, 26, '#c23a2e', 0], [46, 12, '#4b8f5b', 1.57], [-46, -11.5, '#e0a42e', 1.57]]) car(x, z, c, r);
}
function tree(x, z) { const s = rnd(.8, 1.25); put(cylG, '#6d4c31', x, 1.2 * s, z, .3, 2.4 * s, .3); put(sphG, '#4f8a3a', x, 3.7 * s, z, 2 * s, 2.1 * s, 2 * s); put(sphG, '#5d9a45', x + .8, 4.6 * s, z + .4, 1.3 * s, 1.3 * s, 1.3 * s); wall(x, z, .7, .7, 6); }
function car(x, z, c, r) { const g = new T.Group(); box(c, 0, .7, 0, 1.9, .7, 4.2, g); box('#24303c', 0, 1.3, -.2, 1.6, .6, 2.1, g); for (const a of [-1, 1]) for (const b of [-1.3, 1.3]) { const w = put(cylG, '#1c1c1c', a * .95, .38, b, .38, .25, .38, g); w.rotation.z = Math.PI / 2; } g.position.set(x, 0, z); g.rotation.y = r; sc.add(g); r ? wall(x, z, 4.3, 2, 1.7) : wall(x, z, 2, 4.3, 1.7); }

/* ---------- people: hips, knees, elbows; step length tied to distance walked ---------- */
const SKIN = ['#f0c39c', '#c98d61', '#8d5a3a', '#e2a97e', '#5f3c28'], HAIR = ['#2a1d15', '#6b4426', '#c79a4b', '#8d8d8d', '#a34a28'];
function person(o = {}) {
  const g = new T.Group(), skin = o.skin ?? pick(SKIN), top = o.top ?? pick(['#3a6fb0', '#c2553f', '#5b8f5a', '#e0b23f', '#7d5a94', '#dddddd']), leg = o.leg ?? pick(['#33405a', '#6b5a48', '#2b2b30']), f = o.fat ?? rnd(.9, 1.2);
  const body = new T.Group(); body.position.y = .92; g.add(body);
  put(new T.CapsuleGeometry(.24, .38, 4, 12), top, 0, .3, 0, f, 1, f * .8, body); put(sphG, skin, 0, .83, 0, .17, .2, .18, body); put(sphG, o.hair ?? pick(HAIR), 0, .9, .035, .185, .17, .18, body); if (o.hat) { put(cylG, o.hat, 0, 1.02, 0, .2, .12, .2, body); put(cylG, o.hat, 0, .97, -.12, .17, .03, .17, body); }
  if (o.apron) box('#ffffff', 0, .2, -.23 * f, .36, .55, .04, body);
  const limb = (x, y, l, r, c1, c2) => { const a = new T.Group(); a.position.set(x, y, 0); body.add(a); put(cylG, c1, 0, -l / 2, 0, r, l, r, a); const b = new T.Group(); b.position.y = -l; a.add(b); put(cylG, c2, 0, -l / 2, 0, r * .85, l, r * .85, b); return [a, b]; };
  const L = [-1, 1].map(s => { const l = limb(s * .12, 0, .44, .095, leg, leg); box('#26201c', 0, -.45, -.06, .13, .09, .28, l[1]); return l; }), A = [-1, 1].map(s => limb(s * .29 * f, .52, .28, .06, top, skin));
  sc.add(g); return { g, body, L, A, ph: R() * 6, amp: 0, r: 0 };
}
function pose(p, dist, dt, squirm = 0, run = 0) {
  const sp = dist / Math.max(dt, .001), want = clamp(sp / 5, 0, 1); p.amp += (want - p.amp) * Math.min(1, dt * 10); p.ph += dist * (run ? 2.3 : 3.1); const t = performance.now() / 1000;
  for (const i of [0, 1]) { const s = Math.sin(p.ph + i * Math.PI), a = .25 + .55 * p.amp; const m = Math.min(1, p.amp * 3); p.L[i][0].rotation.x = s * a * m; p.L[i][0].rotation.z = squirm * (i ? -.22 : .22) * (1 - m * .4); p.L[i][1].rotation.x = -Math.max(0, Math.cos(p.ph + i * Math.PI)) * (.5 + p.amp * .7) * m - squirm * .25; p.A[i][0].rotation.x = -s * a * .9 * m * (1 - squirm) + squirm * .5; p.A[i][0].rotation.z = squirm * (i ? -.35 : .35); p.A[i][1].rotation.x = (.15 + p.amp * .9) * m + squirm * 1.1; }
  p.body.position.y = .92 - Math.abs(Math.sin(p.ph)) * .04 * p.amp - squirm * .07 + (calm ? 0 : Math.sin(t * 13) * .012 * squirm); p.body.rotation.x = -.05 * p.amp - run * .12 - squirm * .22; p.body.rotation.y = Math.sin(p.ph) * .08 * p.amp;
}

/* ---------- town facts ---------- */
const PL = {
  diner: { n: "Flo's Diner", who: 'Flo', at: [-36, -13.6], own: [-32.5, -12.4], loot: ['diner napkins', -28, -11], look: { top: '#f4a7b9', apron: 1, hair: '#c94f2a' } },
  gas: { n: 'Gas & Gulp', who: 'Dale', at: [0, -17.4], own: [3.4, -16.6], loot: ['a receipt roll', -2.75, -12.6], look: { top: '#2a8f6a', hat: '#e2382f' } },
  house: { n: 'Open House', who: 'Brenda', at: [37, -14.4], own: [33.4, -13], loot: ['glossy house flyers', 28.5, -11], look: { top: '#20242e', hair: '#e0c070' } },
  church: { n: 'St. Agnes', who: 'Pastor Gene', at: [-37, 13.4], own: [-33.4, 12.2], loot: ['wedding programs', -28.5, 11.6], look: { top: '#1a1a1e', leg: '#1a1a1e', hair: '#dddddd' } },
  wings: { n: 'Wing Barn', who: 'Tiny', at: [38, 14], own: [33.6, 12.6], loot: ['wet wipes', 29, 12], look: { top: '#ffc22e', fat: 1.55 } },
  park: { n: 'the park', who: 'Coach Pam', at: [2, 21], own: [3.6, 22], loot: ["somebody's newspaper", -3, 19], look: { top: '#7b4fb0', hat: '#ffffff' } },
};
const WC = { diner: ['Diner bathroom', -36, -13.6, 100], gas: ['Gas station bathroom', 5.5, -28.7, 100], house: ['Open house bathroom', 37, -14.4, 80], church: ['Church bathroom', -37, 13.4, 60], porta: ['Porta-potty', 6.4, 31, 120], bush: ['The bushes', -6.4, 32, 100] };
const home = { diner: 'diner', gas: 'gas', house: 'house', church: 'church', porta: 'park', bush: 'park' };
const DARE = [
  { p: 'gas', t: 'Discount sushi', d: 'Dale marked it down on Tuesday. It is Saturday. He will pay to see you finish it.', c: 40, load: 62, rate: 3.4, w: 'gas station sushi', b: 'Eat the sushi' },
  { p: 'wings', t: 'Widowmaker wings', d: 'Twelve wings. The waiver has a drawing on it. Your shirt is free if you live.', c: 55, load: 85, rate: 2.2, w: 'twelve Widowmaker wings', b: 'Sign the waiver' },
  { p: 'church', t: 'The best man fainted', d: 'The groom needs a toast right now. You have never met the groom.', c: 45, load: 42, rate: 6, w: 'wedding-toast nerves', b: 'Give the toast' },
  { p: 'diner', t: 'Bottomless coffee', d: 'You pay nothing and you move like the wind. So does everything else.', c: 15, load: 48, rate: 1.8, w: 'bottomless coffee', fast: 40, b: 'Drink it all' },
  { p: 'park', t: 'Judge the chili', d: 'Nine entries. One is mostly beans. One is only beans.', c: 35, load: 56, rate: 1.7, w: 'nine kinds of chili', b: 'Judge them all' },
  { p: 'park', t: 'Yoga demo', d: 'Coach Pam needs a volunteer for a pose called the Wind Reliever.', c: 25, load: 30, rate: 8, w: 'yoga', b: 'Assume the pose' },
  { p: 'house', t: 'Prune bread', d: 'Brenda bakes it so the house smells sold. She needs the evidence gone.', c: 30, load: 50, rate: 1.9, w: 'an entire prune loaf', b: 'Eat the loaf' },
  { p: 'diner', t: 'The three-cheese bet', d: 'You are lactose intolerant. Flo bets you will not. Flo is holding the money up.', c: 50, load: 78, rate: 2.7, w: 'a three-cheese bet', b: 'Take the bet' },
];
const GOODS = [['a wedding cake', 'norun', 'Do not run with it.'], ['a bowling ball', 'slow', 'It is heavy.'], ['an angry goose', 'honk', 'It honks. People will look.'], ['a love letter', '', 'It is damp.'], ['a live lobster', '', 'It has opinions.'], ['a tuba', 'slow', 'It is a tuba.'], ['a birthday pie', 'norun', 'Do not run with it.']];
const NAMES = ['Walt', 'Marge', 'Dee', 'Hank', 'Lupe', 'Gus', 'Opal', 'Reggie', 'Fern', 'Otis'];

/* ---------- game state ---------- */
let G, me, folk = [], tags = new Map(), dr, cone;
const K = {}; let day = 1, scars = {};
function fresh() {
  const mem = {}; for (const k in PL) mem[k] = { ban: false, mad: false, ...(scars[k] || {}) };
  const dry = mix(['diner', 'gas', 'house', 'church', 'porta']).slice(0, 3), nolock = pick(['diner', 'gas', 'porta', 'church']), fake = R() < .4;
  G = { mode: 'title', t: 0, len: 270, cash: 0, rent: 130 + day * 30, dig: 100, gut: 12, stomach: [], cramp: 0, next: 12, fast: 0, socks: 2, job: null, offers: [], news: [], gossip: [], mem, dry, nolock, fake, fed: {}, key: false, last: '', cy: 0, used: {}, chase: null, sayT: 3, fly: null, wc: null, stats: { runs: 0, dares: 0, jobs: 0, acc: 0 } };
  for (const k in scars) if (scars[k].ban) G.gossip.push(`${PL[k].who} put your photo up in ${PL[k].n}.`);
  me.x = 11; me.z = 7; me.a = 0; for (const f of folk) { f.x = f.hx; f.z = f.hz; f.say = null; f.chase = 0; f.pause = rnd(0, 2); }
  offers();
}
function offers() {
  const busy = new Set(G.offers.map(o => o.p)); let dares = G.offers.filter(o => o.dare).length;
  while (G.offers.length < 4) {
    const open = Object.keys(PL).filter(k => !busy.has(k) && !G.mem[k].mad); if (!open.length) break; const p = pick(open);
    const pool = DARE.filter(d => d.p == p && d.t != G.last);
    if (pool.length && dares < 3 && (R() < .7 || !dares)) { const d = pick(pool); G.offers.push({ p, dare: d }); dares++; }
    else { const to = pick(Object.keys(PL).filter(k => k != p)), g = pick(GOODS); G.offers.push({ p, to, g, c: 18 + Math.round(Math.hypot(PL[p].at[0] - PL[to].at[0], PL[p].at[1] - PL[to].at[1]) * .3) }); }
    busy.add(p);
  }
}
const log = (s, w = 1) => { G.news.push([w, s]); G.gossip.push(s); };
let toastT; const toast = s => { $('toast').textContent = s; $('toast').style.opacity = 1; clearTimeout(toastT); toastT = setTimeout(() => $('toast').style.opacity = 0, 2600); };
const pay = n => { G.cash = Math.max(0, G.cash + n); n > 0 && sfx.cash(); }, shame = (n) => { G.dig = Math.max(0, G.dig - n); if (!calm) { $('flash').animate([{ opacity: .9 }, { opacity: 0 }], 500); } };

/* ---------- panels ---------- */
let after = null;
function panel(html, btns, cls = '') {
  $('panel').innerHTML = `<div class="card ${cls}">${html}<div class="row">${btns.map((b, i) => `<button data-i="${i}" class="${i ? '' : 'p'}">${esc(b[0])}</button>`).join('')}</div></div>`;
  $('panel').style.display = 'flex'; const was = G.mode; G.mode = 'panel'; G.back = was == 'panel' ? G.back : was; release(); after = i => { $('panel').style.display = 'none'; G.mode = G.back; btns[i][1]?.(); };
}
$('panel').addEventListener('click', e => { const b = e.target.closest('button'); if (b && after) { wake(); const f = after; after = null; f(+b.dataset.i); } });
const ask = (h, p, btns) => panel(`<h2>${esc(h)}</h2><p>${esc(p)}</p>`, btns);

/* ---------- things you can do where you stand ---------- */
const near = (x, z, r) => Math.hypot(me.x - x, me.z - z) < r;
function options() {
  const o = [];
  for (const f of G.offers) if (near(...PL[f.p].at, 3.4)) o.push([f.dare ? f.dare.t : `Job: ${f.g[0]}`, () => take(f), 2]);
  if (G.job && near(...PL[G.job.to].at, 3.4)) o.push([`Hand over ${G.job.g[0]}`, deliver, 5]);
  for (const k in WC) if (near(WC[k][1], WC[k][2], 2.7)) o.push([WC[k][0], () => enter(k), G.gut > 38 ? 4 : 1]);
  if (!G.key && near(...PL.gas.at, 3.4) && !G.mem.gas.mad) o.push(['Ask for the bathroom key', askKey, G.gut > 38 ? 3 : 0]);
  return o.sort((a, b) => b[2] - a[2]);
}
function take(f) {
  const drop = () => G.offers.splice(G.offers.indexOf(f), 1);
  if (f.dare) { const d = f.dare; ask(d.t, `${d.d} Pays $${d.c}.`, [[`${d.b} (+$${d.c})`, () => { drop(); pay(d.c); G.stats.dares++; G.fed[d.p] = 1; G.last = d.t; G.why = d.w; G.stomach.push({ left: d.load, rate: d.rate, wait: rnd(3, 8) }); if (d.fast) G.fast = d.fast; log(`You took on ${d.w}.`); toast(d.fast ? 'You can hear colors. Fast for 40 seconds.' : `+$${d.c}. Your stomach has questions.`); setTimeout(offers, 9000); sfx.groan(); }], ['Not today', null]]); }
  else ask(`Deliver ${f.g[0]}`, `To ${PL[f.to].n}. ${f.g[2]} Pays $${f.c}.`, [[`Take the job (+$${f.c})`, () => { if (G.job) return toast(`You are already carrying ${G.job.g[0]}.`); drop(); G.job = { ...f, t: 60 }; setTimeout(offers, 9000); }], ['Not today', null]]);
}
function deliver() { const j = G.job; G.job = null; G.stats.jobs++; if (G.mem[j.to].mad) { G.mem[j.to].mad = false; toast(`+$${j.c}. ${PL[j.to].who} forgives you.`); } else toast(`+$${j.c}. Delivered ${j.g[0]}.`); pay(j.c); }
function askKey() { ask('Dale has the key', 'It is chained to a hubcap. It is always chained to a hubcap.', [['Pay $5 for it', () => { if (G.cash < 5) return toast('You do not have $5.'); pay(-5); G.key = true; toast('You are holding a hubcap.'); }], ['Beg', () => { shame(6); G.key = true; log('You begged Dale for a hubcap.'); toast('He gave it to you. He enjoyed it.'); }], ['Leave', null]]); }

/* ---------- getting into a bathroom: every one is its own problem ---------- */
function enter(k) {
  const m = G.mem[home[k]], who = PL[home[k]].who, go = () => sit(k);
  if (G.gut < 30) return toast('False alarm. Save it for later.');
  if (k == 'bush') { const seen = folk.filter(f => Math.hypot(f.x + 6.4, f.z - 32) < 13).length; return ask('The bushes', seen ? `${seen} ${seen > 1 ? 'people are' : 'person is'} close enough to wave.` : 'Nobody around. A squirrel, but he is no saint either.', [['Commit', () => { if (seen) { shame(9 * seen); log(`${seen} ${seen > 1 ? 'people' : 'person'} saw you enter the bushes and stay there.`, 4); } sit(k); }], ['Not like this', null]]); }
  if (m.ban && k != 'porta') return ask('Your photo is on the door', `Under it, in ${who}'s handwriting: NOT HIM.`, [['Leave with what is left', null], [`Slide $25 under the door`, () => { if (G.cash < 25) return toast('You do not have $25.'); pay(-25); m.ban = m.mad = false; go(); }]]);
  if (k == 'diner' && !G.fed.diner) return ask('Customers only', 'Flo points at the sign. She made the sign for you.', [['Buy a $4 pickle', () => { if (G.cash < 4) return toast('You cannot afford the pickle.'); pay(-4); G.fed.diner = 1; go(); }], ['"I am in love with you, Flo"', () => { if (R() < .5) { log('You told Flo you loved her to use the bathroom.', 3); G.fed.diner = 1; go(); } else { shame(10); toast('She laughed for a long time. No.'); } }], ['Leave', null]]);
  if (k == 'gas' && !G.key) return ask('Locked', 'You need the key from Dale. Dale is at the front. You are at the back.', [['Run around to the front', null], ['Kick the door', () => { if (R() < .5) { G.key = true; m.mad = true; G.chase = 'gas'; log('You kicked in the gas station bathroom door.', 4); toast('It opened. Dale heard it.'); go(); } else { G.gut += 12; shame(4); toast('The door won. Something inside you moved.'); } }]]);
  if (k == 'house') return ask('Brenda blocks the hallway', '"And what is your budget?"', mix([['"Cash. All cash. Upstairs?"', go], ['"I would like to feel the plumbing."', () => { log('You asked a realtor to let you feel the plumbing.', 3); go(); }], ['"I need the toilet, Brenda."', () => { shame(8); toast('"It is staged." She closed the door.'); G.gut += 5; }]]));
  if (k == 'church' && !G.vow) return ask('There is a wedding going on', 'The bathroom is behind the altar. The room is very, very quiet.', [['Walk down the aisle', () => { G.vow = 1; shame(5); log('You walked down the aisle at a wedding that was not yours.', 3); go(); }], ['"I object!" and run past', () => { G.vow = 1; shame(14); log('You objected to a wedding as a distraction.', 6); go(); }], ['Leave', null]]);
  if (k == 'porta' && !G.line) return ask('There is a line', 'Four people. The man at the front is reading.', [['"Free wings at the Wing Barn!"', () => { G.line = 1; log('You lied to four people about free wings.', 3); G.mem.wings.mad = true; toast('They ran. Tiny will want a word.'); go(); }], ['Pay them $10', () => { if (G.cash < 10) return toast('You do not have $10.'); pay(-10); G.line = 1; go(); }], ['Wait like an adult', () => { G.gut += 22; G.line = 1; toast('That took a while.'); if (G.gut < 100) go(); }]]);
  go();
}
function sit(k) {
  if (G.gut >= 100) return;
  G.mode = 'wc'; release(); G.wc = { k, prog: 0, noise: 0, red: 0, out: 0, next: rnd(2, 3.5), heard: false, turn: 0, turnAt: G.nolock == k ? rnd(4, 7) : 99, phase: 'push', size: clamp(G.gut, 40, 100) };
  G.used[k] = 1; $('stall').style.display = 'block'; $('nlim').style.setProperty('--l', '100%'); $('smsg').textContent = k == 'bush' ? 'Nature.' : G.nolock == k ? 'There is no lock.' : 'You made it.'; $('slog').textContent = '';
  $('door').style.opacity = k == 'bush' ? .25 : 1; $('door').className = ''; $('feet').className = ''; for (const b of ['push', 'leave']) $(b).style.display = ''; $('hold').style.display = 'none';
}
function stepWC(dt) {
  const s = G.wc; if (s.phase != 'push') return; const lim = s.out > 0 ? 34 : 100;
  if (K.push) { s.prog += dt * 1150 / s.size; s.noise += dt * rnd(30, 58); if (R() < dt * 5) sfx.toot(.5); } else s.noise = Math.max(0, s.noise - dt * 60);
  s.next -= dt; if (s.out > 0) { s.out -= dt; if (s.out <= 0) { s.next = rnd(2.2, 4.5) * (WC[s.k][3] / 100); s.heard = false; $('feet').className = ''; $('smsg').textContent = ''; } } else if (s.next < 0) { s.out = rnd(1.8, 3); $('feet').className = 'on'; $('smsg').textContent = pick(['Someone is out there.', '"Hello?"', 'Shh.', 'Footsteps.']); sfx.step(); }
  if (s.out > 0 && s.noise > 34 && !s.heard && s.out < 2.4) { s.heard = true; shame(8); sfx.hey(); $('smsg').textContent = pick(['"Oh my God."', '"Is he okay?"', '"Get the kids."', '"That is not a tuba."']); log(`People heard you through the door at ${WC[s.k][0].toLowerCase()}.`, 3); }
  if (s.noise >= 100) { s.red++; s.noise = 55; sfx.toot(2); $('slog').textContent = `Pipes: ${['fine', 'unhappy', 'very unhappy', 'done'][Math.min(3, s.red)]}`; if (s.k != 'bush' && s.red >= 3) s.clog = true; }
  s.turnAt -= dt; if (s.turnAt < 0 && !s.turn) { s.turn = 1.7; $('door').className = 'turn'; $('hold').style.display = ''; $('smsg').textContent = 'The handle is turning!'; sfx.knock(); }
  if (s.turn > 0) { s.turn -= dt; if (K.hold) { s.safe = (s.safe || 0) + dt; if (s.safe > .7) { s.turn = -1; $('smsg').textContent = '"Occupied!"'; } } else if (s.turn <= 0) { s.turn = -1; shame(18); sfx.hey(); const n = pick(NAMES); $('smsg').textContent = `${n} walked in. Eye contact.`; log(`${n} walked in on you and made eye contact.`, 5); } if (s.turn < 0) { $('door').className = ''; $('hold').style.display = 'none'; } }
  $('prog').style.width = Math.min(100, s.prog) + '%'; $('noise').style.width = Math.min(100, s.noise) + '%'; $('nlim').style.setProperty('--l', lim + '%');
  if (s.prog >= 100) { s.phase = 'paper'; release(); (s.k == 'bush' || G.dry.includes(s.k)) ? noPaper() : flush(); }
}
function noPaper() {
  const s = G.wc, b = [['Launch the drone', launch]]; if (G.socks) b.push([`Use a sock (${G.socks} left)`, () => { G.socks--; shame(4); log(G.socks ? 'You are down to one sock.' : 'You own no socks.', 2); flush(); }]);
  if (G.cash >= 20) b.push(['Use a twenty', () => { pay(-20); log('You used a twenty-dollar bill. For that.', 5); flush(); }]); b.push(['Just stand up and go', () => { shame(22); log('You did not wipe. People could tell.', 6); flush(); }]);
  ask(s.k == 'bush' ? 'It is a bush. There is no paper.' : 'There is no paper', 'There is a cardboard tube. It has a little fringe left. That is all it has.', b);
}
function flush() {
  const s = G.wc, k = s.k, m = G.mem[home[k]]; G.gut = 0; G.stomach = []; G.cramp = 0; G.next = 14; G.stats.runs++; G.dig = Math.min(100, G.dig + 6); $('stall').style.display = 'none'; G.mode = 'walk'; G.back = 'walk'; sfx.flush();
  if (k == 'gas') G.key = false;
  if (!s.clog) return toast(pick(['A new person walks out.', 'Lighter. Wiser.', 'You could run a mile.']));
  ask('The water is rising', `You broke ${WC[k][0].toLowerCase()}. ${PL[home[k]].who} is on the way.`, [['Run', () => { m.ban = m.mad = true; G.chase = home[k]; log(`You flooded ${PL[home[k]].n} and ran.`, 8); toast(`${PL[home[k]].who} is coming!`); }], ['Own up and pay $20', () => { pay(-Math.min(20, G.cash)); shame(5); log(`You paid for the flood at ${PL[home[k]].n} like an adult.`, 3); toast('Respect. Damp respect.'); }], ['Blame the wedding party', () => { if (R() < .5) { log('A wedding party was blamed for your flood.', 6); toast('They bought it.'); } else { m.ban = m.mad = true; shame(8); G.chase = home[k]; log(`You blamed a bride for your flood at ${PL[home[k]].n}.`, 8); toast('Nobody bought it. Run!'); } }]]);
}
$('leave').onclick = () => { if (G.mode != 'wc') return; $('stall').style.display = 'none'; G.gut = clamp(G.gut - G.wc.prog * .4, 25, 99); G.mode = 'walk'; toast('You left with business unfinished.'); };

/* ---------- drone ---------- */
function launch() {
  $('stall').style.display = 'none'; G.mode = G.back = 'fly'; const w = WC[G.wc.k]; G.fly = { x: w[1], z: w[2], y: 5, a: 0, v: [0, 0], t: 50, item: null, warn: 0, hx: w[1], hz: w[2] }; dr.visible = true; toast('Steal something soft. Stay out of their sight when you dip.');
}
function stepFly(dt) {
  const f = G.fly, [mx, mz, m] = stick(); f.t -= dt; const sp = f.item ? 10 : 12; f.v[0] += (mx * sp - f.v[0]) * Math.min(1, dt * 4); f.v[1] += (mz * sp - f.v[1]) * Math.min(1, dt * 4);
  f.x = clamp(f.x + f.v[0] * dt, -W, W); f.z = clamp(f.z + f.v[1] * dt, -D, D); f.y += ((K.act ? 1.5 : 6.5) - f.y) * Math.min(1, dt * 3.2);
  const q = { x: f.x, z: f.z }; push(q, .4, f.y); f.x = q.x; f.z = q.z;
  let eye = 0; for (const n of folk) { const dx = f.x - n.x, dz = f.z - n.z, d = Math.hypot(dx, dz); const see = f.y < 4.2 && d < 8.5 && (-Math.sin(n.a) * dx - Math.cos(n.a) * dz) / (d || 1) > .6; if (see) { eye = 1; f.by = n; } }
  f.warn = clamp(f.warn + (eye ? dt * 1.5 : -dt), 0, 1);
  if (f.warn >= 1) { f.warn = 0; f.t -= 6; sfx.hey(); shame(4); const n = f.by, pl = n.pl; bark(n, pick(['HEY!', 'Is that a DRONE?', 'Get back here!'])); if (f.item) { toast(`You dropped ${f.item}.`); f.item = null; } K.act = 0; f.y = 5; if (pl) { G.mem[pl].mad = true; } log(`${n.n} threw a shoe at your drone.`, 3); }
  if (!f.item) for (const k in PL) { const l = PL[k].loot; if (Math.hypot(f.x - l[1], f.z - l[2]) < 1.8 && f.y < 2.5) { f.item = l[0]; sfx.grab(); toast(`Got ${l[0]}. Fly it home!`); log(`You stole ${l[0]} with a drone.`, 4); } }
  if (f.item && Math.hypot(f.x - f.hx, f.z - f.hz) < 3) { const it = f.item; endFly(); flush(); return toast(`Saved by ${it}.`); }
  if (f.t <= 0) { endFly(); shame(20); sfx.knock(); log('They opened the door while your drone was out shopping.', 6); flush(); toast('Time is up. They opened the door.'); }
  if (R() < dt * 9) tone(rnd(170, 190), .1, 'sawtooth', .012);
}
function endFly() { dr.visible = false; G.fly = null; }

/* ---------- walking ---------- */
function push(p, r, y = 0) { for (const w of walls) { if (y > w.h) continue; const cx = clamp(p.x, w.x0, w.x1), cz = clamp(p.z, w.z0, w.z1), dx = p.x - cx, dz = p.z - cz, d = Math.hypot(dx, dz); if (d >= r) continue; if (d > 1e-4) { p.x = cx + dx / d * r; p.z = cz + dz / d * r; } else { const e = [p.x - w.x0, w.x1 - p.x, p.z - w.z0, w.z1 - p.z], i = e.indexOf(Math.min(...e)); i == 0 ? p.x = w.x0 - r : i == 1 ? p.x = w.x1 + r : i == 2 ? p.z = w.z0 - r : p.z = w.z1 + r; } } }
const st = { x: 0, y: 0 };
function stick() { let x = st.x + (K.d ? 1 : 0) - (K.a ? 1 : 0), y = st.y + (K.s ? 1 : 0) - (K.w ? 1 : 0); const m = Math.hypot(x, y); if (m > 1) { x /= m; y /= m; } const c = Math.cos(G.cy), s = Math.sin(G.cy); return [x * c + y * s, -x * s + y * c, Math.min(1, m), x]; }
function stepWalk(dt) {
  G.t += dt; G.fast = Math.max(0, G.fast - dt); const [mx, mz, m, side] = stick(); const j = G.job, canRun = !(j && j.g[1] == 'slow'); const run = K.run && canRun && m > .1; let sp = run ? 7.8 : 4.6; if (G.fast) sp *= 1.35; if (j?.g[1] == 'slow') sp *= .85; if (G.cramp > 0) sp *= K.clench ? .3 : .6;
  const ox = me.x, oz = me.z; me.x = clamp(me.x + mx * sp * dt, -W, W); me.z = clamp(me.z + mz * sp * dt, -D, D); push(me, .42); const dist = Math.hypot(me.x - ox, me.z - oz);
  if (m > .1) turn(me, Math.atan2(-mx, -mz), dt * 12); G.cy -= side * dt * (st.x ? .9 : .7) * m;
  const sq = G.gut > 45 ? (G.gut - 45) / 55 : 0; pose(me.p, dist, dt, G.cramp > 0 ? 1 : sq * .8, run ? 1 : 0); me.d = (me.d || 0) + dist; if (me.d > (run ? 1.5 : 1.1)) { me.d = 0; sfx.step(); }
  if (run && j?.g[1] == 'norun') { j.jog = (j.jog || 0) + dt; if (j.jog > .7) { G.job = null; shame(5); toast(`You ran. ${j.g[0]} did not survive.`); log(`You dropped ${j.g[0]} in the street.`, 3); } }
  // the gut
  let r = .28; for (const f of G.stomach) { if ((f.wait -= dt) > 0) continue; const e = Math.min(f.left, f.rate * dt * (run ? 1.6 : 1)); f.left -= e; r += e / dt; } G.stomach = G.stomach.filter(f => f.left > .1); G.gut += r * dt;
  if (G.cramp > 0) { G.cramp -= dt; if (!K.clench) G.gut += dt * 7; if (G.cramp <= 0) G.next = clamp(17 - G.gut * .13, 4, 14) * rnd(.8, 1.2); }
  else if (G.gut > 40 && (G.next -= dt) < 0) { G.cramp = 2.6; sfx.groan(); if (navigator.vibrate) navigator.vibrate(80); }
  if (G.gut >= 100) return accident();
  if (j && (j.t -= dt) < 0) { G.job = null; toast(`Too slow. They bought ${j.g[0]} somewhere else.`); }
  if (j?.g[1] == 'honk' && R() < dt * .5) { tone(330, .2, 'square', .09, 260); }
  if (G.chase) chase(dt);
  if (G.t > G.len || G.dig <= 0) over();
}
function chase(dt) {
  const f = folk.find(f => f.pl == G.chase); if (!f) return G.chase = null; f.chase = (f.chase || 0) + dt; const dx = me.x - f.x, dz = me.z - f.z, d = Math.hypot(dx, dz);
  if (d < 1.3) { const c = Math.min(30, G.cash); pay(-c); shame(8); toast(`${f.n} caught you and took $${c}.`); log(`${f.n} chased you down in the street.`, 5); sfx.hey(); G.chase = null; f.chase = 0; G.mem[f.pl].mad = false; return; }
  if (f.chase > 13 || d > 34) { G.chase = null; f.chase = 0; toast(`You lost ${f.n}. They will remember.`); return; }
  move(f, dx / d, dz / d, 6.3, dt, 1); if (R() < dt * .5) bark(f, pick(['Get back here!', 'My FLOORS!', 'I know your mother!']));
}
function accident() {
  G.stats.acc++; shame(36); sfx.toot(4); const w = G.why || 'nerves', spot = Object.keys(PL).sort((a, b) => Math.hypot(PL[a].at[0] - me.x, PL[a].at[1] - me.z) - Math.hypot(PL[b].at[0] - me.x, PL[b].at[1] - me.z))[0]; const near8 = folk.filter(f => Math.hypot(f.x - me.x, f.z - me.z) < 14).length;
  log(`The Incident outside ${PL[spot].n}, caused by ${w}.`, 10); G.gut = 0; G.stomach = []; G.cramp = 0; G.job = null; const c = Math.min(15, G.cash); pay(-c);
  ask('It happened', `Outside ${PL[spot].n}. ${near8 ? `${near8} people saw.` : 'Nobody saw. You will know.'} New pants cost $${c}.`, [['Walk it off', () => G.dig <= 0 && over()]]);
}
function turn(o, a, k) { let d = (a - o.a + Math.PI) % (Math.PI * 2) - Math.PI; if (d < -Math.PI) d += Math.PI * 2; o.a += d * Math.min(1, k); }
function move(f, dx, dz, sp, dt, run = 0) { const ox = f.x, oz = f.z; f.x += dx * sp * dt; f.z += dz * sp * dt; push(f, .4); const d = Math.hypot(f.x - ox, f.z - oz); turn(f, Math.atan2(-dx, -dz), dt * 9); pose(f.p, d, dt, 0, run); return d; }
const bark = (f, s) => { f.say = s; f.sayT = 2.8; };
function stepFolk(dt) {
  for (const f of folk) {
    if (f.sayT > 0) { f.sayT -= dt; if (f.sayT <= 0) f.say = null; } if (G.chase && G.chase == f.pl && G.mode == 'walk') { place(f); continue; }
    if (f.pl) { const dx = f.hx - f.x, dz = f.hz - f.z, d = Math.hypot(dx, dz); if (d > .4) move(f, dx / d, dz / d, 2, dt); else { f.sw += dt * .55; turn(f, f.face + Math.sin(f.sw) * 1.5, dt * 3); pose(f.p, 0, dt); } }
    else if (f.pause > 0) { f.pause -= dt; pose(f.p, 0, dt); } else { const dx = f.tx - f.x, dz = f.tz - f.z, d = Math.hypot(dx, dz); const went = d < .5 ? 0 : move(f, dx / d, dz / d, f.sp, dt); f.stuck = went < f.sp * dt * .3 ? (f.stuck || 0) + dt : 0; if (d < .5 || f.stuck > .8) { [f.tx, f.tz] = goal(); f.pause = f.stuck > .8 ? 0 : rnd(1, 5); f.stuck = 0; } }
    place(f);
  }
  G.sayT -= dt; if (G.sayT < 0 && G.mode == 'walk') { G.sayT = rnd(3.5, 6); const c = folk.filter(f => !f.say && Math.hypot(f.x - me.x, f.z - me.z) < 9); if (c.length) { const f = pick(c), g = G.gossip.length && R() < .7 ? pick(G.gossip.slice(-6)) : null; bark(f, f.pl && G.mem[f.pl].mad ? pick(['Oh, it is YOU.', 'I have your photo.', 'You owe me a floor.']) : g ? `"${g.replace(/^You were/, 'He was').replace(/^You own/, 'He owns').replace(/^You are/, 'He is').replace(/^You /, 'He ').replace(/\byour\b/g, 'his').replace(/\byours\b/g, 'his').replace(/\byou\b/g, 'him')}"` : G.gut > 60 ? pick(['Why is he walking like that?', 'You okay, hon?', 'He is sweating.']) : pick(['Nice day.', 'Try the wings!', 'Do not try the wings.', 'Rent is due, huh?'])); } }
}
const goal = () => R() < .3 ? [rnd(-7, 6), rnd(15, 28)] : R() < .5 ? [rnd(-55, 55), pick([-6.2, 6.2])] : [pick([-21.5, -12.5, 12.5, 21.5]), rnd(-30, 30)];
const place = f => { f.p.g.position.set(f.x, 0, f.z); f.p.g.rotation.y = f.a; };

/* ---------- end of day ---------- */
function over() {
  if (G.mode == 'over') return; const ok = G.cash >= G.rent && G.dig > 0, n = [...G.news].sort((a, b) => b[0] - a[0]), seen = new Set(), top = n.filter(([, s]) => !seen.has(s) && seen.add(s)).map(v => v[1]), third = s => s.replace(/^You /, 'Local ').replace(/^They /, 'Neighbors ').replace(/\byour\b/g, 'his').replace(/\byou\b/g, 'him').replace(/\.$/, '');
  G.mode = 'over'; G.back = 'over'; scars = {}; for (const k in G.mem) if (G.mem[k].ban) scars[k] = { ban: true, mad: false };
  panel(`<div class="mast">The Daily Log, day ${day}</div><h1>${esc(third(top[0] || 'Quiet day in town'))}</h1><p>${ok ? `Rent of $${G.rent} was paid in full, in small, warm bills.` : G.dig <= 0 ? 'He has no dignity left and has asked not to be named. We named him.' : `Rent was $${G.rent}. He had $${G.cash}. The landlord has been told.`}</p><ul>${top.slice(1, 5).map(s => `<li>${esc(third(s))}</li>`).join('')}</ul><p><b>$${G.cash}</b> made, <b>${Math.round(G.dig)}</b> dignity left, <b>${Object.keys(G.used).length} of 6</b> bathrooms used, <b>${G.stats.acc}</b> incidents.</p>`,
    ok ? [['Next day (they remember)', () => { day++; fresh(); G.mode = 'walk'; }], ['New town', reset]] : [['Try the day again', () => { fresh(); G.mode = 'walk'; }], ['New town', reset]], 'news');
}
function reset() { day = 1; scars = {}; fresh(); G.mode = 'walk'; }

/* ---------- labels on the world ---------- */
const v3 = new T.Vector3(); let laid = [];
function tag(id, cls, text, x, y, z, edge) {
  let e = tags.get(id); if (!e) { e = document.createElement('div'); $('tags').append(e); tags.set(id, e); } e.live = 1; const w = innerWidth, h = innerHeight; v3.set(x, y, z).project(cam); let sx = (v3.x * .5 + .5) * w, sy = (-v3.y * .5 + .5) * h; const off = v3.z > 1 || sx < 0 || sx > w || sy < 0 || sy > h;
  if (off && !edge) { e.style.display = 'none'; return; } if (e.txt != text) e.textContent = e.txt = text; if (e.cls != cls) e.className = e.cls = cls; e.style.display = '';
  const hw = (e.w ??= 0) / 2 || 50; if (e.wt != text) { e.wt = text; e.w = e.offsetWidth; } if (v3.z > 1) { sx = w - sx; sy = h * .5; sx = sx < w / 2 ? 0 : w; } sx = clamp(sx, hw + 6, w - hw - 6); sy = clamp(sy, 118, h - 100); if (cls != 'say') { for (let n = 0, hit = 1; hit && n < 8; n++) { hit = 0; for (const q of laid) if (Math.abs(q[0] - sx) < q[2] + hw + 4 && Math.abs(q[1] - sy) < 24) { sy = q[1] + 25; hit = 1; } } laid.push([sx, sy, hw]); } e.style.transform = `translate(${sx - hw | 0}px,${sy - 22 | 0}px)`;
}
const far = (x, z) => Math.round(Math.hypot((G.fly || me).x - x, (G.fly || me).z - z)) + ' m';
function labels() { laid = [];
  for (const e of tags.values()) e.live = 0;
  if (G.mode == 'walk') {
    if (G.job) { const p = PL[G.job.to]; tag('job', 'go', `Deliver here, ${far(...p.at)}`, p.at[0], 3.4, p.at[1], 1); }
    if (G.gut <= 55) G.offers.forEach(f => { const p = PL[f.p]; tag('o' + f.p, 'offer', `${f.dare ? f.dare.t : 'Delivery'} $${f.dare ? f.dare.c : f.c}, ${far(...p.at)}`, p.at[0], 2.9, p.at[1], !G.job); });
    if (G.gut > 40) for (const k in WC) { const w = WC[k], ban = G.mem[home[k]].ban && k != 'porta' && k != 'bush'; tag('w' + k, ban ? 'wc no' : 'wc', `${w[0]}${ban ? ' (banned)' : ''}, ${far(w[1], w[2])}`, w[1], 2.3, w[2], G.gut > 55); }
    for (const f of folk) if (f.say) tag('s' + f.id, 'say', f.say, f.x, 2.4, f.z);
  }
  if (G.mode == 'fly') { const f = G.fly; if (f.item) tag('home', 'go', `Your bathroom, ${far(f.hx, f.hz)}`, f.hx, 3, f.hz, 1); else for (const k in PL) { const l = PL[k].loot; tag('l' + k, 'loot', `${l[0]}, ${far(l[1], l[2])}`, l[1], 1.6, l[2], 1); } for (const n of folk) if (n.say) tag('s' + n.id, 'say', n.say, n.x, 2.4, n.z); }
  for (const [k, e] of tags) if (!e.live) { e.remove(); tags.delete(k); }
}
const show = (id, on) => { const d = on ? '' : 'none'; if ($(id).style.display != d) $(id).style.display = d; }, put2 = (id, t) => { if ($(id).textContent != t) $(id).textContent = t; };
function hud() {
  const w = G.mode == 'walk', f = G.mode == 'fly'; show('hud', w || f || G.mode == 'wc' && false); show('btns', w || f); show('run', w); show('clench', w && G.cramp > 0); const opt = w ? options()[0] : null; G.opt = opt; show('act', f || !!opt); if (f) put2('act', 'Hold to dip'); else if (opt) put2('act', opt[0]);
  if (f) { put2('gutw', 'They open the door in'); $('gutb').style.width = G.fly.t * 2 + '%'; $('gutb').style.background = G.fly.t < 14 ? '#e2382f' : '#ffc22e'; } else { const g = G.gut; put2('gutw', G.cramp > 0 ? 'CRAMP! Hold it in!' : 'Stomach: ' + (g < 25 ? 'fine' : g < 45 ? 'talking' : g < 65 ? 'arguing' : g < 85 ? 'urgent' : 'critical')); $('gutb').style.width = g + '%'; $('gutb').style.background = g < 45 ? '#7ed05a' : g < 72 ? '#ffc22e' : '#e2382f'; }
  put2('cash', `$${G.cash} / $${G.rent} rent`); const l = Math.max(0, G.len - G.t); put2('sub', `Dignity ${Math.round(G.dig)}\nSundown ${l / 60 | 0}:${String(l % 60 | 0).padStart(2, '0')}`);
  const j = G.job, t = f ? (G.fly.item ? `Carrying ${G.fly.item}` : G.fly.warn > .15 ? 'They see you! Climb!' : 'Dip over something soft') : j ? `${j.g[0]} to ${PL[j.to].n}, ${j.t | 0} s. ${j.g[2]}` : ''; show('job', (w || f) && t); put2('job', t);
}

/* ---------- controls ---------- */
const release = () => { for (const k in K) K[k] = 0; st.x = st.y = 0; $('pad').style.display = 'none'; pid = lid = null; for (const b of document.querySelectorAll('.held')) b.classList.remove('held'); };
let pid = null, lid = null, px, py, lx;
$('c').addEventListener('pointerdown', e => { wake(); if (e.pointerType != 'mouse' && e.clientX < innerWidth * .5 && pid == null) { pid = e.pointerId; px = e.clientX; py = e.clientY; Object.assign($('pad').style, { display: 'block', left: px + 'px', top: py + 'px' }); $('pad').firstChild.style.transform = ''; } else if (lid == null) { lid = e.pointerId; lx = e.clientX; } });
addEventListener('pointermove', e => { if (e.pointerId === pid) { let x = (e.clientX - px) / 48, y = (e.clientY - py) / 48; const m = Math.hypot(x, y); if (m > 1) { x /= m; y /= m; } st.x = Math.abs(x) < .12 ? 0 : x; st.y = Math.abs(y) < .12 ? 0 : y; $('pad').firstChild.style.transform = `translate(${x * 40}px,${y * 40}px)`; } else if (e.pointerId === lid) { G.cy -= (e.clientX - lx) * .006; lx = e.clientX; } });
for (const n of ['pointerup', 'pointercancel']) addEventListener(n, e => { if (e.pointerId === pid) { pid = null; st.x = st.y = 0; $('pad').style.display = 'none'; } if (e.pointerId === lid) lid = null; });
for (const id of ['act', 'run', 'clench', 'push', 'hold']) { const b = $(id); b.addEventListener('pointerdown', e => { e.preventDefault(); wake(); try { b.setPointerCapture(e.pointerId); } catch { } K[id] = 1; b.classList.add('held'); if (id == 'act' && G.mode == 'walk') G.opt?.[1](); }); for (const n of ['pointerup', 'pointercancel', 'lostpointercapture']) b.addEventListener(n, () => { K[id] = 0; b.classList.remove('held'); }); }
const KEY = { w: 'w', a: 'a', s: 's', d: 'd', arrowup: 'w', arrowleft: 'a', arrowdown: 's', arrowright: 'd', shift: 'run', c: 'clench', h: 'hold' };
addEventListener('keydown', e => { const k = e.key.toLowerCase(); if (G.mode == 'panel' || G.mode == 'over' || G.mode == 'title') return; if (KEY[k]) K[KEY[k]] = 1; if ((k == ' ' || k == 'e') && !e.repeat) { e.preventDefault(); if (G.mode == 'walk') G.opt?.[1](); K.act = K.push = 1; } });
addEventListener('keyup', e => { const k = e.key.toLowerCase(); if (KEY[k]) K[KEY[k]] = 0; if (k == ' ' || k == 'e') K.act = K.push = 0; }); addEventListener('blur', () => release()); addEventListener('contextmenu', e => e.preventDefault());

/* ---------- camera and loop ---------- */
const eye = new T.Vector3(), aim = new T.Vector3(); let snap = true;
function camera(dt) {
  if (G.mode == 'title' || G.back == 'title') { const t = performance.now() / 9000; cam.position.set(Math.sin(t) * 44, 25, 34 + Math.cos(t) * 12); cam.lookAt(0, 0, -4); snap = true; return; }
  const f = G.fly, o = f || me, y = f ? f.y : 1.3, tall = innerHeight > innerWidth, d = (f ? 9 : 6.4) * (tall ? 1.15 : 1), h = f ? 5.5 : 2.9, s = Math.sin(G.cy), c = Math.cos(G.cy); let k = 1; if (!f) for (let i = 2; i <= 10; i++) { const q = i / 10, x = o.x + s * d * q, z = o.z + c * d * q, yy = y + h * q; if (walls.some(w => w.x1 - w.x0 > 2 && w.z1 - w.z0 > 2 && x > w.x0 - .3 && x < w.x1 + .3 && z > w.z0 - .3 && z < w.z1 + .3 && yy < w.h + .6)) { k = Math.max(.22, (i - 1) / 10); break; } }
  eye.set(o.x + s * d * k, y + h * Math.max(k, .55), o.z + c * d * k); aim.set(o.x - s * 2.5, y + .3 - (f ? 1.5 : 0), o.z - c * 2.5); const a = snap ? 1 : 1 - Math.exp(-dt * 9); cam.position.lerp(eye, a); snap = false; cam.lookAt(aim); if (G.cramp > 0 && !calm) cam.rotation.z += Math.sin(performance.now() / 70) * .012;
}
function size() { const w = innerWidth, h = innerHeight; rd.setPixelRatio(Math.min(devicePixelRatio || 1, 1.75)); rd.setSize(w, h, false); cam.aspect = w / h; cam.fov = h > w ? 72 : 58; cam.updateProjectionMatrix(); for (const e of tags.values()) e.wt = null; }
function tick(dt) { if (G.mode == 'walk') stepWalk(dt); else if (G.mode == 'fly') stepFly(dt); else if (G.mode == 'wc') stepWC(dt); if (G.mode == 'walk' || G.mode == 'fly') stepFolk(dt); }
let last = performance.now();
function frame(n) {
  const dt = Math.min(.05, (n - last) / 1000); last = n;
  if (window.town?.freeze) return requestAnimationFrame(frame);
  tick(dt); if (G.mode == 'title') stepFolk(dt);
  me.p.g.position.set(me.x, 0, me.z); me.p.g.rotation.y = me.a; me.p.g.visible = G.mode != 'fly'; if (G.fly) { dr.position.set(G.fly.x, G.fly.y, G.fly.z); dr.rotation.set(G.fly.v[1] * .03, 0, -G.fly.v[0] * .03); dr.children.forEach(c => c.spin && (c.rotation.y += dt * 40)); dr.item.visible = !!G.fly.item; }
  folk.forEach((f, i) => { const c = cone[i]; c.visible = !!G.fly; if (G.fly) { c.position.set(f.x, .16, f.z); c.rotation.y = f.a; } });
  const q = clamp(G.t / G.len, 0, 1), e = q * q; sc.background.lerpColors(DAY, DUSK, e); sc.fog.color.copy(sc.background); sun.color.setRGB(1, .93 - e * .3, .82 - e * .5); const o = G.fly || me; sun.position.set(o.x + 26 + e * 22, 42 - e * 26, o.z + 18); sun.target.position.set(o.x, 0, o.z);
  camera(dt); hud(); labels(); if (G.mode != 'wc') rd.render(sc, cam); requestAnimationFrame(frame);
}
async function start() {
  try { await Promise.race([document.fonts.load('40px Anton'), new Promise(r => setTimeout(r, 1500))]); } catch { }
  world(); me = { x: 0, z: 0, a: 0, p: person({ top: '#f2f2f2', leg: '#3c5a8c', hat: '#ffc22e', skin: '#e2a97e', fat: 1.05 }) };
  let id = 0; for (const k in PL) { const [x, z] = PL[k].own; folk.push({ id: id++, pl: k, n: PL[k].who, x, z, hx: x, hz: z, a: 0, face: z < 0 ? Math.PI : 0, sw: R() * 6, p: person(PL[k].look) }); }
  for (const n of NAMES) { const [x, z] = goal(), [tx, tz] = goal(); folk.push({ id: id++, n, x, z, hx: x, hz: z, tx, tz, a: R() * 6, sp: rnd(1.2, 1.9), pause: rnd(0, 3), p: person() }); }
  const cg = new T.CircleGeometry(8.5, 18, Math.PI / 2 - .92, 1.84); cg.rotateX(-Math.PI / 2); const cm = new T.MeshBasicMaterial({ color: '#e2382f', transparent: true, opacity: .32, depthWrite: false }); cone = folk.map(() => { const m = new T.Mesh(cg, cm); m.visible = false; sc.add(m); return m; });
  dr = new T.Group(); box('#20242c', 0, 0, 0, .6, .18, .8, dr); for (const a of [-1, 1]) for (const b of [-1, 1]) { const arm = box('#20242c', a * .4, .02, b * .45, .6, .06, .08, dr); arm.rotation.y = a * b * .7; const p = box('#c9d2da', a * .65, .14, b * .65, .7, .02, .07, dr); p.spin = 1; } dr.item = put(cylG, '#ffffff', 0, -.42, 0, .22, .4, .22, dr); dr.visible = false; sc.add(dr);
  fresh(); size(); addEventListener('resize', size); window.town = { st, tick, options, reset, freeze: 0, get G() { return G; }, me, folk, K, PL, WC, enter, sit, take, accident, over, launch, walls, get day() { return day; } };
  const touch = matchMedia('(pointer:coarse)').matches;
  panel(`<h1>Make rent. Hold it in.</h1><p>Rent is <b>$${G.rent}</b> by sundown. The best money in town is terrible for your stomach.</p><p>${touch ? '<b>Left thumb</b> walks. <b>Right thumb</b> looks around. When a cramp hits, hold <b>Clench</b>.' : '<b>WASD</b> to walk, <b>Shift</b> to run, <b>Space</b> to act, <b>C</b> to clench. Drag to look around.'}</p><p>Running shakes things loose. People remember what you do.</p>`, [['Start the day', () => { G.mode = 'walk'; G.back = 'walk'; }]]);
  requestAnimationFrame(frame);
}
start();
