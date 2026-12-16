// The design page's drawings. Every number comes from FB.facts (the document's own text) or FB.rink (scripts/sim/rink.gd).
(function () {
'use strict';
const D = window.FBD = {}, esc = FB.esc;
const svg = (box, body, label, cls) => `<svg viewBox="${box}" class="${cls || ''}" role="img" aria-label="${esc(label)}">${body}</svg>`;
const say = (fig, a, b) => { const r = fig.querySelector('.res'); r.children[0].textContent = a; r.children[1].textContent = b; };
const seg = (key, label, names, on) => `<span class="seg" role="group" aria-label="${label}">${names.map((w, i) => `<button type="button" data-${key}="${i}" aria-pressed="${i === on}">${w}</button>`).join('')}</span>`;
const WEIGHTS = ['Light', 'Medium', 'Heavy'];

// ---- abilities from above, to scale: you stand at 0,0 looking up the picture; metres ------------------------------
const deg = (x, y) => Math.abs(Math.atan2(x, y) * 180 / Math.PI), len = Math.hypot;
D.abilities = F => ({
  barbarian: {
    active: { time: [F.swingWind, 0, F.swingCd], up: 3.4, down: 2.4, who: 'Opponent', at: [0.8, 1.2],
      shapes: [{ sector: F.swingR, deg: F.swingDeg, tag: F.swingR + ' m' }],
      hit: (x, y) => len(x, y) <= F.swingR && deg(x, y) <= F.swingDeg ? ['Head off', 'Any size. The puck drops where it is.'] : ['Missed', 'Out of the swing’s reach.'] },
    puck: { time: [0, 0, F.blastCd], up: 13, down: 1.5, who: 'Defender', at: [0.1, 6], net: 12, shapes: [{ band: 1, l: 12, tag: 'the shot' }],
      hit: (x, y, w) => Math.abs(x) < 0.95 && y > 0.5 ? [w === 2 ? 'Knocked down' : 'Bursts', `The puck flies on at ${F.blastKeep}% of its speed.`] : ['Untouched', 'Not in the shot’s way.'] },
    passive: { up: 2.4, down: 1.8, who: 'Opponent', at: [0.65, 0.4], shapes: [{ ring: 0.95, tag: 'contact' }],
      hit: (x, y, w) => len(x, y) > 0.95 ? ['Nothing', 'No contact.'] : w === 2 ? ['Nothing', 'A heavy stands his ground.'] : ['Nudged back', `At ${F.rebuff} m/s, on their feet, puck kept.`] },
  },
  paladin: {
    active: { time: [F.smiteWind, 0, F.smiteCd], up: 6, down: 3.4, who: 'Opponent', at: [1.6, 3],
      shapes: [{ ring: F.smiteR, x: 0.2, y: F.smiteAt, tag: F.smiteR + ' m' }, { ring: F.killR, x: 0.2, y: F.smiteAt, hot: 1, tag: F.killR + ' m' }],
      hit: (x, y, w) => { const d = len(x - 0.2, y - F.smiteAt); return d <= F.killR ? ['Head off', 'Every size, inside the gold ring.'] : d <= F.smiteR ? [['Knocked down', 'Knocked back', 'Stumbles'][w], 'Thrown away from the strike, and the puck is lost.'] : ['Nothing', 'Past the rim.']; } },
    puck: { time: [0, F.holyT, F.smiteCd], up: 2.6, down: 2, who: 'Checker', noWeight: 1, at: [0.8, 0.6], shapes: [{ ring: 1.2, hot: 1, tag: F.holyT + ' s of light' }],
      hit: (x, y) => len(x, y) < 1.2 ? ['Bounces off', 'Checks, stick checks, bumps and abilities. Only the Sorcerer’s freeze gets the puck.'] : ['Nothing', 'No contact.'] },
  },
  ranger: {
    active: { time: [F.arrowDraw, 0, F.arrowCd], up: 18, down: 2, who: 'Opponent', at: [0.2, 11], shapes: [{ band: 1, l: 18, tag: F.arrowV + ' m/s' }],
      hit: (x, y, w) => Math.abs(x) < 1 && y > 0.6 ? [['Bursts', 'Knocked down', 'Stumbles'][w], ['Out of play, and the puck drops.', 'The puck is knocked loose.', 'Slowed and wobbling, but keeps the puck.'][w]] : ['Missed', 'The arrow sticks in the boards.'] },
    puck: { time: [0, 0, F.arrowCd], up: 31, down: 3, who: 'Net', mark: 'net', noWeight: 1, at: [0, 24], shapes: [{ ring: F.rocketFar, hot: 1, tag: F.rocketFar + ' m' }, { ring: F.rocketNear, tag: F.rocketNear + ' m' }],
      hit: (x, y) => { const d = len(x, y); return d < F.rocketNear ? ['Her usual best shot', 'Close in, the rocket is no better than her full-power shot.'] : d < F.rocketFar ? ['Harder to read', 'The further out she is, the more often the goalie reads it late.'] : ['Deadliest', `${F.rocketV} m/s, and the goalie usually reads it late.`]; } },
  },
  sorcerer: {
    active: { time: [0, F.freezeT, F.freezeCd], up: 5.4, down: 4.8, who: 'Puck', mark: 'puck', noWeight: 1, at: [1.8, 2.4], shapes: [{ ring: F.freezeR, hot: 1, tag: F.freezeR + ' m' }],
      hit: (x, y) => len(x, y) <= F.freezeR ? ['Frozen', `For ${F.freezeT} s. Whoever had it loses it, and nobody can take it.`] : ['Too far', 'Nothing happens, and no cooldown is spent.'] },
    puck: { time: [0, F.mirrorT, F.mirrorCd], up: 3, down: 2, shapes: [{ ghost: 1, x: -F.mirrorGap, tag: 'copy' }, { ghost: 1, x: F.mirrorGap, tag: 'copy' }, { gap: F.mirrorGap, tag: F.mirrorGap + ' m' }] },
    passive: { up: 4.4, down: 2.6, who: 'Loose puck', mark: 'puck', noWeight: 1, at: [1.8, 2.2], shapes: [{ ring: F.pullR, x: 0.5, y: 0.85, hot: 1, tag: F.pullR + ' m' }],
      hit: (x, y) => len(x - 0.5, y - 0.85) <= F.pullR ? ['Slides to her stick', 'If it’s loose, slow and on the ice.'] : ['Stays put', 'Out of the pull’s reach.'] },
  },
  druid: {
    active: { time: [0.13, F.rootsT, F.rootsCd], up: 13.4, down: 1.6, who: 'Opponent', at: [0.3, 7], shapes: [{ band: F.rootsW, l: F.rootsL, tag: F.rootsL + ' m' }],
      hit: (x, y, w) => Math.abs(x) <= F.rootsW / 2 + 0.45 && y > 0 && y <= F.rootsL + 0.45 ? [`Held ${w === 2 ? F.rootsTH : F.rootsT} s`, 'Can’t skate, but can still turn, pass and shoot.'] : ['Free', 'Not on the line.'] },
    puck: { time: [0, F.penguinT, F.penguinCd] },
  },
  cleric: {
    active: { time: [0, F.shieldT, F.shieldCd], up: 33, down: 16, who: 'Teammate', noWeight: 1, mate: 1, at: [5, 9], shapes: [{ ring: F.shieldAim, tag: F.shieldAim + ' m, aimed' }, { ring: F.shieldR, hot: 1, tag: F.shieldR + ' m' }],
      hit: (x, y) => { const d = len(x, y); return d <= F.shieldR ? ['Shielded', `${F.shieldT} s of holy light, for the one in her crosshair or else the nearest.`] : d <= F.shieldAim ? ['Only if aimed at', 'This far out, the crosshair has to be on them.'] : ['Too far', 'No shield, no cooldown.']; } },
    puck: { time: [0, 0, F.shieldCd], up: 13, down: 1.5, net: 12, shapes: [{ curve: 1, tag: 'curves to the near corner' }] },
    passive: { up: 5.4, down: 4.8, who: 'Opponent', noWeight: 1, at: [2, 2.2], shapes: [{ ring: F.silenceR, hot: 1, tag: F.silenceR + ' m' }],
      hit: (x, y) => len(x, y) <= F.silenceR ? ['Silenced', 'Their Y does nothing.'] : ['Free to cast', 'Outside her silence.'] },
  },
  rogue: {
    active: { time: [0.3, F.smokeT, F.smokeCd], up: 18.5, down: 2, who: 'Crosshair', mark: 'aim', noWeight: 1, at: [3, 10], shapes: [{ ring: F.smokeFar, tag: F.smokeFar + ' m' }],
      follow: (x, y) => { const k = Math.min(1, F.smokeFar / len(x, y)); return [x * k, y * k, F.smokeR]; },
      hit: (x, y) => len(x, y) <= F.smokeFar ? ['The smoke lands there', `A cloud ${F.smokeR * 2} m across for ${F.smokeT} s. A puck inside can’t be seen.`] : ['Lands short', `${F.smokeFar} m is as far as it goes.`] },
    puck: { time: [0, 0, F.smokeCd] },
    passive: { up: 3, down: 2.4, who: 'Puck carrier', noWeight: 1, face: 1, at: [0.9, 0.9], shapes: [{ ring: F.pickR, hot: 1, tag: F.pickR + ' m' }],
      hit: (x, y) => len(x, y) > F.pickR ? ['Safe', 'Too far away.'] : y < -0.35 ? ['Safe', 'He’s in front of them. It only works from beside or behind.'] : [F.pickP + '% a second', 'That’s the chance the puck hops onto his stick.'] },
  },
  monk: {
    active: { time: [0, F.flurryT, F.flurryCd], up: 2.9, down: 1.5, who: 'Puck', mark: 'puck', noWeight: 1, at: [-0.9, 1.1], shapes: [{ sector: F.flurryR, deg: 90, hot: 1, tag: F.flurryR + ' m' }],
      hit: (x, y) => len(x, y) <= F.flurryR && y >= 0 ? ['Knocked loose', 'Anywhere in the half circle, without aiming.'] : ['Missed', 'Behind him or out of reach.'] },
    puck: { time: [0, F.burstT, F.flurryCd] },
    passive: { up: 2.9, down: 1.2, who: 'Passing shot', mark: 'puck', noWeight: 1, at: [0.9, 1.2], shapes: [{ ring: F.tipR, x: 0.5, y: 0.85, hot: 1, tag: F.tipR + ' m' }],
      hit: (x, y) => len(x - 0.5, y - 0.85) <= F.tipR ? ['Tipped', 'Exactly to his crosshair on the net.'] : ['Goes by', 'Too far from his blade.'] },
  },
});
const man = (x, y, c, o) => `<g transform="translate(${x} ${-y})" opacity="${o || 1}"><path d="M.2 -.2L.55 -.82L.28 -.95" fill="none" stroke="#6b4426" stroke-width=".09" stroke-linecap="round" stroke-linejoin="round"/><ellipse rx=".45" ry=".3" fill="${c}"/><circle r=".2" fill="#fff" opacity=".85"/></g>`;
D.ability = (a, id) => {
  if (!a || !a.up) return '';
  const H = a.up + a.down, W = Math.max(H * 1.15, 5), f = H / 20, X = -W / 2, step = H > 30 ? 10 : H > 12 ? 5 : 1;
  let b = `<rect x="${X}" y="${-a.up}" width="${W}" height="${H}" class="ice"/>`;
  for (let y = step; y < a.up - f; y += step) b += `<path d="M${X} ${-y}h${W}" class="grid" stroke-width="${f * .06}"/><text x="${X + f * .4}" y="${-y - f * .25}" font-size="${f * .85}" class="gt">${y} m</text>`;
  if (a.net) b += `<path d="M${X} ${-a.net}h${W}" stroke="#c8202f" stroke-width="${f * .16}"/><rect x="-1.5" y="${-a.net - .9}" width="3" height=".9" fill="#fff" stroke="#c8202f" stroke-width="${f * .18}"/>`;
  for (const s of a.shapes || []) {
    const x = s.x || 0, y = s.y || 0, c = s.hot ? 'hot' : 'cool';
    const t = (tx, ty, an) => s.tag ? `<text x="${tx}" y="${ty}" font-size="${f}" text-anchor="${an || 'middle'}" class="tag">${esc(s.tag)}</text>` : '';
    if (s.ring) b += `<circle cx="${x}" cy="${-y}" r="${s.ring}" class="${c}" stroke-width="${f * .14}"/>` + t(x, -y - s.ring + f * 1.2);
    if (s.sector) { const r = s.sector, g = s.deg * Math.PI / 180, sx = Math.sin(g) * r, sy = -Math.cos(g) * r; b += `<path d="M0 0L${-sx} ${sy}A${r} ${r} 0 ${s.deg > 90 ? 1 : 0} 1 ${sx} ${sy}Z" class="hot" stroke-width="${f * .14}"/>` + t(0, -r + f * 1.2); }
    if (s.band) b += `<rect x="${-s.band / 2}" y="${-s.l}" width="${s.band}" height="${s.l}" class="hot" stroke-width="${f * .1}"/>` + t(s.band / 2 + f * .4, -s.l * .4, 'start');
    if (s.ghost) b += man(x, y, 'var(--blue)', .42) + t(x, f * 2.4);
    if (s.gap) b += `<path d="M0 ${f * 3.4}h${s.gap}" stroke="#16212b" stroke-width="${f * .08}"/>` + t(s.gap / 2, f * 4.7);
    if (s.curve) b += `<path d="M.5 -.85C3.6 -5 3.2 -9 1.2 -12" fill="none" stroke="#e0a21b" stroke-width="${f * .35}" stroke-linecap="round"/>` + t(3.3, -5, 'start');
  }
  b += man(0, 0, 'var(--blue)');
  if (a.hit) {
    const r = Math.max(f * .75, .3), m = a.mark;
    const body = m === 'puck' ? `<circle r="${f * .45}" fill="#12181d"/>` : m === 'aim' ? `<path d="M${-r} 0h${2 * r}M0 ${-r}v${2 * r}" stroke="#12181d" stroke-width="${f * .16}"/>`
      : m === 'net' ? `<rect x="-1.5" y="-.9" width="3" height="1.2" fill="#fff" stroke="#c8202f" stroke-width="${f * .2}"/>`
      : `<ellipse rx="${Math.max(.45, f * .55)}" ry="${Math.max(.3, f * .38)}" fill="var(${a.mate ? '--blue' : '--orange'})"/>` + (a.face ? '<path d="M0 -.6l.17 .25h-.34z" fill="var(--orange)"/>' : '');
    b += (a.follow ? `<circle class="cloud" r="${a.follow(1, 1)[2]}"/>` : '') +
      `<g class="drag" tabindex="0" role="slider" aria-label="${esc(a.who)}: drag, or use the arrow keys" aria-valuenow="0"><circle r="${f * 2}" fill="transparent"/>${body}<circle r="${f * 1.3}" class="halo" stroke-width="${f * .1}"/></g>`;
  }
  return `<figure class="ab" data-ab="${id}">${svg(`${X} ${-a.up} ${W} ${H}`, b, 'The ability from above, to scale')}` +
    (a.hit ? `<figcaption><p class="res" aria-live="polite"><b></b> <span></span></p><div class="row"><span>Drag the ${esc(a.who.toLowerCase())}.</span>${a.noWeight ? '' : seg('w', 'Opponent’s weight', WEIGHTS, 1)}</div></figcaption>` : '') + '</figure>';
};
D.wireAbility = (fig, a) => {
  if (!a || !a.hit) return;
  const s = fig.querySelector('svg'), g = fig.querySelector('.drag'), cloud = fig.querySelector('.cloud'), W = s.viewBox.baseVal;
  let [x, y] = a.at, w = 1;
  const put = () => {
    x = Math.max(W.x + .4, Math.min(W.x + W.width - .4, x)); y = Math.max(-a.down + .3, Math.min(a.up - .3, y));
    g.setAttribute('transform', `translate(${x} ${-y})`);
    if (cloud) { const c = a.follow(x, y); cloud.setAttribute('cx', c[0]); cloud.setAttribute('cy', -c[1]); }
    const r = a.hit(x, y, w); say(fig, r[0], r[1]); g.setAttribute('aria-valuetext', r.join('. '));
  };
  const to = e => { const p = new DOMPoint(e.clientX, e.clientY).matrixTransform(s.getScreenCTM().inverse()); x = p.x; y = -p.y; put(); };
  g.onpointerdown = e => { g.setPointerCapture(e.pointerId); to(e); };
  g.onpointermove = e => { if (g.hasPointerCapture(e.pointerId)) to(e); };
  g.onkeydown = e => {
    const k = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, 1], ArrowDown: [0, -1] }[e.key];
    if (k) { e.preventDefault(); x += k[0] * W.height / 40; y += k[1] * W.height / 40; put(); }
  };
  const bs = fig.querySelectorAll('[data-w]');
  bs.forEach(b => { b.onclick = () => { w = +b.dataset.w; bs.forEach(o => o.setAttribute('aria-pressed', o === b)); put(); }; });
  put();
};
// Wind-up, effect and cooldown on one bar.
D.time = t => {
  if (!t || !isFinite(t[2])) return '';
  const [a, b, c] = t, part = (x, k) => x >= .1 ? `<i class="${k}" style="width:${x / c * 100}%"></i>` : '';
  const words = [a >= .1 && a + ' s wind-up', b >= .5 && 'lasts ' + b + ' s', 'ready again after ' + c + ' s'].filter(Boolean).join(', ');
  return `<div class="time"><div class="bar">${part(a, 'wind')}${part(b, 'act')}</div><small>${words[0].toUpperCase() + words.slice(1)}</small></div>`;
};

// ---- the rink, from rink.gd, lying down: up the ice is to the right -------------------------------------------------
D.rink = (R, F) => {
  const w = R.HALF_W, l = R.HALF_L, g = R.GOAL_Z, b = R.BLUE_Z, e = R.END_DOT, n = R.NEUTRAL_DOT, f = R.FACEOFF_R;
  const four = p => [1, -1].flatMap(i => [1, -1].map(j => [p[1] * i, p[0] * j]));
  const dot = (p, r, c) => `<circle cx="${p[0]}" cy="${p[1]}" r="${r}" ${c}/>`;
  const net = i => `<path d="M${g * i} ${-R.CREASE_SIDE}L${(g - 1.3) * i} ${-R.CREASE_SIDE}Q${(g - R.CREASE_R * 1.15) * i} 0 ${(g - 1.3) * i} ${R.CREASE_SIDE}L${g * i} ${R.CREASE_SIDE}z" fill="#9cc8ee" stroke="#c8202f" stroke-width=".12"/><rect x="${i > 0 ? g : -g - R.NET_DEPTH}" y="${-R.NET_W / 2}" width="${R.NET_DEPTH}" height="${R.NET_W}" fill="#fff" stroke="#c8202f" stroke-width=".2"/>`;
  const t = (x, y, s, an) => `<text x="${x}" y="${y}" text-anchor="${an || 'middle'}">${s}</text>`;
  const layer = (k, s) => `<g data-l="${k}" hidden>${s}</g>`;
  const body = `<rect x="${-l}" y="${-w}" width="${2 * l}" height="${2 * w}" rx="${R.CORNER_R}" fill="#fbfdff" stroke="#7a4f2c" stroke-width=".7"/>
<path d="M0 ${-w}v${2 * w}" stroke="#c8202f" stroke-width=".4"/><path d="M${b} ${-w}v${2 * w}M${-b} ${-w}v${2 * w}" stroke="#1d56b8" stroke-width=".4"/><path d="M${g} ${-w + 2}v${2 * w - 4}M${-g} ${-w + 2}v${2 * w - 4}" stroke="#c8202f" stroke-width=".14"/>
<circle r="${f}" class="rl" style="stroke:#1d56b8"/><circle r=".45" fill="#1d56b8"/>${four(e).map(p => dot(p, .45, 'fill="#c8202f"') + dot(p, f, 'class="rl"')).join('')}${four(n).map(p => dot(p, .45, 'fill="#c8202f"')).join('')}${net(1)}${net(-1)}` +
    layer('size', `<path d="M${-l + 2} 11.6H${l - 2}" class="dim"/>` + t(0, 11, 2 * l + ' m') + `<path d="M-14 ${-w + 1}V${w - 1}" class="dim"/>` + t(-13.4, -11, 2 * w + ' m', 'start') + t(g - 3.4, -3, `net ${R.NET_W} x ${R.NET_H} m`, 'end')) +
    layer('face', [[0, 0], ...four(e)].map(p => dot(p, 1.5, 'class="lay"')).join('') + t(0, -6.2, 'after a goal') + t(e[1], .6, 'after a catch') + t(-e[1], .6, 'after a catch')) +
    layer('back', [-1, 1].map(j => dot([-e[1], e[0] * j], 1.5, 'class="lay"') + dot([e[1], e[0] * j], 1.5, 'class="lay o"')).join('') + t(-e[1] + .5, .6, 'blue comes back') + t(e[1] - .5, .6, 'orange comes back')) +
    layer('goalie', `<path d="M${g} ${-F.roam}A${F.roam} ${F.roam} 0 0 0 ${g} ${F.roam}" class="lay"/>` + t(g - 5.2, -7, `${F.roam} m: loose pucks`) + `<path d="M${g - F.cutOut} -1.6v3.2" stroke="#d9600f" stroke-width=".6"/>` + t(g - F.cutOut - .7, 3.8, `${F.cutOut} m: cuts the angle`));
  return `<figure class="rinkfig">${svg(`${-l - 1} ${-w - 1} ${2 * l + 2} ${2 * w + 2}`, body, `The rink from above, ${2 * l} by ${2 * w} metres`)}
<figcaption class="seg" role="group" aria-label="Show on the rink">${[['size', 'Sizes'], ['face', 'Faceoffs'], ['back', 'Coming back'], ['goalie', 'Goalie’s range']].map(([k, n], i) => `<button type="button" data-lay="${k}" aria-pressed="${!i}">${n}</button>`).join('')}</figcaption></figure>`;
};
D.wireRink = fig => {
  const show = k => { fig.querySelectorAll('[data-l]').forEach(g => g.toggleAttribute('hidden', g.dataset.l !== k)); fig.querySelectorAll('[data-lay]').forEach(b => b.setAttribute('aria-pressed', b.dataset.lay === k)); };
  fig.querySelectorAll('[data-lay]').forEach(b => { b.onclick = () => show(b.dataset.lay); }); show('size');
};

// ---- the shot meter: hold it, let go ------------------------------------------------------------------------------------
D.meter = () => `<figure class="tool meter"><button type="button" class="hold">Hold to shoot</button><div class="mbar"><i></i></div><div class="mlab"><span>Tap: snap</span><span>Part way: wrist</span><span>Top: slap</span></div><p class="res" aria-live="polite"><b>Try it.</b> <span>Press and hold, then let go. Space works too.</span></p></figure>`;
D.wireMeter = (fig, F) => {
  const b = fig.querySelector('.hold'), bar = fig.querySelector('i'), all = F.meterUp + F.meterDown;
  let t0 = 0, raf = 0;
  const lvl = t => t < F.meterUp ? t / F.meterUp : Math.max(0, 1 - (t - F.meterUp) / F.meterDown), now = () => (performance.now() - t0) / 1000;
  const tick = () => { const t = now(); bar.style.width = lvl(t) * 100 + '%'; bar.classList.toggle('ember', t >= F.meterUp); if (t >= all) end(); else raf = requestAnimationFrame(tick); };
  const start = () => { if (t0) return; t0 = performance.now(); b.classList.add('on'); say(fig, 'Winding up', '…'); raf = requestAnimationFrame(tick); };
  const end = () => {
    if (!t0) return;
    const t = now(); t0 = 0; cancelAnimationFrame(raf); b.classList.remove('on'); bar.style.width = lvl(t) * 100 + '%';
    if (t >= all) say(fig, 'Fake', 'Held to the bottom: nothing leaves the stick and you keep the puck.');
    else if (t < F.snapTap) say(fig, 'Snap shot', `Let go within ${F.snapTap} s. The slowest shot, but it leaves at once.`);
    else if (t < F.meterUp) say(fig, 'Wrist shot', `${Math.round(lvl(t) * 100)}% of the meter. You keep skating while it charges.`);
    else say(fig, 'Slap shot', 'The hardest shot, but it slows you down and the goalie sees it coming.');
  };
  b.onpointerdown = e => { b.setPointerCapture(e.pointerId); start(); }; b.onpointerup = b.onpointercancel = end;
  b.onkeydown = e => { if (e.code === 'Space' || e.code === 'Enter') { e.preventDefault(); if (!e.repeat) start(); } };
  b.onkeyup = b.onblur = end; b.oncontextmenu = e => e.preventDefault();
};

// ---- body checks: how bad it can get ---------------------------------------------------------------------------------------
const LADDER = ['Bounces off', 'Stumbles', 'Knocked back', 'Knocked down', 'Explodes'];
D.checks = () => `<figure class="tool checks"><div class="row"><span>A</span>${seg('me', 'Your weight', WEIGHTS, 2)}<span>hits a</span>${seg('it', 'Their weight', WEIGHTS, 0)}</div><ol class="ladder">${LADDER.map((l, i) => `<li>${l}${i === 2 ? '<small>from here up the puck comes loose</small>' : ''}</li>`).join('')}</ol><p class="res"><b></b> <span></span></p></figure>`;
D.wireChecks = fig => {
  const v = { me: 2, it: 0 };
  const put = () => {
    fig.querySelectorAll('.ladder li').forEach((li, i) => li.classList.toggle('no', i > (v.me < v.it ? 3 : 4)));
    for (const k in v) fig.querySelectorAll(`[data-${k}]`).forEach(b => b.setAttribute('aria-pressed', +b.dataset[k] === v[k]));
    if (v.me < v.it) say(fig, 'Never explodes a bigger skater.', 'At most it knocks them down.');
    else if (v.me > v.it) say(fig, 'The bigger skater has the edge.', 'The harder the hit, the further right it lands.');
    else say(fig, 'An even match.', 'It takes a big hit to knock down and a huge one to explode.');
  };
  for (const k in v) fig.querySelectorAll(`[data-${k}]`).forEach(b => { b.onclick = () => { v[k] = +b.dataset[k]; put(); }; });
  put();
};

// ---- the goalie's five saves ---------------------------------------------------------------------------------------------------
const SAVES = [['Glove', 'Right stick up-left. The only limb that catches the puck.', -.95, 1.15], ['Blocker', 'Right stick up-right. Turns the puck away to the corner.', .95, 1.15],
  ['Left pad', 'Right stick down-left. Kicked out along the ice.', -1.05, .22], ['Right pad', 'Right stick down-right. Kicked out along the ice.', 1.05, .22], ['Five-hole', 'Right stick straight down. The pads close.', 0, .22]];
D.saves = R => {
  const w = R.NET_W, h = R.NET_H;
  let mesh = '';
  for (let x = -w / 2 + .15; x < w / 2; x += .15) mesh += `M${x.toFixed(2)} 0v${-h}`;
  for (let y = .15; y < h; y += .15) mesh += `M${-w / 2} ${-y.toFixed(2)}h${w}`;
  return `<figure class="tool saves">${svg(`${-w / 2 - .3} ${-h - .2} ${w + .6} ${h + .42}`, `<rect x="${-w / 2 - .3}" y="${-h - .2}" width="${w + .6}" height="${h + .42}" fill="#e9eef1"/><rect x="${-w / 2 - .3}" y="0" width="${w + .6}" height=".25" fill="#fff"/><path d="${mesh}" stroke="#9aa9b5" stroke-width=".008"/><path d="M${-w / 2} 0V${-h}H${w / 2}V0" fill="none" stroke="#c8202f" stroke-width=".09"/>
<g fill="#33404b"><path d="M-.42 -.5Q-.52 -1.15 -.2 -1.22H.2Q.52 -1.15 .42 -.5Z"/><circle cy="-1.34" r=".16"/><path d="M-.35 -1.05Q-.75 -.95 -.68 -.65" fill="none" stroke="#33404b" stroke-width=".17" stroke-linecap="round"/><path d="M.35 -1.05Q.75 -.95 .68 -.65" fill="none" stroke="#33404b" stroke-width=".17" stroke-linecap="round"/></g><g fill="#fff" stroke="#33404b" stroke-width=".025"><path d="M-.5 0Q-.46 -.62 -.36 -.64H-.14L-.1 0Z"/><path d="M.5 0Q.46 -.62 .36 -.64H.14L.1 0Z"/></g>
${SAVES.map((s, i) => `<g class="sv" data-s="${i}" tabindex="0" role="button" aria-label="${s[0]}"><circle cx="${s[2]}" cy="${-s[3]}" r=".19"/><text x="${s[2]}" y="${-s[3] + .05}" text-anchor="middle" font-size=".14">${i + 1}</text></g>`).join('')}`, 'The net with the five saves')}<figcaption><p class="res" aria-live="polite"><b></b> <span></span></p><div class="row">${seg('sv', 'Save', SAVES.map(s => s[0]), 0)}</div></figcaption></figure>`;
};
D.wireSaves = fig => {
  const gs = fig.querySelectorAll('.sv'), bs = fig.querySelectorAll('[data-sv]');
  const go = i => { gs.forEach((g, j) => g.classList.toggle('on', i === j)); bs.forEach((b, j) => b.setAttribute('aria-pressed', i === j)); say(fig, SAVES[i][0], SAVES[i][1]); };
  gs.forEach((g, i) => { g.onclick = g.onpointerenter = g.onfocus = () => go(i); }); bs.forEach((b, i) => { b.onclick = () => go(i); }); go(0);
};

// ---- dangles: the puck round the body, from above ------------------------------------------------------------------------------
const DG = [[/toe drag/i, 'M34 26C40 38 30 50 14 46', 'The puck pulled in close'], [/across/i, 'M34 26Q0 12 -34 26', 'The puck from forehand to backhand'], [/shield/i, 'M34 26C20 8 -24 8 -40 44', 'The puck on the far side of the body'],
  [/legs/i, 'M16 18C8 44 -2 70 0 98', 'The puck between the legs'], [/fake/i, 'M34 26L34 8L34 26Q0 14 -32 32', 'A fake, then the puck moves']];
D.dangle = name => {
  const d = DG.find(x => x[0].test(name));
  return d ? svg('-60 -10 120 120', `<ellipse cy="60" rx="27" ry="17" fill="var(--blue)"/><circle cy="60" r="11" fill="#fff" opacity=".85"/><path d="M14 52L34 28" stroke="#6b4426" stroke-width="5" stroke-linecap="round"/><path d="${d[1]}" class="path"/><circle r="5.5" class="pk"><animateMotion dur="2s" repeatCount="indefinite" keyPoints="0;1;1" keyTimes="0;.45;1" calcMode="linear" path="${d[1]}"/></circle>`, d[2], 'dg') : '';
};

// ---- the gamepad: which buttons a cell of the controls table names ------------------------------------------------------------
const PAD = { LT: [112, 26, 'r'], LB: [112, 58, 'b'], RT: [388, 26, 'r'], RB: [388, 58, 'b'], 'Left stick': [132, 138, 's'], L3: [132, 138, 's'], 'Right stick': [308, 208, 's'], R3: [308, 208, 's'],
  Y: [376, 104, 'c'], X: [342, 138, 'c'], B: [410, 138, 'c'], A: [376, 172, 'c'], Start: [288, 128, 'm'], Back: [212, 128, 'm'] };
D.padKeys = cell => {
  const t = FB.plain(cell), c = t.replace(/\([^)]*\)/g, ''), k = [];
  for (const n of ['Left stick', 'Right stick']) if (new RegExp(n, 'i').test(c)) k.push(n);
  for (const n of ['LT', 'RT', 'LB', 'RB', 'L3', 'R3', 'Start', 'Back']) if (new RegExp('\\b' + n + '\\b').test(c)) k.push(n);
  for (const n of 'ABXY') if (new RegExp('(^|[\\s,/])' + n + '(?=$|[\\s,;/])').test(c)) k.push(n);
  return k;
};
D.pad = () => {
  const col = { A: '#2f8a3e', B: '#c8202f', X: '#1d56b8', Y: '#c98a0c' }, done = new Set();
  const keys = Object.entries(PAD).map(([k, [x, y, t]]) => {
    if (done.has(x + ',' + y)) return '';
    done.add(x + ',' + y);
    const same = Object.keys(PAD).filter(j => PAD[j][0] === x && PAD[j][1] === y);
    const s = t === 'r' ? `<path d="M${x - 42} ${y + 12}q4 -32 42 -32t42 32z"/><text x="${x}" y="${y + 7}">${k}</text>`
      : t === 'b' ? `<rect x="${x - 48}" y="${y - 13}" width="96" height="24" rx="11"/><text x="${x}" y="${y + 5}">${k}</text>`
      : t === 's' ? `<circle cx="${x}" cy="${y}" r="33"/><circle cx="${x}" cy="${y}" r="20" class="cap"/>`
      : t === 'c' ? `<circle cx="${x}" cy="${y}" r="17" style="--c:${col[k]}" class="face"/><text x="${x}" y="${y + 5.5}" class="on">${k}</text>` : `<rect x="${x - 15}" y="${y - 8}" width="30" height="16" rx="8"/>`;
    return `<g class="key" data-k="${same.join('|')}" tabindex="0" role="button" aria-label="${same[0]}">${s}</g>`;
  }).join('');
  return `<svg viewBox="0 0 500 330" class="pad" role="group" aria-label="Gamepad"><path class="shell" d="M96 72C150 60 350 60 404 72C446 84 474 156 484 238C492 306 448 336 412 296L366 252H134L88 296C52 336 8 306 16 238C26 156 54 84 96 72Z"/><path class="dp" d="M181 186h22v22h22v22h-22v22h-22v-22h-22v-22h22z"/>${keys}</svg>`;
};
})();
