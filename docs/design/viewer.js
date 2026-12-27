// The design page's 3D viewer: the game's own models (assets/skaters_original, assets/rink) with their animations and team colours.
// three.js comes from a CDN the first time a viewer is on screen; without it the portrait stays.
(function () {
'use strict';
let lib = null;
const three = () => lib = lib || Promise.all([import('three'), import('three/addons/loaders/GLTFLoader.js'), import('three/addons/controls/OrbitControls.js')])
  .then(([T, G, O]) => ({ T, GLTFLoader: G.GLTFLoader, OrbitControls: O.OrbitControls }));
const TEAM = [0x2f87f5, 0xf57012];
const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const NAMES = { idle: 'Standing', skate_stride: 'Skate', skate_glide: 'Glide', crossover: 'Turn', hockey_stop: 'Hockey stop', shoot_windup: 'Wind up', shoot_release: 'Shoot', check: 'Body check', poke: 'Stick check', deke: 'Deke', block: 'Block',
  celebrate: 'Celebrate', fall: 'Fall', getup: 'Get up', swing: 'Bat swing', smite: 'Smite', bow: 'Bow', cast: 'Cast', roots: 'Roots', throw: 'Throw', bless: 'Bless', flurry: 'Flurry', spin: 'Spin', one_timer_ready: 'One-timer',
  goalie_stance: 'Stance', goalie_glove: 'Glove', goalie_blocker: 'Blocker', goalie_pad_l: 'Left pad', goalie_pad_r: 'Right pad', goalie_five: 'Five-hole', goalie_butterfly: 'Butterfly', goalie_save: 'Save' };
const ABILITY = { heavy: ['swing'], paladin: ['smite'], ranger: ['bow'], sorcerer: ['cast'], druid: ['roots'], cleric: ['bless'], rogue: ['throw'], monk: ['flurry'] };
// A model in the page's one-file copy is gzipped.
const unpack = async at => new Response((await (await fetch(at)).blob()).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
const live = new Set();

// box: the .view element. opt: { look | model, team, height, onClips(names), asset(path) }
async function open(box, opt) {
  const { T, GLTFLoader, OrbitControls } = await three();
  if (!box.isConnected && !opt.offscreen) return null;
  const r = new T.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: !!opt.offscreen });
  r.setPixelRatio(Math.min(devicePixelRatio, 2));
  r.toneMapping = T.ACESFilmicToneMapping; r.toneMappingExposure = 1.15;
  const scene = new T.Scene(), cam = new T.PerspectiveCamera(30, 1, .05, 400), clock = new T.Clock();
  scene.add(new T.HemisphereLight(0xe8f4ff, 0x8a7d70, 2.4));
  const key = new T.DirectionalLight(0xfff0dc, 2.6); key.position.set(3, 6, 5); scene.add(key);
  const rim = new T.DirectionalLight(0x9cc9ff, 2); rim.position.set(-4, 4, -5); scene.add(rim);
  const floor = new T.Mesh(new T.CircleGeometry(1, 64), new T.MeshBasicMaterial({ color: 0xdcebf4, transparent: true, opacity: .92 }));
  floor.rotation.x = -Math.PI / 2; floor.position.y = -.012; if (!opt.offscreen) scene.add(floor);
  const shade = new T.Mesh(new T.CircleGeometry(1, 40), new T.MeshBasicMaterial({ color: 0x27404f, transparent: true, opacity: .25, depthWrite: false }));
  shade.rotation.x = -Math.PI / 2; shade.position.y = -.006; if (!opt.offscreen) scene.add(shade);
  const orbit = opt.offscreen ? null : new OrbitControls(cam, r.domElement);
  if (orbit) { orbit.enablePan = false; orbit.enableZoom = false; orbit.autoRotate = !still; orbit.autoRotateSpeed = 1.1; orbit.maxPolarAngle = 1.6; orbit.minPolarAngle = .6; orbit.addEventListener('start', () => { orbit.autoRotate = false; }); r.domElement.style.touchAction = 'pan-y'; }
  let root = null, mixer = null, clips = [], busy = 0, seen = true, dead = false, base = null;
  const self = { box };
  const size = () => { const w = box.clientWidth || 400, h = box.clientHeight || 500; r.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix(); };
  const frame = () => {
    const b = new T.Box3().setFromObject(root), c = b.getCenter(new T.Vector3()), s = b.getSize(new T.Vector3());
    const tall = opt.height ? opt.height : Math.max(s.y, .3), wide = Math.max(s.x, s.z), far = Math.max(tall * (opt.offscreen ? 1.28 : 1.4), wide / Math.min(cam.aspect, 1.2) * (opt.model ? 1.25 : .9)) / (2 * Math.tan(cam.fov * Math.PI / 360));
    const low = opt.model ? b.min.y : 0, y = opt.model ? c.y : tall * .48; cam.position.set(c.x + far * .5, y + far * .2, c.z + far * .86); cam.lookAt(c.x, y, c.z);
    if (orbit) { orbit.target.set(c.x, y, c.z); orbit.update(); }
    floor.position.set(c.x, low - .012, c.z); shade.position.set(c.x, low - .006, c.z); floor.scale.setScalar(Math.max(wide * .8, tall * .75)); shade.scale.setScalar(Math.max(Math.min(s.x, s.z) * .5, .35));
  };
  self.show = async o => {
    Object.assign(opt, o); const n = ++busy, path = opt.model || `assets/skaters_original/${opt.look}.glb`;
    box.classList.add('loading');
    const at = opt.asset(path, true);
    const g = window.FBPACK && at.startsWith('blob:') ? await new GLTFLoader().parseAsync(await unpack(at), '') : await new GLTFLoader().loadAsync(at);
    if (n !== busy || dead) return;
    if (root) scene.remove(root);
    root = g.scene; scene.add(root); clips = g.animations; mixer = new T.AnimationMixer(root); base = null;
    root.traverse(m => { if (m.isMesh) { m.frustumCulled = false; for (const t of [].concat(m.material)) { t.metalness = Math.min(t.metalness || 0, .35); if (t.map && !/^fb_/.test(t.name) && !base) base = t; } } });
    if (opt.look) { await self.team(opt.team || 0); if (n !== busy || dead) return; }
    const ab = ABILITY[(opt.look || '').replace(/^[a-z]+_/, '')] || [], order = [...ab, 'skate_stride', 'goalie_stance', 'shoot_windup', 'shoot_release', 'check', 'poke', 'deke', 'hockey_stop', 'block', 'celebrate', 'goalie_glove', 'goalie_blocker', 'goalie_pad_l', 'goalie_pad_r', 'goalie_five', 'goalie_butterfly'];
    const have = order.filter(k => clips.some(c => c.name === k));
    self.play(have.includes(opt.clip) ? opt.clip : clips.some(c => c.name === (opt.start || 'skate_glide')) ? (opt.start || 'skate_glide') : have[0]);
    mixer.update(opt.at || 0); size(); root.updateMatrixWorld(true); frame(); r.render(scene, cam);
    if (opt.onClips) opt.onClips(have.map(k => [k, NAMES[k] || k]), self);
    box.classList.remove('loading'); box.classList.add('ready');
  };
  self.team = async t => {
    opt.team = t; const col = new T.Color(TEAM[t]);
    root && root.traverse(m => { if (m.isMesh) for (const x of [].concat(m.material)) if (/^fb_team/.test(x.name)) x.color.copy(col); });
    if (!base || !opt.look) return;
    try { const x = await new T.TextureLoader().setCrossOrigin('anonymous').loadAsync(opt.asset(`assets/skaters_original/${opt.look}_team${t}.jpg`, true)); if (dead || opt.team !== t) return; x.flipY = false; x.colorSpace = T.SRGBColorSpace; x.anisotropy = 4; base.map = x; base.needsUpdate = true; } catch (e) { /* the model's own colours stay */ }
  };
  self.play = k => { const c = mixer && clips.find(c => c.name === k); if (!c) return; opt.clip = k; mixer.stopAllAction(); mixer.clipAction(c).reset().play(); mixer.timeScale = /swing|smite|bow|cast|roots|throw|bless|flurry|shoot|check|poke|deke|goalie_(glove|block|pad|five)/.test(k) ? .6 : 1; };
  self.picture = () => { r.render(scene, cam); return r.domElement.toDataURL('image/png'); };
  self.close = () => { dead = true; live.delete(self); r.setAnimationLoop(null); io.disconnect(); ro.disconnect(); if (orbit) orbit.dispose(); r.dispose(); r.forceContextLoss(); r.domElement.remove(); };
  const io = new IntersectionObserver(e => { seen = e[0].isIntersecting; }), ro = new ResizeObserver(() => { size(); if (root) r.render(scene, cam); });
  live.add(self);
  box.prepend(r.domElement); size(); io.observe(box); ro.observe(box);
  await self.show({});
  if (!opt.offscreen && !dead) r.setAnimationLoop(() => { const d = Math.min(clock.getDelta(), .05); if (!seen || document.hidden) return; mixer && mixer.update(d); orbit.update(); r.render(scene, cam); });
  return self;
}
window.FBV = { open, NAMES, closeAll() { for (const v of [...live]) v.close(); } };
})();
