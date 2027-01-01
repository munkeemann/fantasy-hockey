class_name PuckView
extends Node3D
## The puck: black vulcanised rubber with the crest pressed into its faces (so its spin shows), a soft shadow blob on
## the ice under it that spreads and fades as it rises (so a lifted shot reads), and a faint dark streak behind it at
## speed (motion blur, the way a hard shot looks on TV).
##
## Drawn VIS times Rink's size (PUCK_R 3.8 cm, PUCK_H 2.5 cm), because a true-size puck is two or three pixels from
## centre ice (the owner, issue #2: "Be larger (even though it might be a bit unrealistic, it makes it easier for
## players to see)"); its bottom stays on the ice (the sim's pos is the puck's centre: the drawn puck is raised to
## match). A PuckMarker child (puck_marker.gd) marks the loose puck, or its carrier when it is on a stick.
## Reads only Puck's VIEW fields (pos, vel, spin, holder, frozen, rocket, perfect, blast, guide_t, rift_turn). A Sorcerer's freeze (#159)
## shuts it in an ice flower (#257): a FrozenPuckView child (frozen_puck_view.gd). The barbarian's charged shot in flight (#160,
## Puck.blast) glows ember-orange. A Cleric's guided shot (#175) leaves a golden trail: a GuidedTrail child
## (guided_trail.gd). In a Rogue's smoke (#174, smoke_hides) it isn't drawn at all.

# The Puck fields only its look reads: Game (the drawn puck) and Replay copy each of these (#461: they were left out, so
# none of their effects showed in a match). A new effect on the puck adds its field here.
const MARKS := ["frozen", "rocket", "perfect", "blast", "guide_t", "rift_turn"]
const VIS := 2.4                 # drawn size over the real one (was 1.6 before issue #2)
const STREAK_FROM := 9.0         # m/s: no streak below...
const STREAK_FULL := 24.0        # ...full strength from here
const STREAK_SECONDS := 0.06     # the streak is as long as the puck travels in this time...
const STREAK_MAX := 1.4          # ...up to this many metres
# The Ranger's rocket (ticket 162: Puck.rocket): the same streak, longer, thicker and a bright fletching green.
const ROCKET_COLOR := Color(0.55, 1.0, 0.35)
const ROCKET_SECONDS := 0.1
const ROCKET_MAX := 5.0
const ROCKET_THICK := 2.2
# A perfect shot (#329: Puck.perfect): the same streak in gold, between the two.
const PERFECT_COLOR := Color(1.0, 0.78, 0.3)
# ... and in violet while it swings round a Riftweaver (#460: Puck.rift_turn).
const RIFT_COLOR := Color(0.72, 0.5, 1.0)
const PERFECT_SECONDS := 0.08
const PERFECT_THICK := 1.9
# Taken onto a stick (#570): the sim has it on the blade at once, from up to a metre away; drawn, it comes in over this.
const GATHER := 0.1              # s ...
const GATHER_MOST := 2.0         # m: further off it is a new play (a faceoff, a respawn), there at once
const TEX := "res://assets/rink/"

var _body: MeshInstance3D
var _shadow: MeshInstance3D
var _streak: Node3D
var _shadow_mat: StandardMaterial3D
var _streak_mat: StandardMaterial3D
var _angle := 0.0
var marker: PuckMarker
var _frozen: FrozenPuckView     # the Sorcerer's freeze (#159), built the first time the puck is frozen
static var smoke_hides := false # #174: the puck is in a Rogue's smoke as drawn (RogueFx.covers; Game and the picture
                                # tools set it before sync): body, shadow, streak and marker hidden
static var carry_shift := Vector3.ZERO   # ticket 245: the carrier's stickhandling draws the puck this far from the sim's
                                # (its SkaterView sets it each frame before this syncs; a few cm, a view thing only)
var _trail: GuidedTrail         # the Cleric's guided shot's golden trail (#175), built the first time one is guided
var _rift_trail: GuidedTrail    # ... a violet one while it swings round a Riftweaver (#460), built the first time
var _from := Vector3.ZERO        # taken: how far off the blade it was drawn then ...
var _taken := INF                # ... and s since
var _holder := -1
var _drawn := Vector3.INF        # where it was drawn last
var _blast_glow: MeshInstance3D # the barbarian's blast shot (#160): an ember glow round it, built the first time


func _init() -> void:
	name = "Puck"
	var r := Rink.PUCK_R * VIS
	var h := Rink.PUCK_H * VIS
	_body = MeshInstance3D.new()
	_body.name = "PuckBody"
	_body.mesh = _puck_mesh(r, h)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex("puck_top.png")
	m.roughness = 0.5
	m.metallic_specular = 0.35
	_body.material_override = m
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # the blob is its shadow (one, straight under it)
	add_child(_body)
	# The shadow: a soft dark disc on the ice.
	_shadow = MeshInstance3D.new()
	_shadow.name = "PuckShadow"
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	_shadow.mesh = q
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_texture = _tex("blob.png")
	_shadow_mat.albedo_color = Color(0.0, 0.02, 0.08, 0.6)
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.render_priority = -1
	_shadow.material_override = _shadow_mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	# The streak: two crossed cards along the flight, opaque at the puck and fading behind it.
	_streak = Node3D.new()
	_streak.name = "PuckStreak"
	add_child(_streak)
	_streak_mat = StandardMaterial3D.new()
	_streak_mat.albedo_texture = _tex("streak.png")
	_streak_mat.albedo_color = Color(0.12, 0.13, 0.16, 0.0)
	_streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_streak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in 2:
		var card := MeshInstance3D.new()
		card.name = "StreakCard%d" % k
		var pm := QuadMesh.new()
		pm.size = Vector2(1, h * 1.8)
		pm.center_offset = Vector3(0.5, 0, 0)        # from the puck backwards (+x is "behind" once turned)
		card.mesh = pm
		card.material_override = _streak_mat
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.rotation = Vector3(PI * 0.5 * k, 0, 0)  # one upright, one flat
		_streak.add_child(card)
	_streak.visible = false
	marker = PuckMarker.new()
	add_child(marker)


func _tex(file: String) -> Texture2D:
	var path := TEX + file
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	return null


## A flat cylinder centred on the origin: rounded a little at the edge, the crest texture on both faces (planar UV),
## a dark band round the side (the texture's rim).
static func _puck_mesh(r: float, h: float) -> ArrayMesh:
	var sides := 28
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var hh := h * 0.5
	var bevel := h * 0.18
	for face in [1.0, -1.0]:
		var c := v.size()
		v.append(Vector3(0, hh * face, 0))
		n.append(Vector3(0, face, 0))
		uv.append(Vector2(0.5, 0.5))
		for i in sides + 1:
			var a := TAU * i / sides
			var d := Vector3(cos(a), 0, sin(a))
			v.append(d * (r - bevel) + Vector3(0, hh * face, 0))
			n.append(Vector3(0, face, 0))
			uv.append(Vector2(0.5 + d.x * 0.47, 0.5 + d.z * 0.47 * face))
		for i in sides:
			if face > 0.0:
				idx.append_array([c, c + 1 + i, c + 2 + i])
			else:
				idx.append_array([c, c + 2 + i, c + 1 + i])
	# The side: a bevel ring top and bottom and the straight band between, smooth normals.
	var rings := [[r - bevel, hh, 0.5, 1.0], [r, hh - bevel, 1.0, 0.3], [r, -hh + bevel, 1.0, -0.3], [r - bevel, -hh, 0.5, -1.0]]
	var base := v.size()
	for ring in rings:
		for i in sides + 1:
			var a := TAU * i / sides
			var d := Vector3(cos(a), 0, sin(a))
			v.append(d * float(ring[0]) + Vector3(0, float(ring[1]), 0))
			n.append((d * float(ring[2]) + Vector3(0, float(ring[3]), 0)).normalized())
			uv.append(Vector2(0.02, 0.5))      # the rim's dark rubber
	for k in rings.size() - 1:
		for i in sides:
			var a0 := base + k * (sides + 1) + i
			var b0 := base + (k + 1) * (sides + 1) + i
			idx.append_array([a0, b0 + 1, a0 + 1, a0, b0, b0 + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Taken onto a stick, or off another's: from where it was drawn onto the blade, quick at first and soft at the end. Let go
## again meanwhile (a one-timer, a shot), it is at once where the sim has it: a shot is never drawn late.
func _gather(p: Puck, dt: float) -> void:
	if p.holder != _holder:
		_from = _drawn - position if p.holder >= 0 and _drawn != Vector3.INF and dt > 0.0 else Vector3.ZERO
		_taken = 0.0 if _from.length() < GATHER_MOST and p.frozen <= 0.0 else INF
		_holder = p.holder
	_taken += dt
	if _taken < GATHER and p.holder >= 0:
		position += _from * pow(1.0 - _taken / GATHER, 2.0)
	_drawn = position


## Every rendered frame: put the puck where the sim has it, turn it by its spin, lay its shadow on the ice and stretch
## the streak behind it.
func sync(p: Puck, dt: float) -> void:
	position = p.pos + (carry_shift if p.holder >= 0 else Vector3.ZERO)
	_gather(p, dt)
	var off := p.pos - position      # what stands still in the world (the ice flower, the trails) is not drawn off with it
	var h := Rink.PUCK_H * VIS
	# The sim's pos is the true puck's centre: raise the bigger one so its bottom is where the true one's is.
	_body.position = Vector3(0, (h - Rink.PUCK_H) * 0.5, 0)
	marker.sync(p, dt)
	if p.frozen > 0.0 and _frozen == null:
		_frozen = FrozenPuckView.new()
		add_child(_frozen)
	if _frozen != null:
		_frozen.place(p.frozen, p.pos, dt)
		_frozen.position += off
		_body.position.y += FrozenPuckView.LIFT * _frozen.lift     # up in the ice flower's bud (#257), drawn only
	if p.guide_t >= 0.0 and _trail == null:
		_trail = GuidedTrail.new()
		add_child(_trail)
	if _trail != null:
		_trail.position = off
		_trail.sync(p, dt)
	if p.rift_turn != 0.0 and _rift_trail == null:
		_rift_trail = GuidedTrail.new()
		_rift_trail.rift = true
		add_child(_rift_trail)
	if _rift_trail != null:
		_rift_trail.position = off
		_rift_trail.sync(p, dt)
	if p.blast >= 0 and _blast_glow == null:
		_blast_glow = MeshInstance3D.new()
		_blast_glow.name = "BlastGlow"
		var sp := SphereMesh.new()
		sp.radius = 0.22
		sp.height = 0.44
		_blast_glow.mesh = sp
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(1.0, 0.45, 0.08, 0.7)
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_blast_glow.material_override = gm
		_blast_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_blast_glow)
	if _blast_glow != null:
		_blast_glow.scale = Vector3.ONE * (1.0 if p.blast >= 0 else 0.001)
	_angle = fposmod(_angle + p.spin * dt, TAU)
	_body.rotation = Vector3(0, _angle, 0)
	if _frozen != null and _frozen.lift > 0.0:
		_body.basis = Basis(Vector3(1.0, 0.0, 0.5).normalized(), -0.4 * _frozen.lift) * _body.basis   # tipped, so its face shows
	# Shadow: on the ice (a hair above it), wider and fainter the higher the puck flies.
	var lift := maxf(0.0, position.y - Rink.PUCK_H * 0.5)
	_shadow.position = Vector3(0, 0.004 - position.y, 0)
	var s := Rink.PUCK_R * VIS * 2.0 * (1.5 + lift * 0.4)
	_shadow.scale = Vector3(s, 1, s)
	_shadow_mat.albedo_color.a = 0.8 / (1.0 + lift * 0.35)
	# Streak: along the velocity, behind the puck.
	var speed := p.vel.length()
	var k := clampf((speed - STREAK_FROM) / (STREAK_FULL - STREAK_FROM), 0.0, 1.0)
	_streak.visible = k > 0.0
	# #174: in a Rogue's smoke nothing of it shows (shrunk to nothing rather than hidden: the pictures' GLB export can't
	# carry hidden nodes); the marker is top_level, so it shrinks on its own
	scale = Vector3.ONE * (0.0001 if smoke_hides else 1.0)
	if smoke_hides:
		marker.scale = Vector3.ONE * 0.0001
	if k > 0.0:
		var back := -p.vel / speed
		var up := Vector3.UP if absf(back.y) < 0.95 else Vector3.RIGHT
		var x := back
		var z := x.cross(up).normalized()
		var y := z.cross(x)
		_streak.basis = Basis(x, y, z)
		_streak.position = Vector3(0, (h - Rink.PUCK_H) * 0.5, 0)
		if absf(p.rift_turn) > 0.02:
			_streak.scale = Vector3(minf(speed * PERFECT_SECONDS, ROCKET_MAX), PERFECT_THICK, PERFECT_THICK)
			_streak_mat.albedo_color = Color(RIFT_COLOR, 0.9 * k)
		elif p.rocket:
			_streak.scale = Vector3(minf(speed * ROCKET_SECONDS, ROCKET_MAX), ROCKET_THICK, ROCKET_THICK)
			_streak_mat.albedo_color = Color(ROCKET_COLOR, 0.9 * k)
		elif p.perfect:
			_streak.scale = Vector3(minf(speed * PERFECT_SECONDS, ROCKET_MAX), PERFECT_THICK, PERFECT_THICK)
			_streak_mat.albedo_color = Color(PERFECT_COLOR, 0.9 * k)
		else:
			_streak.scale = Vector3(minf(speed * STREAK_SECONDS, STREAK_MAX), 1, 1)
			_streak_mat.albedo_color = Color(0.12, 0.13, 0.16, 0.5 * k)
