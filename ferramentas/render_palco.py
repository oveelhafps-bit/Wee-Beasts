# a mesma arena de ferramentas/render_arena.py, com câmera inclinada (40 graus), margem de 5 casas
# de cada lado e 1 em cima e embaixo, campo calmo e claro no meio e mata fechada nas bordas.
# blender -b --factory-startup -P render_arena.py -- <pasta_natureza_glb> <saida_png> <tema> [px por casa]
import bpy, sys, os, math, random
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:]
NAT, SAIDA, TEMA = a[0], a[1], a[2]
PX = int(a[3]) if len(a) > 3 else 40
W, H = 18.0, 32.0
FY0, FY1 = 15.0, 17.0
MX, MY = 5.0, 1.0                     # margem fora da arena, em casas
T_CAM = math.radians(0)               # no palco a câmera é de perspectiva: o chão fica na medida normal
K = 1.0 / math.cos(T_CAM)             # o chão estica em y para a grade do jogo continuar quadrada na imagem

def lin(h):
    return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)

TEMAS = {
    "vale": {"chao": ["4f8f38", "5f9f42", "74b24e"], "borda": "2c5a2a", "trilha": "c09a62", "agua": "1c7c8c", "brilho_agua": "5fe6dc", "pedra": "8d968f", "ponte": "9a6a40",
             "ajuste": {}, "arvores": ["Pine", "Tree", "Pine", "Tree"], "beira": ["Bush with Flowers", "Fern", "Plant Big", "Rock Medium", "Bush with Flowers"], "miudos": ["Grass", "Grass Wispy", "Clover", "Flower Single", "Grass"], "sol": (1.0, 0.95, 0.84), "laje": "b4bab0"},
    "vulcao": {"chao": ["5a3d36", "6d4a3e", "835a48"], "borda": "2e1f1e", "trilha": "3a2c2c", "agua": "c8360e", "brilho_agua": "ffb03a", "pedra": "6a5650", "ponte": "6a5a54",
               "ajuste": {"Leaves": (0.0, 0.3, 0.45), "Grass": (0.02, 0.5, 0.6), "Bark": (0.0, 0.5, 0.5), "Rocks": (0.0, 0.6, 0.6), "PathRocks": (0.0, 0.6, 0.6)},
               "arvores": ["Dead Tree", "Dead Tree-CD4edbPSGm", "Twisted Tree", "Dead Tree-MlmK5488ou"], "beira": ["Rock Medium", "Rock Medium-JQxF95498B", "Rock Medium-s1OJ3bBzqc"], "miudos": ["Pebble Round", "Pebble Square"], "sol": (1.0, 0.82, 0.66), "laje": "8a6e64"},
    "pantano": {"chao": ["4c7258", "5a8060", "6c9068"], "borda": "24403a", "trilha": "9a8866", "agua": "3a2f8a", "brilho_agua": "a88aff", "pedra": "7f8c80", "ponte": "7d6348",
                "ajuste": {"Leaves": (-0.05, 0.75, 0.8), "Grass": (-0.04, 0.8, 0.85), "Flowers": (0.25, 0.9, 0.9)},
                "arvores": ["Twisted Tree", "Twisted Tree-7PDBpElkQr", "Dead Tree"], "beira": ["Fern", "Plant Big", "Bush with Flowers", "Rock Medium", "Mushroom Laetiporus"], "miudos": ["Fern", "Mushroom", "Grass Wispy", "Clover"], "sol": (0.9, 0.88, 1.0), "laje": "9ca898"},
    "neve": {"chao": ["7f9cb4", "90acc2", "a6bed0"], "borda": "7f9ab4", "trilha": "5f7694", "agua": "3f8fc4", "brilho_agua": "b4e8ff", "pedra": "93a4b6", "ponte": "8a7060",
             "ajuste": {"Leaves": (0.05, 0.45, 1.0), "Grass": (0.05, 0.2, 1.5), "Bark": (0.0, 0.7, 0.9)},
             "arvores": ["Pine", "Pine-699sFuLCN2", "Pine-79gmlLnweB"], "beira": ["Rock Medium", "Pine", "Rock Medium-JQxF95498B"], "miudos": ["Grass Wispy", "Pebble Round"], "sol": (0.98, 0.98, 1.0), "laje": "c2d0dc"},
}
T = TEMAS[TEMA]
random.seed({"vale": 11, "vulcao": 22, "pantano": 33, "neve": 44}[TEMA])

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
    try:
        sc.render.engine = e; break
    except TypeError:
        pass
sc.render.resolution_x, sc.render.resolution_y = 1080, 1920
try: sc.view_settings.view_transform = 'Standard'
except TypeError: pass
col = sc.collection

def P(x, y, z=0.0):
    return Vector((x, -y * K, z))

def mat(nome, hx, rough=0.85, emis=0.0, emis_cor=None):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs["Base Color"].default_value = lin(hx); b.inputs["Roughness"].default_value = rough
    if emis:
        b.inputs["Emission Color"].default_value = lin(emis_cor or hx); b.inputs["Emission Strength"].default_value = emis
    return m

def mat_ruido(nome, cores, escala=0.6, rough=0.9, borda=None):
    """chão com manchas grandes e suaves; perto da borda da arena escurece para a cor da mata"""
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs["Roughness"].default_value = rough
    try: b.inputs["Specular IOR Level"].default_value = 0.1
    except Exception: pass
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    ru = nt.nodes.new("ShaderNodeTexNoise"); ru.inputs["Scale"].default_value = escala; ru.inputs["Detail"].default_value = 3
    rampa = nt.nodes.new("ShaderNodeValToRGB")
    el = rampa.color_ramp.elements
    el[0].position = 0.32; el[0].color = lin(cores[0]); el[1].position = 0.68; el[1].color = lin(cores[-1])
    if len(cores) > 2:
        meio = el.new(0.5); meio.color = lin(cores[1])
    nt.links.new(geo.outputs["Position"], ru.inputs["Vector"])
    nt.links.new(ru.outputs["Fac"], rampa.inputs["Fac"])
    sai = rampa.outputs["Color"]
    if borda:
        sep = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(geo.outputs["Position"], sep.inputs[0])
        d = nt.nodes.new("ShaderNodeMath"); d.operation = 'SUBTRACT'; d.inputs[1].default_value = W / 2; nt.links.new(sep.outputs[0], d.inputs[0])
        ab = nt.nodes.new("ShaderNodeMath"); ab.operation = 'ABSOLUTE'; nt.links.new(d.outputs[0], ab.inputs[0])
        mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs["From Min"].default_value = W / 2 - 1.2; mr.inputs["From Max"].default_value = W / 2 + 1.8
        nt.links.new(ab.outputs[0], mr.inputs[0])
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'; nt.links.new(mr.outputs[0], mix.inputs[0])
        nt.links.new(sai, mix.inputs[6]); mix.inputs[7].default_value = lin(borda); sai = mix.outputs[2]
    nt.links.new(sai, b.inputs["Base Color"])
    return m

def poe(o, m):
    o.data.materials.clear(); o.data.materials.append(m)

MODELOS = {}
def ajusta_materiais():
    for m in bpy.data.materials:
        if not m.use_nodes or m.get("ajustado"): continue
        nome = m.name
        aj = next((v for k, v in T["ajuste"].items() if nome.startswith(k) or k in nome), None)
        m["ajustado"] = 1
        if not aj: continue
        nt = m.node_tree
        b = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not b or not b.inputs["Base Color"].is_linked: continue
        lk = b.inputs["Base Color"].links[0]
        hs = nt.nodes.new("ShaderNodeHueSaturation")
        hs.inputs["Hue"].default_value = 0.5 + aj[0]; hs.inputs["Saturation"].default_value = aj[1]; hs.inputs["Value"].default_value = aj[2]
        nt.links.new(lk.from_socket, hs.inputs["Color"]); nt.links.new(hs.outputs["Color"], b.inputs["Base Color"])

def modelo(nome):
    if nome in MODELOS: return MODELOS[nome]
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(NAT, nome + ".glb"))
    novos = [o for o in bpy.data.objects if o not in antes]
    malhas = [o for o in novos if o.type == 'MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for o in malhas: o.select_set(True)
    bpy.context.view_layer.objects.active = malhas[0]
    bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(malhas) > 1: bpy.ops.object.join()
    base = bpy.context.view_layer.objects.active
    for o in novos:
        if o != base and o.name in bpy.data.objects: bpy.data.objects.remove(o, do_unlink=True)
    zs = [v.co.z for v in base.data.vertices]; xs = [v.co.x for v in base.data.vertices]; ys = [v.co.y for v in base.data.vertices]
    cx, cy, z0 = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)
    for v in base.data.vertices: v.co -= Vector((cx, cy, z0))
    base.location = (0, 0, 0)
    alt = max(zs) - z0; larg = max(max(xs) - min(xs), max(ys) - min(ys))
    col.objects.unlink(base) if base.name in col.objects else None
    ajusta_materiais()
    MODELOS[nome] = (base.data, alt, larg)
    return MODELOS[nome]

def poe_modelo(nome, x, y, larg_alvo, rot=None, z=0.0):
    me, alt, larg = modelo(nome)
    o = bpy.data.objects.new(nome, me); col.objects.link(o)
    s = larg_alvo / larg
    o.scale = (s, s, s); o.location = P(x, y, z)
    o.rotation_euler.z = rot if rot is not None else random.uniform(0, math.tau)
    return o

def plano(nome, x0, y0, x1, y1, z, m):
    bpy.ops.mesh.primitive_plane_add(size=1, location=P((x0 + x1) / 2, (y0 + y1) / 2, z))
    o = bpy.context.object; o.name = nome; o.scale = (x1 - x0, (y1 - y0) * K, 1); poe(o, m); return o

chao = mat_ruido("chao", T["chao"], 0.16, borda=T["borda"])
plano("chao_cima", -9, -8, W + 9, FY0, 0, chao)
plano("chao_baixo", -9, FY1, W + 9, H + 8, 0, chao)
plano("leito", -9, FY0 - 0.2, W + 9, FY1 + 0.2, -0.6, mat("leito", T["agua"], 0.9))
agua = mat("agua", T["agua"], rough=0.35, emis=0.9 if TEMA == "vulcao" else 0.25, emis_cor=T["agua"])
plano("agua", -9, FY0 - 0.1, W + 9, FY1 + 0.1, -0.22, agua)
# espuma: manchas alongadas mais claras, em vez das faixas retas de ponta a ponta
esp = mat("espuma", T["brilho_agua"], 0.5, emis=0.7, emis_cor=T["brilho_agua"])
for i in range(70):
    x = random.uniform(-6, W + 6); y = random.uniform(FY0 + 0.25, FY1 - 0.15)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=P(x, y, -0.21))
    o = bpy.context.object; o.scale = (random.uniform(0.25, 0.9), random.uniform(0.03, 0.07), 0.01); poe(o, esp)
for yb in (FY0 + 0.12, FY1 - 0.02):      # espuma encostada na margem
    x = -6
    while x < W + 6:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, location=P(x, yb + random.uniform(-0.03, 0.03), -0.2))
        o = bpy.context.object; o.scale = (random.uniform(0.2, 0.5), random.uniform(0.05, 0.1), 0.01); poe(o, esp)
        x += random.uniform(0.3, 0.7)
parede = mat("margem", T["pedra"], 0.9)
for yb, sinal in ((FY0, 1), (FY1, -1)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=P(W / 2, yb + 0.05 * sinal, -0.32))
    o = bpy.context.object; o.scale = (W + 18, 0.25, 0.6); poe(o, parede)
    x = -5.5
    while x < W + 5.5:
        if abs(x - 3.5) > 1.4 and abs(x - 14.5) > 1.4:
            poe_modelo("Rock Medium", x, yb + 0.02 * sinal, random.uniform(0.5, 0.9), z=-0.2)
        x += random.uniform(0.6, 1.0)

terra = mat_ruido("terra", [T["trilha"], T["trilha"]], 2.0)
def trilha(pts, larg=1.7):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        d = math.hypot(x1 - x0, y1 - y0); n = max(2, int(d / 0.3))
        for i in range(n + 1):
            t = i / n
            bpy.ops.mesh.primitive_cylinder_add(radius=larg / 2 * random.uniform(0.95, 1.05), depth=0.04, vertices=24,
                                                location=P(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 0.015))
            poe(bpy.context.object, terra)
        for i in range(int(d / 1.6)):
            t = random.random()
            poe_modelo(random.choice(["Rock Path Round Small", "Rock Path Round Thin", "Rock Path Square Smal"]),
                       x0 + (x1 - x0) * t + random.uniform(-0.4, 0.4), y0 + (y1 - y0) * t + random.uniform(-0.4, 0.4), random.uniform(0.4, 0.6), z=0.02)
for yC, yT, yP in ((29, 25.5, FY1 + 0.3), (3, 6.5, FY0 - 0.3)):
    for x in (3.5, 14.5):
        trilha([(9, yC), (x, yT), (x, yP)])

def mat_lajes(nome, claro, escuro):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs["Roughness"].default_value = 0.85
    tc = nt.nodes.new("ShaderNodeTexCoord")
    vo = nt.nodes.new("ShaderNodeTexVoronoi"); vo.feature = 'DISTANCE_TO_EDGE'; vo.inputs["Scale"].default_value = 1.5
    rampa = nt.nodes.new("ShaderNodeValToRGB"); el = rampa.color_ramp.elements
    el[0].position = 0.02; el[0].color = lin(escuro); el[1].position = 0.06; el[1].color = lin(claro)
    nt.links.new(tc.outputs["Object"], vo.inputs["Vector"])
    nt.links.new(vo.outputs["Distance"], rampa.inputs["Fac"])
    nt.links.new(rampa.outputs["Color"], b.inputs["Base Color"])
    return m
laje = mat_lajes("laje", T["laje"], T["pedra"])
aro = mat("aro", T["pedra"], 0.7)
def base(x, y, r):
    bpy.ops.mesh.primitive_cylinder_add(radius=r + 0.18, depth=0.3, vertices=48, location=P(x, y, 0.08)); poe(bpy.context.object, aro)
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=0.36, vertices=48, location=P(x, y, 0.12)); poe(bpy.context.object, laje)
    for k in range(9):
        ang = k / 9 * math.tau
        me = poe_modelo("Pebble Round", x, y, random.uniform(0.3, 0.5)); me.location += Vector((math.cos(ang) * (r + 0.4), math.sin(ang) * (r + 0.4), 0))
for y in (6.5, 25.5):
    for x in (3.5, 14.5): base(x, y + 0.35, 1.45)
for y in (3, 29): base(9, y + 0.35, 1.95)

madeira = mat("madeira", T["ponte"], 0.8)
madeira2 = mat("madeira2", T["ponte"], 0.8)
for x in (3.5, 14.5):
    for i in range(9):
        y = FY0 - 0.55 + i * 0.39
        bpy.ops.mesh.primitive_cube_add(size=1, location=P(x + random.uniform(-0.04, 0.04), y, 0.12))
        o = bpy.context.object; o.scale = (2.3, 0.45, 0.14); o.rotation_euler.z = random.uniform(-0.02, 0.02); poe(o, madeira)
        bv = o.modifiers.new("c", "BEVEL"); bv.width = 0.03
    for lado in (-1.2, 1.2):
        bpy.ops.mesh.primitive_cube_add(size=1, location=P(x + lado, (FY0 + FY1) / 2, 0.42))
        o = bpy.context.object; o.scale = (0.16, 3.7 * K, 0.14); poe(o, madeira2)
        for yy in (FY0 - 0.7, (FY0 + FY1) / 2, FY1 + 0.7):
            bpy.ops.mesh.primitive_cube_add(size=1, location=P(x + lado, yy, 0.3)); o = bpy.context.object; o.scale = (0.24, 0.24, 0.62); poe(o, madeira2)

def livre(x, y, folga=0.0):
    if FY0 - 0.9 - folga < y < FY1 + 0.9 + folga: return False
    for bx, by, r in ((3.5, 6.5, 2.2), (14.5, 6.5, 2.2), (3.5, 25.5, 2.2), (14.5, 25.5, 2.2), (9, 3, 2.8), (9, 29, 2.8)):
        if math.hypot(x - bx, y - by) < r + folga: return False
    for yC, yT, yP in ((29, 25.5, FY1), (3, 6.5, FY0)):
        for lx in (3.5, 14.5):
            if abs(x - lx) < 1.3 + folga and min(yT, yP) - 0.5 < y < max(yT, yP) + 0.5: return False
            ax, ay, bx2, by2 = 9, yC, lx, yT
            t = max(0, min(1, ((x - ax) * (bx2 - ax) + (y - ay) * (by2 - ay)) / ((bx2 - ax) ** 2 + (by2 - ay) ** 2)))
            if math.hypot(x - (ax + (bx2 - ax) * t), y - (ay + (by2 - ay) * t)) < 1.3 + folga: return False
    return True

# mata fechada fora da arena, em três fileiras; a de dentro é baixa (moita e pedra) para não tapar o jogo
for lado, sg in ((0, -1), (W, 1)):
    for fila, (dist, passo, lmin, lmax) in enumerate(((0.35, 1.5, 1.2, 1.7), (1.9, 1.7, 2.2, 3.0), (3.7, 1.8, 2.6, 3.4))):
        y = -3.0
        while y < H + 6:
            if not (FY0 - 1.0 < y < FY1 + 1.2):
                nome = random.choice(T["beira"] if fila == 0 else T["arvores"])
                if fila == 0 and random.random() < 0.3:
                    y += random.uniform(0.8, 1.4); continue
                poe_modelo(nome, lado + sg * (dist + random.uniform(-0.45, 0.35)), y, random.uniform(lmin, lmax))
            y += random.uniform(passo * 0.8, passo * 1.2)
# miudezas: poucas no campo, muitas perto da borda
for i in range(900):
    x, y = random.uniform(0.2, W - 0.2), random.uniform(0.0, H)
    perto = min(x, W - x)
    if not livre(x, y): continue
    if random.random() > (0.95 if perto < 1.2 else (0.35 if perto < 2.2 else 0.10)): continue
    nome = random.choice(T["miudos"])
    tam = {"Grass": 0.6, "Grass Wispy": 0.65, "Flower Single": 0.35, "Clover": 0.35, "Mushroom": 0.3, "Pebble Round": 0.35, "Pebble Square": 0.3, "Fern": 0.9}.get(nome, 0.45)
    poe_modelo(nome, x, y, tam * random.uniform(0.8, 1.3))

CEU = {"vale": ("8fd0f0", "6fae9a", "5a8f7a"), "vulcao": ("4a2630", "3a2028", "2e1a20"), "pantano": ("5f6fa8", "4a5a78", "3c4a60"), "neve": ("b8dcf4", "a4c4dc", "8fb0cc")}[TEMA]
for fila in range(3):
    x = -14.0
    while x < W + 14:
        nome = random.choice(T["arvores"]); poe_modelo(nome, x, -4.5 - fila * 2.2 + random.uniform(-0.5, 0.5), random.uniform(3.0, 4.6)); x += random.uniform(1.4, 2.2)
for i in range(11):
    bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=random.uniform(9, 15), radius2=0.6, depth=random.uniform(11, 20), location=P(-34 + i * 8.5 + random.uniform(-2, 2), -44 - (i % 3) * 7, 3))
    o = bpy.context.object; o.rotation_euler.z = random.uniform(0, 3); poe(o, mat("morro%d" % i, CEU[1 + i % 2], 1.0, emis=0.35, emis_cor=CEU[0]))
for lado in (-1, 1):
    for i in range(26):
        poe_modelo(random.choice(T["arvores"]), W / 2 + lado * random.uniform(W / 2 + 5.5, W / 2 + 13), random.uniform(-4, H + 2), random.uniform(3.0, 4.4))
sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", 'SUN')); col.objects.link(sol)
sol.data.energy = 3.0; sol.data.color = T["sol"]; sol.data.angle = math.radians(8)
sol.rotation_euler = (math.radians(42), math.radians(-12), math.radians(-30))
w = bpy.data.worlds.new("ceu"); sc.world = w; w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND')
bg.inputs[0].default_value = lin(CEU[0]); bg.inputs[1].default_value = 0.95
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); col.objects.link(cam); sc.camera = cam
cam.data.type = 'PERSP'; cam.data.lens = 42; cam.data.clip_end = 400
cam.location = P(W / 2, 36.0, 10.0)
cam.rotation_euler = (P(W / 2, 8.45, 0.0) - cam.location).to_track_quat('-Z', 'Y').to_euler()
try: sc.eevee.use_shadows = True
except Exception: pass
for attr, val in (("use_gtao", True), ("gtao_distance", 0.8), ("use_raytracing", True), ("taa_render_samples", 32)):
    try: setattr(sc.eevee, attr, val)
    except Exception: pass
sc.render.filepath = SAIDA
bpy.ops.render.render(write_still=True)
print("OK", TEMA)
