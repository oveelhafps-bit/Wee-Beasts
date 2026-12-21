# Modela e renderiza os 5 feitiços (retrato de carta, 640 px, fundo transparente).
# blender -b --factory-startup -P ferramentas/render_feiticos.py -- <pasta_kit_objetos_gltf> <pasta_natureza_glb> <saida>
import bpy, sys, os, math, random
from mathutils import Vector
a = sys.argv[sys.argv.index("--")+1:]
kit, nat, out = a[0], a[1], a[2]
so = a[3].split(",") if len(a) > 3 and a[3] else None
def lin(h): return tuple((int(h[i:i+2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
def mat(nome, hx, emis=0.0, rough=0.5, alfa=1.0):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs["Base Color"].default_value = lin(hx); b.inputs["Roughness"].default_value = rough
    if emis:
        b.inputs["Emission Color"].default_value = lin(hx); b.inputs["Emission Strength"].default_value = emis
    return m
def poe(o, m):
    o.data.materials.clear(); o.data.materials.append(m)
def suave(o):
    for p in o.data.polygons: p.use_smooth = True
def importa(arq, alvo, pos=(0, 0, 0)):
    antes = set(bpy.context.scene.objects)
    if arq.endswith(".glb") or arq.endswith(".gltf"): bpy.ops.import_scene.gltf(filepath=arq)
    novos = [o for o in bpy.context.scene.objects if o not in antes]
    raiz = [o for o in novos if o.parent is None]
    mn = Vector((1e9,)*3); mx = Vector((-1e9,)*3)
    bpy.context.view_layer.update()
    for o in novos:
        if o.type == 'MESH':
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c); mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    s = alvo / max(mx - mn)
    for r in raiz:
        r.scale = r.scale * s
        r.location = (r.location - Vector(((mn.x+mx.x)/2, (mn.y+mx.y)/2, mn.z))) * s + Vector(pos)
    return novos
def motor(sc):
    for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = e; return
        except TypeError: pass
def chao(raio, cor):
    bpy.ops.mesh.primitive_cylinder_add(radius=raio, depth=0.12, vertices=40, location=(0, 0, -0.06))
    o = bpy.context.object; poe(o, mat("chao", cor, rough=0.9)); suave(o); return o

def geiser():
    chao(1.3, "5d8a4a")
    pedra = mat("pedra", "8e9590", rough=0.8)
    for i in range(7):
        ang = i / 7 * math.tau
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.32 + random.random() * 0.12, location=(math.cos(ang) * 0.85, math.sin(ang) * 0.85, 0.12))
        o = bpy.context.object; o.scale = (1, 1, 0.65); poe(o, pedra)
    agua = mat("agua", "3fb0ff", emis=0.35, rough=0.15)
    espuma = mat("espuma", "e8f8ff", emis=0.5, rough=0.2)
    bpy.ops.mesh.primitive_cone_add(radius1=0.42, radius2=0.22, depth=2.4, vertices=24, location=(0, 0, 1.2))
    o = bpy.context.object; poe(o, agua); suave(o)
    for i in range(9):
        ang = i / 9 * math.tau
        r = 0.3 + 0.25 * (i % 2)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.22 + 0.08 * (i % 3), location=(math.cos(ang) * r, math.sin(ang) * r, 2.45 + 0.15 * (i % 2)))
        o = bpy.context.object; poe(o, espuma if i % 2 else agua); suave(o)
    for i in range(10):
        ang = i / 10 * math.tau + 0.3
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.07 + 0.04 * (i % 2), location=(math.cos(ang) * (0.8 + 0.2 * (i % 3)), math.sin(ang) * 0.8, 1.6 + 0.6 * math.sin(i)))
        o = bpy.context.object; poe(o, agua); suave(o)

def enraizar():
    chao(1.4, "6a4a2e")
    casca = mat("casca", "7a5432", rough=0.8)
    folha = mat("folha", "6cc24a", rough=0.6)
    for i in range(6):
        ang = i / 6 * math.tau + 0.2
        cu = bpy.data.curves.new("raiz%d" % i, 'CURVE'); cu.dimensions = '3D'
        sp = cu.splines.new('BEZIER'); sp.bezier_points.add(3)
        r0 = 0.7 + 0.25 * (i % 2)
        pts = [(math.cos(ang) * r0, math.sin(ang) * r0, -0.1), (math.cos(ang) * r0 * 0.7, math.sin(ang) * r0 * 0.7, 0.9),
               (math.cos(ang + 0.9) * 0.5, math.sin(ang + 0.9) * 0.5, 1.7 + 0.3 * (i % 3)), (math.cos(ang + 1.8) * 0.25, math.sin(ang + 1.8) * 0.25, 2.2 + 0.4 * (i % 2))]
        for p, c in zip(sp.bezier_points, pts):
            p.co = c; p.handle_left_type = p.handle_right_type = 'AUTO'
        sp.bezier_points[0].radius = 1.0; sp.bezier_points[3].radius = 0.05
        cu.bevel_depth = 0.16; cu.bevel_resolution = 4; cu.use_fill_caps = True
        o = bpy.data.objects.new("raiz%d" % i, cu); bpy.context.scene.collection.objects.link(o); o.data.materials.append(casca)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.16, location=pts[3]); f = bpy.context.object; f.scale = (1.4, 0.6, 0.35); poe(f, folha); suave(f)

def trovoada():
    nuvem = mat("nuvem", "5a6478", rough=0.7)
    nuvem2 = mat("nuvem2", "8a94a8", rough=0.7)
    for i, (x, z, r) in enumerate([(-0.9, 2.2, 0.6), (-0.3, 2.5, 0.75), (0.4, 2.45, 0.7), (1.0, 2.15, 0.55), (0.0, 2.0, 0.6), (-0.6, 1.95, 0.5), (0.7, 1.95, 0.5)]):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=(x, 0, z)); o = bpy.context.object; poe(o, nuvem2 if z > 2.3 else nuvem); suave(o)
    raio = mat("raio", "ffd21a", emis=1.6, rough=0.3)
    pts = [(0.15, 1.7), (-0.25, 0.95), (0.05, 0.95), (-0.35, 0.0), (0.45, 1.15), (0.12, 1.15), (0.45, 1.7)]
    me = bpy.data.meshes.new("raio"); me.from_pydata([(x, 0, z) for x, z in pts], [], [list(range(len(pts)))])
    o = bpy.data.objects.new("raio", me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.extrude_region_move(TRANSFORM_OT_translate={"value": (0, 0.18, 0)}); bpy.ops.object.mode_set(mode='OBJECT')
    o.location = (-0.15, -0.9, -0.5); o.scale = (2.6, 1, 2.2); poe(o, raio)
    for i in range(5):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.05, location=(random.uniform(-1, 1), -0.3, random.uniform(0.2, 1.6))); poe(bpy.context.object, raio)

def seiva():
    chao(1.1, "4e7a3c")
    vidro = mat("vidro", "d8f4ff", rough=0.05)
    b = next(n for n in vidro.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    try: b.inputs["Alpha"].default_value = 0.18
    except Exception: pass
    try: vidro.surface_render_method = 'BLENDED'
    except Exception: pass
    liq = mat("seiva", "5ee04a", emis=1.2, rough=0.2)
    rolha = mat("rolha", "8a5a34", rough=0.9)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.62, location=(0, 0, 0.62)); o = bpy.context.object; poe(o, vidro); suave(o)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.54, location=(0, 0, 0.56)); o = bpy.context.object; o.scale = (1, 1, 0.82); poe(o, liq); suave(o)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.2, depth=0.55, location=(0, 0, 1.38)); o = bpy.context.object; poe(o, vidro); suave(o)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.23, depth=0.22, location=(0, 0, 1.72)); o = bpy.context.object; poe(o, rolha); suave(o)
    folha = mat("folha", "6cc24a", rough=0.6)
    for i in range(5):
        ang = i / 5 * math.tau
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.22, location=(math.cos(ang) * 0.85, math.sin(ang) * 0.85, 0.1)); f = bpy.context.object
        f.scale = (1.5, 0.6, 0.3); f.rotation_euler.z = ang; poe(f, folha); suave(f)
    for i in range(8):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.05, location=(random.uniform(-0.7, 0.7), random.uniform(-0.3, 0.3), random.uniform(1.0, 2.2))); poe(bpy.context.object, liq)

def maremoto():
    agua = mat("onda", "2f8fe0", emis=0.25, rough=0.15)
    espuma = mat("espuma", "eaf8ff", emis=0.4, rough=0.3)
    # perfil de onda quebrando, varrido ao longo de X
    perfil = [(0.0, 0.0), (1.2, 0.05), (1.9, 0.5), (2.2, 1.3), (2.0, 2.1), (1.5, 2.5), (0.9, 2.45), (0.6, 2.1), (0.95, 1.95), (1.3, 1.7), (1.4, 1.2), (1.0, 0.6), (0.3, 0.25)]
    n = 12; vs = []; fs = []
    for i in range(n):
        x = -1.4 + 2.8 * i / (n - 1)
        k = 1.0 - 0.25 * abs(x) / 1.4
        for (y, z) in perfil: vs.append((x, (y - 1.1) * k, z * k))
    m = len(perfil)
    for i in range(n - 1):
        for j in range(m):
            j2 = (j + 1) % m
            fs.append([i * m + j, i * m + j2, (i + 1) * m + j2, (i + 1) * m + j])
    me = bpy.data.meshes.new("onda"); me.from_pydata(vs, [], fs)
    o = bpy.data.objects.new("onda", me); bpy.context.scene.collection.objects.link(o); poe(o, agua); suave(o)
    o.rotation_euler.z = math.radians(55)
    sub = o.modifiers.new("liso", "SUBSURF"); sub.levels = 2; sub.render_levels = 2
    for i in range(14):
        x = -1.3 + 2.6 * i / 13
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.13 + 0.06 * (i % 3), location=(0.4 + 0.1 * (i % 2), x, 2.35 - 0.25 * abs(x) / 1.4 + 0.08 * (i % 2)))
        poe(bpy.context.object, espuma); suave(bpy.context.object)

CENAS = {"geiser": geiser, "enraizar": enraizar, "trovoada": trovoada, "seiva": seiva, "maremoto": maremoto}
EL = {"geiser": "45b9ff", "enraizar": "86d65a", "trovoada": "ffe04d", "seiva": "86d65a", "maremoto": "45b9ff"}
for k, f in CENAS.items():
    if so and k not in so: continue
    random.seed(7)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; motor(sc)
    sc.render.resolution_x = sc.render.resolution_y = 640; sc.render.film_transparent = True
    try: sc.view_settings.view_transform = 'Standard'
    except TypeError: pass
    f()
    bpy.context.view_layer.update()
    mn = Vector((1e9,)*3); mx = Vector((-1e9,)*3)
    for o in sc.objects:
        if o.type in ('MESH', 'CURVE'):
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c); mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    ctr = (mn + mx) / 2; size = max(mx - mn)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.lens = 60
    d = Vector((0.2, -1.0, 0.35)).normalized()
    cam.location = ctr + d * size * 2.6
    cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    for nome, en, rot, cor in (("chave", 3.0, (45, 0, 30), "ffffff"), ("contra", 2.0, (-50, 0, 190), "ffffff"), ("aro", 3.0, (-60, 0, 160), EL[k])):
        l = bpy.data.objects.new(nome, bpy.data.lights.new(nome, 'SUN')); l.data.energy = en; l.data.color = lin(cor)[:3]
        l.rotation_euler = tuple(math.radians(x) for x in rot); sc.collection.objects.link(l)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[0].default_value = (0.9, 0.92, 1.0, 1); bg.inputs[1].default_value = 0.9
    try: sc.eevee.use_bloom = True
    except Exception: pass
    sc.render.filepath = os.path.join(out, k + "_retrato.png")
    bpy.ops.render.render(write_still=True)
    print("OK", k)
