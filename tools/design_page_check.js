// Checks the design page (docs/design/) against the documents it shows: every word of the text reaches the page, every
// number its diagrams draw is found, every section has a place, every picture and 3D model it names exists.
// Run: node tools/design_page_check.js      Passes when it ends with ALL PASS.
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const FB = require('../docs/design/parse.js');
const read = p => fs.readFileSync(path.join(ROOT, p), 'utf8');
const has = p => fs.existsSync(path.join(ROOT, p));
let bad = 0;
const ok = (name, good, why) => { console.log((good ? 'ok    ' : 'FAIL  ') + name + (good ? '' : ': ' + why)); if (!good) bad++; };

const game = read('docs/GAME_DESIGN.md'), readme = read('docs/classes/README.md');
const doc = FB.parseDoc(game, 'docs/'), idx = FB.parseDoc(readme, 'docs/classes/');
const { classes, roles } = FB.classIndex(idx);
ok('class index', classes.length >= 9 && roles.length >= 9, classes.length + ' classes, ' + roles.length + ' roles');
const text = {}, docs = {};
for (const c of classes) { text[c.id] = read(`docs/classes/${c.id}.md`); docs[c.id] = FB.parseDoc(text[c.id], 'docs/classes/'); }
const files = fs.readdirSync(path.join(ROOT, 'docs/classes')).filter(f => f.endsWith('.md') && f !== 'README.md').map(f => f.slice(0, -3));
ok('every class page is in the index', files.every(f => text[f]), files.filter(f => !text[f]).join(', '));
ok('every class has its numbers', classes.every(c => c.role && isFinite(c.role.top)), classes.filter(c => !c.role).map(c => c.id).join(', '));

const pics = new Set();
const ctx = d => ({ refs: d.refs, dir: d.dir, asset: p => (pics.add(p), p), link: u => u });
const words = s => { const m = new Map(); for (const w of s.toLowerCase().match(/[a-z0-9]{2,}/g) || []) m.set(w, (m.get(w) || 0) + 1); return m; };
const strip = h => h.replace(/<[^>]+>/g, ' ').replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
function complete(name, src, d) {
  let h = FB.html(d.intro, ctx(d)) + d.title;
  FB.walk(d.sections, s => { h += ' ' + FB.inline(s.text, ctx(d)) + ' ' + FB.html(s.body, ctx(d)); });
  for (const m of h.matchAll(/data-pic="([^"]+)"/g)) pics.add(m[1]);
  const clean = src.replace(/^\[[^\]]+\]:.*$/gm, '').replace(/\]\([^)]*\)/g, ']').replace(/!\[[^\]]*\]/g, '').replace(/^(\s*)(- )\[[ x]\]/gmi, '$1$2').replace(/^\s*\d+\.\s/gm, '');
  const a = words(clean), b = words(strip(h)), lost = [];
  for (const [w, n] of a) if ((b.get(w) || 0) < n) lost.push(w + ' x' + (n - (b.get(w) || 0)));
  ok('all the words: ' + name, !lost.length, lost.slice(0, 12).join(', '));
}
complete('GAME_DESIGN.md', game, doc);
complete('classes/README.md', readme, idx);
for (const c of classes) complete('classes/' + c.id + '.md', text[c.id], docs[c.id]);

const { by, extra } = FB.claim(doc);
for (const v of FB.VIEWS) ok('a section for "' + v.name + '"', by[v.id].length > 0, 'no heading matches ' + v.claims);
if (extra.length) console.log('note  sections with a page of their own: ' + extra.map(e => e.name).join(', '));

const { F, missing } = FB.facts({ game, classes: text });
ok('every number in the diagrams (' + Object.keys(F).length + ')', !missing.length, '\n        ' + missing.join('\n        '));
const R = FB.rink(read('scripts/sim/rink.gd'));
for (const k of ['HALF_W', 'HALF_L', 'CORNER_R', 'GOAL_Z', 'NET_W', 'NET_H', 'CREASE_R', 'BLUE_Z', 'FACEOFF_R']) ok('rink.gd ' + k, isFinite(R[k]), 'not read');
ok('rink.gd faceoff dots', R.END_DOT && isFinite(R.END_DOT[1]) && isFinite(R.NEUTRAL_DOT[1]), 'not read');
ok('the document and rink.gd agree on the rink', game.includes(`${R.HALF_L * 2} x ${R.HALF_W * 2} m`), `${R.HALF_L * 2} x ${R.HALF_W * 2} m isn't in the document`);

// The page's own scripts: the pictures, headings and columns they ask for.
const app = read('docs/design/app.js') + read('docs/design/diagrams.js') + read('docs/design/index.html') + read('docs/design/style.css');
for (const m of app.matchAll(/['"(](?:\.\.\/)*((?:docs|rink|match|skaters|concept|ui|assets)\/[\w./-]+\.(?:jpe?g|png|glb))['")]/g)) pics.add(/^(docs|assets)\//.test(m[1]) ? m[1] : 'docs/' + m[1]);
const gone = [...pics].filter(p => !has(p));
ok('every picture exists (' + pics.size + ')', !gone.length, gone.join(', '));
for (const c of classes) {
  const l = FB.looksOf(docs[c.id]), all = [...l.realm, ...l.greenskins];
  const no = all.filter(x => !has(`assets/skaters_original/${x}.glb`) || !has(`docs/design/portraits/${x}.webp`));
  ok('3D models and portraits: ' + c.name, l.realm.length && !no.length, no.join(', ') || 'no body named');
}
for (const [what, re] of [['pad table', /Gamepad/], ['coming table', /Status/], ['even table', /A's win %/], ['shots table', /Shot\|How/], ['dangles table', /Dangle\|/]])
  ok(what, FB.allTables(doc).some(t => re.test(t.head.join('|'))), 'no table with ' + re);
console.log(bad ? `\n${bad} FAILED` : '\nALL PASS');
process.exit(bad ? 1 : 0);
