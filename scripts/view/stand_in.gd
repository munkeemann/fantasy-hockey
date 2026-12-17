class_name StandIn
extends RefCounted
## Plain stand-ins for the real views while they're being made on their own branches (skater_view.gd, rink_view.gd,
## puck_view.gd): the same calls (setup / sync / build), so the game runs either way. Game uses a real view whenever
## its script exists. A team-coloured capsule with a stick, a white ice slab with boards, glass and nets, a black disc.


static func mat(c: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # (stand-ins: no care taken over which way faces wind)
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func mesh_node(mesh: Mesh, material: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = at
	return mi


## The boards' outline (a rounded rectangle, Rink's), n points per corner, inset by `inset`.
static func outline(inset: float = 0.0, n: int = 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cx := Rink.HALF_W - Rink.CORNER_R
	var cz := Rink.HALF_L - Rink.CORNER_R
	var r := Rink.CORNER_R - inset
	for corner in [[1.0, 1.0, 0.0], [-1.0, 1.0, PI * 0.5], [-1.0, -1.0, PI], [1.0, -1.0, PI * 1.5]]:
		for i in n + 1:
			var a: float = corner[2] + PI * 0.5 * i / n
			pts.append(Vector2(corner[0] * cx + cos(a) * r, corner[1] * cz + sin(a) * r))
	return pts


class RinkStandIn extends Node3D:
	func build() -> void:
		var ice := SurfaceTool.new()
		ice.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := StandIn.outline()
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			ice.set_normal(Vector3.UP)
			ice.add_vertex(Vector3.ZERO)
			ice.add_vertex(Vector3(b.x, 0.0, b.y))
			ice.add_vertex(Vector3(a.x, 0.0, a.y))
		add_child(StandIn.mesh_node(ice.commit(), StandIn.mat(Color(0.9, 0.95, 1.0), 0.15)))
		# Boards (white, a yellow kick plate along the bottom) and glass all round.
		var boards := SurfaceTool.new()
		boards.begin(Mesh.PRIMITIVE_TRIANGLES)
		var glass := SurfaceTool.new()
		glass.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			_wall(boards, a, b, 0.0, Rink.BOARD_H)
			_wall(glass, a, b, Rink.BOARD_H, Rink.GLASS_H)
		add_child(StandIn.mesh_node(boards.commit(), StandIn.mat(Color(0.95, 0.95, 0.97), 0.5)))
		var gm := StandIn.mat(Color(0.75, 0.88, 1.0, 0.14), 0.05)
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		add_child(StandIn.mesh_node(glass.commit(), gm))
		# Lines: red at centre, blue lines, red goal lines; nets.
		_line(0.0, Color(0.85, 0.1, 0.1), 0.3)
		for s in [-1.0, 1.0]:
			_line(Rink.BLUE_Z * s, Color(0.1, 0.3, 0.9), 0.3)
			_line(Rink.GOAL_Z * s, Color(0.85, 0.1, 0.1), 0.06)
			_net(Vector3(0.0, 0.0, Rink.GOAL_Z * s))
		# Light: one sun, a cool sky, the dark arena round the ice.
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(deg_to_rad(-60.0), deg_to_rad(30.0), 0.0)
		sun.light_energy = 1.1
		sun.shadow_enabled = true
		add_child(sun)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.03, 0.05, 0.09)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.55, 0.65, 0.8)
		e.ambient_light_energy = 0.6
		env.environment = e
		add_child(env)
		var floor_mesh := PlaneMesh.new()
		floor_mesh.size = Vector2(120.0, 160.0)
		add_child(StandIn.mesh_node(floor_mesh, StandIn.mat(Color(0.06, 0.07, 0.1)), Vector3(0.0, -0.05, 0.0)))

	func _wall(st: SurfaceTool, a: Vector2, b: Vector2, y0: float, y1: float) -> void:
		var n := Vector3(-(b.y - a.y), 0.0, b.x - a.x).normalized()
		st.set_normal(n)
		var p := [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(p[idx])

	## A painted line across the ice at z, as wide as the boards are there.
	func _line(z: float, c: Color, w: float) -> void:
		var half := Rink.HALF_W
		var cz := Rink.HALF_L - Rink.CORNER_R
		if absf(z) > cz:
			var dz := absf(z) - cz
			half = (Rink.HALF_W - Rink.CORNER_R) + sqrt(maxf(Rink.CORNER_R * Rink.CORNER_R - dz * dz, 0.0))
		var m := BoxMesh.new()
		m.size = Vector3(half * 2.0 - 0.1, 0.01, w)
		add_child(StandIn.mesh_node(m, StandIn.mat(c, 0.3), Vector3(0.0, 0.005, z)))

	func _net(goal: Vector3) -> void:
		var box: Array = Rink.net_box(goal)
		var lo: Vector3 = box[0]
		var hi: Vector3 = box[1]
		var red := StandIn.mat(Color(0.85, 0.08, 0.08), 0.4, 0.3)
		var post := CylinderMesh.new()
		post.top_radius = Rink.POST_R
		post.bottom_radius = Rink.POST_R
		post.height = Rink.NET_H
		for p in Rink.posts(goal):
			add_child(StandIn.mesh_node(post, red, (p as Vector3) + Vector3(0.0, Rink.NET_H * 0.5, 0.0)))
		var bar := BoxMesh.new()
		bar.size = Vector3(Rink.NET_W + Rink.POST_R * 2.0, Rink.POST_R * 2.0, Rink.POST_R * 2.0)
		add_child(StandIn.mesh_node(bar, red, Vector3(0.0, Rink.NET_H, goal.z)))
		var mesh := BoxMesh.new()
		mesh.size = hi - lo
		var mm := StandIn.mat(Color(1.0, 1.0, 1.0, 0.35), 0.8)
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var back_z := (lo.z + hi.z) * 0.5 + signf(goal.z) * 0.02
		add_child(StandIn.mesh_node(mesh, mm, Vector3(0.0, (lo.y + hi.y) * 0.5, back_z)))


class SkaterStandIn extends Node3D:
	var body: Node3D
	var stick: MeshInstance3D
	var blade: MeshInstance3D
	var ring: MeshInstance3D
	var size := 1.0

	func setup(look: String, team: int, color: Color) -> void:
		var role := look.get_slice("_", look.get_slice_count("_") - 1)
		size = {"heavy": 1.15, "medium": 1.0, "light": 0.88, "goalie": 1.35}.get(Skater.weight_of(role), 1.0)
		body = Node3D.new()
		add_child(body)
		var cap := CapsuleMesh.new()
		cap.radius = 0.34 * size
		cap.height = 1.55 * size
		var cm := StandIn.mat(color, 0.55)
		body.add_child(StandIn.mesh_node(cap, cm, Vector3(0.0, 0.78 * size + 0.08, 0.0)))
		var head := SphereMesh.new()
		head.radius = 0.2 * size
		head.height = 0.4 * size
		var skin := StandIn.mat(Color(0.45, 0.62, 0.32) if look.begins_with("greenskins") else Color(0.9, 0.75, 0.62), 0.7)
		body.add_child(StandIn.mesh_node(head, skin, Vector3(0.0, 1.68 * size + 0.08, 0.0)))
		var visor := BoxMesh.new()
		visor.size = Vector3(0.24, 0.07, 0.1) * size
		body.add_child(StandIn.mesh_node(visor, StandIn.mat(Color(0.1, 0.1, 0.12)), Vector3(0.0, 1.72 * size + 0.08, 0.17 * size)))
		var sm := StandIn.mat(Color(0.35, 0.22, 0.1), 0.8)
		stick = StandIn.mesh_node(BoxMesh.new(), sm)
		add_child(stick)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.06, 0.05)
		blade = StandIn.mesh_node(bm, StandIn.mat(Color(0.1, 0.1, 0.1)))
		add_child(blade)
		var rm := CylinderMesh.new()
		rm.top_radius = 0.55 * size
		rm.bottom_radius = 0.55 * size
		rm.height = 0.01
		var ringm := StandIn.mat(Color(color, 0.55), 0.4)
		ringm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring = StandIn.mesh_node(rm, ringm, Vector3(0.0, 0.012, 0.0))
		add_child(ring)

	func sync(s: Skater, _dt: float) -> void:
		position = s.pos
		rotation = Vector3(0.0, s.facing, 0.0)
		var down := s.state == Skater.State.DOWN
		body.rotation = Vector3(-PI * 0.45 if down else 0.15 * s.push, 0.0, -0.35 * s.lean)
		body.position.y = -0.5 if down else (-0.35 if s.state == Skater.State.BLOCK else 0.0)   # (#154: on one knee)
		# The stick: from the hands (in front, on the stick side) down to the blade (Skater.blade, in local terms).
		# Local +x is the skater's left (Skater.right() is -x), so the stick side is at -x for a right shot.
		var side := -s.stick_side
		var lat := (s.blade() - s.pos).dot(s.right())
		var hands := Vector3(0.25 * side, 0.95 * size, 0.3)
		var tip := Vector3(-lat, 0.03, 0.85)
		if s.one_timer or s.charge >= 0.0 or s.pass_charge >= 0.0:
			tip = Vector3(0.6 * side, 0.6, 0.1)   # wound up
		elif s.whiff > 0.0:
			tip = Vector3(-0.6 * side, 0.6, 0.5)  # #348: swung through at nothing
		var mid := (hands + tip) * 0.5
		var length := hands.distance_to(tip)
		(stick.mesh as BoxMesh).size = Vector3(0.035, 0.035, length)
		stick.transform = Transform3D(Basis.looking_at(tip - hands, Vector3.UP), mid)
		blade.position = tip
		blade.rotation = Vector3(0.0, 0.0, 0.0)


class PuckStandIn extends Node3D:
	func _init() -> void:
		var m := CylinderMesh.new()
		m.top_radius = Rink.PUCK_R * 1.6
		m.bottom_radius = Rink.PUCK_R * 1.6
		m.height = Rink.PUCK_H * 1.4
		add_child(StandIn.mesh_node(m, StandIn.mat(Color(0.03, 0.03, 0.03), 0.4)))

	func sync(p: Puck, _dt: float) -> void:
		position = p.pos
		rotation.y += p.spin * _dt
