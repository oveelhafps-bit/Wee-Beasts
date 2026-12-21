# Monta a arena 3D com o kit de natureza da Quaternius (CC0) e renderiza o fundo de cima (720x1280).
# A arena do jogo mede 18 x 32: x para a direita, y para baixo. No Blender: (x, -y, z).
# Rio entre y=15 e y=17; pontes em x=3,5 e x=14,5; totens em (3,5 / 14,5, 6,5 e 25,5); Corações em (9, 3) e (9, 29).
# blender -b --factory-startup -P ferramentas/render_arena.py -- <pasta_natureza_glb> <saida_png> <tema>
import bpy, sys, os, math, random
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:]
NAT, SAIDA, TEMA = a[0], a[1], a[2]
W, H = 18.0, 32.0
FY0, FY1 = 15.0, 17.0

def lin(h):
    return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)

# cada tema: cores do chão, da trilha, da água, das pedras e ajuste (tom, saturação, brilho) dos materiais do kit
TEMAS = {
    "vale": {"chao": ["28501f", "33622a", "427632"], "trilha": "7a6440", "agua": "0e3a44", "brilho_agua": "3fd8c8", "pedra": "6e7672", "ponte": "6a4a2e",
             "ajuste": {}, "arvores": ["Pine", "Bush", "Bush with Flowers", "Pine", "Tree"], "miudos": ["Grass", "Grass", "Grass Wispy", "Grass Wispy", "Tall Grass", "Flower Group", "Flower Single", "Clover", "Mushroom", "Pebble Round", "Plant"], "sol": (1.0, 0.96, 0.88)},
    "vulcao": {"chao": ["2a201e", "3a2a24", "4c3226"], "trilha": "1e1a1a", "agua": "8a1e08", "brilho_agua": "ff8a2a", "pedra": "5a4a46", "ponte": "4a4442",
               "ajuste": {"Leaves": (0.0, 0.3, 0.45), "Grass": (0.02, 0.5, 0.6), "Bark": (0.0, 0.5, 0.4), "Rocks": (0.0, 0.6, 0.55), "PathRocks": (0.0, 0.6, 0.5)},
               "arvores": ["Dead Tree", "Rock Medium", "Dead Tree", "Twisted Tree"], "miudos": ["Pebble Round", "Pebble Square", "Rock Path Round Small", "Grass Wispy"], "sol": (1.0, 0.8, 0.65)},
    "pantano": {"chao": ["2e4436", "3a5038", "4a5c36"], "trilha": "6a5e48", "agua": "1e3a36", "brilho_agua": "8a6aff", "pedra": "6a7468", "ponte": "5a4632",
                "ajuste": {"Leaves": (-0.05, 0.75, 0.7), "Grass": (-0.04, 0.8, 0.75), "Flowers": (0.25, 0.9, 0.9)},
                "arvores": ["Twisted Tree", "Dead Tree", "Bush", "Twisted Tree"], "miudos": ["Fern", "Mushroom", "Mushroom Laetiporus", "Grass Wispy", "Clover", "Plant Big"], "sol": (0.85, 0.85, 1.0)},
    "neve": {"chao": ["c6d8e2", "d8e6ee", "e8f2f6"], "trilha": "8a96a6", "agua": "3a7aa0", "brilho_agua": "9adcff", "pedra": "8a98a6", "ponte": "6a5a50",
             "ajuste": {"Leaves": (0.05, 0.45, 0.85), "Grass": (0.05, 0.2, 1.4), "Bark": (0.0, 0.7, 0.8)},
             "arvores": ["Pine", "Pine", "Rock Medium", "Pine"], "miudos": ["Grass Wispy", "Grass Wispy", "Grass", "Pebble Round"], "sol": (0.95, 0.97, 1.0)},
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
sc.render.resolution_x, sc.render.resolution_y = 720, 1280
try: sc.view_settings.view_transform = 'Standard'
except TypeError: pass
col = sc.collection

def P(x, y, z=0.0):
    return Vector((x, -y, z))

def mat(nome, hx, rough=0.85, emis=0.0, emis_cor=None):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs["Base Color"].default_value = lin(hx); b.inputs["Roughness"].default_value = rough
    if emis:
        b.inputs["Emission Color"].default_value = lin(emis_cor or hx); b.inputs["Emission Strength"].default_value = emis
    return m

def mat_ruido(nome, cores, escala=0.6, rough=0.9):
    """chão com manchas: ruído -> rampa entre as cores do tema"""
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs["Roughness"].default_value = rough
    tc = nt.nodes.new("ShaderNodeTexCoord")
    ru = nt.nodes.new("ShaderNodeTexNoise"); ru.inputs["Scale"].default_value = escala; ru.inputs["Detail"].default_value = 6
    rampa = nt.nodes.new("ShaderNodeValToRGB")
    el = rampa.color_ramp.elements
    el[0].position = 0.3; el[0].color = lin(cores[0]); el[1].position = 0.7; el[1].color = lin(cores[-1])
    if len(cores) > 2:
        meio = el.new(0.5); meio.color = lin(cores[1])
    nt.links.new(tc.outputs["Object"], ru.inputs["Vector"])
    nt.links.new(ru.outputs["Fac"], rampa.inputs["Fac"])
    nt.links.new(rampa.outputs["Color"], b.inputs["Base Color"])
    return m

def poe(o, m):
    o.data.materials.clear(); o.data.materials.append(m)

# ---------- modelos do kit: importa uma vez, junta num objeto, depois duplica ligado ----------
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
    # pé do modelo na origem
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

# ---------- chão ----------
def plano(nome, x0, y0, x1, y1, z, m):
    bpy.ops.mesh.primitive_plane_add(size=1, location=P((x0 + x1) / 2, (y0 + y1) / 2, z))
    o = bpy.context.object; o.name = nome; o.scale = (x1 - x0, y1 - y0, 1); poe(o, m); return o

chao = mat_ruido("chao", T["chao"], 0.35)
plano("chao_cima", -4, -4, W + 4, FY0, 0, chao)
plano("chao_baixo", -4, FY1, W + 4, H + 4, 0, chao)
# leito do rio, mais escuro, e a água
plano("leito", -4, FY0 - 0.2, W + 4, FY1 + 0.2, -0.6, mat("leito", T["agua"], 0.9))
agua = mat("agua", T["agua"], rough=0.08, emis=0.9 if TEMA == "vulcao" else 0.07, emis_cor=T["brilho_agua"])
plano("agua", -4, FY0 - 0.1, W + 4, FY1 + 0.1, -0.25, agua)
_nt = agua.node_tree; _b = next(n for n in _nt.nodes if n.type == 'BSDF_PRINCIPLED')
_ru = _nt.nodes.new("ShaderNodeTexNoise"); _ru.inputs["Scale"].default_value = 1.6; _ru.inputs["Detail"].default_value = 8
_tc = _nt.nodes.new("ShaderNodeTexCoord"); _nt.links.new(_tc.outputs["Object"], _ru.inputs["Vector"])
_mp = _nt.nodes.new("ShaderNodeMapping"); _mp.inputs["Scale"].default_value = (0.35, 2.2, 1)
_nt.links.new(_tc.outputs["Object"], _mp.inputs["Vector"]); _nt.links.new(_mp.outputs["Vector"], _ru.inputs["Vector"])
_rp = _nt.nodes.new("ShaderNodeValToRGB"); _e = _rp.color_ramp.elements
_e[0].position = 0.45; _e[0].color = lin(T["agua"]); _e[1].position = 0.62; _e[1].color = lin(T["brilho_agua"])
_nt.links.new(_ru.outputs["Fac"], _rp.inputs["Fac"]); _nt.links.new(_rp.outputs["Color"], _b.inputs["Base Color"])
if TEMA == "vulcao": _nt.links.new(_rp.outputs["Color"], _b.inputs["Emission Color"])
# margens: paredes de terra e pedras soltas
parede = mat("margem", T["pedra"], 0.9)
for yb, sinal in ((FY0, 1), (FY1, -1)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=P(W / 2, yb + 0.08 * sinal, -0.3))
    o = bpy.context.object; o.scale = (W + 8, 0.25, 0.6); poe(o, parede)
    x = -0.5
    while x < W + 0.5:
        if abs(x - 3.5) > 1.4 and abs(x - 14.5) > 1.4:
            poe_modelo("Rock Medium", x, yb + 0.05 * sinal, random.uniform(0.45, 0.8), z=-0.25)
        x += random.uniform(0.45, 0.8)

# ---------- trilhas de terra (discos achatados ao longo das linhas) ----------
terra = mat_ruido("terra", [T["trilha"], T["trilha"]], 2.0)
def trilha(pts, larg=1.5):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        d = math.hypot(x1 - x0, y1 - y0); n = max(2, int(d / 0.35))
        for i in range(n + 1):
            t = i / n
            bpy.ops.mesh.primitive_cylinder_add(radius=larg / 2 * random.uniform(0.92, 1.08), depth=0.04, vertices=20,
                                                location=P(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 0.015))
            poe(bpy.context.object, terra)
        for i in range(int(d / 0.9)):
            t = random.random()
            poe_modelo(random.choice(["Rock Path Round Small", "Rock Path Round Thin", "Rock Path Square Smal"]),
                       x0 + (x1 - x0) * t + random.uniform(-0.4, 0.4), y0 + (y1 - y0) * t + random.uniform(-0.4, 0.4), random.uniform(0.35, 0.6), z=0.02)
for yC, yT, yP in ((29, 25.5, FY1 + 0.3), (3, 6.5, FY0 - 0.3)):
    for x in (3.5, 14.5):
        trilha([(9, yC), (x, yT), (x, yP)])

# ---------- bases de pedra dos totens e dos Corações ----------
def mat_lajes(nome, claro, escuro):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs["Roughness"].default_value = 0.85
    tc = nt.nodes.new("ShaderNodeTexCoord")
    vo = nt.nodes.new("ShaderNodeTexVoronoi"); vo.feature = 'DISTANCE_TO_EDGE'; vo.inputs["Scale"].default_value = 2.2
    rampa = nt.nodes.new("ShaderNodeValToRGB"); el = rampa.color_ramp.elements
    el[0].position = 0.02; el[0].color = lin(escuro); el[1].position = 0.07; el[1].color = lin(claro)
    ru = nt.nodes.new("ShaderNodeTexNoise"); ru.inputs["Scale"].default_value = 6
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs["Factor"].default_value = 0.35
    nt.links.new(tc.outputs["Object"], vo.inputs["Vector"]); nt.links.new(tc.outputs["Object"], ru.inputs["Vector"])
    nt.links.new(vo.outputs["Distance"], rampa.inputs["Fac"])
    nt.links.new(rampa.outputs["Color"], mix.inputs[6]); nt.links.new(ru.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    return m
laje = mat_lajes("laje", {"vale": "8e948c", "vulcao": "5e504a", "pantano": "7a8274", "neve": "a8b4bc"}[TEMA], "2a2e2c")
aro = mat("aro", T["pedra"], 0.7)
def base(x, y, r):
    bpy.ops.mesh.primitive_cylinder_add(radius=r + 0.15, depth=0.2, vertices=48, location=P(x, y, 0.05)); poe(bpy.context.object, aro)
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=0.24, vertices=48, location=P(x, y, 0.08)); poe(bpy.context.object, laje)
    for k in range(10):
        ang = k / 10 * math.tau
        poe_modelo("Pebble Round", x + math.cos(ang) * (r + 0.35), y + math.sin(ang) * (r + 0.35) * 0.9, random.uniform(0.25, 0.4))
for y in (6.5, 25.5):
    for x in (3.5, 14.5): base(x, y, 1.35)
for y in (3, 29): base(9, y, 1.85)

# ---------- pontes nas faixas ----------
madeira = mat("madeira", T["ponte"], 0.8)
for x in (3.5, 14.5):
    for i in range(8):
        y = FY0 - 0.5 + i * 0.42
        bpy.ops.mesh.primitive_cube_add(size=1, location=P(x + random.uniform(-0.05, 0.05), y, 0.12))
        o = bpy.context.object; o.scale = (2.3, 0.36, 0.14); o.rotation_euler.z = random.uniform(-0.03, 0.03); poe(o, madeira)
    for lado in (-1.2, 1.2):
        bpy.ops.mesh.primitive_cube_add(size=1, location=P(x + lado, (FY0 + FY1) / 2, 0.3))
        o = bpy.context.object; o.scale = (0.18, 3.6, 0.22); poe(o, madeira)

# ---------- longe das trilhas e bases: onde dá para enfeitar ----------
def livre(x, y, folga=0.0):
    if FY0 - 0.9 - folga < y < FY1 + 0.9 + folga: return False
    for bx, by, r in ((3.5, 6.5, 2.2), (14.5, 6.5, 2.2), (3.5, 25.5, 2.2), (14.5, 25.5, 2.2), (9, 3, 2.8), (9, 29, 2.8)):
        if math.hypot(x - bx, y - by) < r + folga: return False
    for yC, yT, yP in ((29, 25.5, FY1), (3, 6.5, FY0)):
        for lx in (3.5, 14.5):
            if abs(x - lx) < 1.2 + folga and min(yT, yP) - 0.5 < y < max(yT, yP) + 0.5: return False
            # trecho em diagonal
            ax, ay, bx2, by2 = 9, yC, lx, yT
            t = max(0, min(1, ((x - ax) * (bx2 - ax) + (y - ay) * (by2 - ay)) / ((bx2 - ax) ** 2 + (by2 - ay) ** 2)))
            if math.hypot(x - (ax + (bx2 - ax) * t), y - (ay + (by2 - ay) * t)) < 1.2 + folga: return False
    return True

# árvores e moitas nas bordas (meio fora do quadro)
for lado_x in (0.2, W - 0.2):
    y = -1.0
    while y < H + 1.5:
        if not (FY0 - 1.2 < y < FY1 + 1.2):
            nome = random.choice(T["arvores"])
            larg = random.uniform(2.2, 3.0) if nome not in ("Bush", "Bush with Flowers", "Rock Medium") else random.uniform(1.6, 2.2)
            poe_modelo(nome, lado_x + random.uniform(-0.5, 0.5), y, larg)
        y += random.uniform(1.6, 2.4)
# miudezas espalhadas pelo campo
for i in range(1100):
    x, y = random.uniform(0.4, W - 0.4), random.uniform(0.3, H - 0.3)
    if not livre(x, y): continue
    nome = random.choice(T["miudos"])
    tam = {"Grass": 0.55, "Grass Wispy": 0.6, "Tall Grass": 0.5, "Flower Group": 0.4, "Flower Single": 0.3, "Clover": 0.3, "Mushroom": 0.22, "Mushroom Laetiporus": 0.35,
           "Pebble Round": 0.3, "Pebble Square": 0.25, "Plant": 0.45, "Plant Big": 0.6, "Fern": 0.9, "Rock Path Round Small": 0.4}.get(nome, 0.4)
    poe_modelo(nome, x, y, tam * random.uniform(0.75, 1.3))
# algumas pedras grandes e moitas no campo, longe do caminho
for i in range(14):
    x, y = random.uniform(1.5, W - 1.5), random.uniform(1.0, H - 1.0)
    if livre(x, y, 0.6):
        poe_modelo(random.choice(["Rock Medium", T["arvores"][1] if TEMA != "neve" else "Rock Medium"]), x, y, random.uniform(0.7, 1.1))

# ---------- luz, céu e câmera ----------
sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", 'SUN')); col.objects.link(sol)
sol.data.energy = 2.4; sol.data.color = T["sol"]; sol.data.angle = math.radians(6)
sol.rotation_euler = (math.radians(38), math.radians(-18), math.radians(-35))
w = bpy.data.worlds.new("ceu"); sc.world = w; w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND')
bg.inputs[0].default_value = (0.75, 0.82, 0.95, 1); bg.inputs[1].default_value = 0.45
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); col.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = H
cam.location = P(W / 2, H / 2, 40); cam.rotation_euler = (0, 0, 0)
try:
    sc.eevee.use_shadows = True
except Exception:
    pass
for attr, val in (("use_gtao", True), ("gtao_distance", 0.6), ("use_raytracing", True)):
    try: setattr(sc.eevee, attr, val)
    except Exception: pass
sc.render.filepath = SAIDA
bpy.ops.render.render(write_still=True)
print("OK", TEMA)
