class_name MirrorView
extends Node3D
## The Sorcerer's mirrors, drawn (ticket 163; the sim: scripts/sim/mirrors.gd). A view piece of its own, so the look
## can be swapped: her SkaterView makes one the first time her mirror_t shows and places it every frame; everything is
## worked out from her mirror_* fields and the fields she is drawn with (no state of its own beyond the copies' clip
## timers), so a client, a replay and the picture tools all see the same.
##
## - the copies: a SkaterView each, of her own look and team colour, synced from a copy of her fields (her state,
##   clip, stride, lean, stick side...) with only its place changed: nobody can tell them from her by how they move.
##   Each has a puck on its stick while she has hers (a fake: the same puck, drawn where hers is, at its offset).
## - the shimmer: as they slide out from her (Mirrors.SPREAD) each copy grows from a sliver to her width, in a pale
##   pillar of light; when one pops (a check went through it) or they end, it thins to a sliver and is gone in
##   Mirrors.POP_FADE, a pillar flaring, a ring on the ice spreading and glints rising.
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const GLOW := Color(0.62, 0.86, 1.0)
const IN_TIME := 0.3           # s the appear shimmer shows
const PILLAR_R := 0.55         # m
const PILLAR_H := 1.9          # m
const GLINTS := 8
const SLIVER := 0.06           # the narrowest a copy gets (of its width) while it appears or vanishes

static var _props: Array[StringName] = []

var _copies := {}              # spot -> SkaterView
var _ghosts := {}              # spot -> Skater (the fields it is drawn from)
var _pucks := {}               # spot -> Node3D (the fake puck and its shadow)
var _fx := {}                  # spot -> [pillar, ring, glints node, [materials]]
var _look := ""
var _team := 0
var _color := Color.WHITE


func build(p_look: String, p_team: int, p_color: Color) -> void:
	name = "Mirrors"
	_look = p_look
	_team = p_team
	_color = p_color


## Every frame: the copies where her mirrors are, from `s` (her fields as drawn); `puck_at` the real puck as drawn. All in
## the rink's own frame (this node undoes her view's, which sync has just placed at her): a copy lays its stick on the
## puck, bends and throws snow by its fields' places and ways in the rink, so given any others its stick was drawn as far
## off as she was from centre ice, and came flying in (#522).
func place(s: Skater, dt: float, puck_at: Vector3) -> void:
	transform = Transform3D(Basis(Vector3.UP, s.facing), s.pos).affine_inverse()
	for j in [-1, 0, 1]:
		var pop := _pop_t(s, j)
		var live: bool = s.mirror_t >= 0.0 and j != s.mirror_spot and Mirrors.live(s, j)
		var showing: bool = live or (s.mirror_t >= 0.0 and j != s.mirror_spot and pop >= 0.0)
		if not showing:
			if _copies.has(j):
				(_copies[j] as Node3D).visible = false
				(_pucks[j] as Node3D).visible = false
				_show_fx(j, false)
			continue
		var v := _copy(j)
		var g: Skater = _ghosts[j]
		_ghost(s, g)
		var off := Mirrors.offset(s, j)
		g.pos = s.pos + off
		v.visible = true
		v.scale = Vector3.ONE        # (posed at its full width, then squeezed)
		v.sync(g, dt)
		# Appearing: from a sliver to her width as it slides out; vanishing: back to a sliver.
		var w := 1.0
		if pop >= 0.0:
			w = 1.0 - clampf(pop / Mirrors.POP_FADE, 0.0, 1.0)
		elif s.mirror_t < Mirrors.SPREAD:
			w = clampf(s.mirror_t / Mirrors.SPREAD, 0.0, 1.0)
		w = maxf(w, SLIVER)
		v.scale = Vector3(w, 1.0, lerpf(0.6, 1.0, w))
		var pk := _pucks[j] as Node3D
		pk.visible = s.has_puck and w > 0.3
		if pk.visible:
			pk.position = puck_at + off
			(pk.get_child(1) as Node3D).position = Vector3(0.0, 0.004 - (puck_at.y), 0.0)
		# The shimmer: as it appears, and as it pops.
		var k := 0.0
		var spread := 0.0
		if pop >= 0.0:
			var u := clampf(pop / Mirrors.POP_FADE, 0.0, 1.0)
			k = sin(PI * minf(u * 1.6, 1.0)) * (1.0 - u * 0.5)
			spread = u
		elif s.mirror_t < IN_TIME:
			var u2 := clampf(s.mirror_t / IN_TIME, 0.0, 1.0)
			k = 1.0 - u2
			spread = u2 * 0.6
		_place_fx(j, Vector3(g.pos.x, 0.0, g.pos.z), k, spread, pop >= 0.0)


## The copy at `spot` (made the first time it shows).
func _copy(spot: int) -> SkaterView:
	if _copies.has(spot):
		return _copies[spot]
	var v := SkaterView.new()
	v.name = "Mirror%d" % (spot + 1)
	add_child(v)
	v.setup(_look, _team, _color)
	_copies[spot] = v
	_ghosts[spot] = Skater.new()
	_pucks[spot] = _make_puck()
	add_child(_pucks[spot])
	_fx[spot] = _make_fx(spot)
	return v


## A copy of her fields for a copy to be drawn from: her own effects (arrows, light, roots, the pull, her mirrors) off.
func _ghost(s: Skater, g: Skater) -> void:
	if _props.is_empty():
		for p in s.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_props.append(StringName(p.name))
	for n in _props:
		g.set(n, s.get(n))
	g.mirror_t = -1.0
	g.mirror_live = 0
	g.arrow_t = -1.0
	g.pull_t = -1.0
	g.smite_t = -1.0
	g.roots_t = -1.0
	g.thorn_t = -1.0
	g.conc_t = -1.0


## The fake puck: PuckView's mesh and look, and its shadow blob (no marker, no streak: it sits on a stick).
func _make_puck() -> Node3D:
	var root := Node3D.new()
	root.name = "FakePuck"
	var body := MeshInstance3D.new()
	body.name = "PuckBody"
	var r := Rink.PUCK_R * PuckView.VIS
	var h := Rink.PUCK_H * PuckView.VIS
	body.mesh = PuckView._puck_mesh(r, h)
	body.position = Vector3(0.0, (h - Rink.PUCK_H) * 0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex("puck_top.png")
	m.roughness = 0.5
	m.metallic_specular = 0.35
	body.material_override = m
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)
	var sh := MeshInstance3D.new()
	sh.name = "PuckShadow"
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	sh.mesh = q
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _tex("blob.png")
	sm.albedo_color = Color(0.0, 0.02, 0.08, 0.8)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.render_priority = -1
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ss := Rink.PUCK_R * PuckView.VIS * 3.0
	sh.scale = Vector3(ss, 1.0, ss)
	root.add_child(sh)
	return root


func _tex(file: String) -> Texture2D:
	var path := PuckView.TEX + file
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _make_fx(spot: int) -> Array:
	var mats: Array = []
	var pillar := MeshInstance3D.new()
	pillar.name = "MirrorShimmer%d" % (spot + 1)
	var cyl := CylinderMesh.new()
	cyl.top_radius = PILLAR_R * 0.7
	cyl.bottom_radius = PILLAR_R
	cyl.height = PILLAR_H
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.radial_segments = 20
	pillar.mesh = cyl
	var pm := _glow_mat()
	pillar.material_override = pm
	mats.append(pm)
	add_child(pillar)
	var ring := MeshInstance3D.new()
	ring.name = "MirrorRing%d" % (spot + 1)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.42
	tor.outer_radius = 0.55
	tor.rings = 24
	ring.mesh = tor
	var rm := _glow_mat()
	ring.material_override = rm
	mats.append(rm)
	add_child(ring)
	var glints := Node3D.new()
	glints.name = "MirrorGlints%d" % (spot + 1)
	add_child(glints)
	var gm := _glow_mat()
	mats.append(gm)
	for i in GLINTS:
		var q := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.07, 0.005)
		q.mesh = bm
		q.material_override = gm
		q.rotation = Vector3(0.0, TAU * i / GLINTS, PI * 0.25)
		glints.add_child(q)
	var out := [pillar, ring, glints, mats]
	_show(out, false)
	return out


func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(GLOW.r, GLOW.g, GLOW.b, 0.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## The shimmer at `at` (this frame), `k` 0..1 how bright, `spread` 0..1 how far the ring and glints have gone.
func _place_fx(spot: int, at: Vector3, k: float, spread: float, popping: bool) -> void:
	var fx: Array = _fx[spot]
	if k <= 0.01:
		_show(fx, false)
		return
	_show(fx, true)
	var pillar := fx[0] as MeshInstance3D
	pillar.position = at + Vector3(0.0, PILLAR_H * 0.5, 0.0)
	var wide := 1.0 + (0.35 * spread if popping else -0.3 * spread)
	pillar.scale = Vector3(wide, 1.0, wide)
	var ring := fx[1] as MeshInstance3D
	ring.position = at + Vector3(0.0, 0.01, 0.0)
	var rs := 1.0 + spread * 1.6
	ring.scale = Vector3(rs, 0.15, rs)
	var glints := fx[2] as Node3D
	glints.position = at
	var n := 0
	for q in glints.get_children():
		var a := TAU * n / GLINTS + spread * 2.0
		var rr := 0.35 + spread * 0.6
		(q as Node3D).position = Vector3(cos(a) * rr, 0.4 + 0.15 * float(n % 4) + spread * 1.1, sin(a) * rr)
		n += 1
	var alpha := [0.45, 0.8, 0.95]
	for i in 3:
		var m := (fx[3] as Array)[i] as StandardMaterial3D
		m.albedo_color = Color(GLOW.r, GLOW.g, GLOW.b, float(alpha[i]) * k)


func _show_fx(spot: int, on: bool) -> void:
	if _fx.has(spot):
		_show(_fx[spot], on)


func _show(fx: Array, on: bool) -> void:
	for i in 3:
		(fx[i] as Node3D).visible = on


static func _pop_t(s: Skater, spot: int) -> float:
	return float([s.mirror_pop.x, s.mirror_pop.y, s.mirror_pop.z][spot + 1])
