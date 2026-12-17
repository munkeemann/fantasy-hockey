// The design page: reads the documents, builds each part from them and keeps itself current (see index.html's header).
(function () {
'use strict';
const D = FBD, esc = FB.esc, $ = (s, r) => (r || document).querySelector(s), $$ = (s, r) => [...(r || document).querySelectorAll(s)];
const main = $('#main'), file = location.protocol === 'file:', ROOT = '../../';
const store = { get(k) { try { return JSON.parse(localStorage.getItem('frostbreak.' + k)); } catch (e) { return null; } }, set(k, v) { try { localStorage.setItem('frostbreak.' + k, JSON.stringify(v)); } catch (e) { /* private window: nothing is kept */ } } };
// Text and 3D files can't be read from a page opened as a file, so there they come from GitHub. Pictures always can.
// (The same from design.bat's local server: some antivirus programs stall a model over plain local http.)
const home = /^(127\.0\.0\.1|localhost)$/.test(location.hostname);
// The page as one file (tools/design_one_file.py) has the text, pictures and models in it; the rest is on GitHub.
const pack = window.FBPACK, made = {};
function packed(p) {
  if (!made[p]) { const [kind, b] = pack.files[p]; pack.files[p][1] = ''; made[p] = URL.createObjectURL(new Blob([Uint8Array.from(atob(b), c => c.charCodeAt(0))], { type: kind })); }
  return made[p];
}
// Other people read it (that file, or the page online, #322): no Decisions, no picking of sounds.
const shared = window.FBSHARED = !!pack || !(file || home);
const asset = (p, fetched) => pack && pack.files[p] ? packed(p) : pack || (file || home) && fetched ? FB.RAW + p : ROOT + p;
const portrait = l => pack ? asset('docs/design/portraits/' + l + '.webp') : 'portraits/' + l + '.webp';
let S = null; // everything read: { game, idx, docs, classes, roles, F, R, by, extra }

// ---- reading ---------------------------------------------------------------------------------------------------------
let offline = '';
async function read(p) {
  if (pack) return pack.texts[p];
  try { const r = await fetch((file ? FB.RAW : ROOT) + p, { cache: 'no-cache' }); if (!r.ok) throw Error(r.status + ' ' + p); const t = await r.text(); store.set('doc.' + p, t); return t; }
  catch (e) { const t = store.get('doc.' + p); if (t) { offline = 'GitHub can’t be reached, so this is the copy from your last visit.'; return t; } throw e; }
}
async function load() {
  offline = '';
  const [game, readme, gd] = await Promise.all(['docs/GAME_DESIGN.md', 'docs/classes/README.md', 'scripts/sim/rink.gd'].map(read));
  const idx = FB.parseDoc(readme, 'docs/classes/'), { classes, roles } = FB.classIndex(idx);
  const texts = await Promise.all(classes.map(c => read(`docs/classes/${c.id}.md`)));
  return [game, readme, gd, ...texts];
}
function digest(T) {
  const [game, readme, gd, ...texts] = T, s = { key: T.join('\u0000'), game: FB.parseDoc(game, 'docs/'), idx: FB.parseDoc(readme, 'docs/classes/'), docs: {} };
  Object.assign(s, FB.classIndex(s.idx));
  const ct = {}; s.classes.forEach((c, i) => { ct[c.id] = texts[i]; s.docs[c.id] = FB.parseDoc(texts[i], 'docs/classes/'); c.looks = FB.looksOf(s.docs[c.id]); c.hidden = /hidden/i.test(c.where) || /^\W*(planned|gone|dropped|hidden)/i.test(FB.plain(c.where)); });
  s.F = FB.facts({ game, classes: ct }).F; s.R = FB.rink(gd);
  Object.assign(s, FB.claim(s.game));
  const short = FB.allTables(s.game).find(t => t.head[0] === 'Class' && /Active/.test(t.head[1]));
  for (const c of s.classes) {
    const row = short && short.rows.find(r => new RegExp('classes/' + c.id + '\\.md').test(r[0])), cut = x => { const i = x.search(/; with the puck,? /); return i < 0 ? [x, ''] : [x.slice(0, i), x.slice(i).replace(/^; with the puck,? /, '')]; };
    c.say = { active: '', puck: '', passive: '' };
    if (row) { const a = cut(row[1]), p = cut(row[2]); c.say = { active: a[0], puck: a[1] || p[1], passive: p[0] }; }
  }
  s.title = {}; FB.VIEWS.concat(s.extra).forEach(v => { s.title[v.id] = v.name; });
  return s;
}

// ---- text -------------------------------------------------------------------------------------------------------------
const ctx = d => ({ refs: d.refs, dir: d.dir, asset, link: u => {
  if (/^https?:|^#/.test(u)) return u;
  const [p, h] = FB.join(d.dir, u).split('#'), m = p.match(/^docs\/classes\/([\w-]+)\.md$/);
  if (m) return m[1] === 'README' ? '#/classes' : '#/classes/' + m[1] + (h ? '/' + h : '');
  if (p === 'docs/GAME_DESIGN.md') return '#/document' + (h ? '/' + h : '');
  return /\.(html|jpe?g|png)$/.test(p) ? asset(p) : FB.GH + '/blob/master/' + p + (h ? '#' + h : '');
} });
const G = () => ctx(S.game);
const T = (t, d) => FB.inline(t, d ? ctx(d) : G());
const H = (b, d) => FB.html(b, d ? ctx(d) : G());
const head = t => t.replace(/^\d+\.\s*/, '').replace(/\s*\((ticket|PR)s? \d+\)/g, '');
const capital = s => s.replace(/^(\*\*)?([a-z])/, (m, a, b) => (a || '') + b.toUpperCase());
const pics = list => `<div class="pics">${list.map(([p, t]) => `<button type="button" class="pic" data-pic="${p}" data-alt="${esc(t)}"><img loading="lazy" src="${asset(p)}" alt=""><span>${esc(t)}</span></button>`).join('')}</div>`;
const body = (s, lvl, d) => H(s.body, d) + s.subs.map(x => `<h${lvl}>${T(head(x.text), d)}</h${lvl}>` + body(x, Math.min(lvl + 1, 6), d)).join('');
function sections(list, extra, d) { // [{s, before, after}] as sections with a contents list beside them
  return `<div class="sides"><nav class="toc" aria-label="On this part">${list.map(s => `<a href="#" data-to="${s.id}">${T(head(s.text), d)}</a>`).join('')}</nav><div>` +
    list.map(s => { const x = (extra && extra(s)) || {}; const gone = /\bgone\)/i.test(s.text);
      return `<section class="sec prose" id="${s.id}">` + (gone ? `<details class="fold"><summary>${T(head(s.text), d)}</summary>${body(s, 3, d)}</details>` : `<h2>${T(head(s.text), d)}</h2>${x.before || ''}${body(s, 3, d)}${x.after || ''}`) + '</section>'; }).join('') + '</div></div>';
}
const viewer = (id, look, say) => `<div class="view" data-view="${id}"><img src="${portrait(look)}" alt=""><p class="say">${say || 'Drag to turn'}</p></div>`;
const viewers = {};
async function mount(id, opt) {
  const box = $(`[data-view="${id}"]`); if (!box) return;
  const wait = new IntersectionObserver(async e => {
    if (!e[0].isIntersecting) return; wait.disconnect();
    $('.say', box).textContent = 'Loading the model…';
    try { viewers[id] = await FBV.open(box, { asset, ...opt }); const i = $('img', box); if (i) i.remove(); $('.say', box).textContent = 'Drag to turn'; }
    catch (e) { $('.say', box).textContent = 'The 3D model couldn’t load. It needs an internet connection.'; }
  }, { rootMargin: '150px' });
  wait.observe(box);
}
const press = (btns, b) => btns.forEach(o => o.setAttribute('aria-pressed', o === b));

// ---- the parts ------------------------------------------------------------------------------------------------------------
const PARTS = {
  home() {
    const s = S.by.home[0], q = s.body.find(b => b.t === 'quote'), rest = s.body.filter(b => b !== q), first = rest.find(b => b.t === 'list');
    const news = statusTable(), n = k => news.filter(r => r.k === k).length, play = S.classes.filter(c => !c.hidden);
    return { html: `<section class="hero" style="background-image:url(${asset('docs/rink/tavern_match_broadcast.png')})"><div><h1>Frostbreak</h1><p>${first ? FB.plain(first.items[0].kids[0].text).split('. ').slice(0, 2).join('. ').replace(/\.?$/, '.') : ''}</p></div></section>
<ul class="facts"><li><a href="#/classes"><b>${play.length}</b>classes to play</a></li><li><a href="#/arenas"><b>${arenaItems().filter(a => /^The (?!rink|ice)/i.test(a.name)).length}</b>arenas</a></li><li><a href="#/next"><b>${n('review')}</b>being built now</a></li><li><a href="#/campaign"><b>32</b>teams after the crown, the next big plan</a></li>${shared ? '' : `<li><a href="#/decide"><b>${questions().length}</b>waiting for your yes or no</a></li>`}</ul>
<h2>Pick a skater</h2><div class="line">${play.map(c => `<a href="#/classes/${c.id}"><img src="${portrait(c.looks.realm[0])}" alt="">${esc(c.name)}</a>`).join('')}</div>
<div class="two"><div class="prose">${first ? `<h2>The idea</h2>` + H([{ ...first, items: first.items.slice(1) }]) : ''}<h2>About the document</h2>${H(S.game.intro)}</div><div class="prose"><h2>Where it came from</h2>${q ? H([q]) : ''}${H(rest.filter(b => b !== first))}</div></div>` };
  },
  classes(id) { return id ? classPage(id) : classGrid(); },
  controls() {
    const s = S.by.controls[0];
    const pads = s.subs.map(x => [x, FB.tableWith(x.body, /Gamepad/)]).filter(x => x[1]);
    const rest = s.subs.map(x => `<section class="sec prose" id="${x.id}"><h2>${T(head(x.text))}</h2>${H(x.body)}</section>`).join('');
    return { html: `<h1>Controls</h1><p class="lede">Press a button on the pad to see what it does.</p><div class="row seg">${pads.map(([x], i) => `<button type="button" data-tab="${i}" aria-pressed="${!i}">${i ? 'In goal' : 'Skating'}</button>`).join('')}</div>
<div class="padbox"><div>${D.pad()}</div><div class="does" aria-live="polite"></div></div>${H(s.body)}${rest}`, wire() {
      let tab = 0, cur = 'A';
      const rows = () => pads[tab][1].rows.map((r, i) => ({ r, i, k: D.padKeys(r[1]) }));
      const show = key => {
        cur = key; const names = key.split('|'), hit = rows().filter(x => x.k.some(k => names.includes(k)));
        $$('.key').forEach(k => { const on = k.dataset.k.split('|').some(x => names.includes(x)); k.classList.toggle('lit', on); });
        $('.does').innerHTML = `<h2>${esc(names.join(' and '))}</h2>` + (hit.length ? `<ul>${hit.map(x => `<li><b>${T(x.r[0])}</b><br><small>${T(x.r[1])}. Keyboard and mouse: ${T(x.r[2])}</small></li>`).join('')}</ul>` : '<p>Nothing here.</p>');
        $$('tr.lit').forEach(t => t.classList.remove('lit'));
        const tb = $(`#${CSS.escape(pads[tab][0].id)} tbody`); hit.forEach(x => tb && tb.rows[x.i] && tb.rows[x.i].classList.add('lit'));
      };
      $$('.key').forEach(k => { k.onclick = () => show(k.dataset.k); k.onkeydown = e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); show(k.dataset.k); } }; });
      const bs = $$('[data-tab]'); bs.forEach(b => { b.onclick = () => { tab = +b.dataset.tab; press(bs, b); show(cur); }; });
      show(cur);
    } };
  },
  play() {
    const s = S.by.play[0], dang = FB.allTables(S.game).find(t => /^Dangle$/.test(t.head[0]));
    const X = [
      [/shooting/i, () => ({ before: D.meter(), after: pics([['docs/match/shot_player.jpg', 'A shot, from behind the shooter'], ['docs/skaters/shot_windups.jpg', 'The three wind-ups']]) })],
      [/crosshair/i, () => ({ after: pics([['docs/match/drill_arcs_side.jpg', 'Shots drawn from the side'], ['docs/match/dev_overlays_player.jpg', 'The shot’s path, with the developer overlays on']]) })],
      [/body check/i, () => ({ before: D.checks(), after: pics([['docs/match/burst_close.jpg', 'A check that explodes its target'], ['docs/match/pin_close.jpg', 'Pinned to the boards']]) })],
      [/stick check/i, () => ({ after: pics([['docs/match/stick_close.jpg', 'A stick check knocks the puck loose'], ['docs/skaters/block.jpg', 'Down on one knee to block']]) })],
      [/deke/i, () => ({ before: dang ? `<div class="dgs wide">${dang.rows.map(r => `<div>${D.dangle(r[0])}<h4>${T(r[0].replace(/\*\*/g, ''))}</h4></div>`).join('')}</div>` : '' })],
      [/goalie/i, () => ({ before: D.saves(S.R), after: pics([['docs/skaters/goalies.jpg', 'Both goalies and their five saves'], ['docs/match/shot_net.jpg', 'What the shooter sees']]) })],
      [/faceoff/i, () => ({ before: D.rink(S.R, S.F), after: pics([['docs/match/faceoff_end_player.jpg', 'An end-zone faceoff'], ['docs/match/faceoff_end_broadcast.jpg', 'The same faceoff from the stands']]) })],
      [/skating/i, () => ({ after: pics([['docs/match/carry_player.jpg', 'Carrying the puck up the ice'], ['docs/match/tracks_tavern.jpg', 'Skates leave tracks in the ice']]) })],
    ];
    return { html: `<h1>On the ice</h1>${H(s.body)}` + sections(s.subs, x => { const f = X.find(e => e[0].test(x.text)); return f && f[1](); }), wire() {
      const on = (q, f) => $$(q).forEach(f); on('.meter', f => D.wireMeter(f, S.F)); on('.checks', D.wireChecks); on('.saves', D.wireSaves); on('.rinkfig', D.wireRink);
    } };
  },
  arenas() {
    const s = S.by.arenas[0];
    const A = [[/rink/i, ['docs/rink/top.jpg', 'docs/rink/circle.jpg', 'docs/rink/net.jpg'], []],
      [/castle/i, ['docs/rink/broadcast.jpg', 'docs/rink/behind.jpg', 'docs/rink/corner.jpg', 'docs/match/carry_end.jpg'], [['Gatehouse', 'assets/rink/props/gatehouse.glb'], ['Keep', 'assets/rink/props/keep.glb'], ['Tower', 'assets/rink/props/tower.glb'], ['Brazier', 'assets/rink/props/brazier.glb']]],
      [/alehouse|tavern/i, ['docs/rink/tavern_hall.png', 'docs/rink/tavern_floor.png', 'docs/rink/tavern_player.png', 'docs/rink/tavern_game_broadcast.png'], [['Bar', 'assets/rink/tavern/props/bar_counter.glb'], ['Fireplace', 'assets/rink/tavern/props/fireplace.glb'], ['Kegs', 'assets/rink/tavern/props/barrel_rack.glb'], ['Long table', 'assets/rink/tavern/props/long_table.glb']]],
      [/elven/i, ['docs/rink/elven_avenue.png', 'docs/rink/elven_falls.png', 'docs/rink/elven_above.png', 'docs/rink/elven_game_broadcast.png'], [['Great tree', 'assets/rink/elven/props/great_tree.glb'], ['Gallery', 'assets/rink/elven/props/gallery_bay.glb'], ['Archway', 'assets/rink/elven/props/archway.glb'], ['Lantern', 'assets/rink/elven/props/lantern_post.glb']]],
      [/\bice\b/i, ['docs/match/tracks_top.jpg', 'docs/ui/settings_ice_1280x800.png'], []]];
    const used = new Set(), items = arenaItems();
    const html = items.map((a, i) => {
      const x = A.find(e => !used.has(e) && e[0].test(a.name)); if (x) used.add(x);
      const rest = `<h2>${esc(a.name)}</h2><div class="prose">${H([{ t: 'p', text: a.text }, ...a.kids])}</div>`;
      if (!x) return `<section class="sec">${rest}</section>`;
      const props = x[2].length ? `<h3>Look at it in 3D</h3><div class="view" data-view="arena${i}"><p class="say">Drag to turn</p></div><div class="row seg">${x[2].map((p, j) => `<button type="button" data-prop="${p[1]}" data-for="arena${i}" aria-pressed="${!j}">${p[0]}</button>`).join('')}</div>` : '';
      return `<section class="arena"><div><button type="button" class="pic big" data-pic="${x[1][0]}" data-alt="${esc(a.name)}"><img src="${asset(x[1][0])}" alt="${esc(a.name)}"></button>${/rink/i.test(a.name) ? D.rink(S.R, S.F) : pics(x[1].slice(1).map(p => [p, '']))}</div><div>${rest}${props}</div></section>`;
    }).join('');
    return { html: `<h1>Arenas</h1>${html}${s.subs.map(x => `<h2>${T(x.text)}</h2>` + body(x, 3)).join('')}`, wire() {
      $$('.rinkfig').forEach(D.wireRink);
      $$('.arena .view').forEach(v => { const id = v.dataset.view, bs = $$(`[data-for="${id}"]`); mount(id, { model: bs[0].dataset.prop }); bs.forEach(b => { b.onclick = () => { press(bs, b); viewers[id] && viewers[id].show({ model: b.dataset.prop }); }; }); });
    } };
  },
  modes() { const s = S.by.modes[0]; return { html: `<h1>Modes</h1>${H(s.body)}` + sections(s.subs, x => ({ after: /match/i.test(x.text) ? pics([['docs/ui/lobby_one_1920x1080.jpg', 'The join screen: one person picking a class'], ['docs/ui/lobby_1280x800.jpg', 'Four people at once, on the Steam Deck']]) : /practice/i.test(x.text) ? pics([['docs/ui/oak_practice_1280x800.png', 'Practice: pick a drill and a class']]) : '' })) }; },
  look() {
    return { html: '<h1>Look and sound</h1>' + sections(S.by.look, s => ({ after: /art/i.test(s.text) ? pics([['docs/skaters/team_colours.jpg', 'Every body in both team colours'], ['docs/ui/oak_front_1280x800.png', 'The menus: oak and ice'], ['docs/ui/cooldown_icons.png', 'The ability symbols'], ['docs/concept/paladin_smite.jpg', 'Concept: the Paladin’s smite'], ['docs/concept/druid_roots.jpg', 'Concept: the Druid’s roots'], ['docs/concept/rogue.jpg', 'Concept: the Rogue']]) : /sound/i.test(s.text) ? `<p><a href="#/sounds">Hear every sound${shared ? '' : ' and pick your favourites'}</a></p>` : '' })) };
  },
  campaign() { const s = S.by.campaign[0]; return { html: `<h1>${T(head(s.text))}</h1><div class="prose">${H(s.body)}</div>` + sections(s.subs) }; },
  next() {
    const rows = statusTable(), K = [['', 'Everything'], ['plan', 'Planned'], ['review', 'In progress'], ['now', 'In the game'], ['gone', 'Gone']].filter(k => !k[0] || rows.some(r => r.k === k[0]));
    const big = S.by.next.filter(s => !FB.tableWith(s.body, /Status/)), first = S.by.next.find(s => FB.tableWith(s.body, /Status/)), start = '';
    return { html: `<h1>What’s next</h1><div class="seg filter">${K.map(([k, n]) => `<button type="button" data-k="${k}" aria-pressed="${k === start}">${n} ${k ? rows.filter(r => r.k === k).length : rows.length}</button>`).join('')}</div>
<ul class="news">${rows.map(r => `<li data-s="${r.k}"><b class="st ${r.k}">${esc(r.s)}</b><span>${T(r.what)} <small>${T(r.id)}</small></span></li>`).join('')}</ul>
${first ? `<div class="prose">${H(first.body.filter(b => !(b.t === 'table' && /Status/.test(b.head.join()))))}</div>` : ''}` + big.map(s => `<h1 style="margin-top:1.2em">${T(head(s.text))}</h1><div class="prose">${H(s.body)}</div>` + sections(s.subs)).join(''), wire() {
      const bs = $$('[data-k]'), go = b => { press(bs, b); $$('.news li').forEach(l => { l.hidden = b.dataset.k && l.dataset.s !== b.dataset.k; }); };
      bs.forEach(b => { b.onclick = () => go(b); }); go(bs.find(b => b.dataset.k === start));
    } };
  },
  decide() {
    const s = S.by.decide[0], Q = questions(), A = store.get('answers') || {};
    let group = null, html = '';
    for (const q of Q) { if (q.group !== group) { html += (group ? '</ul>' : '') + `<h2 id="${FB.slug(q.group)}">${T(q.group, q.d)}</h2><ul class="ask">`; group = q.group; }
      const a = A[q.key] || {}; html += `<li data-q="${q.key}"><div>${H([{ t: 'list', items: [{ check: null, kids: q.kids }] }], q.d).replace(/^<ul><li>|<\/li><\/ul>$/g, '')}</div><div><div class="seg" role="group" aria-label="Your answer">${['Yes', 'No'].map(v => `<button type="button" data-a="${v}" aria-pressed="${a.a === v}">${v}</button>`).join('')}</div><textarea rows="1" placeholder="Note" aria-label="Note">${esc(a.n || '')}</textarea></div></li>`; }
    const lead = []; for (const b of s.body) { if (b.t === 'list') break; lead.push(b); }
    return { html: `<h1>Decisions</h1><div class="lede">${H(lead.slice(0, -1))}</div><p class="note">${FBS.on ? 'Your answers are saved beside the game, where Claude can read them.' : 'Your answers stay in this browser. Copy them and paste them to Claude when you’re done.'}</p>${html}</ul><div class="sticky"><span id="count"></span><button type="button" class="go" id="copy">Copy my answers</button></div>`, wire() {
      let later = 0, failed = false;
      const keep = async () => { const d = {}; Q.forEach(q => { const a = A[q.key]; if (a && (a.a || a.n)) d[q.key] = { ...a, q: FB.plain(q.text) }; }); failed = !(await FBS.save('answers', d)); count(); };
      const count = () => { const n = Q.filter(q => A[q.key] && (A[q.key].a || A[q.key].n)).length; $('#count').textContent = n ? `${n} of ${Q.length} answered` + (!FBS.on ? '' : failed ? '. Not saved: is the design.bat window still open?' : ', saved. Ask Claude to read them.') : `${Q.length} questions, none answered yet`; };
      $$('[data-q]').forEach(li => { const k = li.dataset.q, bs = $$('[data-a]', li), save = v => { A[k] = { ...A[k], ...v }; store.set('answers', A); count(); clearTimeout(later); later = setTimeout(keep, 500); };
        bs.forEach(b => { b.onclick = () => { const off = b.getAttribute('aria-pressed') === 'true'; press(bs, off ? null : b); save({ a: off ? '' : b.dataset.a }); }; }); $('textarea', li).oninput = e => save({ n: e.target.value.trim() }); });
      $('#copy').onclick = async e => {
        const t = 'My answers on the Frostbreak design:\n' + Q.filter(q => A[q.key] && (A[q.key].a || A[q.key].n)).map(q => `- ${FB.plain(q.text).slice(0, 200)}\n  ${[A[q.key].a, A[q.key].n].filter(Boolean).join('. ')}`).join('\n'), b = e.target;
        try { await navigator.clipboard.writeText(t); b.textContent = 'Copied'; } catch (x) { const ta = document.createElement('textarea'); ta.value = t; ta.rows = 8; $('.sticky').before(ta); ta.style.width = '100%'; ta.select(); b.textContent = 'Copy it from the box above'; }
        setTimeout(() => { b.textContent = 'Copy my answers'; }, 2500);
      };
      count();
    } };
  },
  sounds() { const p = FBS.part({ board: S.board, voices: S.voices, picks: store.get('sounds') || {}, esc, asset, keep: d => { store.set('sounds', d); return FBS.save('sounds', d); } }); return { html: `<div id="sounds"${shared ? ' class="hearonly"' : ''}>${p.html}</div>`, wire() { p.wire($('#sounds')); } }; },
  document() { return { html: `<h1>${T(S.game.title || 'The whole document')}</h1><div class="prose">${H(S.game.intro)}</div>` + sections(S.game.sections) }; },
  search(q) {
    q = decodeURIComponent(q || ''); const ws = q.toLowerCase().split(/\s+/).filter(Boolean), hits = [];
    if (ws.length) for (const e of index()) { const t = e.text.toLowerCase(), h = e.name.toLowerCase(); if (!ws.every(w => t.includes(w) || h.includes(w))) continue; hits.push([ws.reduce((n, w) => n + (h.includes(w) ? 30 : 0) + Math.min(t.split(w).length - 1, 8), 0), e]); }
    hits.sort((a, b) => b[0] - a[0]);
    const snip = e => { const i = Math.max(0, e.text.toLowerCase().indexOf(ws[0]) - 80), t = e.text.slice(i, i + 240); return (i ? '…' : '') + esc(t).replace(new RegExp('(' + ws.map(w => esc(w).replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|') + ')', 'gi'), '<mark>$1</mark>') + '…'; };
    return { html: `<h1>${hits.length ? hits.length + (hits.length === 1 ? ' place mentions ' : ' places mention ') : 'Nothing mentions '}“${esc(q)}”</h1><ul class="hits">${hits.slice(0, 40).map(([, e]) => `<li><a href="${e.href}">${esc(e.where)}: ${esc(e.name)}</a><br>${snip(e)}</li>`).join('')}</ul>${hits.length ? '' : '<p>Try one shorter word.</p>'}` };
  },
};
const flatText = bs => bs.map(b => b.t === 'table' ? [b.head, ...b.rows].flat().join(' ') : b.t === 'list' ? b.items.map(i => flatText(i.kids)).join(' ') : b.kids ? flatText(b.kids) : b.text || '').join(' ');
function index() {
  if (S.index) return S.index;
  const out = [];
  for (const v of FB.VIEWS.concat(S.extra)) for (const s of S.by[v.id] || []) { const add = x => out.push({ where: v.name, name: FB.plain(head(x.text)), text: FB.plain(flatText(x.body)), href: `#/${v.id}/${v.id === 'classes' ? '/' : ''}${x.id}` }); add(s); FB.walk(s.subs, add); }
  for (const c of S.classes) FB.walk(S.docs[c.id].sections, x => out.push({ where: c.name, name: FB.plain(head(x.text)), text: FB.plain(flatText(x.body)), href: `#/classes/${c.id}/${x.id}` }));
  return S.index = out.filter(e => e.text);
}
function statusTable() {
  const out = [];
  for (const s of S.by.next) for (const b of s.body) if (b.t === 'table' && /Status/.test(b.head.join())) for (const r of b.rows) out.push({ id: r[0], what: r[1], s: capital(FB.plain(r[2])), k: FB.statusOf(FB.plain(r[2])) || 'plan' });
  return out;
}
function arenaItems() {
  return S.by.arenas[0].body.filter(b => b.t === 'list').flatMap(b => b.items).map(i => { const t = i.kids[0].text, m = t.match(/^\*\*([^.*]+)\.\s*([^*]*)\*\*\s*/) || t.match(/^\*\*([^.*]+)()\.?\*\*\.?\s*/); return m ? { name: m[1], text: (m[2] ? `**${m[2]}** ` : '') + t.slice(m[0].length), kids: i.kids.slice(1) } : { name: FB.plain(t).split('.')[0], text: t, kids: i.kids.slice(1) }; });
}
function questions() {
  const Q = [], add = (group, i, d) => { const text = i.kids[0] ? i.kids[0].text : ''; let h = 0; for (const c of FB.plain(text)) h = (h * 31 + c.charCodeAt(0)) | 0; Q.push({ group, kids: i.kids, text, d, key: 'q' + (h >>> 0).toString(36) }); };
  const s = S.by.decide[0]; let g = 'The game';
  for (const b of s.body) { if (b.t === 'p') g = b.text.replace(/\*\*/g, '').replace(/[.:]$/, ''); else if (b.t === 'list') b.items.filter(i => !i.check).forEach(i => add(g, i, S.game)); }
  for (const [v, name] of [['campaign', 'The campaign'], ['next', 'Bigger ideas']]) FB.walk(S.by[v], x => { if (/open questions/i.test(x.text)) x.body.filter(b => b.t === 'list').forEach(b => b.items.forEach(i => add(name, i, S.game))); });
  for (const c of S.classes) { const o = FB.find(S.docs[c.id], /open questions/i); if (o) o.body.filter(b => b.t === 'list').forEach(b => b.items.forEach(i => add(c.name, i, S.docs[c.id]))); }
  return Q;
}

// ---- classes ------------------------------------------------------------------------------------------------------------------
const WT = [['heavy', 'Heavy', 'Slow to start, hard to move, hits hardest.'], ['medium', 'Medium', 'In between on speed and strength.'], ['light', 'Light', 'Fastest and tightest turning, easily knocked about.']];
function classGrid() {
  const s = S.by.classes, parts = s.flatMap(x => [x, ...x.subs]);
  const card = c => `<a class="cls${c.hidden ? ' off' : ''}" href="#/classes/${c.id}"><img loading="lazy" src="${portrait(c.looks.realm[0])}" alt=""><span><b>${esc(c.name)}</b><span>${c.hidden ? esc(capital(FB.plain(c.where).split(/[;:(]/)[0].replace(/,\s*$/, ''))) : T((c.say.active || c.line).split(/[:(]/)[0].replace(/\*\*/g, '').replace(/^./, m => m.toUpperCase()))}</span></span></a>`;
  const even = FB.tableWith(parts.flatMap(x => x.body), /win %/), rest = b => b !== even;
  return { html: `<h1>Classes</h1><p class="lede">Pick one to see it in 3D, try its abilities and compare its numbers.</p>
<div class="wt">${WT.map(([k, n, t]) => `<div><h2>${n}<small>${t}</small></h2>${S.classes.filter(c => c.weight === k).map(card).join('')}</div>`).join('')}</div>
<a class="cls" style="max-width:420px;margin:10px 0 44px" href="#/classes/goalie"><img src="${portrait('realm_goalie')}" alt=""><span><b>Goalie</b><span>The dark knight and the troll, and their five saves</span></span></a>` +
    s.map(x => `<section class="sec prose" id="${x.id}"><h2>${T(head(x.text))}</h2>${H(x.body)}${/team/i.test(x.text) ? pics([['docs/skaters/team_colours.jpg', 'Every body in both team colours'], ['docs/skaters/hands.jpg', 'Right and left shots']]) : ''}</section>` +
      x.subs.map(y => `<section class="sec prose" id="${y.id}"><h2>${T(head(y.text))}</h2>${even && y.body.includes(even) ? evenBars(even) : ''}${H(y.body.filter(rest))}${even && y.body.includes(even) ? `<details class="fold"><summary>The numbers as a table</summary>${H([even])}</details>` : ''}</section>`).join('')).join('') };
}
// Win shares with their 95% ranges, 50% in the middle.
function evenBars(t) {
  return `<div class="bars wide" style="max-width:820px;margin-bottom:1.4em"><p class="note">How often the first team won. The red line is even, and the grey bar is how far off the number could be.</p>${t.rows.map(r => { const m = r[2].match(/([\d.]+)\s*(?:\[([\d.]+)-([\d.]+)\])?/) || []; return `<div class="stat"><span>${esc(FB.plain(r[0]))}</span><span class="range">${m[2] ? `<i style="left:${m[2]}%;width:${m[3] - m[2]}%"></i>` : ''}<b style="left:${m[1]}%"></b></span><b>${esc(m[1] || '')}%</b></div>`; }).join('')}</div>`;
}
const STATS = [['top', 'Top speed', 'm/s'], ['sprint', 'Sprint', 'm/s'], ['push', 'Acceleration', ''], ['turn', 'Turning', ''], ['shot', 'Shot', 'm/s'], ['stamina', 'Stamina', ''], ['weight', 'Weight', '']];
function stats(a, b) {
  const all = S.classes.filter(c => c.role && !c.hidden).map(c => c.role);
  return STATS.map(([k, n, u]) => { const v = all.map(r => r[k]).concat(a[k], b ? b[k] : []), lo = Math.min(...v), hi = Math.max(...v), p = x => hi > lo ? (x - lo) / (hi - lo) * 100 : 50;
    return `<div class="stat"><span>${n}</span><span class="track">${all.map(r => `<i style="left:${p(r[k])}%"></i>`).join('')}${b ? `<i class="it" style="left:${p(b[k])}%"></i>` : ''}<i class="me" style="left:${p(a[k])}%"></i></span><b>${a[k]} ${u}${b ? `<i>${b[k]} ${u}</i>` : ''}</b></div>`; }).join('');
}
function classPage(id) {
  const goalie = id === 'goalie', c = goalie ? { id, name: 'Goalie', looks: { realm: ['realm_goalie'], greenskins: ['greenskins_goalie'] }, say: {} } : S.classes.find(x => x.id === id);
  if (!c) return { html: `<h1>There’s no class called “${esc(id)}”</h1><p><a href="#/classes">See all the classes</a></p>` };
  const d = S.docs[c.id], ab = D.abilities(S.F)[c.id] || {}, find = re => d && d.sections.find(s => re.test(s.text));
  const passive = find(/passive/i), puck = find(/(?:^|[^t] |active.*)\bwith the puck/i), active = d && d.sections.find(s => /^active/i.test(s.text) && s !== puck);
  const parts = goalie ? [] : [['active', 'Y without the puck', active], ['puck', 'Y with the puck', puck], ['passive', 'Always on', passive]].filter(x => x[2]);
  const nm = s => { const t = FB.plain(s.text).replace(/\(.*?\)/g, ' ').split(':').slice(1).join(':') || FB.plain(s.text).replace(/\(.*?\)/g, ''); return capital(t.replace(/^[,\s]+/, '').replace(/^the /, '').trim()); };
  const low = t => { const x = FB.plain(t).toLowerCase(); return x; };
  const trim = (t, name) => { const m = t.match(/^([^:]{2,40}):\s+/); t = t.replace(/\s*\((?:[^()]*, )?in the game[^()]*(?:\([^)]*\)[^()]*)*\)/gi, ''); return capital(m && low(name).includes(low(m[1]).replace(/^the /, '')) ? t.replace(m[0], '') : t); };
  const used = parts.map(p => p[2]), open = /counters/i, hide = /tickets|open questions/i;
  const look = c.looks.realm.length ? c.looks : { realm: [], greenskins: [] }, forms = look.realm.length > 1;
  const g = goalie && S.by.play[0].subs.find(x => /goalie/i.test(x.text));
  return { html: `<p><a href="#/classes">All the classes</a></p><div class="who"><div>${viewer('body', look.realm[0])}<div class="row"><span class="seg" role="group" aria-label="Team">${[['realm', 'The Realm'], ['greenskins', 'The Greenskins']].filter(f => look[f[0]].length).map(([f, n], i) => `<button type="button" data-f="${f}" aria-pressed="${!i}">${n}</button>`).join('')}</span><span class="seg" role="group" aria-label="Colour">${['Blue', 'Orange'].map((n, i) => `<button type="button" data-t="${i}" aria-pressed="${!i}">${n}</button>`).join('')}</span>${forms ? `<span class="seg" role="group" aria-label="Form">${look.realm.map((l, i) => `<button type="button" data-b="${i}" aria-pressed="${!i}">${capital(l.replace(/^realm_/, ''))}</button>`).join('')}</span>` : ''}</div><div class="seg" id="clips" role="group" aria-label="Animation"></div></div>
<div><h1>${esc(c.name)}</h1>${goalie ? `<p class="lede">The dark knight for the Realm, the troll for the Greenskins. The computer plays it, or you do.</p>${D.saves(S.R)}` : `<p class="lede">${capital(c.weight)}. ${c.hidden ? T(c.where, S.idx) : T(capital(FB.plain(c.line).split(/; /)[0]), S.idx)}.</p>
${c.role ? `<h3>The numbers</h3><div class="row"><label for="vs">Compare with</label><select id="vs"><option value="">the other classes</option>${S.classes.filter(x => x !== c && x.role && !x.hidden).map(x => `<option value="${x.id}">${esc(x.name)}</option>`).join('')}</select></div><div class="stats"></div><p class="note"><small>Left is the lowest of any class, right the highest. The small marks are the other classes.</small></p>` : ''}`}</div></div>
${goalie && g ? `<div class="prose">${body(g, 3)}</div>` : ''}
<div class="abs">${parts.map(([k, lab, s]) => `<article class="abl" id="${s.id}"><small>${lab}</small><h2>${esc(nm(s))}</h2>${c.say[k] ? `<p>${T(trim(c.say[k], nm(s)))}</p>` : ''}${D.time((ab[k] || {}).time)}${D.ability(ab[k], k)}<details class="fold"><summary>All the rules</summary><div class="prose">${body(s, 3, d)}</div></details></article>`).join('')}</div>
${d ? `<div class="prose">${H(d.intro, d)}</div>` + d.sections.filter(s => !used.includes(s)).map(s => open.test(s.text) ? `<section class="prose" id="${s.id}"><h2>${T(head(s.text), d)}</h2>${body(s, 3, d)}</section>` : `<details class="fold" id="${s.id}"><summary>${T(head(s.text), d)}</summary><div class="prose">${body(s, 3, d)}</div></details>`).join('') : ''}`, wire() {
    let f = 'realm', b = 0, t = 0;
    $$('.saves').forEach(D.wireSaves);
    $$('.ab').forEach(x => D.wireAbility(x, ab[x.dataset.ab]));
    const show = () => viewers.body && viewers.body.show({ look: look[f][b] || look[f][0], team: t });
    mount('body', { look: look.realm[0], team: 0, start: goalie ? 'goalie_stance' : 'skate_glide', onClips(names, v) {
      const now = v && viewers.body === v ? v.clip : ''; $('#clips').innerHTML = `<button type="button" data-c="${goalie ? 'goalie_stance' : 'skate_glide'}" aria-pressed="true">${goalie ? 'Stance' : 'Glide'}</button>` + names.filter(n => !/^(goalie_stance|skate_glide)$/.test(n[0]) && (!goalie || /^goalie|celebrate/.test(n[0]))).slice(0, 10).map(([k, n]) => `<button type="button" data-c="${k}" aria-pressed="false">${esc(n)}</button>`).join('');
      const bs = $$('#clips button'); bs.forEach(x => { x.onclick = () => { press(bs, x); v.play(x.dataset.c); }; });
    } });
    const fs = $$('[data-f]'), ts = $$('[data-t]'), os = $$('[data-b]');
    fs.forEach(x => { x.onclick = () => { f = x.dataset.f; press(fs, x); show(); }; });
    ts.forEach(x => { x.onclick = () => { t = +x.dataset.t; press(ts, x); viewers.body && viewers.body.team(t); }; });
    os.forEach(x => { x.onclick = () => { b = +x.dataset.b; press(os, x); show(); }; });
    const vs = $('#vs'); if (vs) { const go = () => { const o = S.classes.find(x => x.id === vs.value); $('.stats').innerHTML = stats(c.role, o && o.role); }; vs.onchange = go; go(); }
  } };
}

// ---- going places --------------------------------------------------------------------------------------------------------------
const MENU = () => FB.VIEWS.concat(S.extra).filter(v => v.id !== 'home' && !(shared && v.id === 'decide') && S.by[v.id] && S.by[v.id].length).flatMap(v => v.id === 'look' && S.board ? [v, { id: 'sounds', name: 'Sounds' }] : [v]);
let here = '';
function go(keep) {
  const [view, a, b] = location.hash.replace(/^#\/?/, '').split('/'), v = view || 'home', y = scrollY;
  FBV.closeAll(); FBS.stop(); for (const k in viewers) delete viewers[k];
  let p;
  const arg = v === 'classes' || v === 'search' ? a : '';
  try { p = PARTS[v] ? PARTS[v](arg) : S.by[v] ? { html: S.by[v].map(s => `<h1>${T(head(s.text))}</h1><div class="prose">${H(s.body)}</div>` + (s.subs.length ? sections(s.subs) : '')).join('') } : { html: '<h1>There’s no page here</h1><p><a href="#/home">Go to the start</a></p>' }; }
  catch (e) { console.error(e); p = { html: `<h1>This part couldn’t be drawn</h1><p>The document may have changed shape. <a href="#/document">Read the whole document</a> instead.</p>` }; }
  main.innerHTML = p.html; if (p.wire) try { p.wire(); } catch (e) { console.error(e); }
  $$('#nav a').forEach(x => x.toggleAttribute('aria-current', x.hash === '#/' + v));
  $$('.scroll table', main).forEach(t => { if (t.scrollWidth > t.parentNode.clientWidth) { t.parentNode.tabIndex = 0; t.parentNode.setAttribute('role', 'region'); t.parentNode.setAttribute('aria-label', 'Table, scrolls sideways'); } });
  document.title = (v === 'home' ? '' : (v === 'classes' && a && (S.classes.find(c => c.id === a) || { name: a === 'goalie' ? 'Goalie' : S.title[v] }) || { name: S.title[v] || { document: 'The whole document', search: 'Search', sounds: 'Sounds' }[v] || 'Not found' }).name + ', ') + 'Frostbreak: the design';
  const anchor = v === 'classes' ? b : v === 'search' ? '' : a, el = anchor && document.getElementById(anchor);
  if (keep) scrollTo(0, y); else if (el) reveal(el); else { scrollTo(0, 0); if (here) main.focus({ preventScroll: true }); }
  here = v; $('#nav').classList.remove('open'); $('#menu').setAttribute('aria-expanded', 'false');
}
const reveal = el => { for (let e = el; e; e = e.parentElement) if (e.tagName === 'DETAILS') e.open = true; const d = $('details', el); if (d && el.classList.contains('abl')) d.open = true; el.scrollIntoView(); };

addEventListener('hashchange', () => S && go());
addEventListener('error', e => { const i = e.target; if (i.tagName === 'IMG' && !i.dataset.tried) { i.dataset.tried = 1; const u = new URL(i.src), p = u.pathname.replace(/^.*?\/(docs|assets)\//, '$1/'); if (u.href.startsWith(FB.RAW)) i.style.visibility = 'hidden'; else i.src = FB.RAW + p; } }, true);
document.addEventListener('click', e => {
  const t = e.target.closest('[data-to],.sayer,[data-pic]'); if (!t) return;
  if (t.dataset.to) { e.preventDefault(); const el = document.getElementById(t.dataset.to); if (el) { reveal(el); el.tabIndex = -1; el.focus({ preventScroll: true }); } }
  else if (t.classList.contains('sayer')) { e.preventDefault(); t.setAttribute('aria-expanded', t.getAttribute('aria-expanded') !== 'true'); }
  else { e.preventDefault(); const d = $('#light'), i = $('img', d); delete i.dataset.tried; i.style.visibility = ''; i.src = asset(t.dataset.pic); i.alt = t.dataset.alt; $('p', d).textContent = t.dataset.alt; d.showModal(); }
});
$('#light').onclick = e => { if (e.target.id === 'light') e.target.close(); };
$('#menu').onclick = e => { const o = $('#nav').classList.toggle('open'); e.target.setAttribute('aria-expanded', o); };
$('#find').onsubmit = e => e.preventDefault();
let typing = 0; $('#q').oninput = e => { clearTimeout(typing); const q = e.target.value.trim(); typing = setTimeout(() => { if (q) { history.replaceState(null, '', '#/search/' + encodeURIComponent(q)); S && go(true); } else if (here === 'search') location.hash = '#/home'; }, 200); };
const tix = $('#tickets'); tix.checked = !!store.get('tickets'); document.body.classList.toggle('tix', tix.checked); tix.onchange = () => { document.body.classList.toggle('tix', tix.checked); store.set('tickets', tix.checked); };

function source(when) { if (pack) { $('#source').textContent = `A copy of the design document, made ${pack.made}.`; return; } $('#source').textContent = offline || 'This page reads the design document each time it opens' + (when ? `. The document last changed ${when}.` : '.'); }
async function start() {
  try { S = digest(await load()); } catch (e) { console.error(e); main.innerHTML = `<h1>The design document couldn’t be read</h1><p>The page needs an internet connection the first time. Check it, then <a href="">try again</a>.</p>`; return; }
  try { S.board = FBS.parse(await read('docs/sound_board.html')); } catch (e) { console.error(e); }
  try { S.voices = JSON.parse(await read('assets/audio/voices/voices.json')); } catch (e) { /* no voices yet */ }
  const saved = await FBS.connect(); if (saved) { store.set('sounds', saved.sounds); store.set('answers', saved.answers); }
  $('#nav').innerHTML = MENU().map(v => `<a href="#/${v.id}">${esc(v.name)}</a>`).join('');
  source(); go(); if (pack) return;
  try { const r = await fetch(`https://api.github.com/repos/${FB.REPO}/commits?path=docs/GAME_DESIGN.md&per_page=1`), j = await r.json(); if (j[0]) source(new Date(j[0].commit.committer.date).toLocaleDateString(undefined, { day: 'numeric', month: 'long', year: 'numeric' })); } catch (e) { /* the date is a nicety */ }
}
// Left open in a tab, it looks again when you come back to it.
let looked = Date.now();
document.addEventListener('visibilitychange', async () => {
  if (pack || document.hidden || !S || Date.now() - looked < 60000) return; looked = Date.now();
  try { const t = await load(); if (!offline && t.join('\u0000') !== S.key && !/^(TEXTAREA|INPUT)$/.test(document.activeElement.tagName)) { const { board, voices } = S; S = Object.assign(digest(t), { board, voices }); go(true); } } catch (e) { /* keep what's shown */ }
});
start();
})();
