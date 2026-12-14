class_name PuckMarker
extends Node3D
## Where the puck is, at a glance, from every camera (each split-screen cell renders the same world, so all see it):
## a glowing gold rune-ring on the ice and a gold sigil (a downward heraldic arrowhead, dark-edged so it reads on white
## ice) floating over it. Loose puck: the ring circles the puck and the sigil hangs just above it. On a stick: both move
## to the carrier, a wider ring round their feet and the sigil over their head (above the name tags).
##
## The sigil keeps the same size on screen at any distance (Sprite3D fixed_size) and draws over everything (no depth
## test), so it shows through skaters, nets and glass. The ring is on the ice and is hidden by what stands in front.
## Textures are drawn here at start (no asset files). Child of PuckView; reads only the Puck it is given and the
## carrier's view node (a sibling of PuckView named "Skater<id>", as Game and the shot tools name them).

const GOLD := Color(1.0, 0.8, 0.34)
const EMBER := Color(1.0, 0.46, 0.1)
const UMBER := Color(0.16, 0.08, 0.03)
const RING_AT := 0.78            # the ring's radius in its texture, over the half-width
const RING_LOOSE := 0.42         # m: the ring's radius round a loose puck...
const RING_CARRIER := 0.9        # ...and round a carrier's feet (outside their team ring)
const RING_Y := 0.008            # over the ice (the puck's shadow is at 0.004, skaters' team rings at 0.006)
const SIGIL_TEX := 128           # the sigil texture's size in pixels
const SIGIL_SIZE := 0.05         # its height on screen: this many metres at 1 m from the camera (about 5% of the view)
const SIGIL_TIP := 0.92          # where the arrowhead's point is, down the texture
const LOOSE_UP := 0.22           # m over the puck where the sigil's point aims...
const CARRIER_UP := 2.45         # ...and over the carrier's skates (name tags hang at 2.2)
const GAP_PX := 14.0             # plus this many texture pixels on screen between the point and the anchor
const HEAD := {"realm_goalie": 2.6, "greenskins_goalie": 2.85, "greenskins_light": 1.75}   # taller / shorter than CARRIER_UP

static var _ring_tex: Texture2D
static var _sigil_tex: Texture2D

var ring: MeshInstance3D
var sigil: Sprite3D
var carrier := -1                # who the marker is on (-1: the loose puck)
var _ring_mat: StandardMaterial3D
var _t := 0.0


func _init() -> void:
	name = "PuckMarker"
	top_level = true             # placed in world space: on the carrier, not where the puck is
	ring = MeshInstance3D.new()
	ring.name = "MarkerRing"
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	ring.mesh = q
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_texture = _ring_texture()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_ring_mat.render_priority = 1
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	sigil = Sprite3D.new()
	sigil.name = "MarkerSigil"
	sigil.texture = _sigil_texture()
	sigil.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sigil.fixed_size = true
	sigil.no_depth_test = true
	sigil.shaded = false
	sigil.double_sided = true
	sigil.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sigil.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sigil.render_priority = 10
	sigil.pixel_size = SIGIL_SIZE / SIGIL_TEX
	sigil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sigil)


## Every rendered frame (from PuckView.sync): `p` as drawn, `dt` 0 while paused.
func sync(p: Puck, dt: float) -> void:
	_t += dt
	var pulse := 0.5 + 0.5 * sin(_t * TAU * 0.9)
	var bob := sin(_t * TAU * 0.7) * 4.0
	var who: Node3D = null
	if p.holder >= 0 and get_parent() != null and get_parent().get_parent() != null:
		who = get_parent().get_parent().get_node_or_null("Skater%d" % p.holder) as Node3D
	carrier = p.holder if p.holder >= 0 else -1
	var r: float
	var up: float
	var at: Vector3
	if carrier >= 0:
		# On the carrier as drawn; without its view (a tool with no skaters), over the puck on the stick.
		at = (who.global_position if who.is_inside_tree() else who.position) if who != null else Vector3(p.pos.x, 0.0, p.pos.z)
		var lk: Variant = who.get("look") if who != null else null
		up = float(HEAD.get(lk, CARRIER_UP)) if lk is String else CARRIER_UP
		r = RING_CARRIER
		at.y = 0.0
	else:
		at = Vector3(p.pos.x, 0.0, p.pos.z)
		up = p.pos.y + LOOSE_UP
		r = RING_LOOSE
	transform = Transform3D(Basis.IDENTITY, at)              # top_level: this is the world transform
	var w := r * 2.0 / RING_AT
	ring.position = Vector3(0, RING_Y, 0)
	ring.rotation = Vector3(0, _t * 0.6, 0)                   # the runes turn slowly
	ring.scale = Vector3(w, 1, w) * (1.0 + 0.04 * pulse)
	_ring_mat.albedo_color = Color(1, 1, 1, 0.72 + 0.28 * pulse)
	sigil.position = Vector3(0, up, 0)
	sigil.offset = Vector2(0, (SIGIL_TIP - 0.5) * SIGIL_TEX + GAP_PX + bob)
	sigil.modulate = Color(1, 1, 1, 0.85 + 0.15 * pulse)
	# A Sorcerer's mirrors up (#163): no marker on her, it would give her away among her copies.
	var hide: bool = carrier >= 0 and who != null and who.get("mirrors_up") == true
	ring.visible = not hide
	sigil.visible = not hide


## A gold ring with a dark rim inside and out, a soft ember glow round it, and eight rune diamonds just inside it.
static func _ring_texture() -> Texture2D:
	if _ring_tex != null:
		return _ring_tex
	var n := 256
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2((x + 0.5) / n * 2.0 - 1.0, (y + 0.5) / n * 2.0 - 1.0)
			var rr := d.length()
			var dr := absf(rr - RING_AT)
			var core := 1.0 - smoothstep(0.028, 0.046, dr)          # the gold band
			var rim := 1.0 - smoothstep(0.046, 0.07, dr)            # its dark edge
			var glow := exp(-pow(dr / 0.14, 2.0)) * 0.55            # ember haze
			# rune diamonds: eight, between the ring and the puck
			var a := fposmod(atan2(d.y, d.x), TAU / 8.0) - TAU / 16.0
			var rune_d := absf(rr - 0.6) / 0.075 + absf(a * rr) / 0.035
			var rune := 1.0 - smoothstep(0.75, 1.0, rune_d)
			var rune_rim := 1.0 - smoothstep(1.0, 1.35, rune_d)
			var gold := maxf(core, rune)
			var dark := maxf(rim, rune_rim) * (1.0 - gold)
			var c := EMBER.lerp(GOLD, gold)
			c = c.lerp(UMBER, dark * (1.0 - glow * 0.3))
			var alpha := maxf(maxf(gold, dark * 0.8), glow) if rr < 0.99 else 0.0
			c.a = clampf(alpha, 0.0, 1.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_ring_tex = ImageTexture.create_from_image(img)
	return _ring_tex


## A heraldic arrowhead pointing down (a swallowtail cut in its top), gold shading to ember at the point, an engraved
## line down its middle, a dark edge and a soft warm glow.
static func _sigil_texture() -> Texture2D:
	if _sigil_tex != null:
		return _sigil_tex
	var n := SIGIL_TEX
	var poly := PackedVector2Array([Vector2(0.5, 0.3), Vector2(0.84, 0.1), Vector2(0.78, 0.44), Vector2(0.5, SIGIL_TIP),
			Vector2(0.22, 0.44), Vector2(0.16, 0.1)])
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var pt := Vector2((x + 0.5) / n, (y + 0.5) / n)
			var dist := 1.0
			for i in poly.size():
				var cp := Geometry2D.get_closest_point_to_segment(pt, poly[i], poly[(i + 1) % poly.size()])
				dist = minf(dist, pt.distance_to(cp))
			var inside := Geometry2D.is_point_in_polygon(pt, poly)
			var c: Color
			var alpha: float
			if inside and dist > 0.045:
				var k := clampf((pt.y - 0.1) / (SIGIL_TIP - 0.1), 0.0, 1.0)
				c = GOLD.lightened(0.35 * (1.0 - k)).lerp(EMBER, k * 0.8)
				# the engraving: a dark line down the middle, from the notch most of the way to the point
				if absf(pt.x - 0.5) < 0.018 and pt.y > 0.36 and pt.y < 0.74:
					c = c.lerp(UMBER, 0.7)
				alpha = 1.0
			elif inside or dist < 0.02:
				c = UMBER
				alpha = 1.0
			else:
				c = EMBER
				alpha = exp(-pow((dist - 0.02) / 0.05, 2.0)) * 0.6
			c.a = alpha
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_sigil_tex = ImageTexture.create_from_image(img)
	return _sigil_tex
