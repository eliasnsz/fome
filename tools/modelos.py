"""Modela tudo e exporta GLB. Uso: blender -b --factory-startup -P modelos.py -- <pasta de saida>
Frente dos personagens = +Y no Blender = -Z no Godot. Os materiais sao so nomes: o Godot aplica as texturas."""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix, noise
OUT = sys.argv[sys.argv.index("--") + 1]; random.seed(5); pi = math.pi

def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n): return bpy.data.materials.get(n) or bpy.data.materials.new(n)
def obj(name, bm, m, smooth=True, parent=None, loc=(0, 0, 0)):
    me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free(); me.materials.append(mat(m))
    for p in me.polygons: p.use_smooth = smooth
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); o.parent = parent; o.location = loc; return o
def apply(o, *mods):
    for typ, kw in mods:
        m = o.modifiers.new(typ, typ)
        for k, v in kw.items(): setattr(m, k, v)
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = me; return o
def boxuv(o, s=.5):
    me = o.data; uv = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for p in me.polygons:
        n = p.normal; a = max(range(3), key=lambda i: abs(n[i])); i, j = [(1, 2), (0, 2), (0, 1)][a]
        for l in p.loop_indices: c = me.vertices[me.loops[l].vertex_index].co; uv.data[l].uv = (c[i] * s, c[j] * s)
    return o
def box(name, size, loc, m, bev=.015, parent=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Translation(loc) @ Matrix.Diagonal((*size, 1)))
    if bev: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=2, affect="EDGES", profile=.6)
    return boxuv(obj(name, bm, m, False, parent))
def ring(bm, c, ax, ay, n): return [bm.verts.new(Vector(c) + Vector(ax) * math.cos(2 * pi * i / n) + Vector(ay) * math.sin(2 * pi * i / n)) for i in range(n)]
def bridge(bm, a, b):
    n = len(a)
    for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
def tube(bm, pts, radii, n=10, cap=True):
    pts = [Vector(p) for p in pts]; rings = []; up = Vector((0, 0, 1))
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); s = d.cross(up if abs(d.z) < .95 else Vector((1, 0, 0))).normalized(); u = s.cross(d)
        rings.append(ring(bm, p, s * radii[i], u * radii[i], n))
    for a, b in zip(rings, rings[1:]): bridge(bm, a, b)
    if cap: bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
def tubo(name, pts, radii, m, n=10, parent=None, loc=(0, 0, 0)):
    bm = bmesh.new(); tube(bm, pts, radii, n); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return boxuv(obj(name, bm, m, True, parent, loc), 1)
def join(name, objs):
    for o in bpy.context.view_layer.objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); objs[0].name = name; objs[0].data.name = name; return objs[0]
def export(n):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, n + ".glb"), export_format="GLB", export_yup=True, export_apply=True)
    print("OK", n, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"), "faces")

# ---------------------------------------------------------------- cenario
def cenario():
    reset()
    for v in (0, 1):
        bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); X, Z = 12, 12
        g = [[bm.verts.new((-1.5 + 3 * i / X, 0 if i in (0, X) else .035 * noise.noise(Vector((i * .5 + v * 20, j * .5, 0))), 3 * j / Z)) for i in range(X + 1)] for j in range(Z + 1)]
        for j in range(Z):
            for i in range(X):
                f = bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
                for l in f.loops: l[uvl].uv = ((l.vert.co.x + 1.5) / 6 + v * .5, l.vert.co.z / 3)
        w = obj("w", bm, "parede"); join("parede_%s" % "ab"[v], [w, box("r", (3, .10, .22), (0, -.05, .11), "concreto", .02), box("t", (3, .12, .20), (0, -.06, 2.9), "concreto", .02)])
    join("pilar", [box("p", (.34, .34, 3), (0, 0, 1.5), "concreto", .03), box("b", (.46, .46, .34), (0, 0, .17), "concreto", .03), box("c", (.46, .46, .26), (0, 0, 2.87), "concreto", .03)])
    box("viga", (3, .26, .24), (0, 0, 2.88), "concreto", .02)
    cano = [tubo("c1", [(-1.5, -.17, 2.52), (1.5, -.17, 2.52)], [.055] * 2, "ferro", 12), tubo("c2", [(-1.5, -.13, 2.37), (1.5, -.13, 2.37)], [.03] * 2, "ferro", 10)]
    for x in (-.75, .75): cano += [box("s", (.05, .2, .3), (x, -.1, 2.46), "ferro", .006), tubo("j", [(x + .3, -.17, 2.52), (x + .4, -.17, 2.52)], [.075] * 2, "ferro", 12)]
    join("cano", cano)
    # luminaria com grade (origem no teto)
    pc = [tubo("a", [(0, 0, 0), (0, 0, -.05), (0, 0, -.06), (0, 0, -.16)], [.16, .16, .08, .10], "ferro", 16)]
    for k in range(6):
        a = k * pi / 3; pc.append(tubo("g", [(.10 * math.cos(a) * r, .10 * math.sin(a) * r, z) for r, z in ((1, -.14), (1.15, -.24), (.9, -.34), (.1, -.38))], [.006] * 4, "ferro", 5))
    join("lampada", pc)
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=.065, matrix=Matrix.Translation((0, 0, -.24)) @ Matrix.Diagonal((1, 1, 1.3, 1))); obj("bulbo", bm, "bulbo")
    # brasa e lanterna de poder
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.085)
    for v in bm.verts: v.co *= 1 + .5 * noise.noise(v.co * 14)
    obj("brasa", bm, "brasa", False)
    pc = [tubo("b", [(0, 0, 0), (0, 0, .05), (0, 0, .09)], [.17, .17, .12], "ferro", 8), tubo("t", [(0, 0, .44), (0, 0, .48), (0, 0, .60)], [.17, .17, .03], "ferro", 8)]
    for k in range(4): a = k * pi / 2 + pi / 4; pc.append(tubo("h", [(.14 * math.cos(a), .14 * math.sin(a), .05), (.14 * math.cos(a), .14 * math.sin(a), .46)], [.012] * 2, "ferro", 6))
    pc.append(tubo("alca", [(.09 * math.cos(a), 0, .60 + .11 * math.sin(a)) for a in [i * pi / 8 for i in range(9)]], [.009] * 9, "ferro", 6)); join("candeia", pc)
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=.10, matrix=Matrix.Translation((0, 0, .27)))
    for v in bm.verts: v.co.z += .9 * max(v.co.z - .27, 0)
    obj("chama", bm, "chama")
    # portao: moldura e grade
    join("portao_moldura", [box("e", (.4, .5, 3), (-1.3, 0, 1.5), "concreto", .04), box("d", (.4, .5, 3), (1.3, 0, 1.5), "concreto", .04), box("c", (3, .5, .45), (0, 0, 2.78), "concreto", .04)])
    pc = [box("h", (2.2, .07, .09), (0, 0, z), "ferro", .01) for z in (.15, 1.35, 2.45)]
    for k in range(9): x = -1 + k * .25; pc.append(tubo("v", [(x, 0, .02), (x, 0, 2.5)], [.024] * 2, "ferro", 8))
    pc.append(box("f", (.3, .12, .36), (0, -.03, 1.35), "ferro", .02)); join("portao_grade", pc)
    for v in range(3):
        pc = []
        for k in range(12):
            a, r = random.random() * 2 * pi, random.random() ** .7 * .5; s = random.uniform(.05, .17); bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Translation((r * math.cos(a), r * math.sin(a), s * .3)) @ Matrix.Rotation(random.random() * 6, 4, Vector((random.random(), random.random(), random.random() + .1))) @ Matrix.Diagonal((s * 1.6, s, s * .7, 1)))
            for q in bm.verts: q.co += noise.noise_vector(q.co * 9) * .02
            pc.append(boxuv(obj("e", bm, "concreto", False)))
        join("entulho%d" % v, pc)
    # armario: costas na parede (y = 0), frente para -Y; a porta gira na dobradica
    A, F, L = 2.08, -.62, .47
    pc = [box("l", (.03, .58, A), (s * (L - .015), F / 2 - .01, A / 2), "ferro", .006) for s in (-1, 1)] + [box("f", (2 * L, .03, A), (0, -.03, A / 2), "ferro", .006)]
    pc += [box("t", (2 * L + .04, .64, .04), (0, F / 2, A), "ferro", .01), box("b", (2 * L, .60, .10), (0, F / 2, .05), "ferro", .01), box("p", (2 * L - .1, .025, .025), (0, F / 2, 1.88), "ferro", .004)]; join("armario", pc)
    P = 2 * L - .02; pc = [box("m", (.09, .028, A - .14), (x, 0, (A + .08) / 2), "ferro", .006) for x in (.045, P - .045)]
    pc += [box("c", (P, .022, h), (P / 2, 0, z), "ferro", .006) for h, z in ((1.16, .69), (.26, 1.92))] + [box("q", (.05, .05, .17), (P - .06, -.03, 1.02), "metal_escuro", .01)]
    for k in range(8):
        o = box("r", (P - .16, .055, .012), (0, 0, 0), "ferro", .003); o.data.transform(Matrix.Translation((P / 2, 0, 1.31 + k * .066)) @ Matrix.Rotation(.6, 4, "X")); boxuv(o)
        for q in o.data.uv_layers[0].data: q.uv = (q.uv[0] + k * .37, q.uv[1])       # cada ripa com um pedaco da textura: sem mancha continua
        pc.append(o)
    join("armario_porta", pc)
    # isca: caixa de corda com duas botinas que batem no chao
    pc = [box("c", (.20, .15, .13), (0, 0, .20), "ferro", .02), tubo("k", [(0, .07, .21), (0, .15, .21)], [.010] * 2, "metal_escuro", 8)]
    pc += [tubo("a", [(s * .035 + .03 * math.cos(a), .155, .21 + .03 * math.sin(a)) for a in [i * pi / 5 for i in range(11)]], [.007] * 11, "metal_escuro", 6) for s in (-1, 1)]
    for s, z in ((-1, 0), (1, .035)): pc += [tubo("b", [(s * .055, 0, .15), (s * .055, 0, .05 + z)], [.030, .036], "borracha", 12), box("pe", (.075, .15, .055), (s * .055, -.035, .028 + z), "borracha", .02)]
    join("isca", pc)
    # sal: o saco para pegar e o circulo no chao
    join("saco", [tubo("s", [(0, 0, 0), (0, 0, .02), (0, 0, .09), (0, 0, .17), (0, 0, .21), (0, 0, .25)], [.07, .11, .125, .085, .035, .075], "estopa", 18), tubo("n", [(0, 0, .20), (0, 0, .222)], [.046] * 2, "luva", 14)])
    bm = bmesh.new(); N = 90; rs = []
    for i in range(N):
        a = 2 * pi * i / N; d = Vector((math.cos(a), math.sin(a), 0)); r = 1.0 + .07 * noise.noise(d * 2.1); w = .075 + .05 * noise.noise(d * 6 + Vector((9, 0, 0))); h = .022 + .012 * noise.noise(d * 9)
        rs.append([bm.verts.new(d * (r + e * w) + Vector((0, 0, z * h))) for e, z in ((-1, 0), (-.35, .8), (0, 1), (.4, .75), (1, 0))])
    for i in range(N):
        for k in range(4): bm.faces.new((rs[i][k], rs[i][k + 1], rs[(i + 1) % N][k + 1], rs[(i + 1) % N][k]))
    for k in range(120):
        a, r = random.random() * 2 * pi, random.gauss(1, .12); bmesh.ops.create_cube(bm, size=random.uniform(.008, .02), matrix=Matrix.Translation((r * math.cos(a), r * math.sin(a), .006)) @ Matrix.Rotation(random.random() * 3, 4, "Z"))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); obj("sal", bm, "sal")
    export("cenario")

# ---------------------------------------------------------------- espectro
def espectro():
    reset(); root = bpy.data.objects.new("espectro", None); bpy.context.collection.objects.link(root)
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new("UVMap"); N = 72
    perfil = [(.05, .60, .50), (.35, .47, .40), (.7, .37, .31), (1.05, .30, .24), (1.35, .30, .21), (1.50, .32, .20), (1.60, .25, .18), (1.66, .19, .17)]
    M = 36; rings = []
    for j in range(M + 1):
        z = .05 + (1.66 - .05) * j / M; k = next(i for i in range(len(perfil) - 1) if z <= perfil[i + 1][0] + 1e-6); a, b = perfil[k], perfil[k + 1]; t = (z - a[0]) / (b[0] - a[0]); t = t * t * (3 - 2 * t)
        rx, ry = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t; low = (1 - j / M) ** 1.3; r = []
        for i in range(N):
            an = 2 * pi * i / N; fold = 1 + low * (.13 * math.sin(an * 9 + 2.2 * noise.noise(Vector((math.cos(an), math.sin(an), z)))) + .07 * math.sin(an * 17 + z * 2)) + .05 * noise.noise(Vector((math.cos(an) * 2, math.sin(an) * 2, z * 3)))
            dz = (-.05 + .30 * abs(noise.noise(Vector((math.cos(an) * 5, math.sin(an) * 5, 3))))  + .10 * (i % 3 == 0)) if j == 0 else 0
            r.append(bm.verts.new((rx * fold * math.cos(an), ry * fold * math.sin(an), z + dz)))
        rings.append(r)
    for j in range(M):
        for i in range(N):
            f = bm.faces.new((rings[j][i], rings[j][(i + 1) % N], rings[j + 1][(i + 1) % N], rings[j + 1][i]))
            for l, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))): l[uvl].uv = (a / N * 3, b / M * 2.4)
    obj("manto", bm, "manto", True, root)
    # capuz: casca em volta da cabeca, aberta na frente (+Y)
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=28, radius=1)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > .52 - .25 * max(0, v.co.z) and abs(v.co.x) < .80 and -.92 < v.co.z < .86], context="VERTS")
    for v in bm.verts:
        c = v.co.copy(); n = noise.noise(c * 2.3); v.co = Vector((c.x * .205, c.y * .235 + .02, 1.86 + c.z * .25)) * 1.0 + Vector((c.x, c.y, 0)) * .02 * n
        if c.y > .2: v.co.y += .07 * (c.y - .2) + .05 * max(c.z, 0)
        if c.z > .3 and c.y < 0: v.co.y -= .10 * c.z * -c.y; v.co.z += .05
        if c.z < -.4: v.co.x *= 1.25; v.co.y *= 1.15
    o = obj("capuz", bm, "manto", True, root); apply(o, ("SOLIDIFY", dict(thickness=.018)), ("SUBSURF", dict(levels=1))); boxuv(o, 1.5)
    # rosto: mascara ossea com orbitas fundas e boca escancarada
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=96, v_segments=72, radius=1, matrix=Matrix.Rotation(pi / 2, 4, "X"))
    g = lambda x, z, cx, cz, sx, sz: math.exp(-((x - cx) / sx) ** 2 - ((z - cz) / sz) ** 2)
    for v in bm.verts:
        x, y, z = v.co; f = max(0, y) ** .5; d = 0
        for s in (-1, 1): d -= .62 * g(x, z, s * .38, .20, .21, .19) ; d += .10 * g(x, z, s * .40, .47, .28, .08) + .12 * g(x, z, s * .56, -.10, .16, .14); d -= .13 * g(x, z, s * .52, -.42, .15, .22)
        d += .17 * g(x, z, 0, .02, .08, .20); d -= .16 * g(x, z, .055, -.13, .045, .06) + .16 * g(x, z, -.055, -.13, .045, .06)
        d -= .75 * g(x, z, 0, -.56, .22, .27); d += .06 * g(x, z, 0, -.98, .3, .1)
        jaw = 1 - .32 * max(0, -z) ** 1.3; v.co = Vector((x * .135 * jaw, .045 + (y + d * f) * .15, 1.85 + z * .19 - .05 * max(0, -z) ** 2)); v.co += v.normal * .003 * noise.noise(Vector((x, y, z)) * 7)
    o = boxuv(obj("rosto", bm, "osso", True, root), 1.1); o.data.materials.append(mat("vazio"))
    for p in o.data.polygons:
        q = p.center; X = q.x / .135; Zz = (q.z - 1.85) / .19
        if q.y > .03 and (max(g(X, Zz, .38, .20, .17, .15), g(X, Zz, -.38, .20, .17, .15)) > .42 or g(X * 1.12, Zz, 0, -.62, .19, .27) > .40 or g(abs(X), Zz, .055, -.13, .045, .07) > .5): p.material_index = 1
    pc = []
    for s in (-1, 1): bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=.0135, matrix=Matrix.Translation((s * .050, .118, 1.888))); pc.append(obj("o", bm, "olhos"))
    bpy.context.view_layer.update(); join("olhos", pc).parent = root
    # bracos compridos com garras (pivo no ombro)
    for s, n in ((-1, "braco_e"), (1, "braco_d")):
        sh = Vector((s * .27, .02, 1.50)); el, wr = Vector((s * .14, .20, -.38)), Vector((s * .06, .58, -.36)); pc = [tubo("m", [(-s * .06, 0, .075), (-s * .03, 0, .06), (0, 0, .0), el * .5, el, (el + wr) / 2, wr * .93], [.02, .06, .095, .085, .08, .10, .13], "manto", 16), tubo("a", [el, wr], [.028, .02], "osso", 8)]
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=1, matrix=Matrix.Translation(wr + Vector((0, .05, 0))) @ Matrix.Diagonal((.042, .065, .02, 1))); pc.append(boxuv(obj("p", bm, "osso"), 2))
        for k in range(5):
            a = (k - 2) * .27 * s + (0 if k else -.45 * s); b = wr + Vector((math.sin(a) * .06, .06 + .05 * math.cos(a), 0)); D = Vector((math.sin(a), math.cos(a), 0)); L = (.7 if k in (0, 4) else 1) * .10
            pc.append(tubo("d", [b, b + D * L * .8 + Vector((0, 0, .025)), b + D * L * 1.6 + Vector((0, 0, .005)), b + D * L * 2.2 - Vector((0, 0, .055))], [.011, .0105, .008, .0015], "osso", 7))
        o = join(n, pc); o.parent = root; o.location = sh
    export("espectro")

# ---------------------------------------------------------------- fugitivo de capa amarela
def lanterna(parent=None, loc=(0, 0, 0)):
    o = join("lanterna", [tubo("c", [(0, -.10, 0), (0, -.095, 0), (0, .05, 0), (0, .08, 0), (0, .085, 0), (0, .135, 0), (0, .14, 0)], [.014, .018, .018, .027, .030, .030, .027], "metal_escuro", 20), tubo("v", [(0, .134, 0), (0, .1415, 0)], [.024, .024], "lente", 20), box("b", (.010, .022, .008), (0, .02, .018), "borracha", .002)])
    o.parent = parent; o.location = loc; return o
def luva(s=1):
    pc = []; bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=1, matrix=Matrix.Translation((.030 * s, -.035, -.012)) @ Matrix.Diagonal((.026, .052, .036, 1))); pc.append(obj("p", bm, "luva"))
    for k in range(4):
        y = .005 - k * .023; pc.append(tubo("d", [(.034 * s, y, -.022), (.016 * s, y + .002, -.036), (-.010 * s, y + .003, -.034), (-.028 * s, y + .003, -.016), (-.027 * s, y + .002, .004)], [.0135, .0135, .0125, .0115, .008], "luva", 12))
    pc.append(tubo("t", [(.030 * s, -.055, .008), (.026 * s, -.025, .022), (.010 * s, .008, .026), (-.002 * s, .022, .024)], [.015, .0145, .0125, .008], "luva", 12))
    return pc
def fugitivo():
    reset(); root = bpy.data.objects.new("fugitivo", None); bpy.context.collection.objects.link(root)
    bm = bmesh.new(); N = 48; prof = [(.55, .295, .235), (.75, .265, .20), (1.0, .235, .165), (1.2, .235, .16), (1.36, .22, .145), (1.45, .15, .12), (1.50, .10, .10)]; rs = []
    for z, rx, ry in prof: rs.append([bm.verts.new((rx * (f := 1 + max(0, 1 - z) * .16 * math.sin(7 * 2 * pi * i / N + 1)) * math.cos(2 * pi * i / N), ry * f * math.sin(2 * pi * i / N), z)) for i in range(N)])
    for a, b in zip(rs, rs[1:]): bridge(bm, a, b)
    o = obj("capa", bm, "capa", True, root); apply(o, ("SOLIDIFY", dict(thickness=.012)), ("SUBSURF", dict(levels=1))); boxuv(o)
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=36, v_segments=24, radius=1)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > .55 and abs(v.co.x) < .72 and -.75 < v.co.z < .68], context="VERTS")
    for v in bm.verts: c = v.co.copy(); v.co = Vector((c.x * .155, c.y * .165 - .01 + (.03 if c.y > .5 else 0), 1.62 + c.z * .175 + (.03 * max(0, c.z) if c.y < 0 else 0)))
    o = obj("capuz", bm, "capa", True, root); apply(o, ("SOLIDIFY", dict(thickness=.012)), ("SUBSURF", dict(levels=1))); boxuv(o)
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=1, matrix=Matrix.Translation((0, .015, 1.61)) @ Matrix.Diagonal((.105, .115, .14, 1)))
    obj("cabeca", bm, "pele", True, root)
    for s in (-1, 1): tubo("oculos", [(s * .045, .10, 1.635), (s * .047, .142, 1.635), (s * .047, .145, 1.635)], [.040, .040, .034], "metal_escuro", 20, root); tubo("vidro", [(s * .047, .140, 1.635), (s * .047, .147, 1.635)], [.031, .031], "lente_escura", 20, root)
    for k in range(4): tubo("botao%d" % k, [(0, .165 + .012 * k, 1.28 - k * .17), (0, .187 + .012 * k, 1.28 - k * .17)], [.014, .012], "metal_escuro", 10, root)
    box("mochila", (.30, .15, .36), (0, -.225, 1.18), "borracha", .04, root)
    for s, n in ((-1, "perna_e"), (1, "perna_d")):
        o = join(n, [tubo("p", [(0, 0, .02), (0, .01, -.35), (0, 0, -.60)], [.085, .07, .06], "calca", 14), tubo("b", [(0, 0, -.46), (0, 0, -.48), (0, 0, -.70), (0, 0, -.79)], [.080, .084, .068, .072], "borracha", 14), box("pe", (.105, .25, .09), (0, .06, -.755), "borracha", .03)]); o.parent = root; o.location = (s * .105, 0, .80)
    o = join("braco_e", [tubo("m", [(.05, 0, .055), (.03, 0, .045), (0, 0, 0), (-.05, 0, -.26), (-.03, .07, -.50)], [.02, .05, .078, .066, .072], "capa", 14), tubo("l", [(-.03, .07, -.48), (-.025, .10, -.60)], [.04, .03], "luva", 10)]); o.parent = root; o.location = (-.215, 0, 1.37)
    hand = Vector((-.02, .36, -.24)); g = luva()
    for q in g:
        q.data.transform(Matrix.Translation(hand))
    o = join("braco_d", [tubo("m", [(-.05, 0, .055), (-.03, 0, .045), (0, 0, 0), (.05, .02, -.25), (.03, .16, -.265), (.012, .30, -.25)], [.02, .05, .078, .066, .064, .062], "capa", 14)] + g); o.parent = root; o.location = (.215, 0, 1.37)
    lanterna(o, hand); export("fugitivo")
def mao():
    reset(); root = bpy.data.objects.new("mao", None); bpy.context.collection.objects.link(root); g = luva()
    o = join("braco", g + [tubo("m", [(.030, -.075, -.018), (.034, -.085, -.022), (.055, -.22, -.06), (.10, -.48, -.15)], [.042, .049, .060, .075], "capa", 24)]); apply(o, ("SUBSURF", dict(levels=1))); boxuv(o, 3); o.parent = root; lanterna(root); export("mao")

cenario(); espectro(); fugitivo(); mao()
