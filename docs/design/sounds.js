// The design page's Sounds part: every sound's four versions and the soundtracks to hear, a favourite picked for each, and
// saving (tools/design_server.py, started by design.bat) into sound_picks.json, which the game plays.
(function () {
'use strict';
const GROUPS = [['Skating and the puck', ['stride', 'stop', 'deke', 'shot', 'pass', 'receive', 'steal']], ['Boards, net and goalie', ['boards', 'glass', 'ward_chime', 'post', 'net', 'save']], ['Hits', ['check', 'knockdown']],
  ['Abilities', ['smite', 'roots', 'ice_rise', 'ice_shatter', 'magic_pull', 'bowstring', 'arrow_thunk']], ['The match and the crowd', ['faceoff', 'whistle', 'goal_horn', 'end_horn', 'cheer', 'crowd', 'ooh']], ['Menus', ['ui_move', 'ui_select', 'ui_back']]];
const NAMES = { stop: 'Hockey stop', receive: 'Catching a pass', steal: 'Puck knocked loose', net: 'Puck in the net', check: 'Body check', ooh: 'Crowd gasp', cheer: 'Crowd cheer', crowd: 'Crowd in the background', ice_rise: 'Ice rises', arrow_thunk: 'Arrow hits', magic_pull: 'Magic', ui_move: 'Menu: move', ui_select: 'Menu: select', ui_back: 'Menu: back' };
const nice = n => NAMES[n] || n.replace(/_/g, ' ').replace(/^./, c => c.toUpperCase());

// docs/sound_board.html is written by tools/make_sfx.py with every sound it made, so this part reads that.
function parse(htmlText) {
  const d = new DOMParser().parseFromString(htmlText, 'text/html'), src = e => e.getAttribute(e.dataset.src ? 'data-src' : 'src').replace(/^\.\.\//, '');
  return { music: [...d.querySelectorAll('.track')].filter(t => t.querySelector('audio')).map(t => ({ name: t.querySelector('b').textContent.replace(/^Music \d: /, ''), text: t.querySelector('p').textContent.split(/[.:]/)[0], n: +t.querySelector('b').textContent.match(/\d/)[0], src: src(t.querySelector('audio')) })),
    sfx: [...d.querySelectorAll('tr[id]')].map(r => ({ id: r.id, when: r.querySelector('small').textContent, takes: [...r.querySelectorAll('button.take')].map(b => ({ n: +b.dataset.set, src: src(b), loop: !!b.dataset.loop })) })) };
}

// ---- saving ---------------------------------------------------------------------------------------------------------
const local = /^(127\.0\.0\.1|localhost)$/.test(location.hostname);
let on = false;
async function connect() {
  if (!local) return null;
  try { const r = await Promise.all(['sounds', 'answers'].map(w => fetch('/save/' + w, { cache: 'no-store' }))); if (!r.every(x => x.ok)) return null; const [sounds, answers] = await Promise.all(r.map(x => x.json())); on = true; return { sounds, answers }; } catch (e) { return null; }
}
async function save(what, data) {
  if (!on) return false;
  try { const r = await fetch('/save/' + what, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) }); return r.ok; } catch (e) { return false; }
}

// ---- the part ---------------------------------------------------------------------------------------------------------
// o: { board, voices, picks, esc, asset(path), keep(picks) → Promise<saved?>, portrait(look) }
function part(o) {
  const { board, voices, esc } = o, P = Object.assign({ sfx: {}, voices_off: [] }, o.picks);
  const known = new Set(GROUPS.flatMap(g => g[1])), rest = board.sfx.filter(s => !known.has(s.id)).map(s => s.id), by = Object.fromEntries(board.sfx.map(s => [s.id, s]));
  const take = (src, n, label, picked, kind, loop) => `<span class="take"><button type="button" class="hear" data-src="${esc(o.asset(src))}"${loop ? ' data-loop="1"' : ''} aria-label="Play ${esc(label)}, version ${n}">${n}</button><button type="button" class="fav" data-kind="${kind}" data-n="${n}" aria-pressed="${picked}" aria-label="Use version ${n} for ${esc(label)}">Use</button></span>`;
  const row = s => `<li data-id="${s.id}"><div><b>${nice(s.id)}</b><small>${esc(s.when)}</small></div><div class="takes">${s.takes.map(t => take(t.src, t.n, nice(s.id), P.sfx[s.id] === t.n, 'sfx', t.loop)).join('')}</div></li>`;
  const vs = voices && voices.voices || [];
  const html = `<h1>Sounds</h1><p class="lede">Press a number to hear a version.${window.FBSHARED ? '' : ' Press Use to make it the one the game plays.'}</p><div class="sticky savebar" role="status"><span></span><button type="button" class="go" id="stopit">Stop</button></div>
<h2>Soundtrack</h2><ul class="snd">${board.music.map(m => `<li><div><b>${esc(m.name)}</b><small>${esc(m.text)}</small></div><div class="takes">${take(m.src, m.n, m.name, P.music === m.n, 'music', true)}</div></li>`).join('')}</ul>
${[...GROUPS, ['More', rest]].map(([g, ids]) => { const r = ids.filter(i => by[i]); return r.length ? `<h2>${g}</h2><ul class="snd">${r.map(i => row(by[i])).join('')}</ul>` : ''; }).join('')}
${vs.length ? `<h2 id="voices">Class voices</h2><p class="note">Press a line to hear it.${window.FBSHARED ? '' : ' Press Drop to keep it out of the game.'}</p>${vs.map(v => `<details class="fold"><summary>${esc(v.class)}, ${esc(v.faction)}</summary><ul class="snd">${v.lines.map(l => `<li><div><b>${esc(l.label || nice(l.event))}</b></div><div class="lines">${l.takes.map(t => `<span class="line1"><button type="button" class="hear text" data-src="${esc(o.asset('assets/audio/voices/' + t.file))}">${esc(t.text)}</button><button type="button" class="fav" data-kind="voice" data-file="${esc(t.file)}" aria-pressed="${P.voices_off.includes(t.file)}" aria-label="Drop: ${esc(t.text)}">Drop</button></span>`).join('')}</div></li>`).join('')}</ul></details>`).join('')}` : ''}`;
  return { html, stop, wire(root) {
    const say = root.querySelector('.savebar span');
    const count = () => Object.keys(P.sfx).length + (P.music ? 1 : 0);
    const tell = ok => { const n = count(); say.textContent = window.FBSHARED ? 'Press Stop to end a sound.' : !on ? 'Nothing is saved to the game yet. Close this and open design.bat, next to play.bat, to turn saving on.' : ok === false ? 'That didn’t save. Is the design.bat window still open?' : n ? `${n} picked and saved. The game uses them, even while it’s running.` : 'Saving is on. Anything you don’t pick plays the Sound set from Settings.'; };
    tell();
    root.addEventListener('click', async e => {
      const b = e.target.closest('.hear,.fav,#stopit'); if (!b) return;
      if (b.id === 'stopit') return stop();
      if (b.classList.contains('hear')) return hear(b);
      const was = b.getAttribute('aria-pressed') === 'true', n = +b.dataset.n, k = b.dataset.kind, li = b.closest('li');
      if (k === 'voice') { P.voices_off = P.voices_off.filter(f => f !== b.dataset.file).concat(was ? [] : [b.dataset.file]); b.setAttribute('aria-pressed', !was); }
      else {
        (k === 'music' ? [...root.querySelectorAll('.fav[data-kind=music]')] : [...li.querySelectorAll('.fav')]).forEach(x => x.setAttribute('aria-pressed', x === b && !was));
        if (k === 'music') { if (was) { delete P.music; delete P.music_at; } else { P.music = n; P.music_at = Math.floor(Date.now() / 1000); } }
        else if (was) delete P.sfx[li.dataset.id]; else P.sfx[li.dataset.id] = n;
      }
      tell(await o.keep(P));
    });
  } };
}
let now = null, btn = null;
function stop() { if (now) now.pause(); if (btn) btn.classList.remove('playing'); now = btn = null; }
function hear(b) {
  const same = btn === b; stop(); if (same) return;
  btn = b; b.classList.add('playing'); now = new Audio(b.dataset.src); now.loop = !!b.dataset.loop;
  now.onended = stop; now.onerror = () => { b.classList.remove('playing'); b.title = 'This sound couldn’t be loaded'; }; now.play().catch(() => {});
}
window.FBS = { parse, connect, save, part, stop, get on() { return on; } };
})();
