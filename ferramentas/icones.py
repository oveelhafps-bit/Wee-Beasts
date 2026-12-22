# Ícones do menu e da luta em 3D, com o sombreado das feras e contorno escuro. Junta tudo numa placa de 4 colunas, 96 pontos cada.
# blender -b --factory-startup -P icones.py -- <criaturas.py> <extras.py> <pasta> <placa.png> [nome1,nome2]
import bpy, sys, os, math, random
import numpy as np
from mathutils import Vector, Matrix, Euler
ARGS = sys.argv[sys.argv.index("--") + 1:]
fonte = open(ARGS[0], encoding="utf-8").read().split("# ---------------------------------------------------------------- criaturas")[0]
sys.argv = ["x", "--", ARGS[2]]
exec(compile(fonte, "criaturas_base", "exec")); OUT = ARGS[2]
f2 = open(ARGS[1], encoding="utf-8").read(); exec(compile(f2[f2.index("def motor("):f2.index("def ponte(")], "extras_base", "exec"))
TAU = math.tau; GRANDE = 384; LADO = 96; COLUNAS = 4

def poe(o, mat, chanfro=0.05, seg=3):
    if mat: o.data.materials.append(mat)
    if chanfro: b = o.modifiers.new("c", "BEVEL"); b.width = chanfro; b.segments = seg; b.limit_method = 'ANGLE'
    return o
def caixa(pos, tam, mat, rot=(0, 0, 0), chanfro=0.05):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos); o = bpy.context.object; o.scale = tam; bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.rotation_euler = Euler(rot); return poe(o, mat, chanfro)
def cone(pos, r1, r2, alt, mat, v=40, rot=(0, 0, 0), chanfro=0.03, macio=True):
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r1, radius2=r2, depth=alt, location=pos); o = bpy.context.object; o.rotation_euler = Euler(rot)
    if macio:
        for p in o.data.polygons: p.use_smooth = len(p.vertices) == 4
    return poe(o, mat, chanfro)
def argola(pos, r, g, mat, rot=(math.pi / 2, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=g, major_segments=48, minor_segments=14, location=pos); o = bpy.context.object; o.rotation_euler = Euler(rot)
    for p in o.data.polygons: p.use_smooth = True
    o.data.materials.append(mat); return o
def chapa(pts, esp, mat, y=0.0, chanfro=0.05, dentro=None):
    """contorno (x, z) com espessura, de frente para a câmera; 'dentro' abre um furo com o mesmo número de pontos"""
    n = len(pts); vs = [(x, y, z) for x, z in pts]; fs = [list(range(n))]
    if dentro: vs += [(x, y, z) for x, z in dentro]; fs = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    me = bpy.data.meshes.new("c"); me.from_pydata(vs, [], fs); o = bpy.data.objects.new("c", me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT'); o.select_set(False)
    s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = esp; s.offset = 0; return poe(o, mat, chanfro)
def redondo(w, h, r, k=8):
    pts = []
    for cx, cz, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(k + 1): a = math.radians(a0 + 90 * i / k); pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts
def gira(objs, rot, pos=(0, 0, 0)):
    bpy.context.view_layer.update(); m = Matrix.Translation(pos) @ Euler(rot).to_matrix().to_4x4()
    for o in objs: o.matrix_world = m @ o.matrix_world
def novos(f, *a):
    antes = set(bpy.context.scene.objects); f(*a); return [o for o in bpy.context.scene.objects if o not in antes and o.type != 'LIGHT']
def losango(l, a, f, mat, y=0.0, z=0.0):
    """cristal de oito faces"""
    me = bpy.data.meshes.new("l"); me.from_pydata([(l, y, z), (-l, y, z), (0, y - f, z), (0, y + f, z), (0, y, z + a), (0, y, z - a)], [], [(0, 4, 2), (2, 4, 1), (1, 4, 3), (3, 4, 0), (2, 5, 0), (1, 5, 2), (3, 5, 1), (0, 5, 3)])
    o = bpy.data.objects.new("l", me); bpy.context.scene.collection.objects.link(o); return poe(o, mat, 0.03, 2)

def baralho():
    def carta(cor):
        chapa(redondo(1.12, 1.56, 0.16), 0.1, toon("borda" + cor, "ffe7a8", 0.1)); chapa(redondo(0.92, 1.36, 0.1), 0.05, toon("c" + cor, cor, 0.1), -0.06, 0.02)
    gira(novos(carta, "3d8bf0"), (0, -0.42, 0), (-0.42, 0.3, -0.03)); gira(novos(carta, "4fc05a"), (0, 0.0, 0), (0.0, 0.15, 0.1)); gira(novos(carta, "8a55e6"), (0, 0.36, 0), (0.4, 0, -0.06))
    def gema(): losango(0.24, 0.36, 0.16, toon("gema", "fff2c0", 0.35), -0.14)
    gira(novos(gema), (0, 0.36, 0), (0.4, 0, -0.06))
def lobby():
    pa = toon("parede", "f6dcae"); te = toon("telha", "ee6a3a", 0.05); po = toon("porta", "8a5430"); ja = luz("janela", "ffe06a", 1.15); ma = toon("madeira", "a86a3c")
    caixa((0, 0, -0.32), (1.3, 0.95, 0.95), pa, chanfro=0.08); chapa([(-0.72, 0.1), (0.72, 0.1), (0, 0.85)], 0.9, pa, 0, 0.03)
    for l in (-1, 1): caixa((l * 0.47, -0.02, 0.5), (1.28, 1.3, 0.2), te, (0, l * 0.83, 0), 0.07)
    chapa([(x, z - 0.45) for x, z in redondo(0.46, 0.72, 0.2)], 0.12, po, -0.5, 0.03); bola((0.12, -0.6, -0.46), (0.045,) * 3, ja)
    chapa([(x, z + 0.42) for x, z in redondo(0.32, 0.32, 0.15)], 0.1, ja, -0.52, 0.02); argola((0, -0.55, 0.42), 0.18, 0.045, ma); caixa((0.56, 0.2, 0.9), (0.24, 0.24, 0.5), ma)
def guia():
    ca = toon("capa", "2fa898", 0.05); pg = toon("pagina", "fff4d8", 0.1); ou = toon("ouro", "ffcf3a", 0.15); fi = toon("fita", "f0503c", 0.1)
    caixa((0, 0.16, 0), (1.36, 0.1, 1.66), ca, chanfro=0.08); caixa((0.04, 0, 0), (1.24, 0.26, 1.5), pg, chanfro=0.03); caixa((0, -0.17, 0), (1.36, 0.1, 1.66), ca, chanfro=0.08); caixa((-0.64, 0, 0), (0.14, 0.42, 1.66), toon("lombo", "1f8478"), chanfro=0.06)
    caixa((0.4, -0.05, -0.86), (0.2, 0.06, 0.4), fi, chanfro=0.02)
    bpy.ops.object.text_add(location=(0.06, -0.24, 0)); o = bpy.context.object; o.data.body = "?"; o.data.size = 1.5; o.data.extrude = 0.07; o.data.bevel_depth = 0.035; o.data.offset = 0.03; o.data.align_x = 'CENTER'; o.data.align_y = 'CENTER'; o.rotation_euler = (math.pi / 2, 0, 0); o.data.materials.append(ou)
def engrenagem():
    n = 8; f = []; d = []
    for i in range(n * 10):
        k = (i % 10) / 10; r = 0.98 if 0.18 < k < 0.62 else 0.74; a = i / (n * 10) * TAU; f.append((math.cos(a) * r, math.sin(a) * r)); d.append((math.cos(a) * 0.33, math.sin(a) * 0.33))
    chapa(f, 0.42, toon("aco", "9db6cf", 0.05), 0, 0.06, d); argola((0, -0.2, 0), 0.5, 0.075, toon("aro", "dfeaf5", 0.1))
def moeda():
    losango(0.92, 1.1, 0.42, toon("ouro", "ffc02a", 0.1)); losango(0.46, 0.56, 0.12, toon("claro", "ffe88a", 0.3), -0.33)
def trofeu():
    ou = toon("ouro", "ffc02a", 0.1); cl = toon("claro", "fff0a8", 0.3); ma = toon("base", "7a4a8a")
    cone((0, 0, 0.35), 0.24, 0.66, 0.95, ou); argola((0, 0, 0.83), 0.64, 0.09, cl, (0, 0, 0))
    for l in (-1, 1): argola((l * 0.66, 0, 0.42), 0.3, 0.08, ou)
    cone((0, 0, -0.28), 0.13, 0.13, 0.4, ou); cone((0, 0, -0.52), 0.42, 0.22, 0.2, ou); caixa((0, 0, -0.78), (0.95, 0.75, 0.34), ma, chanfro=0.08)
    chapa([(math.cos(math.pi / 2 + i * math.pi / 5) * (0.27 if i % 2 == 0 else 0.12), 0.4 + math.sin(math.pi / 2 + i * math.pi / 5) * (0.27 if i % 2 == 0 else 0.12)) for i in range(10)], 0.12, cl, -0.56, 0.02)
def cadeado():
    ou = toon("ouro", "ffb62a", 0.1); aco = toon("aco", "c3d2e2", 0.05); es = toon("furo", "5a3414")
    argola((0, 0, 0.28), 0.42, 0.13, aco); caixa((0, 0, -0.32), (1.36, 0.6, 1.1), ou, chanfro=0.16); bola((0, -0.31, -0.22), (0.15, 0.06, 0.15), es); caixa((0, -0.31, -0.45), (0.13, 0.08, 0.36), es, chanfro=0.02)
def essencia():
    hx = [(math.cos(math.pi / 6 + i * TAU / 6), math.sin(math.pi / 6 + i * TAU / 6)) for i in range(6)]
    chapa([(x * 1.02, z * 1.02) for x, z in hx], 0.42, toon("ambar", "f08a1c", 0.05), 0, 0.1); chapa([(x * 0.74, z * 0.74) for x, z in hx], 0.14, toon("luz", "ffbe3c", 0.25), -0.22, 0.05)
def fala():
    br = toon("balao", "f2f7ff", 0.1); pt = toon("ponto", "5b6ad0", 0.1)
    chapa(redondo(1.9, 1.3, 0.5), 0.4, br, 0, 0.1); chapa([(-0.62, -0.45), (-0.05, -0.5), (-0.72, -1.05)], 0.34, br, 0, 0.05)
    for i in (-1, 0, 1): bola((i * 0.46, -0.22, 0), (0.15, 0.08, 0.15), pt)
def liga(cor, claro, pata):
    def esc(k): return [(x * k, z * k + 0.02) for x, z in [(0, 0.98), (0.42, 0.86), (0.86, 0.9), (0.9, 0.2), (0.72, -0.42), (0.36, -0.84), (0, -1.08), (-0.36, -0.84), (-0.72, -0.42), (-0.9, 0.2), (-0.86, 0.9), (-0.42, 0.86)]]
    chapa(esc(1.0), 0.34, toon("borda", claro, 0.12), 0, 0.08); chapa(esc(0.78), 0.14, toon("campo", cor, 0.05), -0.18, 0.04); m = toon("pata", pata, 0.2)
    bola((0, -0.3, -0.18), (0.29, 0.1, 0.24), m)
    for x, z, s in ((-0.36, 0.1, 0.115), (-0.13, 0.31, 0.13), (0.13, 0.31, 0.13), (0.36, 0.1, 0.115)): bola((x, -0.3, z), (s, 0.09, s * 1.25), m)
def cristal(cor, claro):
    losango(0.62, 1.12, 0.5, toon("cr", cor, 0.15)); losango(0.3, 0.62, 0.14, toon("cl", claro, 0.4), -0.36, 0.1)

LISTA = [("baralho", baralho, -0.1), ("lobby", lobby, -0.45), ("guia", guia, -0.35), ("engrenagem", engrenagem, -0.3), ("moeda", moeda, -0.2), ("trofeu", trofeu, 0.0), ("cadeado", cadeado, -0.3), ("essencia", essencia, 0.0),
    ("fala", fala, 0.2), ("liga_bronze", lambda: liga("c06a34", "eda86a", "ffe2c0"), -0.25), ("liga_prata", lambda: liga("8fa3ba", "dfe8f2", "ffffff"), -0.25), ("liga_ouro", lambda: liga("f0a01c", "ffe07a", "fff6cc"), -0.25),
    ("liga_cristal", lambda: liga("2fb0dc", "a8f0ff", "f0feff"), -0.25), ("liga_lenda", lambda: liga("8a3fe0", "e0a8ff", "fbeaff"), -0.25), ("cristal_luar", lambda: cristal("ffe28a", "fffbe6"), -0.2), ("cristal_ocaso", lambda: cristal("8a48ea", "dcbcff"), -0.2)]
so = ARGS[4].split(",") if len(ARGS) > 4 and ARGS[4] else [n for n, *_ in LISTA]
for nome, f, vira in LISTA:
    if nome not in so: continue
    sc = cena(GRANDE, GRANDE); random.seed(5); objs = novos(f); gira(objs, (0, 0, vira)); foto(sc, nome, (0, 0, 0), 14, 2.75)

linhas = (len(LISTA) + COLUNAS - 1) // COLUNAS; pl = np.zeros((LADO * linhas, LADO * COLUNAS, 4), np.float32); G = 11; q = GRANDE // LADO
disco = [(dx, dy) for dx in range(-G, G + 1) for dy in range(-G, G + 1) if dx * dx + dy * dy <= G * G and (dx * dx + dy * dy > (G - 3) ** 2 or (dx + dy) % 3 == 0)]
for i, (nome, *_) in enumerate(LISTA):
    im = bpy.data.images.load(os.path.join(OUT, nome + ".png")); px = np.array(im.pixels[:], np.float32).reshape(GRANDE, GRANDE, 4); a = px[:, :, 3]
    if max(a[:G].max(), a[-G:].max(), a[:, :G].max(), a[:, -G:].max()) > 0.05: print("ENCOSTA NA BORDA", nome)
    gordo = np.zeros_like(a)
    for dx, dy in disco: gordo = np.maximum(gordo, np.roll(np.roll(a, dy, 0), dx, 1))
    rgb = px[:, :, :3] * a[:, :, None] + np.array([0.055, 0.07, 0.1], np.float32) * (gordo * (1 - a))[:, :, None]      # contorno escuro por trás
    pre = np.concatenate([rgb, gordo[:, :, None]], 2).reshape(LADO, q, LADO, q, 4).mean((1, 3)); al = pre[:, :, 3:4]; pre[:, :, :3] = np.where(al > 0.003, pre[:, :, :3] / np.maximum(al, 0.003), 0)
    y = (linhas - 1 - i // COLUNAS) * LADO; x = (i % COLUNAS) * LADO; pl[y:y + LADO, x:x + LADO] = pre
def salva(arr, cam):
    h, w = arr.shape[:2]; im = bpy.data.images.new("s", w, h, alpha=True); im.pixels.foreach_set(arr.ravel().astype(np.float32)); im.filepath_raw = cam; im.file_format = 'PNG'; im.save()
salva(pl, ARGS[3]); a = pl[:, :, 3:4]; ver = np.concatenate([pl[:, :, :3] * a + np.array([0.1, 0.17, 0.18], np.float32) * (1 - a), np.ones_like(a)], 2); salva(np.repeat(np.repeat(ver, 2, 0), 2, 1), os.path.join(OUT, "ver.png")); print("PLACA", pl.shape)
