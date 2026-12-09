"""
sky_citadel.py — ปั้น "ปราสาทประภาคารลอยฟ้า" (ดีไซน์ออริจินัลของเกม) แบบ low-poly สไตล์แฟนตาซี
  ฐานหินกรวยกลับหัว (หลายชั้นหิน) · ลานหญ้า 3 ขั้นซ้อนขึ้นไป · กำแพงหินขาว + หอคอยหลังคาฟ้า · ต้นไม้
  ประภาคารหินขาวกลางยอด (ห้องโคมว่างไว้ใส่คริสตัลเรืองแสง/ลำแสงหมุนในเกม) · หินลอยรอบเกาะ
  สีทั้งหมดจากภาพพาเลตต์ภาพเดียว (UV ชี้ช่องสี) -> Import 3D เข้า Roblox ได้ SurfaceAppearance ภาพเดียว
รัน: blender -b --factory-startup --python blender/sky_citadel.py -- <out.glb> <preview.png> [seed]
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Vector, noise

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[0] if args else "//sky_citadel.glb"
PREVIEW = args[1] if len(args) > 1 else None
SEED = int(args[2]) if len(args) > 2 else 7
rng = random.Random(SEED)

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---------------------------------------------------------------- พาเลตต์สี (ช่องละ 1 สี)
PAL = {
    "rock0": (0.36, 0.31, 0.27), "rock1": (0.45, 0.39, 0.33), "rock2": (0.54, 0.48, 0.41), "rock3": (0.29, 0.25, 0.23),
    "rockDark": (0.21, 0.18, 0.17), "dirt": (0.42, 0.30, 0.20),
    "grass0": (0.36, 0.62, 0.24), "grass1": (0.44, 0.71, 0.28), "grass2": (0.30, 0.53, 0.21),
    "stone": (0.90, 0.89, 0.84), "stone2": (0.80, 0.79, 0.74), "stoneDark": (0.62, 0.61, 0.58),
    "roof": (0.20, 0.45, 0.78), "roof2": (0.16, 0.36, 0.66), "gold": (0.95, 0.74, 0.28),
    "band": (0.15, 0.55, 0.62), "glass": (0.55, 0.88, 0.95), "metal": (0.25, 0.27, 0.30),
    "trunk": (0.38, 0.25, 0.15), "leaf0": (0.25, 0.52, 0.22), "leaf1": (0.33, 0.62, 0.26), "leaf2": (0.47, 0.70, 0.30),
    "moss": (0.33, 0.48, 0.22), "wood": (0.55, 0.38, 0.22), "crystal": (0.45, 0.95, 1.0), "crystal2": (0.25, 0.75, 0.95),
    "water": (0.50, 0.80, 0.97), "foam": (0.92, 0.97, 1.0),
}
NAMES = list(PAL)
GRID = 8  # ช่อง 8x8
CELL = 16
IMG_N = GRID * CELL
img = bpy.data.images.new("CitadelPalette", IMG_N, IMG_N)
px = [0.0] * (IMG_N * IMG_N * 4)
UVC = {}
for i, n in enumerate(NAMES):
    cx, cy = i % GRID, i // GRID
    r, g, b = PAL[n]
    for y in range(cy * CELL, cy * CELL + CELL):
        for x in range(cx * CELL, cx * CELL + CELL):
            k = (y * IMG_N + x) * 4
            px[k:k + 4] = [r, g, b, 1.0]
    UVC[n] = ((cx + 0.5) / GRID, (cy + 0.5) / GRID)
img.pixels = px
img.pack()

mat = bpy.data.materials.new("Citadel")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes.get("Principled BSDF")
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img
tex.interpolation = "Closest"
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.85


# ---------------------------------------------------------------- ตัวช่วยสร้างเมช
class Builder:
    """สะสมรูปทรงลง bmesh เดียว แล้วกำหนดช่องสีต่อหน้า"""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def paint(self, faces, color):
        u, v = UVC[color]
        for f in faces:
            for lp in f.loops:
                lp[self.uv].uv = (u, v)

    def add_faces(self, verts_list, color):
        vs = [self.bm.verts.new(p) for p in verts_list]
        return vs

    def finish(self, smooth=False):
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me)
        self.bm.free()
        for p in me.polygons:
            p.use_smooth = smooth
        me.materials.append(mat)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def ring_verts(bm, center, radius, z, n, jitter=0.0, rot=0.0, seed=0.0, rfunc=None):
    out = []
    for i in range(n):
        a = rot + i / n * math.tau
        r = radius
        if rfunc:
            r = rfunc(a, r)
        if jitter:
            r *= 1 + (noise.noise(Vector((math.cos(a) * 2.3 + seed, math.sin(a) * 2.3, z * 0.7))) * jitter)
        out.append(bm.verts.new((center[0] + math.cos(a) * r, center[1] + math.sin(a) * r, z)))
    return out


def bridge(B, r1, r2, color_fn):
    n = len(r1)
    faces = []
    for i in range(n):
        j = (i + 1) % n
        f = B.bm.faces.new((r1[i], r1[j], r2[j], r2[i]))
        faces.append(f)
        B.paint([f], color_fn(i, f))
    return faces


def cap(B, ring, color, center_z=None, up=True):
    c = Vector((0, 0, 0))
    for v in ring:
        c += v.co
    c /= len(ring)
    if center_z is not None:
        c.z = center_z
    cv = B.bm.verts.new(c)
    n = len(ring)
    faces = []
    for i in range(n):
        j = (i + 1) % n
        f = B.bm.faces.new((ring[i], ring[j], cv) if up else (ring[j], ring[i], cv))
        faces.append(f)
    B.paint(faces, color)
    return faces


def cylinder(B, center, r_bot, r_top, z0, z1, n, color_side, color_top=None, color_bot=None, jitter=0.0, rot=0.0, rings=1, bot_tip=False):
    rs = []
    for k in range(rings + 1):
        t = k / rings
        z = z0 + (z1 - z0) * t
        r = r_bot + (r_top - r_bot) * t
        rs.append(ring_verts(B.bm, center, r, z, n, jitter, rot, seed=center[0] * 3.1 + k))
    for k in range(rings):
        bridge(B, rs[k], rs[k + 1], lambda i, f: color_side if isinstance(color_side, str) else color_side(i, k))
    if color_top:
        cap(B, rs[-1], color_top, up=True)
    if color_bot:
        if bot_tip:
            cap(B, rs[0], color_bot, center_z=z0 - (r_bot * 1.2), up=False)
        else:
            cap(B, rs[0], color_bot, up=False)
    return rs


def box(B, cf_center, size, yaw, color, color_top=None):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    ca, sa = math.cos(yaw), math.sin(yaw)
    pts = []
    for dz in (-hz, hz):
        for dx, dy in ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)):
            pts.append(B.bm.verts.new((cf_center[0] + dx * ca - dy * sa, cf_center[1] + dx * sa + dy * ca, cf_center[2] + dz)))
    b, t = pts[:4], pts[4:]
    faces = [B.bm.faces.new((b[3], b[2], b[1], b[0])), B.bm.faces.new((t[0], t[1], t[2], t[3]))]
    for i in range(4):
        j = (i + 1) % 4
        faces.append(B.bm.faces.new((b[i], b[j], t[j], t[i])))
    B.paint(faces, color)
    if color_top:
        B.paint([faces[1]], color_top)
    return faces


# ---------------------------------------------------------------- 1) ฐานหินกรวยกลับหัว + ขั้นหิน
TOP_R = 30.0
DEPTH = 46.0


def rock_shade(i, k):
    v = noise.noise(Vector((i * 0.37, k * 0.9, 3.3)))
    if k % 3 == 1:
        return "rock3"
    return "rock1" if v > 0.15 else ("rock2" if v > -0.2 else "rock0")


rock = Builder("IslandRock")
N = 72
RINGS = 18
prev = None
for k in range(RINGS + 1):
    t = k / RINGS
    z = -t * DEPTH
    # โปรไฟล์: ขอบบนกว้าง ค่อยๆ เรียวเป็นปลายแหลม + ชั้นหินเป็นขั้นๆ (สลับรัศมีหดเป็นช่วง)
    base_r = TOP_R * (1 - t) ** 0.85 + 0.6
    step = 0.93 if (k % 3 == 2) else 1.0
    r_k = base_r * step

    def rf(a, r, k=k, t=t):
        n1 = noise.noise(Vector((math.cos(a) * 1.6, math.sin(a) * 1.6, t * 3.0 + 1.7)))
        n2 = noise.noise(Vector((math.cos(a) * 4.5, math.sin(a) * 4.5, t * 7.0 + 9.1)))
        return r * (1 + 0.16 * n1 + 0.08 * n2)

    ring = ring_verts(rock.bm, (0, 0), r_k, z + noise.noise(Vector((k * 0.7, 2.0, 0))) * 0.8, N, rot=k * 0.05, rfunc=rf)
    if prev:
        for i in range(N):
            j = (i + 1) % N
            f = rock.bm.faces.new((ring[i], ring[j], prev[j], prev[i]))
            rock.paint([f], rock_shade(i, k))
    else:
        top_ring = ring
    prev = ring
cap(rock, prev, "rockDark", center_z=-DEPTH - 6, up=False)
# ขอบบน: ดินใต้หญ้า
cap(rock, top_ring, "dirt", center_z=0.2, up=True)
# หินห้อยใต้เกาะ (stalactite) + รากห้อย
for _ in range(14):
    a = rng.uniform(0, math.tau)
    rr = rng.uniform(4, 17)
    z_top = -DEPTH * (rr / TOP_R) ** 1.2 * 0.6 - rng.uniform(4, 12)
    cylinder(rock, (math.cos(a) * rr, math.sin(a) * rr), rng.uniform(1.6, 3.4), rng.uniform(0.2, 0.6), z_top - rng.uniform(5, 11), z_top + 3, 7,
             "rock0", None, None, jitter=0.18)
rock_ob = rock.finish()

# ---------------------------------------------------------------- 2) ลานหญ้า 3 ขั้น (ขั้นล่างกว้าง ซ้อนขึ้นไป) + หน้าผาหินแต่ละขั้น
grass = Builder("Grass")
TIERS = [  # (รัศมี, ความสูงผิว)
    (TOP_R * 1.02, 0.6),
    (17.5, 7.5),
    (9.5, 14.0),
]


def grass_rf(a, r):
    return r * (1 + 0.06 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, r))))


for ti, (R, zt) in enumerate(TIERS):
    n = 64
    top = ring_verts(grass.bm, (0, 0), R, zt, n, rfunc=grass_rf)
    lip = ring_verts(grass.bm, (0, 0), R * 1.015, zt - 0.7, n, rfunc=grass_rf)
    # ขอบหญ้าย้อยเป็นจักๆ
    drip = []
    for i in range(n):
        a = i / n * math.tau
        d = 1.2 + 1.4 * max(0.0, noise.noise(Vector((math.cos(a) * 5, math.sin(a) * 5, ti))))
        drip.append(grass.bm.verts.new((math.cos(a) * R * 0.995, math.sin(a) * R * 0.995, zt - 0.7 - d)))
    bridge(grass, top, lip, lambda i, f: "grass2")
    bridge(grass, lip, drip, lambda i, f: "moss")
    cap(grass, top, "grass1", up=True)
    # จุดหญ้าโทนอ่อน/เข้มบนลาน (ทำเป็นวงแบนนูนนิดหน่อย)
    for _ in range(10 if ti == 0 else 5):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0, R * 0.8)
        cylinder(grass, (math.cos(a) * rr, math.sin(a) * rr), rng.uniform(1.5, 3.5), rng.uniform(1.2, 3.0), zt, zt + 0.08, 10,
                 "grass0", rng.choice(["grass0", "grass2"]))
grass_ob = grass.finish()

cliffs = Builder("Cliffs")
for ti in (1, 2):
    R, zt = TIERS[ti]
    zb = TIERS[ti - 1][1]
    cylinder(cliffs, (0, 0), R * 1.04, R * 0.98, zb - 0.2, zt - 0.6, 40, lambda i, k: rock_shade(i, k + ti), None, None, jitter=0.07, rings=3)
# บันไดหินขึ้นแต่ละขั้น (ด้านหน้า +Y)
for ti in (1, 2):
    R, zt = TIERS[ti]
    zb = TIERS[ti - 1][1]
    steps = 9
    for s in range(steps):
        h = (zt - zb) / steps
        y = -(R + 6.5) + s * (6.5 / steps) * 1.0
        box(cliffs, (0, y + 0.2, zb + h * (s + 0.5) - 0.1), (5.0, 1.1, h * (s + 1) + 0.2 - h * s * 0.98), 0, "stone2", "stone")
cliffs_ob = cliffs.finish()

# ---------------------------------------------------------------- 3) กำแพงหินขาว + หอคอยหลังคาฟ้า (รอบขั้นล่าง/ขั้นกลาง)
walls = Builder("Walls")


def wall_ring(R, z, height, thick, gaps, towers, tower_r, tower_h):
    n = 48
    for i in range(n):
        a0, a1 = i / n * math.tau, (i + 1) / n * math.tau
        am = (a0 + a1) / 2
        if any(abs(((am - g + math.pi) % math.tau) - math.pi) < 0.16 for g in gaps):
            continue
        seg = 2 * R * math.sin(math.pi / n) + 0.1
        cx, cy = math.cos(am) * R, math.sin(am) * R
        box(walls, (cx, cy, z + height / 2), (thick, seg, height), am, "stone2", "stone")
        # ใบเสมา
        if i % 2 == 0:
            box(walls, (cx, cy, z + height + 0.55), (thick, seg * 0.45, 1.1), am, "stone", "stone")
    for t in range(towers):
        a = t / towers * math.tau + math.pi / towers
        cx, cy = math.cos(a) * R, math.sin(a) * R
        cylinder(walls, (cx, cy), tower_r, tower_r * 0.92, z - 1.5, z + tower_h, 10, "stone", None, None)
        cylinder(walls, (cx, cy), tower_r * 1.18, tower_r * 1.18, z + tower_h, z + tower_h + 0.8, 10, "stone2", "stone2", "stoneDark")
        # หน้าต่าง (แถบมืด)
        cylinder(walls, (cx, cy), tower_r * 1.01, tower_r * 1.01, z + tower_h * 0.62, z + tower_h * 0.72, 10, "stoneDark")
        # หลังคากรวยสีฟ้า + ยอดทอง
        rs = cylinder(walls, (cx, cy), tower_r * 1.35, 0.15, z + tower_h + 0.8, z + tower_h + tower_r * 2.6, 10,
                      lambda i, k: "roof" if i % 2 else "roof2", None, "roof2")
        cylinder(walls, (cx, cy), 0.12, 0.05, z + tower_h + tower_r * 2.6, z + tower_h + tower_r * 2.6 + 1.6, 5, "gold", "gold")


wall_ring(TOP_R * 0.9, TIERS[0][1], 2.6, 1.0, [-math.pi / 2], 6, 2.0, 8.0)
wall_ring(TIERS[1][0] * 0.86, TIERS[1][1], 2.2, 0.9, [-math.pi / 2], 4, 1.6, 6.0)
# บ้านหินหลังคาฟ้าเล็กๆ บนขั้นล่าง
for _ in range(5):
    a = rng.uniform(0, math.tau)
    if abs(((a + math.pi / 2 + math.pi) % math.tau) - math.pi) < 0.6:
        continue
    rr = rng.uniform(19.5, 24)
    cx, cy = math.cos(a) * rr, math.sin(a) * rr
    w, d, h = rng.uniform(3.5, 5), rng.uniform(3, 4), rng.uniform(2.6, 3.6)
    z = TIERS[0][1]
    box(walls, (cx, cy, z + h / 2), (w, d, h), a, "stone2", "stone")
    # หลังคาจั่ว (ปริซึม)
    ca, sa = math.cos(a), math.sin(a)

    def P(dx, dy, dz):
        return walls.bm.verts.new((cx + dx * ca - dy * sa, cy + dx * sa + dy * ca, z + h + dz))
    a1, a2, a3, a4 = P(-w / 2 - 0.4, -d / 2 - 0.4, 0), P(w / 2 + 0.4, -d / 2 - 0.4, 0), P(w / 2 + 0.4, d / 2 + 0.4, 0), P(-w / 2 - 0.4, d / 2 + 0.4, 0)
    r1, r2 = P(-w / 2 - 0.4, 0, 2.0), P(w / 2 + 0.4, 0, 2.0)
    fs = [walls.bm.faces.new((a1, a2, r2, r1)), walls.bm.faces.new((a3, a4, r1, r2)), walls.bm.faces.new((a4, a1, r1)), walls.bm.faces.new((a2, a3, r2))]
    walls.paint(fs, "roof")
walls_ob = walls.finish()

# ---------------------------------------------------------------- 4) ประภาคาร (กลางขั้นบนสุด)
lh = Builder("Lighthouse")
Z0 = TIERS[2][1]
H = 22.0
# ฐานแปดเหลี่ยม
cylinder(lh, (0, 0), 4.6, 4.3, Z0 - 0.5, Z0 + 1.6, 8, "stone2", "stone", rot=math.pi / 8)
# ตัวหอเรียวขึ้น + แถบสีเขียวน้ำทะเล
segs = [(0.0, 0.22, "stone"), (0.22, 0.27, "band"), (0.27, 0.55, "stone"), (0.55, 0.60, "band"), (0.60, 0.86, "stone")]
for t0, t1, colr in segs:
    r0 = 3.2 - 1.1 * t0
    r1 = 3.2 - 1.1 * t1
    cylinder(lh, (0, 0), r0, r1, Z0 + 1.6 + H * t0, Z0 + 1.6 + H * t1, 16, colr)
# หน้าต่างเล็กไล่ขึ้น
for k in range(4):
    a = k * 1.9
    z = Z0 + 4 + k * 4.2
    rr = 3.2 - 1.1 * ((z - Z0 - 1.6) / H) + 0.05
    box(lh, (math.cos(a) * rr, math.sin(a) * rr, z), (0.3, 0.8, 1.4), a, "stoneDark")
ZT = Z0 + 1.6 + H * 0.86
RT = 3.2 - 1.1 * 0.86
# ระเบียงรอบหอ + ราวกันตก
cylinder(lh, (0, 0), RT + 1.4, RT + 1.6, ZT, ZT + 0.6, 16, "stone2", "stone", "stoneDark")
for k in range(16):
    a = k / 16 * math.tau
    box(lh, (math.cos(a) * (RT + 1.35), math.sin(a) * (RT + 1.35), ZT + 1.2), (0.18, 0.18, 1.2), a, "metal")
cylinder(lh, (0, 0), RT + 1.38, RT + 1.38, ZT + 1.75, ZT + 1.9, 16, "metal")
# ห้องโคม (โปร่ง: เสาโลหะ 8 ต้น ว่างข้างในไว้ใส่คริสตัลในเกม) + หลังคาโดมทอง + ยอดแหลม
LZ0, LZ1 = ZT + 0.6, ZT + 4.4
for k in range(8):
    a = k / 8 * math.tau
    box(lh, (math.cos(a) * (RT - 0.3), math.sin(a) * (RT - 0.3), (LZ0 + LZ1) / 2), (0.25, 0.25, LZ1 - LZ0), a, "metal")
cylinder(lh, (0, 0), RT - 0.1, RT - 0.1, LZ1, LZ1 + 0.4, 16, "metal", None, "metal")
dome = []
for k in range(6):
    t0, t1 = k / 6, (k + 1) / 6
    r0 = (RT + 0.3) * math.cos(t0 * math.pi / 2)
    r1 = (RT + 0.3) * math.cos(t1 * math.pi / 2) + 0.05
    cylinder(lh, (0, 0), r0, r1, LZ1 + 0.4 + (RT + 0.3) * 0.8 * math.sin(t0 * math.pi / 2), LZ1 + 0.4 + (RT + 0.3) * 0.8 * math.sin(t1 * math.pi / 2), 16,
             "gold" if k % 2 == 0 else "roof", None)
TOPZ = LZ1 + 0.4 + (RT + 0.3) * 0.8
cylinder(lh, (0, 0), 0.25, 0.04, TOPZ, TOPZ + 3.5, 6, "gold", "gold")
# พื้นห้องโคม (ฐานวางคริสตัล)
cylinder(lh, (0, 0), 1.0, 0.8, LZ0, LZ0 + 0.6, 8, "metal", "gold")
lh_ob = lh.finish()
LAMP = (0.0, 0.0, (LZ0 + LZ1) / 2 + 0.3)  # จุดกลางห้องโคม (ในเกม: ใส่คริสตัลนีออน + ลำแสงหมุน)

# ---------------------------------------------------------------- 5) ต้นไม้ (สนกลม low-poly) บนลานขั้น 1-2
trees = Builder("Trees")


def tree(x, y, z, s):
    cylinder(trees, (x, y), 0.35 * s, 0.25 * s, z - 0.3, z + 1.6 * s, 6, "trunk")
    col = rng.choice(["leaf0", "leaf1", "leaf2"])
    for k, (r, h) in enumerate(((1.9, 1.2), (1.5, 2.4), (1.0, 3.4))):
        cylinder(trees, (x, y), r * s, 0.15 * s, z + h * s, z + (h + 1.8) * s, 7, col, None, col, rot=k * 0.4)


placed = 0
while placed < 26:
    ti = 0 if placed < 18 else 1
    R, zt = TIERS[ti]
    inner = (TIERS[1][0] + 2.5) if ti == 0 else (TIERS[2][0] + 2)
    outer = R * 0.84 if ti == 0 else R * 0.8
    a = rng.uniform(0, math.tau)
    if abs(((a + math.pi / 2 + math.pi) % math.tau) - math.pi) < 0.35:
        continue  # เว้นทางเดินด้านหน้า
    rr = rng.uniform(inner, outer)
    tree(math.cos(a) * rr, math.sin(a) * rr, zt, rng.uniform(0.9, 1.5))
    placed += 1
trees_ob = trees.finish()

# ---------------------------------------------------------------- 6) หินลอยรอบเกาะ (ก้อนเล็กมีหญ้าบนหัว)
floats = Builder("FloatRocks")
for _ in range(9):
    a = rng.uniform(0, math.tau)
    rr = rng.uniform(TOP_R + 6, TOP_R + 16)
    z = rng.uniform(-14, 4)
    s = rng.uniform(1.8, 4.2)
    cx, cy = math.cos(a) * rr, math.sin(a) * rr
    cylinder(floats, (cx, cy), s * 0.25, s, z - s * 1.6, z, 9, lambda i, k: rock_shade(i, k), None, "rock0", jitter=0.2, rings=2)
    cylinder(floats, (cx, cy), s * 1.02, s * 0.96, z, z + 0.35, 9, "grass2", "grass1", None, jitter=0.12)
floats_ob = floats.finish()


# ---------------------------------------------------------------- 7) น้ำตก (ไหลจากขอบลานล่างลงไปตามหน้าผา) + คริสตัลงอกจากหิน
water = Builder("Waterfalls")
for k, a in enumerate((0.55, 2.35, 3.9, 5.2)):
    R0 = TOP_R * 1.0
    w = 2.6 + (k % 2) * 1.2
    fall = 30 + k * 4
    n = 10
    prev_l = prev_r = prev_lb = prev_rb = None
    for i in range(n + 1):
        t = i / n
        # ไหลพ้นขอบออกไปเป็นโค้ง แล้วดิ่งลง (กว้างขึ้นนิดตอนล่าง)
        out = R0 + 0.6 + 4.5 * math.sqrt(t)
        z = 0.4 - fall * t ** 1.4
        ww = w * (1 + 0.6 * t)
        ca, sa = math.cos(a), math.sin(a)
        cx, cy = ca * out, sa * out
        l = water.bm.verts.new((cx - sa * ww / 2, cy + ca * ww / 2, z))
        r = water.bm.verts.new((cx + sa * ww / 2, cy - ca * ww / 2, z))
        # ด้านหลัง (จุดแยก เลื่อนเข้าหาเกาะนิด) -> มองจากฝั่งไหนก็เห็นสายน้ำ
        lb = water.bm.verts.new((cx - sa * ww / 2 - ca * 0.15, cy + ca * ww / 2 - sa * 0.15, z))
        rb = water.bm.verts.new((cx + sa * ww / 2 - ca * 0.15, cy - ca * ww / 2 - sa * 0.15, z))
        if prev_l:
            f = water.bm.faces.new((prev_l, prev_r, r, l))
            water.paint([f], "foam" if i in (1, n) else "water")
            f2 = water.bm.faces.new((lb, rb, prev_rb, prev_lb))
            water.paint([f2], "water")
        prev_l, prev_r, prev_lb, prev_rb = l, r, lb, rb
    # ลำน้ำบนลานไหลมาที่ขอบ
    box(water, (math.cos(a) * (R0 - 3), math.sin(a) * (R0 - 3), 0.66), (7, w, 0.12), a, "water", "water")
water_ob = water.finish()

crys = Builder("Crystals")


def crystal(x, y, z, h, r, tilt_a, tilt):
    tip = Vector((x + math.cos(tilt_a) * tilt * h, y + math.sin(tilt_a) * tilt * h, z + h))
    bot = Vector((x - math.cos(tilt_a) * tilt * h * 0.3, y - math.sin(tilt_a) * tilt * h * 0.3, z - h * 0.25))
    ring = []
    for i in range(6):
        aa = i / 6 * math.tau
        ring.append(crys.bm.verts.new((x + math.cos(aa) * r, y + math.sin(aa) * r, z + h * 0.15)))
    tv, bv = crys.bm.verts.new(tip), crys.bm.verts.new(bot)
    for i in range(6):
        j = (i + 1) % 6
        f1 = crys.bm.faces.new((ring[i], ring[j], tv))
        f2 = crys.bm.faces.new((ring[j], ring[i], bv))
        crys.paint([f1], "crystal" if i % 2 else "crystal2")
        crys.paint([f2], "crystal2")


for _ in range(12):  # กระจุกคริสตัลงอกออกจากผนังหินใต้เกาะ
    a = rng.uniform(0, math.tau)
    t = rng.uniform(0.15, 0.6)
    rr = TOP_R * (1 - t) ** 0.85 * 0.95
    z = -t * DEPTH
    for _ in range(3):
        crystal(math.cos(a) * rr, math.sin(a) * rr, z + rng.uniform(-1, 1), rng.uniform(2.5, 5.5), rng.uniform(0.5, 1.0), a + rng.uniform(-0.6, 0.6), rng.uniform(0.3, 0.7))
for _ in range(8):  # คริสตัลบนลานบนสุดรอบประภาคาร
    a = rng.uniform(0, math.tau)
    rr = rng.uniform(5.5, 8)
    crystal(math.cos(a) * rr, math.sin(a) * rr, TIERS[2][1], rng.uniform(1.6, 3.2), rng.uniform(0.35, 0.6), a, rng.uniform(0.1, 0.3))
crys_ob = crys.finish()

# ---------------------------------------------------------------- ลดหน้า (ถ้าเกิน) + ส่งออก
objs = [rock_ob, grass_ob, cliffs_ob, walls_ob, lh_ob, trees_ob, floats_ob, water_ob, crys_ob]
total = 0
for ob in objs:
    ob.data.calc_loop_triangles()
    n = len(ob.data.loop_triangles)
    total += n
    print("TRIS", ob.name, n)
print("TRIS total", total, "lamp", LAMP)

if PREVIEW:
    sc = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else ("BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else engines[0])
    sc.render.resolution_x, sc.render.resolution_y = 1280, 960
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.55, 0.75, 0.95, 1)
    bg.inputs[1].default_value = 0.9
    sc.world = world
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 4.0
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
    sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("Cam")
    cam.lens = 40
    co = bpy.data.objects.new("Cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    target = Vector((0, 0, 2))
    for i, (pos, name) in enumerate([((95, -125, 42), "a"), ((-70, -120, -40), "b"), ((0, -150, 10), "c")]):
        co.location = Vector(pos)
        co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = PREVIEW.replace(".png", f"_{name}.png")
        bpy.ops.render.render(write_still=True)
        print("RENDERED", sc.render.filepath)

bpy.ops.object.select_all(action="DESELECT")
for ob in objs:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_image_format="AUTO")
print("EXPORTED", OUT)
