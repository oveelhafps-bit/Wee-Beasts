# retrato da carta com cenário do elemento, a partir dos MESMOS modelos que andam no vale,
# com material de volume, luz de contorno, fundo desfocado e o filtro Kuwahara (pincelada) do compositor. 768 px.
# blender -b --factory-startup -P retrato_cena.py -- <criaturas.py> <render_feiticos.py> <natureza_glb> <saida> [chaves]
import bpy, sys, os, math, random
from mathutils import Vector, Euler, noise
ARGS = sys.argv[sys.argv.index("--") + 1:]
fonte = open(ARGS[0], encoding="utf-8").read(); sys.argv = ["x", "--", ARGS[3]]
exec(compile(fonte[:fonte.index("for k, f in CRIATURAS.items():")], "criaturas_base", "exec"))
NAT = ARGS[2]; OUT = ARGS[3]; SO = ARGS[4].split(",") if len(ARGS) > 4 else None
f3 = open(ARGS[1], encoding="utf-8").read(); esp = {"bpy": bpy, "math": math, "random": random, "Vector": Vector, "os": os, "sys": sys}
exec(compile(f3[f3.index("def lin("):f3.index("CENAS = {")], "feiticos_base", "exec"), esp)
esp["chao"] = lambda raio, cor: None
FEITICOS = {n: esp[n] for n in ("geiser", "enraizar", "trovoada", "seiva", "maremoto")}

def toon(nome, hx, emis=0.0):            # troca o sombreado chapado por um com volume, relevo fino e um pouco de luz por dentro
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    c = lin(hx); b.inputs["Roughness"].default_value = 0.5
    tc = nt.nodes.new("ShaderNodeTexCoord"); ru = nt.nodes.new("ShaderNodeTexNoise"); ru.inputs["Scale"].default_value = 5.0; ru.inputs["Detail"].default_value = 6
    nt.links.new(tc.outputs["Object"], ru.inputs["Vector"])
    rp = nt.nodes.new("ShaderNodeValToRGB"); e = rp.color_ramp.elements
    e[0].position = 0.3; e[0].color = (c[0] * 0.55, c[1] * 0.55, c[2] * 0.68, 1); e[1].position = 0.65; e[1].color = (min(1, c[0] * 1.15), min(1, c[1] * 1.15), min(1, c[2] * 1.1), 1)
    nt.links.new(ru.outputs["Fac"], rp.inputs["Fac"]); nt.links.new(rp.outputs["Color"], b.inputs["Base Color"])
    bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.25; bp.inputs["Distance"].default_value = 0.05
    nt.links.new(ru.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    try: b.inputs["Subsurface Weight"].default_value = 0.12; b.inputs["Subsurface Radius"].default_value = (0.3, 0.2, 0.15)
    except Exception: pass
    if emis:
        b.inputs["Emission Color"].default_value = c; b.inputs["Emission Strength"].default_value = emis * 1.5
    return m

# cenário de cada elemento: cor do céu (perto do horizonte, alto), chão, luz de contorno, luz principal, faíscas, modelos do fundo
CENARIO = {
    "eletrico": ("8a5fd0", "1c1440", "4a3f78", "ffe04d", "fff0b0", "fff27a", ["Dead Tree", "Rock Medium"]),
    "planta": ("5fae7a", "0c2a2c", "3f6a30", "c8ff7a", "fff2c8", "d8ff9a", ["Tree", "Fern", "Pine", "Plant Big"]),
    "pedra": ("7a8fb0", "141a2a", "5a4a3c", "9ad0ff", "ffd8a8", "ffcf8a", ["Rock Medium", "Rock Medium-JQxF95498B", "Rock Medium-s1OJ3bBzqc"]),
    "agua": ("38b0d0", "0a1f52", "b08a78", "8af0ff", "fff0e8", "d8fbff", ["Rock Medium", "Plant Big", "Fern"]),
    "gelo": ("bfe4f8", "2a5a9a", "9ab8d0", "bff0ff", "ffffff", "ffffff", ["Pine", "Rock Medium"]),
    "fogo": ("e8602a", "2a1024", "3a2428", "ff7a2a", "ffd0a0", "ffb04a", ["Dead Tree", "Rock Medium"]),
}
ELEM = {"zunivolt": "eletrico", "faiscol": "eletrico", "colmeia": "eletrico", "cascudo": "pedra", "rolapedra": "pedra", "dentuco": "pedra", "pedregao": "pedra", "espinheiro": "planta", "cogulinhos": "planta", "cogumago": "planta",
        "bolhuda": "agua", "coralina": "agua", "orvalha": "agua", "nevasco": "gelo", "fagulhas": "fogo", "javabrasa": "fogo", "cinzalada": "fogo", "fornalha": "fogo",
        "geiser": "agua", "maremoto": "agua", "enraizar": "planta", "seiva": "planta", "trovoada": "eletrico"}

def solido(nome, hx, rough=0.9, emis=0.0):
    m = bpy.data.materials.new(nome); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs["Base Color"].default_value = lin(hx); b.inputs["Roughness"].default_value = rough
    if emis: b.inputs["Emission Color"].default_value = lin(hx); b.inputs["Emission Strength"].default_value = emis
    return m
def neblina(m, cor, perto_d, longe_d):
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    cd = nt.nodes.new("ShaderNodeCameraData"); mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[1].default_value = perto_d; mr.inputs[2].default_value = longe_d
    em = nt.nodes.new("ShaderNodeEmission"); em.inputs[0].default_value = lin(cor); em.inputs[1].default_value = 0.7; mx = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(cd.outputs["View Distance"], mr.inputs[0]); nt.links.new(mr.outputs[0], mx.inputs[0]); nt.links.new(b.outputs[0], mx.inputs[1]); nt.links.new(em.outputs[0], mx.inputs[2]); nt.links.new(mx.outputs[0], out.inputs[0])
def traz(nome, pos, larg, tinta=None, giro=0.0):
    antes = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(NAT, nome + ".glb")); novos = [o for o in bpy.data.objects if o not in antes]
    bpy.context.view_layer.update()
    mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
    for o in novos:
        if o.type == 'MESH':
            for c in o.bound_box: w = o.matrix_world @ Vector(c); mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    s = larg / max(mx.x - mn.x, mx.y - mn.y)
    r = bpy.data.objects.new("r", None); bpy.context.scene.collection.objects.link(r)
    for o in novos:
        if o.parent is None: o.parent = r
    r.scale = (s, s, s); r.rotation_euler.z = giro; r.location = Vector(pos) - Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z)) * s

def ceu_em_degrade(perto, alto):
    w = bpy.data.worlds.new("w"); bpy.context.scene.world = w; w.use_nodes = True; nt = w.node_tree
    bg = next(n for n in nt.nodes if n.type == 'BACKGROUND')
    geo = nt.nodes.new("ShaderNodeTexCoord"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); rp = nt.nodes.new("ShaderNodeValToRGB")
    e = rp.color_ramp.elements; e[0].position = 0.02; e[0].color = lin(perto); e[1].position = 0.5; e[1].color = lin(alto)
    nt.links.new(geo.outputs["Generated"], sep.inputs[0]); nt.links.new(sep.outputs[2], rp.inputs[0]); nt.links.new(rp.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = 0.7

def pincelada(sc, tam=5):
    """filtro Kuwahara no compositor: junta as cores em pinceladas, como nas cartas pintadas"""
    ng = bpy.data.node_groups.new("comp", "CompositorNodeTree"); sc.compositing_node_group = ng
    ng.interface.new_socket("Image", in_out='OUTPUT', socket_type='NodeSocketColor')
    rl = ng.nodes.new("CompositorNodeRLayers"); ku = ng.nodes.new("CompositorNodeKuwahara"); so = ng.nodes.new("NodeGroupOutput")
    for i in ku.inputs:
        if i.name == "Size": i.default_value = tam
        if i.name == "Type":
            try: i.default_value = "Anisotropic"
            except Exception: pass
    ng.links.new(rl.outputs["Image"], ku.inputs["Image"]); ng.links.new(ku.outputs["Image"], so.inputs[0])

for k, f in list(CRIATURAS.items()) + list(FEITICOS.items()):
    if k not in ELEM or (SO and k not in SO): continue
    perto, alto, chao, borda, chave_l, fag, mods = CENARIO[ELEM[k]]
    PISCA = False; random.seed(5)
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True
    try:
        pr = bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
        for d in pr.devices: d.use = True
        sc.cycles.device = 'GPU'
    except Exception as ex: print("cpu", ex)
    sc.render.resolution_x = sc.render.resolution_y = 768
    try: sc.view_settings.view_transform = 'Standard'
    except Exception: pass
    f(); bpy.context.view_layer.update()
    mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
    for o in sc.objects:
        if o.type in ('MESH', 'CURVE'):
            for c in o.bound_box: w = o.matrix_world @ Vector(c); mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    bichos = [o for o in sc.objects if o.type in ('MESH', 'CURVE')]
    alt = mx.z - mn.z; larg = mx.x - mn.x; tam = max(alt, larg * 0.9)
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, mn.z)); g = bpy.context.object; mc = solido("chao", chao); neblina(mc, perto, 2.4 * tam, 5.5 * tam); g.data.materials.append(mc)
    sub = g.modifiers.new("s", "SUBSURF"); sub.subdivision_type = 'SIMPLE'; sub.levels = sub.render_levels = 6
    tx = bpy.data.textures.new("n", 'CLOUDS'); tx.noise_scale = 2.5; dp = g.modifiers.new("d", "DISPLACE"); dp.texture = tx; dp.strength = 0.16 * tam; dp.mid_level = 0.62
    laje_m = solido("laje", chao); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z - 0.1 * tam)); lj = bpy.context.object
    for v in lj.data.vertices: v.co *= 1 + 0.14 * noise.noise(v.co * 1.7); v.co.z = min(v.co.z, 0.85)
    lj.scale = (0.78 * tam, 0.62 * tam, 0.13 * tam); lj.data.materials.append(laje_m)
    for i in range(11):                   # fundo e laterais com o cenário do elemento
        lado = -1 if i % 2 else 1
        traz(random.choice(mods), (lado * random.uniform(0.75, 2.6) * tam, random.uniform(1.6, 5.0) * tam, mn.z - 0.05), random.uniform(0.8, 1.9) * tam, giro=random.uniform(0, 6))
    for m in list(bpy.data.materials):      # o cenário do fundo também some na neblina
        if m.use_nodes and m.name.split(".")[0] in ("Leaves_Pine", "Leaves_NormalTree", "Leaves_TwistedTree", "Bark_DeadTree", "Bark_NormalTree", "Bark_TwistedTree", "Rocks", "Rocks_Desert"):
            try: neblina(m, perto, 2.6 * tam, 8.0 * tam)
            except StopIteration: pass
    fm = solido("fag", fag, emis=2.2)
    cl = bpy.data.objects.new("cl", bpy.data.lights.new("cl", 'POINT')); sc.collection.objects.link(cl); cl.location = (0.1 * tam, 1.9 * tam, mn.z + 0.7 * tam); cl.data.color = lin(perto)[:3]; cl.data.energy = 160 * tam * tam; cl.data.shadow_soft_size = 0.6 * tam
    for i in range(40):                   # faíscas, bolhas ou pólen no ar
        s = random.uniform(0.004, 0.014) * tam
        bola(Vector((random.uniform(-1.3, 1.3) * tam, random.uniform(-0.6, 2.5) * tam, mn.z + random.uniform(0.05, 1.7) * tam)), (s, s, s), fm, n=0)
    ceu_em_degrade(perto, alto)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 55
    alvo = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z + alt * 0.47)); d = Vector((0.38, -1.0, 0.16)).normalized()
    corpo = [o.matrix_world @ Vector(c) for o in bichos for c in o.bound_box]
    from bpy_extras.object_utils import world_to_camera_view
    dist = 3.0 * tam
    for _ in range(6):                    # aproxima até a fera ocupar 86% do quadro
        cam.location = alvo + d * dist; cam.rotation_euler = (alvo - cam.location).to_track_quat('-Z', 'Y').to_euler(); bpy.context.view_layer.update()
        ps = [world_to_camera_view(sc, cam, q) for q in corpo]; x0, x1 = min(p.x for p in ps), max(p.x for p in ps); y0, y1 = min(p.y for p in ps), max(p.y for p in ps)
        dist *= max(x1 - x0, y1 - y0) / 0.86
        meio = Vector(((x0 + x1) / 2 - 0.5, (y0 + y1) / 2 - 0.53)); alvo = alvo + cam.matrix_world.to_3x3() @ Vector((meio.x, meio.y, 0)) * dist * 36 / 55
    cam.location = alvo + d * dist; cam.rotation_euler = (alvo - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cam.data.dof.use_dof = True; cam.data.dof.focus_distance = (alvo - cam.location).length - 0.3 * tam; cam.data.dof.aperture_fstop = 1.1 / max(0.6, tam / 2)
    def luz_area(pos, cor, forca, t):
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", 'AREA')); sc.collection.objects.link(l); l.data.color = lin(cor)[:3]; l.data.energy = forca * tam * tam; l.data.size = t * tam
        l.location = alvo + Vector(pos) * tam; l.rotation_euler = (alvo - l.location).to_track_quat('-Z', 'Y').to_euler()
    luz_area((-1.3, -1.6, 1.5), chave_l, 48, 1.2); luz_area((1.6, 1.2, 1.1), borda, 120, 0.7); luz_area((-1.7, 1.3, 0.8), borda, 90, 0.7); luz_area((0.8, -1.8, 0.1), "8090c0", 12, 1.5)
    pincelada(sc)
    sc.render.filepath = os.path.join(OUT, k + ".png"); bpy.ops.render.render(write_still=True); print("OK", k)
