# Renderiza o baú de prêmio (Fantasy Props MegaKit, Quaternius, CC0): fechado e aberto com moedas e brilho.
# blender -b --factory-startup -P ferramentas/render_bau.py -- <pasta_gltf_objetos> <saida_pasta>
import bpy, sys, os, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
KIT, OUT = a[0], a[1]
def lin(h): return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)
for aberto in (False, True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = e; break
        except TypeError: pass
    sc.render.resolution_x = sc.render.resolution_y = 512; sc.render.film_transparent = True
    try: sc.view_settings.view_transform = 'Standard'
    except TypeError: pass
    bpy.ops.import_scene.gltf(filepath=os.path.join(KIT, "Chest_Wood.gltf"))
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and not o.data.materials: bpy.data.objects.remove(o, do_unlink=True)
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    print("ossos", [b.name for b in arm.pose.bones])
    tampa = arm.pose.bones["Chest_Top"]; tampa.rotation_mode = 'XYZ'
    tampa.rotation_euler = (math.radians(float(os.environ.get("ANG_ABERTO" if aberto else "ANG_FECHADO", "0"))), 0, 0)
    bpy.context.view_layer.update()
    if aberto:
        if os.path.exists(os.path.join(KIT, "Coin_Pile.gltf")):
            antes = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.join(KIT, "Coin_Pile.gltf"))
            novos = [o for o in bpy.data.objects if o not in antes]
            for o in novos:
                if o.parent is None: o.scale = (0.9, 0.9, 0.9); o.location = (0, 0, 0.35)
        brilho = bpy.data.materials.new("brilho"); brilho.use_nodes = True
        b = next(n for n in brilho.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        b.inputs["Base Color"].default_value = lin("ffd966"); b.inputs["Emission Color"].default_value = lin("ffcf4a"); b.inputs["Emission Strength"].default_value = 3
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.25, location=(0, 0, 0.55)); s = bpy.context.object; s.scale = (1.3, 0.7, 0.25); s.data.materials.append(brilho)
        l = bpy.data.objects.new("dentro", bpy.data.lights.new("dentro", 'POINT')); l.data.energy = 120; l.data.color = (1, 0.8, 0.35); l.location = (0, 0, 0.9); sc.collection.objects.link(l)
    bpy.context.view_layer.update()
    mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
    for o in bpy.data.objects:
        if o.type == 'MESH':
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c); mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    ctr = (mn + mx) / 2; size = max(mx - mn)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = size * 1.25
    d = Vector((0.55, -1.0, 0.7)).normalized(); cam.location = ctr + d * size * 5
    cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    for nome, en, rot in (("chave", 4.5, (45, 0, 30)), ("contra", 2.5, (-50, 0, 190))):
        l = bpy.data.objects.new(nome, bpy.data.lights.new(nome, 'SUN')); l.data.energy = en
        l.rotation_euler = tuple(math.radians(x) for x in rot); sc.collection.objects.link(l)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[1].default_value = 0.8
    sc.render.filepath = os.path.join(OUT, "bau_aberto.png" if aberto else "bau.png")
    bpy.ops.render.render(write_still=True)
    print("OK", aberto)
