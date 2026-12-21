import bpy, sys, os, math, json
from mathutils import Vector
a = sys.argv[sys.argv.index("--")+1:]
src, elenco, out = a[0], json.load(open(a[1], encoding="utf-8")), a[2]
so = a[3].split(",") if len(a) > 3 and a[3] else None
COSTAS = os.environ.get("VISTA") == "costas"
RETRATO = os.environ.get("VISTA") == "retrato"   # retrato de carta: do peito para cima, luz de contorno do elemento
COR_EL = {"fogo": "ff7043", "agua": "45b9ff", "planta": "86d65a", "eletrico": "ffe04d", "pedra": "c2a377"}   # de costas: as suas feras andando rumo ao rival
def lin(h):
    return tuple((int(h[i:i+2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
def motor(sc):
    for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = e; return
        except TypeError: pass
for k, info in elenco.items():
    if k.startswith("_") or (so and k not in so): continue
    if (COSTAS or RETRATO) and not info.get("jogo") and not os.environ.get("TODAS"): continue
    for pisca in ((False,) if COSTAS or RETRATO else (False, True)):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene; motor(sc)
        sc.render.resolution_x = sc.render.resolution_y = 512; sc.render.film_transparent = True
        try: sc.view_settings.view_transform = 'Standard'
        except TypeError: pass
        bpy.ops.import_scene.gltf(filepath=os.path.join(src, info["modelo"] + ".glb"))
        import bmesh
        for o in sc.objects:
            if o.type == 'MESH' and not o.data.materials: o.hide_render = True
            if o.type != 'MESH' or not o.data.materials: continue
            idx = [i for i, m in enumerate(o.data.materials) if m and m.name.split(".")[0] == "Eye_Black"]
            if not idx: continue
            bm = bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
            vistos = set()
            for f0 in bm.faces:
                if f0.material_index not in idx or f0.index in vistos: continue
                ilha, pilha = set(), [f0]
                while pilha:
                    f = pilha.pop()
                    if f.index in vistos: continue
                    vistos.add(f.index); ilha.add(f)
                    for e in f.edges:
                        for g in e.link_faces:
                            if g.material_index in idx and g.index not in vistos: pilha.append(g)
                vs = {v for f in ilha for v in f.verts}
                cen = sum((v.co for v in vs), Vector()) / len(vs)
                ext = [max(v.co[i] for v in vs) - min(v.co[i] for v in vs) for i in range(3)]
                ordem = sorted(range(3), key=lambda i: ext[i])
                meio, maior = ordem[1], ordem[2]
                if ext[meio] < 1e-6: continue
                fator = min(4.0, 0.75 * ext[maior] / ext[meio])
                for v in vs: v.co[meio] = cen[meio] + (v.co[meio] - cen[meio]) * fator
            bm.to_mesh(o.data); bm.free()
        arm = next((o for o in sc.objects if o.type == 'ARMATURE'), None)
        acts = list(bpy.data.actions)
        idle = next((x for x in acts if x.name.endswith("|Idle")), None) or next((x for x in acts if x.name.endswith("|Flying_Idle")), None)
        if arm and idle:
            arm.animation_data_create(); arm.animation_data.action = idle
            try: arm.animation_data.action_slot = idle.slots[0]
            except Exception: pass
            sc.frame_set(int(idle.frame_range[0]) + 4)
        for o in sc.objects:
            if o.parent is None: o.rotation_mode = 'XYZ'; o.rotation_euler.z += math.radians(-22 if COSTAS else 22)
        bpy.context.view_layer.update()
        cores = info.get("cores", {})
        corpo = None
        for m in bpy.data.materials:
            if not m.use_nodes: continue
            b = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
            if not b: continue
            b.inputs["Roughness"].default_value = 0.6; b.inputs["Metallic"].default_value = 0.0
            c = list(b.inputs["Base Color"].default_value)
            nm = m.name.split(".")[0]
            troca = False
            for suf, hx in cores.items():
                if nm.endswith("_" + suf) or nm == suf: c = list(lin(hx)); troca = True
            if nm == "Eye_White": c = [0.85, 0.86, 0.9, 1]
            elif nm != "Eye_Black" and not troca: c = [min(1, x * 1.3) for x in c[:3]] + [1]
            if m.name.split(".")[0].endswith("_Main") and corpo is None: corpo = c
            b.inputs["Base Color"].default_value = c
        if pisca and corpo:
            for m in bpy.data.materials:
                if m.name.split(".")[0] in ("Eye_White", "Eye_Black"):
                    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
                    b.inputs["Base Color"].default_value = [x * 0.7 for x in corpo[:3]] + [1]
        dg = bpy.context.evaluated_depsgraph_get()
        mins = Vector((1e9,)*3); maxs = Vector((-1e9,)*3)
        for o in sc.objects:
            if o.type == 'MESH' and not o.hide_render:
                ev = o.evaluated_get(dg); me = ev.to_mesh()
                for v in me.vertices:
                    w = ev.matrix_world @ v.co; mins = Vector(map(min, mins, w)); maxs = Vector(map(max, maxs, w))
                ev.to_mesh_clear()
        ctr = (mins+maxs)/2; size = max(maxs-mins)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.type = 'ORTHO'; cam.data.ortho_scale = size*1.2; cam.data.clip_end = size*30
        d = Vector((0.0, 1.0, 0.45) if COSTAS else (0.0, -1.0, 0.28)).normalized()
        cam.location = ctr + d*size*6
        if RETRATO:
            # foco na metade de cima (cabeça e peito), câmera em perspectiva um pouco abaixo dos olhos
            alto = maxs.z - mins.z
            foco = Vector((ctr.x, ctr.y, mins.z + alto * 0.62))
            cam.data.type = 'PERSP'; cam.data.lens = 70
            dr = Vector((0.25, -1.0, 0.12)).normalized()
            cam.location = foco + dr * size * 2.05
            cam.rotation_euler = (foco - cam.location).to_track_quat('-Z','Y').to_euler()
            sc.render.resolution_x = sc.render.resolution_y = 640
        cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z','Y').to_euler()
        if RETRATO:
            ce = lin(COR_EL[info["el"]])
            for nome, en, rot in (("aro1", 3.0, (-60, 0, 150)), ("aro2", 2.5, (-60, 0, 210))):
                l = bpy.data.objects.new(nome, bpy.data.lights.new(nome, 'SUN')); l.data.energy = en; l.data.color = ce[:3]
                l.rotation_euler = tuple(math.radians(x) for x in rot); sc.collection.objects.link(l)
        for nome, en, rot in (("chave", 3.0, (45, 0, 30)), ("contra", 2.0, (-50, 0, 190)), ("baixo", 0.6, (150, 0, 0))):
            l = bpy.data.objects.new(nome, bpy.data.lights.new(nome, 'SUN')); l.data.energy = en
            l.rotation_euler = tuple(math.radians(x) for x in rot); sc.collection.objects.link(l)
            if COSTAS: l.rotation_euler.z += math.pi   # de costas, a luz principal vem de trás da câmera
        w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
        bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND')
        bg.inputs[0].default_value = (0.9, 0.92, 1.0, 1); bg.inputs[1].default_value = 0.9
        sc.render.filepath = os.path.join(out, k + ("_costas" if COSTAS else ("_retrato" if RETRATO else ("_pisca" if pisca else ""))) + ".png")
        bpy.ops.render.render(write_still=True)
    print("OK", k)
