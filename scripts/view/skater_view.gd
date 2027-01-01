class_name SkaterView
extends Node3D
## A skater (or goalie) on the ice: the Spoken Realms character on skates with its stick, gloves and shoulder pads
## in the team colour, a coloured ring under it, its clips driven from the sim's VIEW fields (scripts/sim/skater.gd).
##
## The models are built by tools/skaters/build_all.py (Skins.file): every clip is authored with the
## stick on the character's left (+x in model space) and the blade at Skater.blade(); a skater whose blade is on the
## other side is drawn mirrored. Missing asset: a capsule in the team colour, so the game never breaks.
##
## Clips: idle, skate_glide and skate_stride (phase-locked to Skater.stride, blended in by push), crossover /
## crossover_r (carving to its left / right), and one action at a time over the top (the state's clip, cross-faded):
## hockey_stop, shoot_windup (scrubbed by charge; also as a spin with a shot queued ends, #29), shoot_release,
## one_timer_ready, check, deke / deke_l, spin / spin_r, poke, fall, getup, celebrate (celebrate_slide, celebrate_knee: #433), goalie_stance, goalie_butterfly,
## goalie_save / goalie_save_r, the save moves goalie_glove, goalie_blocker, goalie_pad_l, goalie_pad_r and goalie_five
## (#104: Skater.save_move at move_t), and the barbarian's swing (#63).
## Head off (#63): a HEADLESS skater's head is hidden and a copy of it flies off, tumbling (_head).
## Body checks (#75): a stumble or a knock-back rocks the body (Skater.wobble; the way he was hit, and a fall's or a throw's:
## HitReact, #445); an EXPLODED skater is gone in a cartoon
## burst, a puff of snow and bits of its kit flying along the hit (_burst), until it's back on an own end-zone dot (#131).
## Pinned to the boards (#76): leaning into them (the check's pose, held), shoved against them, shaking.
## The stick check (#77): the poke's jab, the body turned part way toward where the stick goes (STICK_TURN).
## The Ranger's arrow (#115): the bow clip (the nocked arrow and the drawn string are in the model, on the fb_arrow and
## fb_string bones); once loosed, the archer's view draws its arrow from the archer's arrow_* fields (_arrow): a
## shaft with a steel head and team-coloured fletching, a faint streak behind it in flight, stuck where it stopped.
## The Sorcerer (#126): the cast clip (the staff raised, then swept down to the ice, as she freezes the puck: #159; the
## frozen puck's ice is PuckView's); her magic attraction's ribbon from the puck to her blade (AttractRibbonView, while
## pull_t >= 0; the puck's drawn position is SkaterView.puck_at, set by whoever draws the frame) is a view piece of its
## own, a child of her view placed in its frame (_sorcery), so another look can be swapped in. Her mirrors (#163: two
## copies of her moving as she does, a fake puck on each stick) are MirrorView's (scripts/view/mirror_view.gd), a
## child of her view made the first time they show; mirrors_up tells the puck marker and name tags to keep quiet.
## The barbarian's blast (#160): his charged shot's glow and sparks on the blade, and the fireball where it burst through
## a defender, a BlastFx child (scripts/view/blast_fx.gd) while either shows (_blast_view).
## The Ranger's and the Cleric's armed next shot (#198: Skater.rocket_armed, guide_armed): a green or gold glow on the
## blade, a ChargeFx child (scripts/view/charge_fx.gd) while it's armed (_charge_view).
## The Druid's penguin (ticket 164): while he is shifted (Skater.penguin_t > 0) the view rebuilds itself as his penguin
## look (Skater.drawn_look: realm_penguin, greenskins_penguin; _shape), and back after; a puff of leaves and feathers
## shows each way (ShiftPuffFx, from shift_t). `base_look` stays his own.

const LEAN_MAX := 0.30                 # radians the body tips into a full carve
const MOVE_IN := 7.0                   # a second: from standing into skating as he pushes off (#570; the real skating 3, as out of it)
const CROSS_OUT := 6.0                 # ... a turn's crossover out of the way of the other one's (#513; the real skating's 10: his lean less) ...
const CROSS_IN := 4.0                  # ... and in (and out into straight skating)
const FADE := 9.0                      # blend weights move this fast (per second)
const ACT_FADE := 0.10                 # seconds to cross-fade from one action clip to the next
const ACT_OUT := 0.30                  # ... and out of the last one into skating (#509: 0.15; the top hand has further to go, back beside the hip)
const AGAIN := 0.05                    # s apart in an action's clip: more, and it fades over to itself instead of jumping there
const RELEASE_HIT := 0.14              # where shoot_release's blade meets the puck (the sim's SHOOT starts there)
const MOUTH_AHEAD := 0.26              # m: a Dragon-Knight's mouth, ahead of his head bone (mouth_at, #439) ...
const MOUTH_UP := 0.06                 # ... and above it
const WRIST_DRAW := 0.4                # #217: how far through shoot_windup a wrist shot draws the stick at the meter's top
const SAVE_TIME := 0.45                # a goalie's SAVE before it settles again (goalie.gd)
const KNEEL_AT := 0.2                  # s: the block clip (#154) is down on the knee by here, held after (skate_poses.KNEEL_AT)
const TWIN := {"spin": "spin_r", "spin_r": "spin", "deke": "deke_l", "deke_l": "deke",
		"goalie_save": "goalie_save_r", "goalie_save_r": "goalie_save", "goalie_glove": "goalie_blocker",
		"goalie_blocker": "goalie_glove", "goalie_pad_l": "goalie_pad_r", "goalie_pad_r": "goalie_pad_l"}
const RING_R := {"heavy": 0.62, "medium": 0.58, "light": 0.52, "goalie": 0.9}
# The flying head (#63; Claude's numbers): it pops up off the shoulders and away along Skater.head_dir, tumbling end
# over end, bounces on the ice and shrinks away just before the skater is back, head on, on a dot. Cartoon, no
# blood: the neck is left bare.
const HEAD_UP := 4.2                   # m/s up as it comes off (up some 0.6 m, at 0.3 s)
const HEAD_OUT := 3.8                  # m/s along the swing
const HEAD_G := 14.0                   # m/s/s: more than real gravity, so it lands (about 0.8 s) and hops once in the second
const HEAD_SPIN := 13.0                # rad/s end over end
const HEAD_R := 0.14                   # m: it bounces with its middle this high off the ice
const HEAD_BOUNCE := 0.45              # of its fall speed it keeps in the bounce
const HEAD_GONE := 0.12                # s before the respawn it shrinks away
# The explode (#75; Claude's numbers): cartoon, no gore. The body swells a touch and is gone; a puff of snow balls up
# where it stood and bits of its kit (the stick in two, the gloves, the skates, a scrap of its uniform) fly off along
# the hit, tumbling, bounce and lie on the ice; all of it shrinks away just before the respawn.
const WOBBLE_HZ := 17.0                # rad/s of the wobble after a stumble or a knock-back
const CHECK_IN := 1.8                  # the check clip's start this much faster, ...
const CHECK_AT := 0.24                 # ... held here: low, the skates driving
const PIN_POSE := 0.55                 # PINNED (#76): the check clip held this far through, shaking ...
const PIN_SHAKE := 0.07                # ... this much (radians), at
const PIN_HZ := 26.0                   # rad/s
const STICK_TURN := 0.6                # of the angle to the stick check's way the body turns (#77), at most 75 degrees
const BURST_SWELL := 0.04              # s: the body swells to 1.12 ...
const BURST_GONE := 0.08               # ... and is gone by this
const BURST_G := 12.0                  # m/s/s on the bits
const BURST_PUFFS := 16               # snow puffs: they balloon out from where it stood and melt away
# The snap, the wrist shot and the pass (ticket 446), for a look with their clips: how far the wind-up draws the puck from
# the sim's (toward the stick side, ahead: skate_poses.py's WRIST_BACK and PASS_BACK), and where a release starts (the
# puck has gone: the blade is already sweeping).
# (the puck DRAW_FACE ahead of the blade's middle: in front of its face, not through it)
const DRAW_FACE := 0.035
const DRAW_BACK := 4.0            # m/s, the most: about the clips' own cross-fade
const WRIST_BACK := Vector2(0.12, -0.38 + DRAW_FACE)
const PASS_BACK := Vector2(0.05, -0.24 + DRAW_FACE)
const SWEEP_FROM := 0.02
const RELEASES := {"slap": "shoot_release", "wrist": "wrist_release", "snap": "snap_release", "pass": "pass_release"}
const START_SLOW := 2.5                # m/s: up to here the stride is the quick first steps (ticket 442) ...
const START_FAST := 6.5                # ... and from here the long stride
const BACK_LEGS := 0.3                 # m/s: how fast he must move back (or ahead) with RB held for the stride to turn round
const WOOD := Color(0.55, 0.36, 0.18)
const LEATHER := Color(0.25, 0.16, 0.1)
const STEEL := Color(0.72, 0.74, 0.78)
const SNOW := Color(0.94, 0.97, 1.0)
## #327 (Sean: "The lighting on all the characters is very desaturated"): every mesh of a skater is also on this render
## layer (20), the only thing the arenas' skater fill lights (RinkView.skater_fill) reach. Clear of DevOverlay's 11-18.
const LIGHT_LAYER := 1 << 19
const ARROW_LEN := 0.95                # m, tip to nock: a long arrow, so it reads at a distance (#115)
const ARROW_R := 0.016                 # m: the shaft, thicker than a real one for the same reason
const STREAK_LEN := 4.0                # m of faint streak behind it in flight (about a tick and a half at 45 m/s x 3)

var look := ""                         # the model drawn now (the Druid's penguin while shifted, ticket 164)
var asked := ""                        # the look drawn now by its own name; `look` is the model it is drawn with (Settings.model_of, #501)
var base_look := ""                    # the skater's own look, as setup() was given it
var team := 0
var color := Color.WHITE
var fallback := false                  # true when the model could not be loaded (a capsule stands in)

var _lean_node: Node3D                 # tips into carves
var _mirror_node: Node3D               # scale.x = -1 for a blade on the other side
var _model: Node3D
var _tree: AnimationTree
var _player: AnimationPlayer
var _ring: MeshInstance3D
var _spray: SnowSpray
var _len := {}                         # clip -> seconds
var _w := {"move": 0.0, "stride": 0.0, "cross": 0.0, "act": 0.0, "slot": 0.0, "start": 1.0, "back": 0.0}
var _t := {"idle": 0.0, "glide": 0.0, "cross": 0.0, "loop": 0.0}
var _slot_clip := ["", ""]             # the action clip in slot a / b
var _slot_t := [0.0, 0.0]
var _slot := 0                         # the slot playing now
var _cross_clip := ""
var _mirror := 1.0
var _flipped := false                  # the stick changed sides this frame
var _goalie := false                   # a goalie look: its goalie clips hold the stick in the right (blocker) hand,
                                       # the catching glove on the left; every other clip holds it on the left
var _lean := 0.0
var _hands: StickHands                 # the stickhandling layer (ticket 245: scripts/view/stick_hands.gd), null for a look without it
var _hit: HitReact                     # how he takes a hit (#445: scripts/view/hit_react.gd), every look
var _cross: CrossCheck          # the body check: the stick shoved out across the chest (#505)
var _deke_hands: DekeHands             # the deke drawn on the real puck (#390: scripts/view/deke_hands.gd), every look
var _shot := "pass"                    # what he winds up for, or just let go: a key of RELEASES
var shot_back := Vector2.ZERO         # how far his wind-up has drawn the puck
var _legs: SkateLegs                   # the legs skating on under a shot (ticket 443: scripts/view/skate_legs.gd), null for a look without
var _shot_stick: ShotStick              # the snap and the wrist shot (#443: scripts/view/shot_stick.gd), null for goalies
var _two: TwoHands                      # both hands on the stick (ticket 463: scripts/view/two_hands.gd), null for a look with _legs and for goalies (the other hand is the catching glove)
var _real := false                     # the look has the real skating's clips (ticket 442: "skate_start", "skate_back")
var puck_shift := Vector3.ZERO         # where this skater's puck is drawn from the sim's this frame (ticket 245; zero without the layer)
var _last_state := -1
var _last_action := ""
var _back_legs := false       # #344: the stride clip is running in reverse now

var _clear: StickClear                  # the stick round his body, not through it (#511: scripts/view/stick_clear.gd), null for goalies
static var no_clear := false            # the checks' knob, as no_two
static var no_two := false             # the checks' and the picture tools' knob (motion_check, scene_shot --clips=1): the clips' own hands
static var _team_mats := {}
static var _uniform_mats := {}
static var _uniform_pics := {}         # "<look>_team<side>" -> its uniform's texture, or null (keep_uniform)
static var _heads := {}                # look -> its head as a mesh of its own (#63; _head_mesh), or {} if it has none

var _skel: Skeleton3D
var _head_bone := -1                   # the skeleton's head bone, -1 for none (goalies: nobody swings at them)
var _head_fly: Node3D                  # the flying copy, its origin at the head's middle (placed in the world each frame;
                                       # a child only while it flies: a hidden node breaks the picture tools' GLB import)
var _head_off := false                 # the head is off now (HEADLESS)
var _head_p0 := Vector3.ZERO           # where the head's middle was as it came off
var _head_b0 := Basis.IDENTITY         # and how it was turned
var _arrow_node: Node3D               # the Ranger's arrow once loosed (#115), placed back into this view's frame
var _streak: MeshInstance3D            # its streak, shown in flight only
var _ribbon_view: AttractRibbonView    # her magic attraction's ribbon (#126), built the first time she draws a puck
var _mirror_view: MirrorView           # her mirrors (#163), built the first time they show
var mirrors_up := false                # her mirrors are up this frame (#163): PuckMarker hides (it would give her away)
static var puck_at := Vector3.ZERO     # the puck where it is drawn this frame (Game, the picture tools): the ribbon's end
var _smite_fx: SmiteFx                 # the Paladin's smite drawn (#123: scripts/view/smite_fx.gd), a child while it shows
var _holy_fx: HolyFx                   # his holy light drawn (#161: scripts/view/holy_fx.gd), a child while it shows
var _shield_fx: ShieldFx               # a Cleric's shield on this skater (#175: scripts/view/shield_fx.gd), while it shows
var _cleric_fx: ClericFx               # a Cleric's silence ring and blessing (#175: scripts/view/cleric_fx.gd)
var _roots_fx: RootsFx                 # vines round this skater's feet while a Druid's roots hold it (#156: scripts/view/roots_fx.gd)
var _roots_line: RootsLineFx           # the Druid's line of roots (#156: scripts/view/roots_line_fx.gd), a child while it shows
var _thorns_fx: ThornsFx               # the Druid's thorns flicker (#141: scripts/view/thorns_fx.gd), a child while it shows
var _rogue_fx: RogueFx                 # the Rogue's bomb, cloud and dagger glint (#174: scripts/view/rogue_fx.gd), a child while any shows
var _monk_fx: MonkFx                   # the Monk's flurry, burst and tip (#173: scripts/view/monk_fx.gd), while one shows
var _blast_fx: BlastFx                 # the barbarian's blast (#160: scripts/view/blast_fx.gd), a child while it shows
var _charge_fx: ChargeFx               # the Ranger's / the Cleric's armed shot (#198: scripts/view/charge_fx.gd)
var _conc_fx: ConcFx                   # the broken spell's cue over its caster (#301: scripts/view/conc_fx.gd), a child while it shows
var _pop_t := -1.0                     # s since a Cleric's shield on this skater was cut short (#301: ShieldFx.pop), -1: not popping
var _pop_at := Vector3.ZERO            # ... and where he was the frame before
var _puff_fx: ShiftPuffFx              # the Druid's shape-shift puff (ticket 164: scripts/view/shift_puff_fx.gd), a child while it shows
static var _shapes := {}               # look -> its PackedScene, loaded at setup for a look that can shift (no hitch mid-match)
var _burst_node: Node3D                # EXPLODED (#75): the puff and the bits, a child while it lasts
var _bits: Array = []                  # [node, launch velocity (local), spin axis, spin rate, start (local)]
var _sat := false                      # hidden for sitting out (#563)
var _puffs: Array = []                 # [node, which way it goes (local), its size, how high it starts, how far it goes]


## Is `s` sitting the match out (#563)? Then it isn't drawn (set only as that changes: practice hides views its own way).
func absent(s: Skater) -> bool:
	if s.sitting != _sat:
		_sat = s.sitting
		visible = not _sat
	return _sat


## Builds the model, stick, skates and team colour for look ("realm_heavy", "greenskins_goalie" ...).
func setup(p_look: String, p_team: int, p_color: Color) -> void:
	base_look = p_look
	_build_look(p_look, p_team, p_color)


## Builds the model, stick, skates and team colour for the look drawn now (the skater's own, or the Druid's penguin).
func _build_look(p_look: String, p_team: int, p_color: Color) -> void:
	asked = p_look
	look = Settings.model_of(p_look)
	var alt := Settings.model_of(String(Skater.PENGUIN_LOOKS.get(base_look, "")))
	if alt != "" and not _shapes.has(alt) and Skins.built(alt):
		_shapes[alt] = load(Skins.file(alt))
	team = p_team
	color = p_color
	_goalie = asked.contains("goalie")
	_skel = null
	_head_bone = -1
	_free_head()
	_head_off = false
	for c in get_children():
		remove_child(c)        # (out of the tree at once: a shift mid-match never draws both models for a frame)
		c.queue_free()
	_arrow_node = null
	_streak = null
	_ribbon_view = null
	_mirror_view = null
	_smite_fx = null
	_holy_fx = null
	_shield_fx = null
	_cleric_fx = null
	_roots_fx = null
	_roots_line = null
	_thorns_fx = null
	_rogue_fx = null
	_blast_fx = null
	_charge_fx = null
	_puff_fx = null
	_conc_fx = null
	_pop_t = -1.0
	_burst_node = null
	_bits.clear()
	_puffs.clear()
	_len.clear()
	_slot_clip = ["", ""]
	_tree = null
	_player = null
	_monk_fx = null
	_hands = null
	_deke_hands = null
	_hit = null
	_cross = null
	_legs = null
	_shot_stick = null
	_two = null
	_clear = null
	puck_shift = Vector3.ZERO
	_lean_node = Node3D.new()
	_lean_node.name = "Lean"
	add_child(_lean_node)
	_mirror_node = Node3D.new()
	_mirror_node.name = "Body"
	_lean_node.add_child(_mirror_node)
	_build_ring()
	_build_spray()
	var path := Skins.file(ClassArt.model(look))   # (#386 on: a December class's stand-in till its model is built)
	var scene: PackedScene = _shapes.get(ClassArt.model(look), null)
	if scene == null:
		scene = load(path) if ResourceLoader.exists(path) else null
	if scene == null:
		_build_fallback()
		return
	_model = scene.instantiate()
	_mirror_node.add_child(_model)
	_player = _find(_model, "AnimationPlayer") as AnimationPlayer
	if _player == null:
		return
	_player.active = false
	for clip in _player.get_animation_list():
		_len[String(clip)] = _player.get_animation(clip).length
	_tint(_model)
	ClassArt.mark(_model, look)
	SkaterLight.edge(_model, color)
	_build_tree()
	_build_head()
	_hands = StickHands.make(look, _model)
	_deke_hands = DekeHands.make(look, _model)
	_hit = HitReact.make(_deke_hands, _player.get_animation(&"fall") if _len.has("fall") else null,
			_player.get_animation(&"getup") if _len.has("getup") else null)
	_cross = CrossCheck.make(_hit)
	_real = _len.has("skate_start") and _len.has("skate_back")
	_legs = SkateLegs.make(_deke_hands) if not _goalie else null
	if _legs != null:
		_legs.tight = _real
	_shot_stick = ShotStick.make(_deke_hands) if not _goalie else null
	_two = TwoHands.make(look, _deke_hands, _player.get_animation(&"skate_glide"), _model) if not _real and not _goalie and _len.has("skate_glide") else null
	_clear = StickClear.make(look, _deke_hands, _model) if not _goalie else null
	lit_by_fill(self)


## Puts every mesh under root on LIGHT_LAYER as well (#327): the arenas' skater fill lights it, nothing else. And no
## shadow falls on it (#517, "too many shadows on them"); it still casts its own on the ice.
static func lit_by_fill(root: Node) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).layers |= LIGHT_LAYER
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m != null:
				m.disable_receive_shadows = true


## Every rendered frame: where it is and what it is doing, from the sim's VIEW fields.
func sync(s: Skater, dt: float) -> void:
	if absent(s):
		return
	_shape(s)
	if s.has_puck:
		PuckView.carry_shift = Vector3.ZERO     # (ticket 245: set below by a look that stickhandles)
	position = s.pos
	rotation = Vector3(0.0, s.facing, 0.0)
	var model_x := Vector3(cos(s.facing), 0.0, -sin(s.facing))      # the model's +x (its left) in the world
	var sim_x := signf(s.right().dot(model_x))                         # the sim's "right" along the model's +x
	if sim_x == 0.0:
		sim_x = 1.0
	var side := s.right().dot(model_x) * s.stick_side                # the blade's side (in a spin blade() goes round)
	var held := 1.0          # the side the clip holds the stick: +1 the character's left
	if _goalie and s.state in [Skater.State.GOALIE, Skater.State.BUTTERFLY, Skater.State.SAVE]:
		held = -1.0
	var m := -1.0 if side * held < -0.01 else 1.0
	_flipped = m != _mirror
	_mirror = m
	_mirror_node.scale = Vector3(_mirror, 1.0, 1.0)
	var lean_x := s.lean * sim_x                                       # + carving toward the model's +x
	var lean_to := lean_x if s.state == Skater.State.SKATE else 0.0
	_lean = move_toward(_lean, lean_to, dt * 4.0)
	_lean_node.rotation = Vector3(0.0, 0.0, -_lean * LEAN_MAX)
	if s.wobble > 0.0 and (s.down_dir == Vector3.ZERO or _hit == null) and (s.state == Skater.State.SKATE or s.whiff > 0.0):
		# rocked by a body check (#75): a quick wobble, back and forth and side to side, dying away
		var w := s.wobble_amp * minf(s.wobble / 0.35, 1.0) * sin(s.wobble * WOBBLE_HZ)
		_lean_node.rotation.x += w * 0.7
		_lean_node.rotation.z += w
	if s.state == Skater.State.STICK and s.stick_dir != Vector3.ZERO:
		# the stick check (#77): the body turns part way toward the stick's way (the jab goes ahead of the body)
		var rel := angle_difference(s.facing, atan2(s.stick_dir.x, s.stick_dir.z))
		var k := clampf(minf(s.state_t, Match.STICK_TIME - s.state_t) / 0.06, 0.0, 1.0)
		_lean_node.rotation.y = clampf(rel * STICK_TURN, -1.31, 1.31) * k
	elif s.state == Skater.State.PINNED:
		# pressed into the boards (#76): leaning in, shaking as it struggles, calming toward the end
		var left := clampf((s.hold_t - s.state_t) / 0.5, 0.0, 1.0)
		_lean_node.rotation.x += 0.12 + PIN_SHAKE * 0.5 * left * sin(s.state_t * PIN_HZ * 0.7)
		_lean_node.rotation.z += PIN_SHAKE * left * sin(s.state_t * PIN_HZ)
	_update_ring(s)
	_arrow(s)
	_sorcery(s)
	_mirrors(s, dt)
	_smite(s)
	_holy(s)
	_cleric(s, dt)
	_conc(s)
	_druid_fx(s)
	_rogue(s)
	_puff(s)
	_blast_view(s)
	_charge_view(s)
	_monk(s)
	_kit_fx(s, dt)   # #386 on: the December classes' effects (ClassFx)
	_snow(s, dt)
	_last_state = s.state
	_burst(s)
	if _tree == null:
		_fallback_pose(s)
		return
	_drive(s, dt, lean_x, sim_x)
	if _hit != null:
		_hit.apply(s, _lean_node, _w.act, _spray)   # #445: the way and the force of a hit: the fall, the throw, the stagger
	if _deke_hands != null:
		# #390, #414: the blade on a deke's or a dangle's puck, the body moving with it (legs, chest, head)
		_deke_hands.apply(s, dt, _last_action == "")
	puck_shift = Vector3.ZERO
	if _hands != null:
		# stickhandling (ticket 245): the stick laid on the drawn puck and the hands on the stick, fading with the actions
		# (and with a dangle's body, #414)
		var dh := _deke_hands.weight if _deke_hands != null else 0.0
		if _shot_stick != null:      # (a shot's puck lies still)
			dh = maxf(dh, _shot_stick.weight if not ShotStick.wants(s) else minf(_shot_stick.weight + dt / ShotStick.FADE, 1.0))
			if s.square_up() and s.has_puck:
				dh = 1.0                 # (nor does he stickhandle on the way from there into the slap)
		puck_shift = _hands.apply(s, dt, (1.0 - _w.act) * (1.0 - dh))
	if _shot_stick != null:
		_shot_stick.apply(s, dt)
		if _real and _shot_stick.weight > 0.0:
			_legs.onto_stick("", true)      # (an arm too short for how far the blade goes: its hand slides along the shaft)
	if _legs != null and _real and _w.act > 0.001:
		_legs.onto_stick(_slot_clip[_slot])
	if _clear != null and not no_clear:
		_clear.apply(TwoHands.held(_slot_clip, _w.slot, _w.act), dt, _cross.weight if _cross != null else 0.0)      # (CrossCheck holds the stick out itself) #511: round his body, not through it
	if _two != null and not no_two:
		_two.apply(TwoHands.held(_slot_clip, _w.slot, _w.act), dt, _w.act <= 0.001 and (_deke_hands == null or _deke_hands.weight <= 0.001) \
				and (_shot_stick == null or _shot_stick.weight <= 0.001))
	if _cross != null:
		_cross.apply(s, dt, self)   # #505: the body check's cross-check, both hands on the stick
	if s.has_puck:
		if shot_back != Vector2.ZERO:      # the wind-up's draw (ticket 446)
			puck_shift += s.right() * (s.stick_side * shot_back.x) + s.forward() * shot_back.y
		if s.gloved and _deke_hands != null:   # #525: a goalie's catch is in his glove, not on his stick
			puck_shift = _deke_hands.glove() - s.blade()
		PuckView.carry_shift = puck_shift
	_head(s)


# ---------------------------------------------------------------- the clips
func _drive(s: Skater, dt: float, lean_x: float, sim_x: float) -> void:
	var speed := Vector2(s.vel.x, s.vel.z).length()
	var action := ""
	var at := 0.0
	var loop_t: float = _t.loop
	var drawn := Vector2.ZERO
	if s.state != Skater.State.SHOOT:
		_shot = _winding(s)
	elif s.swing_t < 0.0 and s.whiff <= 0.0:
		# what the sim says left his stick, not a guess from the wind-up (a one-timer let go late never showed one)
		_shot = {Match.SNAP: "snap", Match.WRIST: "wrist", Match.SLAP: "slap", "one_timer": "slap"}.get(s.shot_kind, "pass")
	_t.loop += dt
	match s.state:
		Skater.State.STOP:
			action = "hockey_stop"
			at = s.state_t
		Skater.State.SHOOT when _shot_stick != null and ShotStick.going(s) and s.shot_way != Vector3.ZERO:
			action = ""        # #443: he skates on, ShotStick has the stick
		Skater.State.SHOOT when _len.has("wrist_release") and _shot != "slap" and s.swing_t < 0.0 and s.whiff <= 0.0:
			action = RELEASES[_shot]
			at = SWEEP_FROM + s.state_t * (_clip_len(action) - SWEEP_FROM) / Match.SHOOT_TIME
		Skater.State.SHOOT:
			action = "shoot_release"
			at = RELEASE_HIT + s.state_t * (_clip_len(action) - RELEASE_HIT) / Match.SHOOT_TIME
			if s.swing_t >= 0.0:     # #348: a one-timer's swing comes down to the ice as its window runs out ...
				at = RELEASE_HIT * clampf(s.swing_t / maxf(s.swing_w, 0.01), 0.0, 1.0)
			elif s.whiff > 0.0:      # ... and, meeting nothing, goes on round slowly while he gets over it
				at = RELEASE_HIT + s.state_t * (_clip_len(action) - RELEASE_HIT) / maxf(s.state_t + s.whiff, 0.05)
		Skater.State.CHECK:
			# (#505: down into the lunge and held there to its end, the legs under CrossCheck's shove)
			action = "check"
			at = minf(s.state_t * CHECK_IN, CHECK_AT)
		Skater.State.DEKE:
			action = "deke_l" if s.deke_dir * sim_x * _mirror > 0.0 else "deke"
			at = _fit(action, s.state_t, Match.DEKE_TIME)
		Skater.State.STICK:
			action = "poke"
			at = _fit(action, s.state_t, Match.STICK_TIME)
		Skater.State.DOWN, Skater.State.HEADLESS, Skater.State.EXPLODED:
			action = "fall"
			at = HitReact.fall_at(s)   # #445: drawn out over a throw through the air
		Skater.State.PINNED:
			action = "check"
			at = _clip_len("check") * PIN_POSE
		Skater.State.SWING:
			action = "swing"
			at = _fit(action, s.state_t, Match.SWING_TIME)
		Skater.State.SMITE:
			action = "smite"   # the Paladin's smite (#123): overhead, the slam at Match.SMITE_WINDUP, back to the carry
			at = _fit(action, s.state_t, Match.SMITE_TIME)
		Skater.State.ROOTS:
			action = "roots"   # the Druid's roots (#141, #156): the stick pointed the way he aims, the blade stamped down at Match.ROOTS_HIT
			at = _fit(action, s.state_t, Match.ROOTS_TIME)
		Skater.State.FLURRY:
			action = "flurry"  # the Monk's flurry (#173): jabs swept across the half circle, the blade where the sim's is
			at = _fit(action, s.state_t, Match.FLURRY_TIME)
		Skater.State.BOW:
			action = "bow"     # the Ranger's arrow (#115): the draw, the loose, the follow-through
			at = _fit(action, s.state_t, Match.BOW_TIME)
		Skater.State.CAST:
			action = "cast"    # the Sorcerer's freeze (#159): the staff up, swept down to the ice
			at = _fit(action, s.state_t, Match.CAST_TIME)
		Skater.State.THROW:
			action = "throw"   # the Rogue's smoke bomb (#174): from the belt, overhand, let go at Match.SMOKE_THROW
			at = _fit(action, s.state_t, Match.SMOKE_TIME)
		Skater.State.WRAP:
			# the Rogue's wrap-around (#283): skating round the net, then the reach round the post, Wraparound's timing
			if s.wrap_t >= 0.0:
				action = "wrap" if Wraparound.forehand(s) else "wrap_b"
				at = _fit(action, s.wrap_t, Wraparound.TIME)
		Skater.State.BLESS:
			action = "bless"   # the Cleric's shield (#175): the stick raised to the teammate and back
			at = _fit(action, s.state_t, Match.BLESS_TIME)
		Skater.State.GETUP:
			action = "getup"
			at = _fit(action, s.state_t, Match.GETUP_TIME)
		Skater.State.BLOCK:
			# the block (#154): down on one knee over the sim's BLOCK_DOWN, the stick across the ice, held there
			action = "block"
			at = minf(s.state_t / Match.BLOCK_DOWN, 1.0) * KNEEL_AT
		Skater.State.BLOCK_UP:
			action = "block"   # the way down played back up over BLOCK_RISE
			at = maxf(1.0 - s.state_t / Match.BLOCK_RISE, 0.0) * KNEEL_AT
		Skater.State.GOALIE:
			action = "goalie_stance"
			at = fmod(loop_t, _clip_len("goalie_stance"))
		Skater.State.BUTTERFLY:
			action = "goalie_butterfly"
			at = s.state_t
		Skater.State.SAVE when s.save_move != Goalie.Move.NONE and _len.has("goalie_five"):
			# the save moves (#104), at the sim's move_t: the clips are authored with the glove on the model's +x (its
			# left), so a move to the sim's left is on +x unless the model is mirrored
			var left := s.save_move in [Goalie.Move.GLOVE, Goalie.Move.PAD_L]
			var plus := (-1.0 if left else 1.0) * sim_x * _mirror > 0.0
			match s.save_move:
				Goalie.Move.GLOVE, Goalie.Move.BLOCKER:
					action = "goalie_glove" if plus else "goalie_blocker"
				Goalie.Move.PAD_L, Goalie.Move.PAD_R:
					action = "goalie_pad_l" if plus else "goalie_pad_r"
				_:
					action = "goalie_five"
			at = clampf(maxf(s.move_t, 0.0), 0.0, _clip_len(action) - 0.001)
		Skater.State.SAVE:
			if absf(s.save_dir) < 0.3:
				action = "goalie_butterfly"
			else:
				action = "goalie_save" if s.save_dir * sim_x * _mirror > 0.0 else "goalie_save_r"
			at = _fit(action, s.state_t, SAVE_TIME) if action != "goalie_butterfly" else s.state_t
		Skater.State.CELEBRATE when s.cheer == Skater.CHEER_SLIDE and _len.has("celebrate_slide"):
			# the scorer's belly slide (#433): skating in underneath (no action) until the sim's dive, then the clip, held
			if s.cheer_t >= 0.0:
				action = "celebrate_slide"
				at = minf(s.cheer_t, _clip_len(action) - 0.001)
		Skater.State.CELEBRATE when s.cheer == Skater.CHEER_KNEE and _len.has("celebrate_knee"):
			action = "celebrate_knee"   # the scorer down on one knee pumping a fist (#433), held at its end
			at = minf(s.state_t, _clip_len(action) - 0.001)
		Skater.State.CELEBRATE:
			action = "celebrate"
			at = fmod(s.state_t, _clip_len("celebrate"))
		_:
			if s.slap_t >= 0.0 and s.has_puck:
				# #217: the slap's wind-up: from the wrist shot's draw up to the full wind-up, held there (the stick high)
				action = "shoot_windup"
				at = lerpf(WRIST_DRAW, 0.999, clampf(s.slap_t / Match.SLAP_WINDUP, 0.0, 1.0)) * _clip_len("shoot_windup")
			elif s.charge >= 0.0 and s.has_puck and _shot_stick != null and s.shot_way != Vector3.ZERO:
				if s.square_up():      # #443: past the GREAT band: the slap's wind-up begins as he squares up to it
					action = "shoot_windup"
					at = WRIST_DRAW * clampf((s.charge_t - (Match.PERFECT[Match.WRIST] as Vector2).y) / (Match.FILL - (Match.PERFECT[Match.WRIST] as Vector2).y), 0.0, 1.0) * _clip_len("shoot_windup")
			elif s.charge >= 0.0 and s.has_puck and _len.has("wrist_windup"):
				action = "wrist_windup"
				# (a bot's snap: drawn back as little as a person's tap of LT)
				var u := clampf(s.charge, 0.0, 1.0) * (Match.SNAP_T / Match.FILL if _shot == "snap" and s.charge_t < 0.0 else 1.0)
				at = u * _clip_len(action)
				drawn = WRIST_BACK * smoothstep(0.0, 1.0, u)
			elif s.pass_charge >= 0.0 and s.has_puck and _len.has("pass_windup"):
				action = "pass_windup"
				var u := clampf(s.pass_charge, 0.0, 1.0)
				at = u * _clip_len(action)
				drawn = PASS_BACK * smoothstep(0.0, 1.0, u)
			elif s.charge >= 0.0 and s.has_puck:
				# a wrist shot draws the stick back only part way (#217: WRIST_DRAW at the meter's top; the slap goes on)
				action = "shoot_windup"
				at = clampf(s.charge, 0.0, 1.0) * _clip_len("shoot_windup") * WRIST_DRAW
			elif s.pass_charge >= 0.0 and s.has_puck:
				# The pass on A (#86): a shorter wind-up, half the shot's at most, as the pass's meter fills.
				action = "shoot_windup"
				at = clampf(s.pass_charge, 0.0, 1.0) * _clip_len("shoot_windup") * 0.46
			elif s.one_timer or (s.charge >= 0.0 and not s.has_puck):
				action = "one_timer_ready"
				at = fmod(loop_t, _clip_len("one_timer_ready"))
			elif s.has_puck and s.dangle == Skater.DANGLE_LEGS \
					and (absf(s.hand_f - Skater.HAND_F) > 0.02 or absf(s.hand_z - s.carry_z()) > 0.02):
				# between the legs (#218): the deke's clip held where its blade is as far over (Skater.deke_out's way out:
				# the stick follows the puck to the arms' reach; the puck is drawn where it is). The other dangles (#414)
				# skate on underneath and DekeHands moves the body for them.
				var back := s.hand_f < Skater.HAND_F
				var k := (Skater.HAND_F - s.hand_f) / (Skater.HAND_F + DekeHands.CLIP_BACK) if back \
						else (s.hand_f - Skater.HAND_F) / DekeHands.CLIP_REACH
				var way := (-1.0 if back else 1.0) * s.stick_side
				action = "deke_l" if way * sim_x * _mirror > 0.0 else "deke"
				at = asin(clampf(k, 0.0, 1.0)) / PI * 0.42 / 0.45 * _clip_len(action)
			elif s.breath_t >= 0.0 and _len.has("breath"):
				# the Dragon-Knight's breath (#439): rears back, then head and chest thrown forward as the fire lands at
				# DragonKnight.BREATH_HIT, back by BREATH_FX (he skates on underneath: the clip's legs glide)
				action = "breath"
				at = minf(_fit(action, s.breath_t, DragonKnight.BREATH_FX), _clip_len(action) - 0.001)
	if not _len.has(action):
		action = ""
	# the action: a new clip goes into the other slot and fades in
	if action != "":
		if _flipped and TWIN.get(_slot_clip[_slot], "") == action:
			_slot_clip[_slot] = action          # the same move seen in the mirror: swapped in place, no fade
			_set_slot_anim(_slot, action)
		elif action != _slot_clip[_slot] or (_last_action == "" and _w.act > 0.02 and absf(at - float(_slot_t[_slot])) > AGAIN):
			# (#570: the same action again while the last one is still fading out comes in beside it: it was wound back to
			# its start in one frame, a second tap of the brakes throwing his head 30 cm)
			_slot = 1 - _slot
			_slot_clip[_slot] = action
			_set_slot_anim(_slot, action)
			if _w.act < 0.02:
				# the last action had faded out: the new one fades in from the skating, not through the last one's
				# final frame (#38: a deke after a shot lifted the blade 20 cm off the puck on the way in)
				_w.slot = float(_slot)
		_slot_t[_slot] = clampf(at, 0.0, _clip_len(action))
	var fast := ACT_FADE * (0.5 if action == "shoot_release" else 1.0)
	_w.slot = move_toward(_w.slot, float(_slot), dt / fast)
	_w.act = move_toward(_w.act, 1.0 if action != "" else 0.0, dt / (ACT_FADE * 1.5 if action != "" else ACT_OUT))
	_last_action = action
	# (eased: a wrist shot's draw that turns into a slap, a deke or a stop lets the puck slide back, as the clips fade)
	shot_back = shot_back.move_toward(drawn * _w.act, dt * DRAW_BACK) if s.has_puck else Vector2.ZERO
	# skating underneath: idle when still, glide, the stride by push, crossovers in hard carves
	var moving := speed > 0.4 or s.push > 0.05
	_w.move = move_toward(_w.move, 1.0 if moving else 0.0, dt * (MOVE_IN if moving and not _real else 3.0))
	# (real skating: a full stride at any speed while he pushes at all, not a half one as the push falls off near the top)
	var stride_to := smoothstep(0.02, 0.22, s.push) if _real else clampf(s.push * 1.6, 0.0, 1.0)
	_w.stride = move_toward(_w.stride, stride_to, dt * FADE * 0.6)
	var want_cross := s.crossover and s.state == Skater.State.SKATE
	var c := "crossover" if lean_x * _mirror > 0.0 else "crossover_r"
	# a turn that goes straight into the other one comes out of the first before it starts the next (the real skating's from
	# the start; #513: every look's, Sean: "use the realm Monk as an example"; the clip was swapped in one frame, the head
	# jumping up to 35 cm)
	var other: bool = want_cross and c != _cross_clip and _w.cross > 0.02 and not _flipped
	_w.cross = move_toward(_w.cross, 1.0 if want_cross and not other else 0.0, dt * ((10.0 if _real else CROSS_OUT) if other else (5.0 if _real else CROSS_IN)))
	if want_cross and not other:
		if c != _cross_clip and _len.has(c):
			_cross_clip = c
			(_tree.tree_root as AnimationNodeBlendTree).get_node(&"cross").animation = StringName(c)
	_t.idle = fmod(_t.idle + dt, _clip_len("idle"))
	_t.glide = fmod(_t.glide + dt, _clip_len("skate_glide"))
	_t.cross = fmod(_t.cross + dt * clampf(speed / 7.0, 0.6, 1.5), _clip_len(_cross_clip if _cross_clip != "" else "crossover"))
	var p := "parameters/"
	_tree.set(p + "idle_t/seek_request", _t.idle)
	_tree.set(p + "glide_t/seek_request", _t.glide)
	# the clip's left push starts at 0; seen in the mirror that's the right foot, so it runs half a cycle on
	var phase := s.stride + (0.5 if _mirror < 0.0 else 0.0)
	# #216: skating backwards, the stride clip runs in reverse (the skates push out the other way), but only while he
	# really moves backwards (#344: RB held he can also skate up-ice, or still be turning round); sideways it stays as it was
	var along := s.vel.dot(s.forward())
	if not s.backward:
		_back_legs = false
	elif absf(along) > BACK_LEGS:
		_back_legs = along < 0.0
	if _legs != null:
		var slapping := s.square_up() and s.has_puck or s.one_timer or s.swing_t >= 0.0 \
				or s.state == Skater.State.SHOOT and s.shot_kind in [Match.SLAP, "one_timer"]
		var on := s.state in [Skater.State.SKATE, Skater.State.SHOOT] and not s.backward \
				and (slapping or s.charge >= 0.0 or s.pass_charge >= 0.0 or s.state == Skater.State.SHOOT)
		_legs.track(s, on, slapping, dt)
		if on:
			_back_legs = _legs.backwards      # (his skates' way, not his body's)
	if _back_legs and not _real:
		phase = -phase
	if _real:
		_w.start = move_toward(_w.start, 1.0 - smoothstep(START_SLOW, START_FAST, speed), dt * 4.0)
		_w.back = move_toward(_w.back, 1.0 if _back_legs else 0.0, dt * 5.0)
		_tree.set(p + "start_t/seek_request", fposmod(phase, 1.0) * _clip_len("skate_start"))
		_tree.set(p + "back_t/seek_request", fposmod(phase, 1.0) * _clip_len("skate_back"))
		_tree.set(p + "first/blend_amount", _w.start)
		_tree.set(p + "backward/blend_amount", _w.back)
		if s.push > 0.02:      # the crossover keeps the stride's time: the inside skate drives under on its own push
			_t.cross = fposmod(phase + (0.5 if _cross_clip == "crossover_r" else 0.0), 1.0) * _clip_len(_cross_clip)
	_tree.set(p + "stride_t/seek_request", fposmod(phase, 1.0) * _clip_len("skate_stride"))
	_tree.set(p + "cross_t/seek_request", _t.cross)
	_tree.set(p + "act0_t/seek_request", _slot_t[0])
	_tree.set(p + "act1_t/seek_request", _slot_t[1])
	_tree.set(p + "loco/blend_amount", _w.stride)
	_tree.set(p + "turn/blend_amount", _w.cross)
	_tree.set(p + "move/blend_amount", _w.move)
	_tree.set(p + "acts/blend_amount", _w.slot)
	if _legs != null and _legs.wants(_slot_clip[_slot], _w.act, speed, dt):
		_tree.set(p + "out/blend_amount", 0.0)
		_tree.advance(0.0)
		_legs.read()
		_tree.set(p + "out/blend_amount", _w.act)
		_tree.advance(0.0)
		var Xi := _legs._rig._skel.global_transform.affine_inverse()
		_legs.apply(Xi * s.pos, (Xi.basis * Vector3.UP).normalized(), Xi.basis.y.length(), _slot_clip[_slot])
		_legs.turn_under(s)
		return
	_tree.set(p + "out/blend_amount", _w.act)
	_tree.advance(0.0)
	if _legs != null and _real and _w.act <= 0.001:
		_legs.read()
	if _legs != null:
		_legs.turn_under(s)
	if _legs != null and _real and s.state in [Skater.State.SKATE, Skater.State.STOP, Skater.State.SHOOT]:
		_legs.on_ice()


## What he is winding up for (ticket 446): the release's clip once it's gone. Nothing wound up: a pass off the blade.
func _winding(s: Skater) -> String:
	if s.slap_t >= 0.0 or s.one_timer:
		return "slap"
	if s.charge >= 0.0:
		if s.charge_t < 0.0:      # a bot's: it holds no meter, the sim says which
			return "snap" if s.shot_kind == Match.SNAP else "wrist"
		return "wrist" if s.charge_t >= Match.SNAP_T else "snap"
	if s.pass_charge >= 0.0 or s.state_t > 0.1:
		return "pass"
	return _shot


func _set_slot_anim(slot: int, clip: String) -> void:
	var bt := _tree.tree_root as AnimationNodeBlendTree
	(bt.get_node(StringName("act%d" % slot)) as AnimationNodeAnimation).animation = StringName(clip)


## A clip played over the sim's length for that state.
func _fit(clip: String, t: float, sim_len: float) -> float:
	return t * _clip_len(clip) / maxf(sim_len, 0.05)


func _clip_len(clip: String) -> float:
	return maxf(_len.get(clip, 1.0), 0.001)


## The blend tree: (idle | (glide | stride) | crossover) under (action a | action b). Every clip is scrubbed by a
## TimeSeek each frame, so the pose is a pure function of the sim's fields and the view's own clocks.
func _build_tree() -> void:
	var bt := AnimationNodeBlendTree.new()
	var y := 0.0
	for pair in [["idle", "idle"], ["glide", "skate_glide"], ["stride", "skate_stride"], ["cross", "crossover"],
			["start", "skate_start"], ["back", "skate_back"], ["act0", "idle"], ["act1", "idle"]]:
		var a := AnimationNodeAnimation.new()
		a.animation = StringName(pair[1] if _len.has(pair[1]) else "idle")
		bt.add_node(StringName(pair[0]), a, Vector2(0, y))
		var seek := AnimationNodeTimeSeek.new()
		bt.add_node(StringName(pair[0] + "_t"), seek, Vector2(200, y))
		bt.connect_node(StringName(pair[0] + "_t"), 0, StringName(pair[0]))
		y += 120.0
	_cross_clip = "crossover"
	for b in ["first", "backward", "loco", "turn", "move", "acts", "out"]:
		bt.add_node(StringName(b), AnimationNodeBlend2.new(), Vector2(400, y))
		y += 120.0
	bt.connect_node(&"loco", 0, &"glide_t")
	# the stride: the long one, the quick first steps, backwards (ticket 442; a look without them: the long one alone)
	bt.connect_node(&"first", 0, &"stride_t")
	bt.connect_node(&"first", 1, &"start_t")
	bt.connect_node(&"backward", 0, &"first")
	bt.connect_node(&"backward", 1, &"back_t")
	bt.connect_node(&"loco", 1, &"backward")
	bt.connect_node(&"turn", 0, &"loco")
	bt.connect_node(&"turn", 1, &"cross_t")
	bt.connect_node(&"move", 0, &"idle_t")
	bt.connect_node(&"move", 1, &"turn")
	bt.connect_node(&"acts", 0, &"act0_t")
	bt.connect_node(&"acts", 1, &"act1_t")
	bt.connect_node(&"out", 0, &"move")
	bt.connect_node(&"out", 1, &"acts")
	bt.connect_node(&"output", 0, &"out")
	_tree = AnimationTree.new()
	_tree.name = "SkaterTree"
	_player.add_sibling(_tree)
	for lib in _player.get_animation_library_list():
		_tree.add_animation_library(lib, _player.get_animation_library(lib))
	_tree.tree_root = bt
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_tree.active = true


# ---------------------------------------------------------------- head off (#63)
## The flying head for this skater, from the look's head mesh (_head_mesh) with this skater's own materials.
func _build_head() -> void:
	_skel = _find(_model, "Skeleton3D") as Skeleton3D
	if _skel == null or _goalie:
		return
	for b in _skel.get_bone_count():
		if _skel.get_bone_name(b).to_lower() == "head":
			_head_bone = b
			break
	if _head_bone < 0:
		return
	var h := _head_mesh()
	if h.is_empty():
		return
	_head_fly = Node3D.new()
	_head_fly.name = "FlyingHead"
	var mi := MeshInstance3D.new()
	mi.name = "Head"
	mi.mesh = h.mesh
	mi.layers |= LIGHT_LAYER
	mi.position = -(h.centre as Vector3)
	var src: Array = h.src
	for i in src.size():
		var from := _model.get_node_or_null(src[i][0]) as MeshInstance3D
		if from != null:
			mi.set_surface_override_material(i, from.get_active_material(int(src[i][1])))
	_head_fly.add_child(mi)


## The look's head as a plain mesh, in the head bone's space: every triangle of the skinned body whose corners hang
## mostly (half their weight or more) on the head bone or the bones under it (jaw, hair, helmet). Made once per look.
## {"mesh": ArrayMesh, "centre": the middle of the head, "src": [[the body part's path, its surface], ...] per surface}.
func _head_mesh() -> Dictionary:
	if _heads.has(look):
		return _heads[look]
	var under := {}
	var stack: Array[int] = [_head_bone]
	while not stack.is_empty():
		var b: int = stack.pop_back()
		under[b] = true
		for c in _skel.get_bone_children(b):
			stack.append(c)
	var mesh := ArrayMesh.new()
	var src := []
	var sum := Vector3.ZERO
	var count := 0
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		var body := n as MeshInstance3D
		if body.mesh == null or body.skin == null:
			continue
		var skin := body.skin
		var on_head := PackedByteArray()
		on_head.resize(skin.get_bind_count())
		var bind := -1
		for j in skin.get_bind_count():
			var bone := skin.get_bind_bone(j)
			if bone < 0:
				bone = _skel.find_bone(skin.get_bind_name(j))
			on_head[j] = 1 if under.has(bone) else 0
			if bone == _head_bone:
				bind = j
		if bind < 0:
			continue
		var to_head := skin.get_bind_pose(bind)
		for si in body.mesh.get_surface_count():
			var a := body.mesh.surface_get_arrays(si)
			var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_WEIGHTS] == null or pv.is_empty():
				continue
			var bones = a[Mesh.ARRAY_BONES]
			var wts: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := int(bones.size() / float(pv.size()))
			var keep := PackedByteArray()
			keep.resize(pv.size())
			for v in pv.size():
				var w := 0.0
				for k in per:
					var bi := int(bones[v * per + k])
					if bi >= 0 and bi < on_head.size() and on_head[bi] == 1:
						w += wts[v * per + k]
				keep[v] = 1 if w >= 0.5 else 0
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				idx.resize(pv.size())
				for v in pv.size():
					idx[v] = v
			var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var remap := PackedInt32Array()
			remap.resize(pv.size())
			remap.fill(-1)
			var ov := PackedVector3Array()
			var on := PackedVector3Array()
			var ou := PackedVector2Array()
			var oi := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				if keep[idx[t]] == 0 or keep[idx[t + 1]] == 0 or keep[idx[t + 2]] == 0:
					continue
				for k in 3:
					var v := idx[t + k]
					if remap[v] < 0:
						remap[v] = ov.size()
						var p := to_head * pv[v]
						ov.append(p)
						sum += p
						count += 1
						if not nrm.is_empty():
							on.append((to_head.basis * nrm[v]).normalized())
						if not uv.is_empty():
							ou.append(uv[v])
					oi.append(remap[v])
			if oi.is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = ov
			arr[Mesh.ARRAY_INDEX] = oi
			if not on.is_empty():
				arr[Mesh.ARRAY_NORMAL] = on
			if not ou.is_empty():
				arr[Mesh.ARRAY_TEX_UV] = ou
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			src.append([_model.get_path_to(body), si])
	var h := {}
	if count > 0:
		h = {"mesh": mesh, "centre": sum / count, "src": src}
	_heads[look] = h
	return h


## Head off (#63), each frame after the clips: HEADLESS shrinks the head bone to nothing (the neck is left) and the
## flying copy goes up and away along Skater.head_dir from where the head was, tumbling; it shrinks away just before
## the respawn, and the skater is back on an own end-zone dot (#131), head on, standing, in a puff of snow. All from state_t and the
## VIEW fields, so a client and the picture tools see the same.
func _head(s: Skater) -> void:
	if _head_bone < 0:
		return
	var off := s.state == Skater.State.HEADLESS
	if off and not _head_off:
		_head_off = true
		var at := _skel.global_transform * _skel.get_bone_global_pose(_head_bone)
		var hd: Dictionary = _heads.get(look, {})
		var centre: Vector3 = hd.get("centre", Vector3.ZERO)
		_head_p0 = at * centre
		_head_b0 = at.basis
	elif not off and _head_off:
		_head_off = false
		_skel.set_bone_pose_scale(_head_bone, Vector3.ONE)
		_show_head(false)
		_w.act = 0.0                     # standing at once, not getting up from the fall
		_tree.set("parameters/out/blend_amount", 0.0)
		_tree.advance(0.0)
		if _spray != null:
			_spray.throw(s.pos, s.forward(), 0.6, PI)
	if not _head_off:
		return
	_skel.set_bone_pose_scale(_head_bone, Vector3.ONE * 0.001)
	if _head_fly == null:
		return
	var dir := s.head_dir
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else -s.forward()
	var u := s.state_t
	var k := clampf((Match.HEAD_TIME - u) / HEAD_GONE, 0.0, 1.0)
	_show_head(k > 0.02)
	var axis := Vector3.UP.cross(dir).normalized()
	var world := Transform3D(Basis(axis, HEAD_SPIN * u) * _head_b0.scaled(Vector3.ONE * maxf(k, 0.02)),
			head_flight(_head_p0, dir, u))
	# (a child placed from the world each frame, not top_level: the GLB export of the picture tools keeps it right)
	_head_fly.transform = global_transform.affine_inverse() * world


func _show_head(on: bool) -> void:
	if _head_fly == null or (_head_fly.get_parent() != null) == on:
		return
	if on:
		add_child(_head_fly)
	else:
		remove_child(_head_fly)


func _free_head() -> void:
	if _head_fly != null and _head_fly.get_parent() == null:
		_head_fly.free()
	_head_fly = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_free_head()


## Where the flying head's middle is t s after it came off at p0, thrown along dir (#63): up and out, falling, a
## bounce on the ice.
static func head_flight(p0: Vector3, dir: Vector3, t: float) -> Vector3:
	var p := p0
	var v := dir * HEAD_OUT + Vector3.UP * HEAD_UP
	var left := t
	while left > 0.0:
		var h := minf(1.0 / 120.0, left)
		v.y -= HEAD_G * h
		p += v * h
		if p.y < HEAD_R and v.y < 0.0:
			p.y = HEAD_R
			v = Vector3(v.x * 0.7, -v.y * HEAD_BOUNCE, v.z * 0.7)
		left -= h
	return p


# ---------------------------------------------------------------- the explode (#75)
## EXPLODED, each frame: the body swells and is gone, the puff and the bits fly (from state_t and down_dir, so a client
## and the picture tools see the same); back to whole at the respawn, in a puff of snow.
func _burst(s: Skater) -> void:
	var on := s.state == Skater.State.EXPLODED
	if on and _burst_node == null:
		_make_burst(s)
		if _spray != null:
			_spray.throw(s.pos, s.down_dir, 1.0, PI)
	elif not on and _burst_node != null:
		remove_child(_burst_node)
		_burst_node.queue_free()
		_burst_node = null
		_bits.clear()
		_puffs.clear()
		_lean_node.scale = Vector3.ONE
		if _tree != null:
			_w.act = 0.0                 # standing at once on its dot, not getting up from a fall
			_tree.set("parameters/out/blend_amount", 0.0)
			_tree.advance(0.0)
		if _spray != null:
			_spray.throw(s.pos, s.forward(), 0.6, PI)
	if not on:
		return
	var u := s.state_t
	var body := 1.0 + 3.0 * u if u < BURST_SWELL else clampf(1.12 * (BURST_GONE - u) / (BURST_GONE - BURST_SWELL), 0.001, 1.12)
	_lean_node.scale = Vector3.ONE * body
	_ring.scale = Vector3(0.001, 0.001, 0.001)
	var k := clampf((Match.BURST_TIME - u) / HEAD_GONE, 0.0, 1.0)      # everything shrinks away before the respawn
	for b in _bits:
		var n: Node3D = b[0]
		n.position = SkaterView.bit_flight(b[4], b[1], u)
		var spin: float = b[3]
		n.basis = Basis(b[2], spin * minf(u, 0.9)).scaled(Vector3.ONE * maxf(k, 0.01))
	var grow := clampf(u / 0.35, 0.0, 1.0)
	grow = 1.0 - (1.0 - grow) * (1.0 - grow) * (1.0 - grow)          # fast out, slowing
	var melt := clampf((0.75 - u) / 0.45, 0.0, 1.0) if u > 0.3 else 1.0
	for pf in _puffs:
		var n2: Node3D = pf[0]
		var way: Vector3 = pf[1]
		var far: float = pf[4]
		var size: float = pf[2]
		var h0: float = pf[3]
		n2.position = way * (0.15 + far * grow) + Vector3(0.0, h0 + 0.3 * grow, 0.0)
		n2.scale = Vector3.ONE * maxf(size * (0.4 + 0.6 * grow) * melt, 0.001)


## Builds the burst's pieces, launched along the hit (down_dir, in this view's own frame) with a little scatter, the
## same every time for this skater.
func _make_burst(s: Skater) -> void:
	_burst_node = Node3D.new()
	_burst_node.name = "Burst"
	add_child(_burst_node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + s.id * 104729
	var dir := s.down_dir
	dir.y = 0.0
	dir = (dir.normalized() if dir.length() > 0.01 else -s.forward()).rotated(Vector3.UP, -s.facing)
	var across := Vector3(dir.z, 0.0, -dir.x)
	var kit := [
		["stick", Vector3(0.035, 0.035, 0.7), WOOD, 1.0], ["stick", Vector3(0.035, 0.035, 0.5), WOOD, 0.9],
		["blade", Vector3(0.26, 0.08, 0.025), color, 0.6], ["glove", Vector3(0.13, 0.1, 0.17), color, 1.15],
		["glove", Vector3(0.13, 0.1, 0.17), color, 0.85], ["skate", Vector3(0.1, 0.13, 0.27), LEATHER, 0.7],
		["skate", Vector3(0.1, 0.13, 0.27), LEATHER, 0.8], ["cloth", Vector3(0.32, 0.02, 0.24), color, 1.3],
	]
	for i in kit.size():
		var piece: Array = kit[i]
		var mi := MeshInstance3D.new()
		mi.name = "Bit%d_%s" % [i, piece[0]]
		var bm := BoxMesh.new()
		bm.size = piece[1]
		mi.mesh = bm
		mi.material_override = _flat_mat(piece[2])
		if piece[0] == "skate":
			var blade := MeshInstance3D.new()
			blade.name = "Runner"
			var rb := BoxMesh.new()
			rb.size = Vector3(0.012, 0.035, 0.3)
			blade.mesh = rb
			blade.position = Vector3(0.0, -0.08, 0.0)
			blade.material_override = _flat_mat(STEEL)
			mi.add_child(blade)
		var holder := Node3D.new()
		holder.name = "Kit%d" % i
		holder.add_child(mi)
		_burst_node.add_child(holder)
		var side := rng.randf_range(-1.0, 1.0)
		var v := dir * rng.randf_range(1.5, 4.5) * float(piece[3]) + across * side * 2.6 \
				+ Vector3.UP * rng.randf_range(3.0, 5.5)
		var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var start := Vector3(across.x * side * 0.25, rng.randf_range(0.5, 1.3), across.z * side * 0.25)
		_bits.append([holder, v, axis, rng.randf_range(8.0, 16.0), start])
	for i in BURST_PUFFS:
		var pm := MeshInstance3D.new()
		pm.name = "Puff%d" % i
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 12
		sm.rings = 6
		pm.mesh = sm
		pm.material_override = _flat_mat(SNOW)
		_burst_node.add_child(pm)
		var a := TAU * float(i) / BURST_PUFFS + rng.randf_range(-0.3, 0.3)
		var low := i % 3 == 0                                              # a third of them skim the ice
		var way := Vector3(cos(a), rng.randf_range(-0.1, 0.5) if not low else 0.0, sin(a)).normalized() + dir * 0.6
		_puffs.append([pm, way, rng.randf_range(0.14, 0.24) if low else rng.randf_range(0.18, 0.34),
				0.12 if low else rng.randf_range(0.5, 1.4), rng.randf_range(0.7, 1.3) if low else rng.randf_range(0.4, 0.9)])
	_burst(s)


## A burst's bit `t` s after it left `p0` at `v0` (#75): falling, bouncing low on the ice, sliding to a stop.
static func bit_flight(p0: Vector3, v0: Vector3, t: float) -> Vector3:
	var p := p0
	var v := v0
	var left := t
	while left > 0.0:
		var h := minf(1.0 / 120.0, left)
		v.y -= BURST_G * h
		p += v * h
		if p.y < 0.05 and v.y < 0.0:
			p.y = 0.05
			v = Vector3(v.x * 0.6, -v.y * 0.3, v.z * 0.6)
		left -= h
	return p


static var _flat_mats := {}


func _flat_mat(c: Color) -> StandardMaterial3D:
	if not _flat_mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		_flat_mats[c] = m
	return _flat_mats[c]


# ---------------------------------------------------------------- the Druid's roots and thorns (#141)
## Each frame: while the Druid's line of roots shows (Skater.roots_t >= 0) a RootsLineFx child draws it from roots_from
## to roots_at (#156); while this skater is held by roots (root_t >= 0, any skater) a RootsFx child draws the vines
## round its feet; while the thorns flicker (thorn_t >= 0) a ThornsFx child at thorn_at. Separate pieces so their look
## can be swapped; placed in this view's frame, dropped when done.
func _druid_fx(s: Skater) -> void:
	var xf := Transform3D(Basis(Vector3.UP, s.facing), s.pos)
	var line := s.roots_t >= 0.0
	if line and _roots_line == null:
		_roots_line = RootsLineFx.new()
		_roots_line.build(s.id)
		add_child(_roots_line)
	elif not line and _roots_line != null:
		remove_child(_roots_line)
		_roots_line.queue_free()
		_roots_line = null
	if line:
		_roots_line.update(s, xf)
	var on := s.root_t >= 0.0
	if on and _roots_fx == null:
		_roots_fx = RootsFx.new()
		_roots_fx.build(s.id)
		add_child(_roots_fx)
	elif not on and _roots_fx != null:
		remove_child(_roots_fx)
		_roots_fx.queue_free()
		_roots_fx = null
	if on:
		_roots_fx.update(s, xf)
	var th := s.thorn_t >= 0.0
	if th and _thorns_fx == null:
		_thorns_fx = ThornsFx.new()
		_thorns_fx.build(s.id)
		add_child(_thorns_fx)
	elif not th and _thorns_fx != null:
		remove_child(_thorns_fx)
		_thorns_fx.queue_free()
		_thorns_fx = null
	if th:
		_thorns_fx.update(s, xf)


# ---------------------------------------------------------------- the Rogue's smoke and sneak attack (#174)
## Each frame: while the Rogue has a bomb in the air, a cloud standing or a wrap-around under way (RogueFx.showing) a RogueFx
## child draws it (a separate piece so its look can be swapped), placed in this view's frame; dropped when it's done.
func _rogue(s: Skater) -> void:
	var on := RogueFx.showing(s)
	if on and _rogue_fx == null:
		_rogue_fx = RogueFx.new()
		_rogue_fx.build(s.id)
		add_child(_rogue_fx)
	elif not on and _rogue_fx != null:
		remove_child(_rogue_fx)
		_rogue_fx.queue_free()
		_rogue_fx = null
	if on:
		_rogue_fx.update(s, Transform3D(Basis(Vector3.UP, s.facing), s.pos))
# ---------------------------------------------------------------- the Druid's penguin (ticket 164)
## Each frame, first: the model drawn follows Skater.drawn_look (the penguin while shifted); a change rebuilds the view
## as that look (its clips, team colours and stick come with it). A look with no model keeps the one it has.
func _shape(s: Skater) -> void:
	var want := s.drawn_look()
	if (want == asked and look == Settings.model_of(want)) or base_look == "" or not (want == base_look or Skins.exists(Settings.model_of(want))):
		return
	_build_look(want, team, color)


## Each frame: while the shift's puff shows (Skater.shift_t >= 0) a ShiftPuffFx child draws it round him; dropped after.
func _puff(s: Skater) -> void:
	var on := s.shift_t >= 0.0
	if on and _puff_fx == null:
		_puff_fx = ShiftPuffFx.new()
		_puff_fx.build(s.id)
		add_child(_puff_fx)
	elif not on and _puff_fx != null:
		remove_child(_puff_fx)
		_puff_fx.queue_free()
		_puff_fx = null
	if on:
		_puff_fx.update(s, Transform3D(Basis(Vector3.UP, s.facing), s.pos))


# ---------------------------------------------------------------- the barbarian's blast (#160)
## Each frame: while his shot is charged (Skater.blast) or its fireball shows (blast_t >= 0) a BlastFx child draws it
## (the glow and sparks on his blade; the fireball where the shot went through), placed in this view's frame.
func _blast_view(s: Skater) -> void:
	var on := s.blast or s.blast_t >= 0.0
	if on and _blast_fx == null:
		_blast_fx = BlastFx.new()
		_blast_fx.build(s.id)
		add_child(_blast_fx)
	elif not on and _blast_fx != null:
		remove_child(_blast_fx)
		_blast_fx.queue_free()
		_blast_fx = null
	if on:
		_blast_fx.update(s, Transform3D(Basis(Vector3.UP, s.facing), s.pos))


# ---------------------------------------------------------------- the armed shot (#198)
## Each frame: while the Ranger's rocket or the Cleric's guided shot is armed a ChargeFx child draws the glow on the
## blade, placed in this view's frame; dropped once the shot is away or the charge is lost.
func _charge_view(s: Skater) -> void:
	var on := s.rocket_armed or s.guide_armed
	if on and _charge_fx == null:
		_charge_fx = ChargeFx.new()
		_charge_fx.build(s.id)
		add_child(_charge_fx)
	elif not on and _charge_fx != null:
		remove_child(_charge_fx)
		_charge_fx.queue_free()
		_charge_fx = null
	if on:
		_charge_fx.update(s, Transform3D(Basis(Vector3.UP, s.facing), s.pos))


# ---------------------------------------------------------------- the Paladin's smite (#123)
## Each frame: while the smite's light shows (Skater.smite_t >= 0) a SmiteFx child draws it (the pillar, the crack, the
## sparks; a separate piece so its look can be swapped), placed in this view's frame; dropped when it's done.
func _smite(s: Skater) -> void:
	var on := s.smite_t >= 0.0
	if on and _smite_fx == null:
		_smite_fx = SmiteFx.new()
		_smite_fx.build(s.id)
		add_child(_smite_fx)
	elif not on and _smite_fx != null:
		remove_child(_smite_fx)
		_smite_fx.queue_free()
		_smite_fx = null
	if on:
		_smite_fx.update(s, Transform3D(Basis(Vector3.UP, s.facing), s.pos))


## Each frame (#386 on): while one of the December classes' effects shows on this skater (ClassFx.showing) a ClassFx child
## draws it; dropped when none shows.
func _kit_fx(s: Skater, dt: float) -> void:
	var on := ClassFx.showing(s)
	var fx: ClassFx = get_node_or_null("KitFx") as ClassFx
	if on and fx == null:
		fx = ClassFx.new()
		fx.build(s.id)
		fx.name = "KitFx"
		add_child(fx)
	elif not on and fx != null:
		remove_child(fx)
		fx.queue_free()
		fx = null
	if on:
		fx.update(s, dt)


## Each frame: while the Monk's flurry, burst or tip shows (#173: MonkFx.showing) a MonkFx child draws it (a separate
## piece so its look can be swapped), placed in this view's frame; dropped when none shows.
func _monk(s: Skater) -> void:
	var on := MonkFx.showing(s)
	if on and _monk_fx == null:
		_monk_fx = MonkFx.new()
		_monk_fx.build(s.id)
		add_child(_monk_fx)
	elif not on and _monk_fx != null:
		remove_child(_monk_fx)
		_monk_fx.queue_free()
		_monk_fx = null
	if on:
		_monk_fx.update(s, Transform3D(Basis(Vector3.UP, s.facing), s.pos))


## Each frame: while he is filled with holy light (#161: Skater.holy_t >= 0) a HolyFx child draws its aura round him
## (a separate piece so its look can be swapped), placed in this view's frame; dropped when it's over.
func _holy(s: Skater) -> void:
	var on := s.holy() and not s.shielded()   # (a Cleric's shield draws its own bubble: _cleric)
	if on and _holy_fx == null:
		_holy_fx = HolyFx.new()
		_holy_fx.build(s.id)
		add_child(_holy_fx)
	elif not on and _holy_fx != null:
		remove_child(_holy_fx)
		_holy_fx.queue_free()
		_holy_fx = null
	if on:
		_holy_fx.update(s, Transform3D(Basis(Vector3.UP, s.facing), s.pos))


## Each frame (#175): a Cleric's own light (a ClericFx child: her silence ring, her blessing's beam), and on anyone in a
## Cleric's shield (Skater.shielded()) a ShieldFx bubble, dropped when it's over; cut short (she went down, #301) it
## pops first (ShieldFx.pop). Placed in this view's frame.
func _cleric(s: Skater, dt: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, s.facing), s.pos)
	if s.stats().has("silence"):   # (or lent by a card, #312)
		if _cleric_fx == null:
			_cleric_fx = ClericFx.new()
			_cleric_fx.build()
			add_child(_cleric_fx)
		_cleric_fx.update(s, xf)
	var on := s.shielded()
	if on and _shield_fx == null:
		_shield_fx = ShieldFx.new()
		_shield_fx.build()
		add_child(_shield_fx)
	elif not on and _shield_fx != null:
		# (its own end fades it out first; a faceoff's line-up, the skater put elsewhere, just drops it)
		if _pop_t < 0.0 and _shield_fx.seen < Match.SHIELD_TIME - ShieldFx.FADE_OUT and s.pos.distance_to(_pop_at) < 1.0:
			_pop_t = 0.0
		elif _pop_t >= 0.0:
			_pop_t += dt
		if _pop_t < 0.0 or _pop_t >= ShieldFx.POP:
			remove_child(_shield_fx)
			_shield_fx.queue_free()
			_shield_fx = null
			_pop_t = -1.0
		else:
			_shield_fx.pop(s, xf, _pop_t)
	_pop_at = s.pos
	if on:
		_pop_t = -1.0
		_shield_fx.update(s, xf)


## Each frame (#301): while a spell this skater held up breaks (Skater.conc_t >= 0: floored or killed with it up) a ConcFx
## child draws the cue over it, placed in this view's frame; dropped when it's done.
func _conc(s: Skater) -> void:
	var on := s.conc_t >= 0.0
	if on and _conc_fx == null:
		_conc_fx = ConcFx.new()
		_conc_fx.build(s.id, s.role)
		add_child(_conc_fx)
	elif not on and _conc_fx != null:
		remove_child(_conc_fx)
		_conc_fx.queue_free()
		_conc_fx = null
	if on:
		_conc_fx.update(s, Transform3D(Basis(Vector3.UP, s.facing), s.pos))


# ---------------------------------------------------------------- the Ranger's arrow (#115)
## Each frame: the arrow this skater loosed, while it's out (Skater.arrow_t >= 0): its tip at arrow_pos, pointing along
## arrow_vel; in flight a streak behind it. It's this view's child, placed in the view's frame (the archer's). Built the first time this view's skater looses one.
func _arrow(s: Skater) -> void:
	var on := s.arrow_t >= 0.0 and s.arrow_vel.length_squared() > 0.0001
	if not on:
		if _arrow_node != null:
			_arrow_node.visible = false
		return
	if _arrow_node == null:
		_make_arrow()
	_arrow_node.visible = true
	var d := s.arrow_vel.normalized()
	var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	# (in this view's own frame, not top_level: the pictures' GLB export keeps only local transforms; sync has just set
	# this view's position and facing)
	var world := Transform3D(Basis.looking_at(d, up), s.arrow_pos)
	_arrow_node.transform = Transform3D(Basis(Vector3.UP, s.facing), s.pos).affine_inverse() * world
	_streak.visible = s.arrow_stuck < 0.0 and s.arrow_vel.length() > Match.ARROW_SPEED * 0.5


# ---------------------------------------------------------------- the Sorcerer (#126)
## Each frame: her attraction's ribbon while she draws the puck (pull_t >= 0), placed in this view's frame (as the
## arrow: the pictures' GLB export keeps local transforms only).
func _sorcery(s: Skater) -> void:
	var inv := Transform3D(Basis(Vector3.UP, s.facing), s.pos).affine_inverse()
	if s.pull_t >= 0.0 and _ribbon_view == null:
		_ribbon_view = AttractRibbonView.new()
		add_child(_ribbon_view)
	if _ribbon_view != null:
		_ribbon_view.place(s.pull_t, inv * puck_at, inv * s.blade())


## Each frame: her mirrors (#163), while any shows (live or fading): MirrorView draws the copies in this view's frame.
func _mirrors(s: Skater, dt: float) -> void:
	mirrors_up = Mirrors.up(s)
	if s.mirror_t >= 0.0 and _mirror_view == null:
		_mirror_view = MirrorView.new()
		add_child(_mirror_view)
		_mirror_view.build(asked, team, color)
	if _mirror_view != null:
		_mirror_view.place(s, dt, puck_at)


## The arrow: looking along -z (Basis.looking_at), its tip at the origin, the shaft behind it along +z.
func _make_arrow() -> void:
	_arrow_node = Node3D.new()
	_arrow_node.name = "Arrow"
	add_child(_arrow_node)
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = ARROW_R
	cyl.bottom_radius = ARROW_R
	cyl.height = ARROW_LEN
	cyl.radial_segments = 6
	shaft.mesh = cyl
	shaft.material_override = _flat_mat(WOOD.lightened(0.15))
	shaft.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	shaft.position = Vector3(0.0, 0.0, ARROW_LEN * 0.5)
	_arrow_node.add_child(shaft)
	var head := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = ARROW_R * 2.8
	cone.height = 0.11
	cone.radial_segments = 6
	head.mesh = cone
	head.material_override = _flat_mat(STEEL)
	head.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	head.position = Vector3(0.0, 0.0, 0.03)
	_arrow_node.add_child(head)
	for k in 3:
		var vane := MeshInstance3D.new()
		var q := BoxMesh.new()
		q.size = Vector3(0.002, 0.07, 0.16)
		vane.mesh = q
		vane.material_override = _flat_mat(color)
		vane.rotation = Vector3(0.0, 0.0, TAU * k / 3.0)
		vane.position = Vector3(0.0, 0.0, ARROW_LEN - 0.1) + Vector3(0.0, 0.04, 0.0).rotated(Vector3.BACK, TAU * k / 3.0)
		_arrow_node.add_child(vane)
	_streak = MeshInstance3D.new()
	var tail := CylinderMesh.new()
	tail.top_radius = ARROW_R * 1.6
	tail.bottom_radius = 0.0
	tail.height = STREAK_LEN
	tail.radial_segments = 6
	_streak.mesh = tail
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(1.0, 1.0, 1.0, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_streak.material_override = sm
	_streak.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	_streak.position = Vector3(0.0, 0.0, ARROW_LEN + STREAK_LEN * 0.5)
	_arrow_node.add_child(_streak)


# ---------------------------------------------------------------- dressing
func _tint(root: Node) -> void:
	var mat := team_material(color)
	var side := RinkView.TEAM_COLORS.find(color)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m == null:
				continue
			if m.resource_name.begins_with("fb_team"):     # (fb_team.001: a low-poly stick's own, #503)
				mi.set_surface_override_material(i, mat)
			elif side >= 0 and m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture != null \
					and not m.resource_name.begins_with("fb_"):
				var u := uniform_material(ClassArt.model(look), side, m as BaseMaterial3D)
				if u != null:
					mi.set_surface_override_material(i, u)


## The character's own body material with its painted texture swapped for the side's (#50, the owner: "if anything,
## color should be shading on the uniforms, not blobs"): tools/skaters/team_shade.py shades the uniform's cloth
## toward each team colour and keeps its painted light and dark; the colour belongs to the side, not the faction,
## so swapping factions puts the Realm in orange. Null when the look has no team textures. Shared per look and side.
static func uniform_material(p_look: String, side: int, body: BaseMaterial3D) -> BaseMaterial3D:
	var key := "%s_team%d" % [p_look, side]
	if not _uniform_mats.has(key):
		if not _uniform_pics.has(key):
			keep_uniform(p_look, side, uniform_image(p_look, side))
		var u: BaseMaterial3D = null
		if _uniform_pics[key] != null:
			u = body.duplicate() as BaseMaterial3D
			u.albedo_texture = _uniform_pics[key]
		_uniform_mats[key] = u
	return _uniform_mats[key]


## Where a Dragon-Knight's flames leave his helm (#439, DragonFire): a little in front of and above the head bone in the
## pose it's in (the breath clip throws it forward), toward the way he breathes.
func mouth_at(s: Skater) -> Vector3:
	var way := s.breath_dir if s.breath_dir != Vector3.ZERO and s.breath_t >= 0.0 else s.forward()
	if _skel == null or _head_bone < 0:
		return s.pos + Vector3(0.0, ClassFx.MOUTH_H, 0.0) + way * 0.3
	var h := _skel.global_transform * _skel.get_bone_global_pose(_head_bone).origin
	return h + way * MOUTH_AHEAD + Vector3(0.0, MOUTH_UP, 0.0)


## How high the top of the head (a helmet's horns too, roughly) is in the pose it's in: where the join screen hangs a
## person's tag (#251).
func head_top() -> float:
	if _skel == null or _head_bone < 0:
		return 2.1
	return (global_transform.affine_inverse() * _skel.global_transform * _skel.get_bone_global_pose(_head_bone).origin).y + 0.45


## The picture of a side's uniform, mipmapped (below). Null when the look has no team textures. The join screen's stage
## (#251) takes the same steps bit by bit and hands it over with keep_uniform.
static func uniform_image(p_look: String, side: int) -> Image:
	var path := uniform_path(p_look, side)
	return mipmapped((load(path) as Texture2D).get_image()) if path != "" else null


static func uniform_path(p_look: String, side: int) -> String:
	var path := Skins.file(p_look, "_team%d.jpg" % side)
	return path if ResourceLoader.exists(path) else ""


## The slow part: a plain imported picture has no mipmaps, and the body is seen small across the rink. Only works on the
## Image, so it may run on a worker thread (reading a texture there may not: it waits for the main thread).
static func mipmapped(img: Image) -> Image:
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	return img


static func keep_uniform(p_look: String, side: int, img: Image) -> void:
	_uniform_pics["%s_team%d" % [p_look, side]] = ImageTexture.create_from_image(img) if img != null else null


static func has_uniform(p_look: String, side: int) -> bool:
	return _uniform_pics.has("%s_team%d" % [p_look, side])


## The team colour, a little lit from within so it reads in shade (shared by every skater of that colour).
static func team_material(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _team_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.55
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.35
		_team_mats[key] = m
	return _team_mats[key]


func _build_ring() -> void:
	var role := look.get_slice("_", 1) if look.contains("_") else "medium"
	var r: float = RING_R.get(Skater.weight_of(role), 0.58)   # by weight (#115)
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.07
	tm.outer_radius = r
	tm.rings = 28
	tm.ring_segments = 4
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	_ring.mesh = tm
	_ring.scale = Vector3(1.0, 0.04, 1.0)
	_ring.position = Vector3(0.0, 0.006, 0.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = m
	add_child(_ring)
	SkaterLight.foot_shade(_ring, r)


func _update_ring(s: Skater) -> void:
	# the ring stays flat on the ice and under the body when it falls (not tipped by the lean)
	_ring.visible = true
	var sc := 1.0 + (0.15 if s.has_puck else 0.0)
	_ring.scale = Vector3(sc, 0.04, sc)


## Its snow (#466: SnowSpray), off the skates in a stop (_snow), as a thrown body lands (HitReact), as it bursts and comes back.
func _build_spray() -> void:
	_spray = SnowSpray.new(get_index() if is_inside_tree() else 0)
	add_child(_spray)


## A hockey stop throws snow the way he slides, more the faster and the heavier he is, for as long as he brakes hard; let
## go, no more of it leaves the ice.
func _snow(s: Skater, dt: float) -> void:
	if _spray == null:
		return
	_spray.thin = move_toward(_spray.thin, SnowSpray.WITH_PUCK if s.has_puck else 1.0, 4.0 * dt)
	var stop := s.state == Skater.State.STOP
	var speed := Vector2(s.vel.x, s.vel.z).length()
	if stop and _last_state != Skater.State.STOP:
		_spray.throw(s.pos, s.vel if speed > 0.5 else s.forward(), SnowSpray.stop_force(speed, s.weight()), 0.9, s.vel,
				clampf(speed / float(Skater.STOP_DECEL[s.role]), 0.1, 0.5) * 0.6)
	elif stop:
		_spray.source = Vector3(s.pos.x, 0.0, s.pos.z)
		_spray.slide = Vector3(s.vel.x, 0.0, s.vel.z)
	elif _last_state == Skater.State.STOP:
		_spray.cut()
	_spray.step(dt)


func _build_fallback() -> void:
	fallback = true
	var body := MeshInstance3D.new()
	body.name = "Fallback"
	var cap := CapsuleMesh.new()
	var goalie := asked.ends_with("goalie")
	cap.radius = 0.45 if goalie else 0.3
	cap.height = 2.0 if goalie else 1.8
	body.mesh = cap
	body.position = Vector3(0.0, cap.height * 0.5, 0.0)
	body.material_override = team_material(color)
	_mirror_node.add_child(body)
	var stick := MeshInstance3D.new()
	stick.name = "FallbackStick"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.04, 1.2)
	stick.mesh = bm
	stick.position = Vector3(0.3, 0.45, 0.45)
	stick.rotation = Vector3(0.6, 0.0, 0.0)
	_mirror_node.add_child(stick)


func _fallback_pose(s: Skater) -> void:
	var down := s.state == Skater.State.DOWN
	_lean_node.rotation.x = -1.3 if down else 0.0


func _find(root: Node, cls: String) -> Node:
	var found := root.find_children("*", cls, true, false)
	return found[0] if found.size() > 0 else null
