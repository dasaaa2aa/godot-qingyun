#!/usr/bin/env python3
"""参数化树生成器(Blender无头): 配方 -> 预生成变体GLB。
方法(宅男下凡《用代码种一片森林》): 树干圆柱弯曲+树皮纹, 树枝逐级分叉,
枝梢叶簇面片(alpha贴图), 换配方换树种, 换种子换形态。
运行: blender -b -P tools/gen_trees.py
"""
import bpy, math, os, random
from mathutils import Vector, Quaternion

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets", "models", "trees", "tex")
OUT = os.path.join(ROOT, "assets", "models", "trees")

# ---------------- 配方 ----------------
# trunk_len/radius/bend, branch_levels, spread(分叉角), up_bias(向上性),
# leaf_size/flat(叶簇压扁), droop(枝梢下垂)
RECIPES = {
    "pine":  dict(bark="bark_dark.png", leaf="leaf_pine.png", trunk_len=3.4, radius=0.30,
                  bend=0.10, levels=3, children=(3, 4), spread=1.05, up_bias=0.55,
                  len_ratio=0.62, leaf_size=1.9, leaf_flat=0.42, cards=3, whorl=True),
    "peach": dict(bark="bark_dark.png", leaf="leaf_peach.png", trunk_len=1.7, radius=0.34,
                  bend=0.30, levels=3, children=(3, 4), spread=0.85, up_bias=0.30,
                  len_ratio=0.66, leaf_size=1.65, leaf_flat=0.75, cards=3),
    "maple": dict(bark="bark.png", leaf="leaf_maple.png", trunk_len=2.4, radius=0.28,
                  bend=0.18, levels=3, children=(3, 4), spread=0.80, up_bias=0.38,
                  len_ratio=0.64, leaf_size=1.8, leaf_flat=0.72, cards=3),
    "ling":  dict(bark="bark_pale.png", leaf="leaf_ling.png", trunk_len=2.2, radius=0.30,
                  bend=0.38, levels=3, children=(3, 3), spread=0.90, up_bias=0.42,
                  len_ratio=0.62, leaf_size=1.6, leaf_flat=0.70, cards=3, glow=True),
    "bamboo": dict(bark="bark_pale.png", leaf="leaf_bamboo.png", trunk_len=7.6, radius=0.09,
                   bend=0.06, levels=0, children=(0, 0), spread=0.0, up_bias=1.0,
                   len_ratio=0.5, leaf_size=1.12, leaf_flat=0.85, cards=2, culms=5),
}
VARIANTS = {"pine": 3, "peach": 3, "maple": 3, "ling": 2, "bamboo": 3}

# ---------------- 材质 ----------------
def make_mat(name, tex=None, color=(1, 1, 1, 1), alpha_clip=False, emission=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.95
    bsdf.inputs["Base Color"].default_value = color
    if tex:
        node = m.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(os.path.join(TEX, tex))
        m.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_clip:
            m.node_tree.links.new(node.outputs["Alpha"], bsdf.inputs["Alpha"])
    if emission:
        bsdf.inputs["Emission Color"].default_value = emission + (1,)
        bsdf.inputs["Emission Strength"].default_value = 2.2
    if alpha_clip:
        # glTF alphaMode=MASK
        try:
            m.blend_method = 'CLIP'
            m.alpha_threshold = 0.45
        except Exception:
            pass
        try:
            m.surface_render_method = 'DITHERED'
        except Exception:
            pass
    m.use_backface_culling = False
    return m

# ---------------- 网格构建 ----------------
class Builder:
    def __init__(self):
        self.verts, self.faces, self.uvs, self.mats = [], [], [], []  # mats: 每面材质序号
    def add_face(self, pts, uvs, mat):
        base = len(self.verts)
        self.verts.extend(pts)
        self.uvs.extend(uvs)
        self.faces.append(tuple(base + i for i in range(len(pts))))
        self.mats.append(mat)
    def tube(self, points, radii, mat, sides=7, v_repeat=1.0):
        rings = []
        for i, p in enumerate(points):
            if i == 0:
                tan = (points[1] - points[0]).normalized()
            elif i == len(points) - 1:
                tan = (points[-1] - points[-2]).normalized()
            else:
                tan = (points[i + 1] - points[i - 1]).normalized()
            ref = Vector((0, 0, 1)) if abs(tan.z) < 0.9 else Vector((1, 0, 0))
            n1 = tan.cross(ref).normalized()
            n2 = tan.cross(n1).normalized()
            ring = []
            for s in range(sides + 1):
                a = s / sides * math.tau
                ring.append(p + (n1 * math.cos(a) + n2 * math.sin(a)) * radii[i])
            rings.append(ring)
        v_acc = 0.0
        for i in range(len(points) - 1):
            seg = (points[i + 1] - points[i]).length
            for s in range(sides):
                quad = [rings[i][s], rings[i][s + 1], rings[i + 1][s + 1], rings[i + 1][s]]
                u0, u1 = s / sides * 2, (s + 1) / sides * 2
                self.add_face(quad, [(u0, v_acc), (u1, v_acc),
                                     (u1, v_acc + seg * v_repeat), (u0, v_acc + seg * v_repeat)], mat)
            v_acc += seg * v_repeat
    def leaf_cluster(self, center, size, flat, cards, mat, rng, tilt=0.35):
        yaw0 = rng.uniform(0, math.pi)
        for c in range(cards):
            yaw = yaw0 + c * math.pi / cards
            right = Vector((math.cos(yaw), math.sin(yaw), 0))
            up = Vector((rng.uniform(-tilt, tilt), rng.uniform(-tilt, tilt), 1)).normalized()
            w, h = size / 2, size * flat / 2
            pts = [center - right * w - up * h, center + right * w - up * h,
                   center + right * w + up * h, center - right * w + up * h]
            self.add_face(pts, [(0, 0), (1, 0), (1, 1), (0, 1)], mat)
    def orb(self, center, r, mat):
        top, bot = center + Vector((0, 0, r)), center - Vector((0, 0, r))
        ring = [center + Vector((math.cos(a) * r, math.sin(a) * r, 0))
                for a in [i * math.pi / 2 for i in range(4)]]
        for i in range(4):
            self.add_face([top, ring[i], ring[(i + 1) % 4]], [(0.5, 1), (0, 0), (1, 0)], mat)
            self.add_face([bot, ring[(i + 1) % 4], ring[i]], [(0.5, 0), (1, 1), (0, 1)], mat)

def rot_dir(d, angle, rng):
    axis = d.cross(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))))
    if axis.length < 1e-4:
        axis = Vector((1, 0, 0))
    return (Quaternion(axis.normalized(), angle) @ d).normalized()

class TreeGen:
    def __init__(self, recipe, seed):
        self.r = recipe
        self.rng = random.Random(seed)
        self.b = Builder()
        self.tips = []
    def grow(self, pos, direction, length, radius, depth):
        r, rng = self.r, self.rng
        segs = 3
        points, radii = [pos.copy()], [radius * (1.5 if depth == 0 else 1.0)]
        p, d = pos.copy(), direction.copy()
        for i in range(segs):
            d = rot_dir(d, rng.uniform(0, r["bend"]) * (1.6 if depth == 0 else 1.0), rng)
            d = (d + Vector((0, 0, r["up_bias"] * 0.22))).normalized()  # 向光性
            p = p + d * (length / segs)
            points.append(p.copy())
            radii.append(radius * (1.0 - 0.55 * (i + 1) / segs))
        self.b.tube(points, radii, 0, sides=7 if depth < 2 else 5, v_repeat=0.55)
        end_dir = d
        if depth >= r["levels"]:
            self.tips.append((p, radius))
            return
        n = rng.randint(*r["children"])
        for i in range(n):
            t = rng.uniform(0.45, 1.0) if i > 0 else 1.0
            # 沿枝取分叉点
            fi = t * segs
            i0 = min(int(fi), segs - 1)
            bp = points[i0].lerp(points[i0 + 1], fi - i0)
            ang = r["spread"] * rng.uniform(0.55, 1.15) * (0.35 if i == 0 else 1.0)
            nd = rot_dir(end_dir, ang, rng)
            if r.get("whorl"):  # 松: 枝先平伸再上翘
                nd.z = abs(nd.z) * 0.35 + 0.12
                nd = nd.normalized()
            self.grow(bp, nd, length * r["len_ratio"] * rng.uniform(0.8, 1.15),
                      radius * 0.60, depth + 1)
        if depth >= 1:  # 中段也挂叶簇, 树冠更满
            self.tips.append((points[-1], radius * 0.7))
    def bamboo_clump(self):
        r, rng = self.r, self.rng
        for c in range(r["culms"]):
            base = Vector((rng.uniform(-0.55, 0.55), rng.uniform(-0.55, 0.55), 0))
            h = r["trunk_len"] * rng.uniform(0.78, 1.12)
            lean = Vector((rng.uniform(-0.09, 0.09), rng.uniform(-0.09, 0.09), 1)).normalized()
            nodes = 9
            points, radii = [], []
            for i in range(nodes + 1):
                t = i / nodes
                sway = math.sin(t * 2.2 + c) * 0.16 * t * t
                points.append(base + lean * (h * t) + Vector((sway, sway * 0.6, 0)))
                radii.append(r["radius"] * (1.15 - 0.55 * t) * (1.28 if i % 1 == 0 and i > 0 else 1.0))
            self.b.tube(points, radii, 2, sides=7, v_repeat=0.12)
            # 上半部枝条+竹叶
            for i in range(4, nodes + 1):
                for _ in range(2):
                    a = rng.uniform(0, math.tau)
                    bd = Vector((math.cos(a), math.sin(a), rng.uniform(-0.15, 0.45))).normalized()
                    bl = rng.uniform(0.9, 1.6)
                    bp = points[i]
                    mid = bp + bd * bl * 0.55 + Vector((0, 0, 0.12))
                    end = bp + bd * bl + Vector((0, 0, -0.28))  # 下垂
                    self.b.tube([bp, mid, end], [0.022, 0.016, 0.008], 2, sides=5)
                    self.tips.append((mid.lerp(end, 0.5), 0.02))
                    self.tips.append((end, 0.02))
    def build(self):
        r, rng = self.r, self.rng
        if r["levels"] == 0:
            self.bamboo_clump()
        else:
            self.grow(Vector((0, 0, -0.15)), Vector((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), 1)).normalized(),
                      r["trunk_len"], r["radius"], 0)
        for pos, _rad in self.tips:
            size = r["leaf_size"] * rng.uniform(0.75, 1.3)
            self.b.leaf_cluster(pos + Vector((0, 0, size * 0.12)), size, r["leaf_flat"],
                                r["cards"], 1, rng)
            if r.get("glow") and rng.random() < 0.30:
                self.b.orb(pos + Vector((rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), -0.35)),
                           rng.uniform(0.05, 0.09), 3)
        return self.b

def export_tree(species, variant, seed):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    recipe = RECIPES[species]
    gen = TreeGen(recipe, seed)
    b = gen.build()
    mesh = bpy.data.meshes.new(species)
    mesh.from_pydata([tuple(v) for v in b.verts], [], b.faces)
    mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        uv.data[loop.index].uv = b.uvs[loop.vertex_index]
    mats = [make_mat("bark", recipe["bark"]),
            make_mat("leaf", recipe["leaf"], alpha_clip=True),
            make_mat("culm", None, color=(0.035, 0.17, 0.055, 1)),
            make_mat("glow", None, color=(1.0, 0.85, 0.5, 1), emission=(1.0, 0.78, 0.42))]
    for m in mats:
        mesh.materials.append(m)
    for poly, mi in zip(mesh.polygons, b.mats):
        poly.material_index = mi
        poly.use_smooth = (mi != 1)
    obj = bpy.data.objects.new(f"{species}_{variant}", mesh)
    bpy.context.collection.objects.link(obj)
    path = os.path.join(OUT, f"{species}_{variant}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_apply=True)
    tris = sum(len(f) - 2 for f in b.faces)
    print(f"TREE {species}_{variant} tris={tris} tips={len(gen.tips)} size={os.path.getsize(path)}")

for species, count in VARIANTS.items():
    for v in range(count):
        export_tree(species, v, seed=hash((species, v)) & 0xFFFF)
print("ALL TREES DONE")
