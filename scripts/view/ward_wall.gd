class_name WardWall
extends Node3D
## The magic walls over the glass (#484, the owner: "showing the invisible walls above the rink as an opaque magic dome";
## agreed with them instead: straight walls, no roof, see-through, lit where it matters). The puck bounces off a wall over
## the boards at any height (Puck._walls), and nothing said so: now
##   - a faint row of runes stands on the glass's top rail all round the rink: here the magic starts;
##   - a puck that hits above the glass sends a ring of runes out from the very spot, wider and brighter the harder it
##     hit, gone in LIFE s (up to HITS at once: a fifth takes the oldest's place);
##   - the wall near a puck that is up there and close to it glows a little.
## Its look goes with the arena (LOOKS, named by RinkView.ward_look): angular frost-blue runes, amber chalk marks, silver
## leaf script (assets/rink/ward_<look>.png, drawn by tools/rink/make_ward_runes.py).
##
## One mesh, one draw, a few hundred triangles; the shader (assets/rink/ward_wall.gdshader) pulls the strip's top edge up
## only beside a hit or the puck, so an idle wall fills a thin line of pixels. It only adds light, fades to a third on the side
## between the camera and the ice (worked out from the camera of whatever viewport draws it, so each split-screen picture
## has its own), and leaves a hole where the puck is behind it.
##
## Game feeds it the match's events (event), so an online client sees the same, and calls sync() every frame. A goal's
## replay shows the hits again by the replay's own tick (each hit remembers the one it came on), slow motion included.
## Only a view: it reads, never writes the match.

const SHADER := "res://assets/rink/ward_wall.gdshader"
const HITS := 4                # rings at once (the shader's mat4 has four columns)
const LIFE := 0.85             # s a ring lives
const CELL := 0.45             # m: a rune's cell
const SOFT := 5.0              # m/s into the wall: the faintest ring ...
const HARD := 26.0             # ... and the brightest
const REACH_SOFT := 1.5        # m: how far a ring gets
const REACH_HARD := 3.4
const NEAR := 3.5              # m from the wall where a puck up there starts it glowing
const KEEP := 40               # hits remembered for the replay
const NO_PUCK := Vector3(0.0, -9.0, 0.0)
const LOOKS := {
	"castle": {"tint": Color(0.36, 0.72, 1.0), "hot": Color(0.88, 0.97, 1.0), "gaps": 0.22, "rest": 0.6},
	"tavern": {"tint": Color(1.0, 0.6, 0.2), "hot": Color(1.0, 0.92, 0.72), "gaps": 0.34, "rest": 0.55},
	"elven": {"tint": Color(0.7, 0.84, 0.92), "hot": Color(0.97, 1.0, 1.0), "gaps": 0.0, "rest": 0.5},
}

var mat: ShaderMaterial
var hits: Array = []           # [where, m/s into the wall, age s, the replay's tick it came on], the newest last


## Is a "boards" event one off the magic wall? (The sim calls everything over the boards "glass".)
static func off_ward(e: Dictionary) -> bool:
	return String(e.get("kind", "")) == "boards" and (e.get("pos", Vector3.ZERO) as Vector3).y > Rink.GLASS_H


## How hard a hit at `speed` m/s into the wall shows, 0..1.
static func force(speed: float) -> float:
	return clampf((speed - SOFT) / (HARD - SOFT), 0.0, 1.0)


## How much the wall glows by a puck there, 0..1: only one in the air over the glass (or about to be), near the wall.
static func glow_at(p: Vector3, held: bool) -> float:
	if held:
		return 0.0
	return smoothstep(Rink.GLASS_H - 0.5, Rink.GLASS_H + 0.2, p.y) * smoothstep(-NEAR, -0.4, Rink.board_sd(p))


## Puts the wall up in one of LOOKS (RinkView.ward_look).
func build(look: String) -> void:
	name = "WardWall"
	var row: Dictionary = LOOKS.get(look, LOOKS.castle)
	var ring := RinkView.outline(RinkView.GLASS_O, RinkView.POST_STEP, 8)
	var around: float = ring[-1][2]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	for i in ring.size() - 1:
		var a: Array = ring[i]
		var b: Array = ring[i + 1]
		for c in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]:   # (UV.y: the top edge; the shader lifts it)
			v.append((c[0][0] as Vector3) + Vector3(0.0, Rink.GLASS_H + CELL * float(c[1]), 0.0))
			n.append(c[0][1])
			t.append(Vector2(c[0][2], c[1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = t
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mat = ShaderMaterial.new()
	mat.shader = load(SHADER)
	mat.set_shader_parameter("runes", runes(look))
	mat.set_shader_parameter("tint", row.tint)
	mat.set_shader_parameter("hot", row.hot)
	mat.set_shader_parameter("gaps", row.gaps)
	mat.set_shader_parameter("rest", row.rest)
	mat.set_shader_parameter("base", Rink.GLASS_H)
	mat.set_shader_parameter("cell", CELL)
	mat.set_shader_parameter("around", around)
	mat.set_shader_parameter("cells", roundf(around / CELL))
	var mi := MeshInstance3D.new()
	mi.name = "Runes"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-Rink.HALF_W - 1.0, Rink.GLASS_H, -Rink.HALF_L - 1.0),
			Vector3(Rink.HALF_W * 2.0 + 2.0, 40.0, Rink.HALF_L * 2.0 + 2.0))
	add_child(mi)
	_show([], NO_PUCK, 0.0)


## The look's sixteen runes, with mipmaps for sure (they shimmer in the distance without; the import may skip them).
static func runes(look: String) -> Texture2D:
	var path := RinkView.TEX + "ward_%s.png" % (look if LOOKS.has(look) else "castle")
	var img: Image = null
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		img = t.get_image() if t != null else null
	if img == null or img.is_empty():
		img = Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if not img.has_mipmaps():
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## One sim event (Game hands over every one); tick: the replay's (Replay.ticks()), to show it again there.
func event(e: Dictionary, tick: int) -> void:
	if off_ward(e):
		hits.append([e.pos, float(e.get("speed", 10.0)), 0.0, tick])
		if hits.size() > KEEP:
			hits.pop_front()


## Every frame: the puck as drawn (null: no match), dt s of play on.
func sync(puck: Puck, dt: float) -> void:
	var on := []
	for h in hits:
		h[2] += dt
		if h[2] < LIFE:
			on.append([h[0], h[1], h[2]])
	_show(on, puck.pos if puck != null else NO_PUCK, glow_at(puck.pos, puck.holder >= 0) if puck != null else 0.0)


## A frame of a goal's replay, at its tick `at` (Replay.at_tick()).
func sync_replay(puck: Puck, at: float) -> void:
	var on := []
	for h in hits:
		var age := (at - float(h[3])) / 60.0
		if age >= 0.0 and age < LIFE:
			on.append([h[0], h[1], age])
	_show(on, puck.pos, glow_at(puck.pos, puck.holder >= 0))


## Nothing hit, nothing remembered (a new match, a recording jumped).
func clear() -> void:
	hits.clear()
	_show([], NO_PUCK, 0.0)


## A hit's two columns for the shader: where and how far its ring gets; its age (0..1) and strength.
static func columns(at: Vector3, speed: float, age: float) -> Array[Vector4]:
	var k := force(speed)
	return [Vector4(at.x, at.y, at.z, lerpf(REACH_SOFT, REACH_HARD, k)), Vector4(age / LIFE, lerpf(0.4, 1.0, k), 0.0, 0.0)]


func _show(on: Array, puck: Vector3, glow: float) -> void:
	if mat == null:
		return
	var at := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
	var how := at
	var from := maxi(on.size() - HITS, 0)
	for i in range(from, on.size()):
		var c := columns(on[i][0], on[i][1], on[i][2])
		at[i - from] = c[0]
		how[i - from] = c[1]
	mat.set_shader_parameter("hit_at", at)
	mat.set_shader_parameter("hit_how", how)
	mat.set_shader_parameter("puck", Vector4(puck.x, puck.y, puck.z, glow))   # (its place always: the wall never covers it)
