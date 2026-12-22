"""A fan's poses, for background Blender (#483): the two-bone arms tools/rink/build_patron.py always had, and what a
crowd does with them (hands on the knees, clasped, in the air, on the head, banging on the glass), a scarf and a hand
banner. render_crowd.py draws the painted crowds with these, build_patron.py bakes the animated fans' clips.

The characters face -y, their left is +x, z is up. Every reach is worked out from the character's own arms and belly, so
one pose fits a goblin and an orc.
"""
import bpy, math
from mathutils import Matrix, Vector

RIGHT = Vector((-1, 0, 0))   # the character's right, forward, up in Blender
FWD = Vector((0, -1, 0))
UP = Vector((0, 0, 1))
SIDE = {"Right": RIGHT, "Left": -RIGHT}


class Rig:
    def __init__(self, rig, body=None):
        self.rig = rig
        self.body = body
        self.W = rig.matrix_world.copy()
        self.W_INV = self.W.inverted()

    def world_head(self, name):
        return self.W @ self.rig.pose.bones[name].head

    def bone_world(self, name):
        """The posed bone's matrix in world space (without the armature's 0.01 scale on its axes)."""
        loc, q, _ = (self.W @ self.rig.pose.bones[name].matrix).decompose()
        return Matrix.Translation(loc) @ q.to_matrix().to_4x4()

    def rest_world(self, name):
        loc, q, _ = (self.W @ self.rig.data.bones[name].matrix_local).decompose()
        return Matrix.Translation(loc) @ q.to_matrix().to_4x4()

    def rest_head(self, name):
        return self.W @ self.rig.data.bones[name].head_local

    def aim(self, name, d_world):
        """Turns a posed bone about its head so its length (y axis) points along d_world; children follow."""
        pb = self.rig.pose.bones[name]
        cur = pb.matrix.copy()
        head = cur.translation.copy()
        y = (cur.to_3x3() @ Vector((0, 1, 0))).normalized()
        d = (self.W_INV.to_3x3() @ d_world).normalized()
        q = y.rotation_difference(d)
        pb.matrix = Matrix.Translation(head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-head) @ cur
        bpy.context.view_layer.update()

    def rest_len(self, a, b):
        return (self.rest_head(b) - self.rest_head(a)).length

    def arm(self):
        return self.rest_len("RightArm", "RightForeArm") + self.rest_len("RightForeArm", "RightHand")

    def reach(self, side, target, pole):
        """Two-bone IK in world space: the upper arm and forearm of `side` ("Left"/"Right") put the hand's root on
        `target`, the elbow bent toward `pole`."""
        up, lo, hand = side + "Arm", side + "ForeArm", side + "Hand"
        a, b = self.rest_len(up, lo), self.rest_len(lo, hand)
        S = self.world_head(up)
        t = target - S
        d = max(min(t.length, (a + b) * 0.999), abs(a - b) * 1.01)
        u = t.normalized()
        v = (pole - u * pole.dot(u)).normalized()
        ca = (a * a + d * d - b * b) / (2.0 * a * d)
        ang = math.acos(max(-1.0, min(1.0, ca)))
        E = S + (u * math.cos(ang) + v * math.sin(ang)) * a
        self.aim(up, E - S)
        self.aim(lo, (S + u * d) - E)

    def front(self, z, wide=0.12):
        """How far forward the body comes at height z (rest pose), near its middle."""
        W = self.body.matrix_world
        ys = [-p.y for p in (W @ v.co for v in self.body.data.vertices) if abs(p.z - z) < 0.06 and abs(p.x) < wide]
        return max(ys) if ys else 0.15

    # --- what a fan does ------------------------------------------------------------------------------------------------

    def bow(self, amount):
        for b in ("neck", "Head"):
            d = self.bone_world(b).to_3x3() @ Vector((0, 1, 0))
            self.aim(b, d + FWD * amount)

    def clasp(self):
        """Standing at ease, hands together in front."""
        z = self.rest_head("Hips").z + self.arm() * 0.12
        y = self.front(z) + 0.05
        for s, d in SIDE.items():
            self.reach(s, Vector((0, -y, z)) + d * self.arm() * 0.12, d - UP * 0.4 - FWD * 0.3)
            self.aim(s + "Hand", -d + FWD * 0.3 - UP * 0.3)

    def knees(self):
        """Seated, a hand on each knee."""
        for s, d in SIDE.items():
            k = self.world_head(s + "Leg")
            self.reach(s, k + UP * 0.09 - FWD * 0.04, d - FWD * 0.4)
            self.aim(s + "Hand", FWD - UP * 0.5)

    def up(self, right, left, out=0.2):
        """Arms in the air: how much of each arm's length the hands are above the shoulders."""
        L = self.arm()
        for s, d, k in (("Right", RIGHT, right), ("Left", -RIGHT, left)):
            wide = out + math.sqrt(max(0.0, 0.8 - k * k)) * 0.6
            self.reach(s, self.world_head(s + "Arm") + (UP * k + d * wide + FWD * 0.12) * L, d - FWD * 0.2)
            self.aim(s + "Hand", UP + d * 0.1)

    def on_head(self, sides=("Right", "Left")):
        """Hands on the head: oh no."""
        self.bow(0.22)
        h = self.world_head("Head")
        top = self.world_head("head_end") if "head_end" in self.rig.pose.bones else h + UP * 0.2
        r = self.rest_len("Head", "head_end") if "head_end" in self.rig.data.bones else 0.2
        for s in sides:
            d = SIDE[s]
            self.reach(s, h.lerp(top, 0.8) + d * r * 0.62 + FWD * 0.03, d)
            self.aim(s + "Hand", -d + UP * 0.5)

    def bang(self, t, times=6):
        """Fists on the glass in front, one after the other, `times` a loop (t 0..1)."""
        L = self.arm()
        for i, (s, d) in enumerate(SIDE.items()):
            c = math.cos(math.tau * (t * times + 0.5 * i))
            k = max(c, -0.4)                       # quick in, a short stop on the glass
            far = L * (0.74 + 0.16 * k)
            self.reach(s, self.world_head(s + "Arm") + FWD * far + UP * L * (0.28 - 0.06 * k) + d * L * 0.05,
                       d - UP * 0.7)
            self.aim(s + "Hand", UP + FWD * 0.35)


def scarf(rig, body, uv_team, uv_pale):
    """A scarf round the neck and two ends down the chest, in the fan's own mesh and texture (it samples the texture at
    a patch of the team's cloth and at a pale one), so it costs no draw of its own."""
    neck = rig.rest_head("neck")
    head = rig.rest_head("Head")
    W = body.matrix_world
    near = [W @ v.co for v in body.data.vertices]
    z = neck.z * 0.6 + head.z * 0.4
    ring = [p for p in near if abs(p.z - z) < 0.04 and (Vector((p.x, p.y, z)) - Vector((neck.x, neck.y, z))).length < 0.2]
    rx = max([abs(p.x - neck.x) for p in ring] + [0.07]) * 0.85 + 0.02
    fy = max([-(p.y - neck.y) for p in ring] + [0.07]) + 0.02
    by = max([(p.y - neck.y) for p in ring] + [0.06]) + 0.02
    th = 0.045
    N, M = 14, 6
    v, f, uv = [], [], []

    def add(a, b, c, d, pale):
        i = len(v)
        v.extend((a, b, c, d))
        f.append((i, i + 1, i + 2, i + 3))
        uv.append(uv_pale if pale else uv_team)

    def P(i, j):
        a, b = math.tau * i / N, math.tau * j / M
        dy = fy if math.sin(a) > 0 else by
        r = 1.0 + math.cos(b) * th / rx
        return Vector((neck.x + math.cos(a) * rx * r, neck.y - math.sin(a) * dy * r, z + math.sin(b) * th * 1.3))

    for i in range(N):
        for j in range(M):
            add(P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1), i % 5 == 1)
    ln = rig.arm() * 0.55
    for s in (-1.0, 1.0):
        x = neck.x + s * 0.055
        for k in range(7):
            z0, z1 = z - ln * k / 7, z - ln * (k + 1) / 7
            y0 = neck.y - fy - 0.03 if k == 0 else -rig.front(z0) - 0.03
            y1 = -rig.front(z1) - 0.03
            add(Vector((x - 0.045, y0, z0)), Vector((x + 0.045, y0, z0)), Vector((x + 0.045, y1, z1)),
                Vector((x - 0.045, y1, z1)), k in (3, 5))
    me = bpy.data.meshes.new("scarf")
    me.from_pydata(v, [], f)
    lay = me.uv_layers.new(name=body.data.uv_layers[0].name)
    for p, t in zip(me.polygons, uv):
        for li in p.loop_indices:
            lay.data[li].uv = t
    me.materials.append(body.data.materials[0])
    ob = bpy.data.objects.new("scarf", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.vertex_groups.new(name="Spine02").add(list(range(len(v))), 1.0, "REPLACE")
    _join(ob, body)


def _join(ob, body):
    for x in bpy.context.selected_objects:
        x.select_set(False)
    ob.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    # the joined vertices keep their place in the world
    ob.data.transform(body.matrix_world.inverted() @ ob.matrix_world)
    ob.matrix_world = body.matrix_world
    bpy.ops.object.join()


def banner(rig, color, sway):
    """A hand banner in the right fist: a pole and a swallow-tailed pennant with a pale stripe. For the painted crowd
    only: it is a thing of its own, placed for the pose the fan is in. Returns the objects made."""
    H = rig.world_head("RightHand") + UP * 0.05
    tilt = Matrix.Rotation(sway, 4, "Y")
    out = []

    def mesh(name, v, f, mats, idx=None):
        me = bpy.data.meshes.new(name)
        me.from_pydata([H + (tilt @ Vector(p)) for p in v], [], f)
        for m in mats:
            me.materials.append(m)
        if idx:
            for p, k in zip(me.polygons, idx):
                p.material_index = k
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        out.append(ob)

    def mat(c):
        m = bpy.data.materials.new("banner")
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*c, 1.0)
        b.inputs["Roughness"].default_value = 1.0
        return m

    r = 0.018
    mesh("pole", [(-r, 0, -0.35), (r, 0, -0.35), (r, 0, 0.82), (-r, 0, 0.82)], [(0, 1, 2, 3)], [mat((0.09, 0.05, 0.025))])
    # the cloth flies to the fan's left, in from the edge of its cell
    n, w, h = 6, 0.5, 0.34
    v, f, idx = [], [], []
    for i in range(n + 1):
        x = r + w * i / n
        wave = 0.03 * math.sin(i * 1.3 + sway * 9.0)
        cut = 0.0
        for j, k in enumerate((0.0, 0.36, 0.64, 1.0)):
            v.append((x - (0.14 if i == n and j in (1, 2) else 0.0), wave, 0.8 - h * k + wave * 0.6 - cut))
    for i in range(n):
        for j in range(3):
            a = i * 4 + j
            f.append((a, a + 1, a + 5, a + 4))
            idx.append(1 if j == 1 else 0)
    mesh("cloth", v, f, [mat(color), mat((0.62, 0.56, 0.45))], idx)
    return out
