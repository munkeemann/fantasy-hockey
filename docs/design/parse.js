// The design page's reader: turns docs/GAME_DESIGN.md and docs/classes/*.md into blocks and HTML, and pulls the
// numbers its diagrams need out of the text. No numbers of the game live here: only where in the document to find them.
// Used by the page (index.html) and by tools/design_page_check.js. Plain script, no build step.
(function (root) {
'use strict';
const REPO = 'munkeemann/fantasy-hockey';
const GH = 'https://github.com/' + REPO;
const RAW = 'https://raw.githubusercontent.com/' + REPO + '/master/';
const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const slug = s => s.toLowerCase().replace(/`|\*|\[|\]/g, '').replace(/\([^)]*\)/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const plain = s => s.replace(/!?\[([^\]]*)\]\([^)]*\)/g, '$1').replace(/\*\*|`/g, '').replace(/\s+/g, ' ').trim();

// ---- blocks ------------------------------------------------------------------------------------------------------
function blocks(src, refs) {
  const L = src.replace(/\r/g, '').split('\n'), out = [];
  let i = 0;
  const item = /^(\s*)([-*]|\d+\.)\s+(.*)$/;
  while (i < L.length) {
    let s = L[i], m;
    if (!s.trim()) { i++; continue; }
    if ((m = s.match(/^\[([^\]]+)\]:\s*(\S+)/))) { refs[m[1].toLowerCase()] = m[2]; i++; continue; }
    if ((m = s.match(/^(#{1,6})\s+(.*)$/))) { out.push({ t: 'h', l: m[1].length, text: m[2], id: slug(m[2]) }); i++; continue; }
    if (/^\s*```/.test(s)) {
      const b = []; i++;
      while (i < L.length && !/^\s*```/.test(L[i])) b.push(L[i++]);
      i++; out.push({ t: 'code', text: b.join('\n') }); continue;
    }
    if (/^\s*>/.test(s)) {
      const b = [];
      while (i < L.length && /^\s*>/.test(L[i])) b.push(L[i++].replace(/^\s*> ?/, ''));
      out.push({ t: 'quote', kids: blocks(b.join('\n'), refs) }); continue;
    }
    if (/^\s*\|/.test(s)) {
      const b = [];
      while (i < L.length && /^\s*\|/.test(L[i])) b.push(L[i++].trim().replace(/^\||\|$/g, '').split('|').map(c => c.trim()));
      out.push({ t: 'table', head: b[0], rows: b.slice(2) }); continue;
    }
    if ((m = s.match(item))) {
      const base = m[1].length, ord = /\d/.test(m[2]), items = [];
      while (i < L.length && (m = L[i].match(item)) && m[1].length === base) {
        const b = [m[3]]; i++;
        while (i < L.length) {
          if (!L[i].trim()) {
            let j = i; while (j < L.length && !L[j].trim()) j++;
            if (j < L.length && /^\s+/.test(L[j]) && L[j].search(/\S/) > base) { b.push(''); i = j; continue; }
            break;
          }
          if (L[i].search(/\S/) <= base) break;
          b.push(L[i++].slice(base).replace(/^\s{1,3}/, ''));
        }
        let text = b.join('\n'), check = null, c;
        if ((c = text.match(/^\[([ x])\]\s+/i))) { check = c[1] !== ' '; text = text.slice(c[0].length); }
        items.push({ check, kids: blocks(text, refs) });
        let j = i; while (j < L.length && !L[j].trim()) j++;
        const n = j < L.length && L[j].match(item);
        if (n && n[1].length === base) i = j;
      }
      out.push({ t: 'list', ord, items }); continue;
    }
    const b = [];
    while (i < L.length && L[i].trim() && !/^(#{1,6}\s|\s*>|\s*\||\s*```)/.test(L[i]) && !(b.length && item.test(L[i]))) b.push(L[i++].trim());
    if (!b.length) b.push(L[i++].trim());
    out.push({ t: 'p', text: b.join(' ') });
  }
  return out;
}

// A document: its title, intro blocks and a tree of sections (## with its ### and #### inside).
function parseDoc(src, dir) {
  const refs = {}, all = blocks(src, refs), doc = { title: '', intro: [], sections: [], refs, dir, all };
  const stack = [];
  for (const b of all) {
    if (b.t === 'h') {
      if (b.l === 1) { doc.title = b.text; continue; }
      const s = { l: b.l, text: b.text, id: b.id, body: [], subs: [] };
      while (stack.length && stack[stack.length - 1].l >= b.l) stack.pop();
      (stack.length ? stack[stack.length - 1].subs : doc.sections).push(s);
      stack.push(s);
    } else (stack.length ? stack[stack.length - 1].body : doc.intro).push(b);
  }
  return doc;
}
const walk = (secs, f) => secs.forEach(s => { f(s); walk(s.subs, f); });
function find(doc, re) { let r = null; walk(doc.sections, s => { if (!r && re.test(s.text)) r = s; }); return r; }

// ---- text to HTML --------------------------------------------------------------------------------------------------
const STATUS = [
  [/^(in the game|built)\b/i, 'now'], [/^(in review|in progress)\b/i, 'review'],
  [/^(planned|not started|to decide)\b/i, 'plan'], [/^(gone|was in the game|was built)\b/i, 'gone'],
];
const statusOf = s => { for (const [re, k] of STATUS) if (re.test(s.trim())) return k; return ''; };

function join(dir, rel) {
  const p = (dir + rel).split('/'), o = [];
  for (const x of p) if (x === '..') o.pop(); else if (x && x !== '.') o.push(x);
  return o.join('/');
}
const REFWORD = '(?:tickets?|PRs?|issues?)';
const REFS = new RegExp('\\s*\\((?:in review, |see )?(?:(?:' + REFWORD + ' |#)\\d+(?:(?:, | and | or )(?:' + REFWORD + ' |#)?\\d+)*)\\)', 'g');
const OWNER = /((?:^|[\s(])(?:The owner|the owner|Sean)(?:'s)?(?: \((?:tickets?|PR|issue|\d+ \w+)[^)]{0,30}\))?(?:,? (?:in )?(?:ticket \d+|on [^:".]{1,24}|\d+ \w{3}))*(?: then)?:) "([\s\S]{12,900}?)"(?=[.);]|\s*$|\s+[A-Z(]|, then)/g;

// ctx: { refs, dir, asset(path), link(path, hash) }
function inline(raw, ctx) {
  const st = [], put = h => '\u0001' + (st.push(h) - 1) + '\u0002';
  const img = (path, alt) => `<button type="button" class="pic" data-pic="${esc(path)}" data-alt="${esc(alt)}"><img loading="lazy" src="${esc(ctx.asset(path))}" alt="${esc(alt)}"></button>`;
  function go(s) {
    s = s.replace(/`([^`]+)`/g, (_, c) => {
      const p = /^[\w./-]+\.(?:jpe?g|png)$/.test(c) && !/\*/.test(c)
        ? (c.includes('/') ? c : (/^(poses_|block|goalies|hands|stride)/.test(c) ? 'docs/skaters/' : 'docs/concept/') + c) : '';
      return p ? put(`<button type="button" class="piclink" data-pic="${esc(p)}" data-alt="${esc(c)}"><code>${esc(c)}</code></button>`) : put(`<code>${esc(c)}</code>`);
    });
    s = s.replace(/!\[([^\]]*)\]\(([^)\s]+)\)/g, (_, a, u) => put(img(join(ctx.dir, u), a)));
    s = s.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (_, a, u) => put(`<a href="${esc(ctx.link(u))}"${/^https?:/.test(ctx.link(u)) ? ' target="_blank" rel="noopener"' : ''}>` + go(a) + '</a>'));
    s = s.replace(OWNER, (_, who, q) => {
      const open = who.match(/^[\s(]*/)[0];
      return put(`${esc(open)}<span class="said"><button type="button" class="sayer" aria-expanded="false"><span>${go(who.slice(open.length))}</span></button><q>${go(q)}</q></span>`);
    });
    s = s.replace(/\[([^\]]+)\](?!\()/g, (m, a) => ctx.refs[a.toLowerCase()] ? a : m);
    s = s.replace(REFS, m => put(`<span class="ref"> ${num(esc(m.trim()))}</span>`));
    s = num(esc(s));
    s = s.replace(/\*\*([\s\S]+?)\*\*/g, (_, b) => {
      const k = statusOf(b.replace(/<[^>]+>/g, ''));
      return k ? `<b class="st ${k}">${b.replace(/[.:,]\s*$/, '')}</b>` : `<strong>${b}</strong>`;
    });
    return s.replace(/(^|[\s(])\*([^*\s][^*]*)\*/g, '$1<em>$2</em>');
  }
  function num(s) {
    return s.replace(/\b(tickets?|PRs?|issues?) (\d+)((?:(?:, | and | or )\d+(?![\d.]* (?:m|s)\b))*)/gi, (m, w, n, more) => {
      const a = (x, t) => `<a class="tk" target="_blank" rel="noopener" href="${GH}/issues/${x}">${t}</a>`;
      return a(n, w + ' ' + n) + more.replace(/\d+/g, d => a(d, d));
    }).replace(/(^|[\s(])#(\d+)\b/g, (m, p, n) => `${p}<a class="tk" target="_blank" rel="noopener" href="${GH}/issues/${n}">#${n}</a>`);
  }
  let h = go(raw);
  for (let k = 0; k < 6 && /\u0001/.test(h); k++) h = h.replace(/\u0001(\d+)\u0002/g, (_, n) => st[n]);
  return h;
}

// A long bullet opens with its first sentence; the rest unfolds. Returns [first, rest] or null.
function splitLong(t) {
  if (plain(t).length < 430) return null;
  const re = /[.:]"?\)?\s+(?=[A-Z"(*])/g;
  let m;
  while ((m = re.exec(t))) {
    const a = t.slice(0, m.index + m[0].trimEnd().length), n = plain(a).length;
    if (n < 45) continue;
    if (n > 330) return null;
    const c = (x, ch) => x.split(ch).length - 1;
    if (c(a, '(') === c(a, ')') && c(a, '"') % 2 === 0 && c(a, '**') % 2 === 0 && c(a, '`') % 2 === 0) return [a, t.slice(a.length).trim()];
  }
  return null;
}

function html(bs, ctx) {
  return bs.map(b => {
    switch (b.t) {
      case 'h': return `<h4>${inline(b.text, ctx)}</h4>`;
      case 'p': return `<p>${inline(b.text, ctx)}</p>`;
      case 'code': return `<pre>${esc(b.text)}</pre>`;
      case 'quote': return `<blockquote>${html(b.kids, ctx)}</blockquote>`;
      case 'table': return table(b, ctx);
      case 'list': {
        const tag = b.ord ? 'ol' : 'ul';
        return `<${tag}>` + b.items.map(it => {
          const k = it.kids.slice(), first = k[0] && k[0].t === 'p' ? k.shift().text : '';
          const box = it.check === null ? '' : `<span class="box">${it.check ? 'Yes' : 'Open'}</span> `;
          const sp = splitLong(first);
          if (sp) return `<li>${box}<details class="more"><summary>${inline(sp[0], ctx)}</summary><p>${inline(sp[1], ctx)}</p>${html(k, ctx)}</details></li>`;
          return `<li>${box}${inline(first, ctx)}${html(k, ctx)}</li>`;
        }).join('') + `</${tag}>`;
      }
    }
    return '';
  }).join('\n');
}
function table(b, ctx) {
  const wide = b.head.length > 4;
  return `<div class="scroll"><table class="${wide ? 'wide' : ''}"><thead><tr>${b.head.map(c => `<th>${inline(c, ctx)}</th>`).join('')}</tr></thead><tbody>` +
    b.rows.map(r => '<tr>' + r.map((c, i) => {
      const k = i && c.length < 60 ? statusOf(plain(c)) : '';
      return `<td>${k ? `<b class="st ${k}">${inline(c, ctx)}</b>` : inline(c, ctx)}</td>`;
    }).join('') + '</tr>').join('') + '</tbody></table></div>';
}

// ---- which part of the page shows which section of GAME_DESIGN.md -------------------------------------------------
// By the section's own heading. A section nobody claims gets a page of its own in the menu.
const VIEWS = [
  { id: 'home', name: 'Start', claims: /pitch/i },
  { id: 'classes', name: 'Classes', claims: /^\d+\. The (teams|classes)/i },
  { id: 'controls', name: 'Controls', claims: /controls/i },
  { id: 'play', name: 'On the ice', claims: /how it plays/i },
  { id: 'modes', name: 'Modes', claims: /modes/i },
  { id: 'arenas', name: 'Arenas', claims: /arenas/i },
  { id: 'look', name: 'Look and sound', claims: /art direction|sound and music|releases/i },
  { id: 'campaign', name: 'Campaign', claims: /campaign/i },
  { id: 'next', name: "What's next", claims: /coming|ideas/i },
  { id: 'decide', name: 'Decisions', claims: /not yet confirmed/i },
];
function claim(doc) {
  const by = {}; VIEWS.forEach(v => { by[v.id] = []; });
  const extra = [];
  for (const s of doc.sections) {
    const v = VIEWS.find(v => v.claims.test(s.text));
    if (v) by[v.id].push(s); else { by[s.id] = [s]; extra.push({ id: s.id, name: s.text.replace(/^\d+\.\s*/, '') }); }
  }
  return { by, extra };
}

// ---- tables the widgets read --------------------------------------------------------------------------------------
function tableWith(bs, re) { return bs.find(b => b.t === 'table' && re.test(b.head.join('|'))); }
function allTables(doc) { return doc.all.filter(b => b.t === 'table'); }
const n1 = s => { const m = String(s).match(/-?[\d.]+/); return m ? +m[0] : NaN; };

// The class list from docs/classes/README.md: [{id, name, weight, where, line}], and the numbers of every role.
function classIndex(readme) {
  const idx = allTables(readme).find(t => /Class/.test(t.head[0]) && /one line/i.test(t.head.join('|')));
  const rol = allTables(readme).find(t => /ROLES/.test(t.head[0]));
  const classes = idx ? idx.rows.map(r => {
    const m = r[0].match(/\[([^\]]+)\]\(([\w-]+)\.md\)/) || [0, plain(r[0]), slug(r[0])];
    return { id: m[2], name: m[1], weight: plain(r[1]), where: r[2], line: r[3] };
  }) : [];
  const roles = rol ? rol.rows.map(r => {
    const two = plain(r[1]).split('/').map(n1);
    return { role: (r[0].match(/`(\w+)`/) || [])[1], nick: (r[0].match(/\(([A-Z][a-z]+)\)/) || [])[1] || '',
      top: two[0], sprint: two[1], push: n1(r[2]), turn: n1(r[3]), weight: n1(r[4]), shot: n1(r[5]), shotText: plain(r[5]), stamina: n1(r[6]), size: n1(r[7]) };
  }) : [];
  for (const c of classes) {
    const nick = roles.find(r => r.nick && new RegExp('\\b' + r.nick + '\\b').test(plain(c.where)));
    c.role = roles.find(r => r.role === c.id) || nick || null;
  }
  return { classes, roles };
}
// The bodies a class page names: { realm: [looks], greenskins: [looks] }.
function looksOf(doc) {
  const o = { realm: [], greenskins: [] };
  const s = find(doc, /bodies/i), src = JSON.stringify(doc.all.slice(0, 400));
  const scan = t => (t.match(/\b(realm|greenskins)_[a-z]+\b(?!\.)/g) || []).forEach(l => {
    if (/_(stick|anims|team|club|bow)/.test(l)) return;
    const f = l.split('_')[0]; if (!o[f].includes(l)) o[f].push(l);
  });
  if (s) scan(JSON.stringify(s.body));
  scan(src.replace(/(realm|greenskins)_\w+_(stick|anims)\w*/g, ''));
  // A class with a body of its own may also mention the starting three (the Rogue's page: the Dangler stays).
  const three = /_(light|medium|heavy)$/;
  for (const f in o) if (o[f].some(l => !three.test(l))) o[f] = o[f].filter(l => !three.test(l));
  return o;
}

// ---- facts: every number the diagrams draw, read from the text ------------------------------------------------------
// where: 'game', a class id, or 'rink' (scripts/sim/rink.gd). The check fails when one isn't found.
const N = '([\\d.]+)';
const FACTS = {
  meterUp: ['game', 'meter fills in ' + N + ' s'], meterDown: ['game', 'then falls over the next ' + N + ' s'],
  snapTap: ['game', 'tap it \\(let go within ' + N + ' s\\) for a snap'],
  slapWind: ['game', "slap's wind-up starts at the meter's top and lasts at least " + N + ' s'],
  passTap: ['game', 'A tap is a soft pass \\(' + N + ' m/s\\)'], passFull: ['game', "it's a hard one \\(" + N + ' m/s\\)'],
  pinMax: ['game', 'pins the skater \\(up to ' + N + ' s\\)'],
  cutOut: ['game', "up to the crease's edge \\(" + N + ' m out\\)'], roam: ['game', 'slides into its end \\(up to ' + N + ' m from its net'],
  kneelWide: ['game', 'it stops a puck ' + N + ' m either side'], kneelHigh: ['game', 'of its middle up to ' + N + ' m high'],
  backPace: ['game', 'Slower: ' + N + '% of the class'], stopTime: ['game', 'stopped in about ' + N + ' s'],
  swingR: ['barbarian', 'Reach: ' + N + ' m'], swingDeg: ['barbarian', 'from ' + N + ' degrees to his stick side'],
  swingWind: ['barbarian', 'a ' + N + ' s wind-up'], swingCd: ['barbarian', 'Cooldown: ' + N + " s from one swing's"],
  blastCd: ['barbarian', 'His next Y is ' + N + ' s later'],
  blastKeep: ['barbarian', 'carries on at ' + N + '%'], rebuff: ['barbarian', 'at least ' + N + ' m/s away'],
  killR: ['paladin', 'the kill ring: ' + N + ' m'], smiteR: ['paladin', 'Out to the marks: ' + N + ' m'],
  smiteAt: ['paladin', 'hits the ice \\(' + N + ' m in front'], smiteWind: ['paladin', 'on the ice ' + N + ' s after Y'],
  smiteCd: ['paladin', 'Cooldown: ' + N + ' s \\(as'], holyT: ['paladin', 'holy light for ' + N + ' s'],
  arrowV: ['ranger', 'Flight: ' + N + ' m/s'], arrowDraw: ['ranger', 'leaves the string ' + N + ' s after'],
  arrowCd: ['ranger', 'Cooldown: ' + N + ' s from one arrow'], rocketV: ['ranger', N + ' m/s from [\\d.]+ m out'],
  rocketFar: ['ranger', '[\\d.]+ m/s from ' + N + ' m out'], rocketNear: ['ranger', 'From ' + N + ' m out it grows'],
  freezeR: ['sorcerer', 'middle within ' + N + ' m of hers'], freezeT: ['sorcerer', 'Frozen for ' + N + ' s'],
  freezeCd: ['sorcerer', 'Cooldown: ' + N + ' s \\(ticket 303'], mirrorCd: ['sorcerer', 'Cooldown: ' + N + ' s to her next Y'], mirrorGap: ['sorcerer', 'across the ice, ' + N + ' m apart'],
  mirrorT: ['sorcerer', 'They last ' + N + ' s'], pullR: ['sorcerer', 'ice within ' + N + ' m of her blade'],
  rootsL: ['druid', 'where he is, ' + N + ' m long'], rootsW: ['druid', 'cut short by the boards, ' + N + ' m wide'],
  rootsT: ['druid', 'Light Medium Heavy ' + N + ' s'], rootsTH: ['druid', 'Light Medium Heavy [\\d.]+ s [\\d.]+ s ' + N + ' s'],
  rootsCd: ['druid', 'Cooldown: ' + N + ' s\\. The ability'], penguinCd: ['druid', 'Cooldown: ' + N + ' s from the shift'], penguinT: ['druid', 'For ' + N + ' s, [\\d.]+% better'],
  penguinUp: ['druid', 'For [\\d.]+ s, ' + N + '% better'], thornsT: ['druid', 'it stumbles ' + N + ' s'],
  shieldR: ['cleric', 'nearest teammate within ' + N + ' m'], shieldAim: ['cleric', 'ray, up to ' + N + ' m'],
  shieldT: ['cleric', 'holy light for ' + N + ' s'], shieldCd: ['cleric', 'Cooldown ' + N + ' s'], silenceR: ['cleric', 'skater within ' + N + ' m of her'],
  smokeFar: ['rogue', 'up to ' + N + ' m from him'], smokeR: ['rogue', 'bursts into smoke ' + N + ' m round'],
  smokeT: ['rogue', 'high, for ' + N + ' s'], smokeCd: ['rogue', 'Cooldown: ' + N + ' s \\(shared'],
  pickR: ['rogue', 'within ' + N + ' m of him'], pickP: ['rogue', 'has a ' + N + '% a second'],
  flurryR: ['monk', 'out to ' + N + ' m everywhere'], flurryT: ['monk', 'The move: ' + N + ' s'], flurryCd: ['monk', 'Cooldown: ' + N + ' s \\('],
  burstT: ['monk', 'For ' + N + ' s his top speeds'], burstX: ['monk', 'push are ' + N + ' times'], tipR: ['monk', 'passing within ' + N + ' m of his blade'],
};
const flat = src => src.replace(/\*\*|`/g, '').replace(/\|\s*-[-|\s]*\|/g, ' ').replace(/\|/g, ' ').replace(/\s+/g, ' ');
function facts(src) { // src: { game, rink, classes: {id: text} }
  const cache = {}, F = {}, missing = [];
  for (const [k, [where, re]] of Object.entries(FACTS)) {
    const t = cache[where] || (cache[where] = flat(where === 'game' ? src.game : src.classes[where] || ''));
    const m = t.match(new RegExp(re));
    if (m && isFinite(+m[1].replace(/\.$/, ''))) F[k] = +m[1].replace(/\.$/, ''); else missing.push(k + ' (' + where + ': ' + re + ')');
  }
  return { F, missing };
}
// The rink's measurements, from scripts/sim/rink.gd's constants (metres).
function rink(gd) {
  const R = {}, num = e => {
    e = e.replace(/\b([A-Z][A-Z_]+)\b/g, (m, w) => w in R && typeof R[w] === 'number' ? R[w] : 'x');
    return /^[\d.\s*+/()-]+$/.test(e) ? Function('return (' + e + ')')() : NaN;
  };
  for (const m of gd.matchAll(/^const ([A-Z_]+) :?=\s*([^#\r\n]+)/gm)) {
    const v = m[2].trim().match(/^Vector2\(([^,]+),([^)]+)\)(.*)$/);
    R[m[1]] = v ? [num(v[1] + v[3]), num(v[2] + v[3])] : num(m[2].trim());
  }
  return R;
}
root.FB = { GH, RAW, REPO, esc, slug, plain, parseDoc, walk, find, inline, html, table, statusOf, VIEWS, claim, tableWith, allTables, classIndex, looksOf, FACTS, facts, rink, join, n1 };
if (typeof module !== 'undefined') module.exports = root.FB;
})(typeof window !== 'undefined' ? window : globalThis);
