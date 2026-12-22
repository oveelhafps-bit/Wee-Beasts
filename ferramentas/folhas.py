# Efeitos quadro a quadro (explosão, respingo, choque, folhas, poeira e fumaça) e a placa que junta todos:
# uma linha por efeito, 12 quadros por linha. A poeira e a fumaça saem claras, para o jogo tingir com a cor da arena ou da fera.
# blender -b --factory-startup -P folhas.py -- <criaturas.py> <extras.py> <pasta dos quadros> <placa.png> [nome1,nome2]
import bpy, sys, os, math, random
import numpy as np
from mathutils import Vector
ARGS = sys.argv[sys.argv.index("--") + 1:]
fonte = open(ARGS[0], encoding="utf-8").read().split("# ---------------------------------------------------------------- criaturas")[0]
sys.argv = ["x", "--", ARGS[2]]
exec(compile(fonte, "criaturas_base", "exec")); OUT = ARGS[2]
f2 = open(ARGS[1], encoding="utf-8").read(); exec(compile(f2[f2.index("def motor("):f2.index("def ponte(")], "extras_base", "exec"))

LADO, QUADROS, ELEV = 160, 12, 38
_e = math.radians(ELEV)
CAM = Vector((0, -math.cos(_e), math.sin(_e)))      # para onde a câmera está
CIMA = Vector((0, math.sin(_e), math.cos(_e)))      # o alto da imagem
TAU = math.tau

def sobe(a, b, x):
    x = min(1.0, max(0.0, (x - a) / (b - a))); return x * x * (3 - 2 * x)
def freia(x, p=3.0): return 1 - (1 - min(1.0, max(0.0, x))) ** p
def mistura(cores, k):
    k = min(0.9999, max(0.0, k)) * (len(cores) - 1); i = int(k); f = k - i
    return "".join("%02x" % round(int(cores[i][j:j + 2], 16) * (1 - f) + int(cores[i + 1][j:j + 2], 16) * f) for j in (0, 2, 4))

def furo():
    """material que apaga o que está atrás dele"""
    m = bpy.data.materials.new("furo"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    nt.links.new(nt.nodes.new("ShaderNodeHoldout").outputs[0], nt.nodes.new("ShaderNodeOutputMaterial").inputs[0]); return m

def tufo(pos, r, mat, some, centro, fu):
    """bolo de fumaça que some virando lua: um furo cresce do lado de dentro até comer a bola toda"""
    if r < 0.01 or some >= 1: return
    bola(pos, (r, r, r), mat)
    if some > 0.02:
        dentro = centro - pos; dentro = dentro.normalized() if dentro.length > 0.01 else CIMA
        h = r * 1.3 * some; bola(pos + CAM * r * 1.3 + dentro * r * 0.65 * (1 - some), (h, h, h), fu)

def placa(pts, mat, w=0.0, c=Vector((0, 0, 0.8))):
    """polígono chapado, de frente para a câmera"""
    me = bpy.data.meshes.new("p"); me.from_pydata([c + Vector((1, 0, 0)) * x + CIMA * y + CAM * w for x, y in pts], [], [list(range(len(pts)))])
    o = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(mat); return o

def estrela(raio, dentro, n, mat, w, giro=0.0, c=Vector((0, 0, 0.8))):
    placa([(math.cos(giro + i * math.pi / n) * (raio * (1.0 if i % 4 == 0 else 0.7) if i % 2 == 0 else dentro),
            math.sin(giro + i * math.pi / n) * (raio * (1.0 if i % 4 == 0 else 0.7) if i % 2 == 0 else dentro)) for i in range(n * 2)], mat, w, c)

def risco(pts, larg, mat, w, c=Vector((0, 0, 0.8))):
    """tira em zigue-zague, grossa na base e fina na ponta"""
    n = len(pts); vs = []
    for i, p in enumerate(pts):
        d = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized(); l = larg * (1 - 0.88 * i / (n - 1)) * 0.5
        for s in (1, -1): vs.append(c + Vector((1, 0, 0)) * (p.x - d.y * l * s) + CIMA * (p.y + d.x * l * s) + CAM * w)
    me = bpy.data.meshes.new("r"); me.from_pydata(vs, [], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n - 1)])
    o = bpy.data.objects.new("r", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(mat)

QUENTE = ["fffbe0", "ffe678", "ffb52e", "fb7a20", "c4552c", "75504a", "524a56"]
def fogo(t, rn):
    """clarão, bola de fogo que incha e fumaça escura que se desfaz"""
    fu = furo(); c = Vector((0, 0, 0.8))
    if t < 0.2:
        estrela(1.55 * freia(t / 0.1 + 0.35) * (1 - 0.45 * sobe(0.07, 0.2, t)), 0.42 * (1 - 0.6 * sobe(0.07, 0.2, t)), 8, luz("b", "fff6c8", 1.3), 1.6, 0.3)
    for i in range(14):
        a = i * 2.39996; d = ((i + 0.5) / 14) ** 0.5; tam = rn.uniform(0.34, 0.5); ini = rn.uniform(0.36, 0.56); q = rn.uniform(-0.07, 0.09)
        ab = freia(t * 1.25)
        pos = Vector((math.cos(a) * d * ab, 0.3 * math.sin(a * 1.7), 0.8 + math.sin(a) * d * 0.95 * ab + 0.4 * t * t))
        r = tam * sobe(-0.14, 0.15, t) * (1 - 0.22 * t); k = t * 1.12 + 0.2 * d + q - 0.06; some = sobe(ini, ini * 0.45 + 0.72, t)
        tufo(pos, r, toon("f%d" % i, mistura(QUENTE, k), max(0.0, 0.7 - k)), some, c, fu)
        miolo = 1 - sobe(0.3, 0.74, t + q)
        if miolo > 0.05 and some < 0.6:      # o miolo ainda em brasa, na frente
            m = r * 0.74 * miolo; bola(pos + CAM * r * 0.62 + (c - pos) * 0.12, (m, m, m), luz("m%d" % i, mistura(QUENTE, k - 0.24), 1.05))
    for i in range(9):      # fagulhas que riscam para fora
        a = i / 9 * TAU + rn.uniform(-0.25, 0.25); v = rn.uniform(1.15, 1.5); p = freia(t * 1.5, 2.2) * v; l = 0.34 * (1 - sobe(0.25, 0.75, t))
        if l > 0.03: placa([(math.cos(a) * (p - l) , math.sin(a) * (p - l)), (math.cos(a) * p - math.sin(a) * 0.045, math.sin(a) * p + math.cos(a) * 0.045), (math.cos(a) * (p + 0.06), math.sin(a) * (p + 0.06)), (math.cos(a) * p + math.sin(a) * 0.045, math.sin(a) * p - math.cos(a) * 0.045)], luz("s", mistura(QUENTE, 0.15 + t * 0.6), 1.2), 1.4)

def agua(t, rn):
    """respingo: línguas de água de tamanhos diferentes que saem voando, se soltam do chão e caem, com espuma e gotas"""
    ag = toon("agua", "36a2f0", 0.15); cl = toon("claro", "9ae0ff", 0.3); es = toon("espuma", "e6f6ff", 0.2); fu = furo()
    T = t * 1.08 + 0.05; rb = 0.2 + 0.72 * freia(t * 1.1, 2.0)
    if t < 0.5: k = 1 - sobe(0.1, 0.5, t); bola(Vector((0, 0, 0.12)), (0.62 * (0.5 + t), 0.62 * (0.5 + t), 0.75 * k), ag); bola(Vector((-0.08, -0.12, 0.3 * k)), (0.3 * k, 0.3 * k, 0.7 * k), cl)
    for i in range(13):
        a = i / 13 * TAU + rn.uniform(-0.3, 0.3); vr = rn.uniform(0.7, 1.45); vz = rn.uniform(2.3, 4.7); gr = rn.uniform(0.09, 0.17) * (1 - 0.45 * t); pts = []; raios = []
        for j in range(9):      # cada ponto da língua saiu com uma velocidade: os lentos caem primeiro e ela se solta do chão
            s = 0.2 + 0.8 * j / 8; z = vz * s * T - 4.4 * T * T; d = 0.12 + vr * s * T
            if z > 0.0: pts.append(Vector((math.cos(a) * d, math.sin(a) * d, z))); raios.append(0.35 + 0.65 * math.sin(math.pi * min(1.0, 0.15 + 0.75 * s)))
        mt = cl if i % 3 == 1 else ag
        if len(pts) >= 3: tubo(pts, gr, mt, raios)
        if pts: k = gr * (1.05 if len(pts) >= 3 else 0.9); bola(pts[-1], (k, k, k), mt)
    for i in range(16):
        a = i / 16 * TAU; d = rb * 1.12 * rn.uniform(0.9, 1.1)
        tufo(Vector((math.cos(a) * d, math.sin(a) * d, 0.05)), rn.uniform(0.16, 0.3) * sobe(-0.1, 0.15, t) * (1 - 0.3 * t), es if i % 3 else cl, sobe(0.4 + 0.03 * (i % 4), 0.95, t), Vector((0, 0, 0)), fu)
    for i in range(14):
        a = rn.uniform(0, TAU); v = rn.uniform(0.8, 1.5); vz = rn.uniform(2.8, 5.0); z = 0.1 + vz * T - 4.4 * T * T; k = rn.uniform(0.05, 0.1) * (1 - 0.3 * t)
        if z > 0: bola(Vector((math.cos(a) * v * T, math.sin(a) * v * T, z)), (k, k, k * 1.3), cl if i % 3 else es)

def eletrico(t, rn):
    """raios que saem do meio, trocam de desenho a cada dois quadros e se soltam do centro"""
    q = int(t * QUADROS); r2 = random.Random((q // 2) * 7 + 3); am = luz("am", "ffbe12", 1.0); br = luz("br", "fffdf0", 1.3)
    if t < 0.36: s = 1 - sobe(0.06, 0.36, t); estrela(1.15 * s, 0.34 * s, 7, am, 0.5, t * 2); estrela(0.86 * s, 0.26 * s, 7, br, 0.6, t * 2)
    n = 8; fora = 1.42 * freia(t * 2.4 + 0.12); de = fora * sobe(0.2, 1.0, t)
    for i in range(n):
        if (i * 5) % n / n < (t - 0.5) * 1.7: continue
        a = i / n * TAU + r2.uniform(-0.28, 0.28); f = fora * r2.uniform(0.72, 1.0); passos = 5
        if f - de < 0.12: continue
        pts = []
        for j in range(passos + 1):
            s = de + (f - de) * j / passos; z = (0.17 if j % 2 else -0.17) * (0 if j in (0, passos) else 1) * r2.uniform(0.6, 1.2) * (0.5 + 0.5 * (f - de))
            pts.append(Vector((math.cos(a) * s - math.sin(a) * z, math.sin(a) * s + math.cos(a) * z)))
        l = 0.34 * (1 - 0.55 * t); risco(pts, l, am, 0.2); risco([pts[0].lerp(pts[1], 0.15)] + pts[1:-1] + [pts[-2].lerp(pts[-1], 0.7)], l * 0.5, br, 0.3)
    for i in range(7):      # estrelinhas que piscam
        a = rn.uniform(0, TAU); d = rn.uniform(0.7, 1.35) * freia(t * 1.6); s = 0.16 * (1 - t) * (1.0 if (i + q) % 3 else 0.35)
        if s > 0.03: estrela(s, s * 0.3, 4, br, 0.7, 0, Vector((0, 0, 0.8)) + Vector((1, 0, 0)) * math.cos(a) * d + CIMA * math.sin(a) * d)

def planta(t, rn):
    """folhas que giram para fora e caem, com um sopro verde no meio"""
    c = Vector((0, 0, 0.8)); fu = furo(); ve = [luz("v1", "d6f56e", 1.0), luz("v2", "a4de3c", 1.0), luz("v3", "3c8a3a", 1.0)]; nv = luz("nv", "f6ffcc", 1.0); su = toon("sopro", "e6fab4", 0.3)
    for i in range(8):
        a = i / 8 * TAU; d = 0.72 * freia(t * 1.4); s = rn.uniform(0.2, 0.32)
        tufo(c + Vector((math.cos(a) * d, 0.35, math.sin(a) * d * 0.9)), s * sobe(-0.1, 0.18, t) * (1 - 0.2 * t), su, sobe(0.18, 0.62, t), c, fu)
    for i in range(10):
        a = i / 10 * TAU + rn.uniform(-0.2, 0.2) + 1.5 * freia(t, 2.0); d = rn.uniform(0.65, 1.2) * freia(t * 1.3 + 0.08, 2.4); tam = rn.uniform(0.3, 0.42) * sobe(-0.1, 0.15, t) * (1 - sobe(0.66, 1.0, t))
        g = a + 1.2 + 5.0 * t * rn.choice((-1, 1)); fo = 0.6 + 0.4 * abs(math.cos(rn.uniform(0, 3) + t * 9)); cor = i % 3
        if tam < 0.03: continue
        p = Vector((math.cos(a) * d, math.sin(a) * d * 0.9 - 0.35 * t * t)); u = Vector((math.cos(g), math.sin(g))); v = Vector((-u.y, u.x)) * fo
        def f(x, y): q = p + u * x * tam + v * y * tam; return (q.x, q.y)
        cima = [f(-1, 0), f(-0.55, 0.4), f(0.0, 0.56), f(0.6, 0.34), f(1.05, 0)]; baixo = [f(-1, 0), f(-0.55, -0.4), f(0.0, -0.56), f(0.6, -0.34), f(1.05, 0)]
        placa(cima, ve[cor], 0.5 + 0.03 * i); placa(baixo, ve[min(2, cor + 1)] if cor < 2 else ve[1], 0.5 + 0.03 * i)
        placa([f(-1.25, 0.03), f(0.8, 0.035), f(0.8, -0.035), f(-1.25, -0.03)], nv, 0.51 + 0.03 * i)

def poeira(t, rn):
    """anel de poeira que corre pelo chão e se desfaz em luas"""
    fu = furo(); m = toon("po", "d9d0c4")
    for i in range(15):
        a = i / 15 * TAU + rn.uniform(-0.12, 0.12); d = (0.35 + 0.95 * freia(t * 1.15, 2.6)) * rn.uniform(0.88, 1.06); s = rn.uniform(0.24, 0.38); ini = rn.uniform(0.26, 0.45)
        tufo(Vector((math.cos(a) * d, math.sin(a) * d, s * 0.5 + 0.3 * t)), s * sobe(-0.12, 0.16, t) * (1 - 0.15 * t), m, sobe(ini, ini * 0.5 + 0.72, t), Vector((0, 0, 0.1)), fu)

def fumaca(t, rn):
    """tufo que estoura, sobe um pouco e se desfaz em luas"""
    fu = furo(); m = toon("fu", "dcd6d0"); c = Vector((0, 0, 0.8))
    for i in range(12):
        a = i * 2.39996; d = 0.98 * ((i + 0.5) / 12) ** 0.5; s = rn.uniform(0.32, 0.48); ini = rn.uniform(0.26, 0.48); ab = freia(t * 1.2)
        tufo(Vector((math.cos(a) * d * ab, 0.3 * math.sin(a * 1.7), 0.8 + math.sin(a) * d * ab + 0.25 * t)), s * sobe(-0.12, 0.17, t) * (1 - 0.18 * t), m, sobe(ini, ini * 0.5 + 0.7, t), c, fu)

LISTA = [("fogo", fogo, 0.85, 3.3), ("agua", agua, 0.55, 3.2), ("planta", planta, 0.75, 3.6), ("eletrico", eletrico, 0.8, 3.1), ("poeira", poeira, 0.2, 3.5), ("fumaca", fumaca, 0.9, 3.3)]
so = ARGS[4].split(",") if len(ARGS) > 4 and ARGS[4] else [n for n, *_ in LISTA]
for nome, f, z, esc in LISTA:
    if nome not in so: continue
    for i in range(QUADROS):
        sc = cena(LADO, LADO); f((i + 0.35) / QUADROS * 0.88, random.Random(5)); foto(sc, "%s_%02d" % (nome, i), (0, 0, z), ELEV, esc)

pl = np.zeros((LADO * len(LISTA), LADO * QUADROS, 4), np.float32)
for l, (nome, *_) in enumerate(LISTA):
    for i in range(QUADROS):
        im = bpy.data.images.load(os.path.join(OUT, "%s_%02d.png" % (nome, i))); px = np.array(im.pixels[:], np.float32).reshape(LADO, LADO, 4)
        borda = max(px[0, :, 3].max(), px[-1, :, 3].max(), px[:, 0, 3].max(), px[:, -1, 3].max())
        if borda > 0.05: print("ENCOSTA NA BORDA", nome, i, round(float(borda), 2))
        y = (len(LISTA) - 1 - l) * LADO; pl[y:y + LADO, i * LADO:(i + 1) * LADO] = px
def salva(arr, cam):
    h, w = arr.shape[:2]; im = bpy.data.images.new("s", w, h, alpha=True); im.pixels.foreach_set(arr.ravel()); im.filepath_raw = cam; im.file_format = 'PNG'; im.save()
salva(pl, ARGS[3])
a = pl[:, :, 3:4]; ver = pl[:, :, :3] * a + np.array([0.36, 0.68, 0.27], np.float32) * (1 - a); ver = np.concatenate([ver, np.ones_like(a)], 2)
salva(ver.reshape(ver.shape[0] // 2, 2, ver.shape[1] // 2, 2, 4).mean((1, 3)), os.path.join(OUT, "ver.png"))
print("PLACA", pl.shape)
