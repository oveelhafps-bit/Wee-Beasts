# totens e Corações modelados com as mesmas funções das feras (ferramentas/criaturas.py),
# em 4 pedras (uma por arena), frente e costas, inteiro, rachado e caído. 256 px, pé em y=212, 48 px por casa.
# blender -b --factory-startup -P estruturas.py -- <criaturas.py> <saida> [tema1,tema2]
import bpy, sys, os, math, random
from mathutils import Vector, Euler
ARGS = sys.argv[sys.argv.index("--") + 1:]
fonte = open(ARGS[0], encoding="utf-8").read().split("# ---------------------------------------------------------------- criaturas")[0]
sys.argv = ["x", "--", ARGS[1]]
exec(compile(fonte, "criaturas_base", "exec"))
OUT = ARGS[1]; SO_T = ARGS[2].split(",") if len(ARGS) > 2 else None
LADO = {0: ("f6e2a0", "ffe9a8"), 1: ("a45cff", "c79aff")}          # luar e ocaso: cor do cristal e do brilho
TEMAS = {"vale": ("9aa396", "7d877a", "5fa83c"), "vulcao": ("5c4c4a", "453836", "ff6a1a"), "pantano": ("7e8c7c", "64725f", "8a5fd0"), "neve": ("a9bccb", "8a9fb2", "f4fbff")}

def bloco(pos, esc, mat, sem=0, rot=(0, 0, 0), ch=0.09):
    """bloco talhado: cubo levemente torto com cantos bem chanfrados"""
    bpy.ops.mesh.primitive_cube_add(size=2, location=pos)
    o = bpy.context.object; rnd = random.Random(sem)
    for v in o.data.vertices: v.co += Vector((rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), rnd.uniform(-0.03, 0.03)))
    o.scale = esc; o.rotation_euler = Euler(rot); o.data.materials.append(mat)
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bv = o.modifiers.new("chanfro", "BEVEL"); bv.width = ch; bv.segments = 3
    for p in o.data.polygons: p.use_smooth = False
    return o

def gema(c, alt, larg, cor, brilho, giro=0.4):
    """cristal bipiramidal de 6 lados, com faces claras e escuras"""
    m = toon("gema", cor, 0.35)
    for s in (1, -1):
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=larg, radius2=0, depth=alt * (0.62 if s > 0 else 0.38), location=c + Vector((0, 0, s * alt * (0.31 if s > 0 else 0.19))))
        o = bpy.context.object; o.rotation_euler = (0 if s > 0 else math.pi, 0, giro); o.data.materials.append(m)
        for p in o.data.polygons: p.use_smooth = False
    bola(c + Vector((-larg * 0.3, -larg * 0.75, alt * 0.12)), (larg * 0.1, larg * 0.06, alt * 0.12), luz("bg", "ffffff", 1.4), rot=(0, 0.3, 0))

def enfeite(tema, z, r, cor):
    m = toon("enf", cor, 0.5 if tema == "vulcao" else 0.0)
    if tema == "vulcao": return
    for k in range(5):      # musgo, limo ou neve por cima dos degraus
        ang = random.uniform(-2.6, -0.5)
        bola(Vector((math.cos(ang) * r, math.sin(ang) * r * 0.85, z)), (random.uniform(0.12, 0.22), 0.1, 0.06), m)

def totem(lado, tema, rachado=False, caido=False):
    c1, c2, enf = TEMAS[tema]; cor, bri = LADO[lado]
    p1, p2 = toon("p1", c1), toon("p2", c2); esc = toon("esc", "2a2c2e"); lume = luz("lume", bri, 1.25)
    if caido:
        for k, (x, y, z, s, r) in enumerate([(-0.5, -0.1, 0.18, 0.3, 0.4), (0.35, -0.25, 0.16, 0.28, -0.5), (0.0, 0.25, 0.22, 0.34, 0.2), (0.62, 0.2, 0.14, 0.2, 0.9), (-0.15, -0.45, 0.13, 0.2, -0.2)]):
            bloco((x, y, z), (s, s * 0.8, s * 0.6), p1 if k % 2 else p2, k, (0.15, 0.2, r))
        gema(Vector((0.1, -0.35, 0.42)), 0.35, 0.12, cor, bri); return
    bloco((0, 0, 0.32), (0.78, 0.66, 0.32), p2, 1); bloco((0, 0, 1.0), (0.62, 0.54, 0.4), p1, 2, (0, 0, 0.04)); bloco((0, 0, 1.6), (0.7, 0.6, 0.2), p2, 3, (0, 0, -0.03))
    for s in (-1, 1):       # orelhas/ombros de pedra dão silhueta de bicho
        bloco((s * 0.66, 0.02, 1.02), (0.14, 0.3, 0.26), p2, 5 + s, (0, s * 0.12, 0)); bloco((s * 0.5, 0, 1.92), (0.13, 0.2, 0.16), p1, 8 + s, (0, s * 0.35, 0))
    # rosto na frente: testa brava, olhos acesos e dentes
    bloco((0, -0.56, 1.22), (0.5, 0.1, 0.08), p2, 9)
    for s in (-1, 1):
        bola(Vector((s * 0.24, -0.55, 1.06)), (0.15, 0.06, 0.1), esc); bola(Vector((s * 0.24, -0.6, 1.06)), (0.11, 0.04, 0.065), lume)
    bola(Vector((0, -0.55, 0.78)), (0.34, 0.05, 0.1), esc)
    for i in range(4): bloco((-0.21 + i * 0.14, -0.6, 0.79), (0.045, 0.03, 0.06), toon("dente", "f2ead4"), 20 + i, ch=0.02)
    # runa nas costas, para o seu totem não ser um muro liso
    for (x, z, w, h, r) in [(0, 1.0, 0.05, 0.26, 0), (-0.13, 1.08, 0.05, 0.15, 0.8), (0.13, 1.08, 0.05, 0.15, -0.8)]:
        bloco((x, 0.55, z), (w, 0.03, h), lume, 30, (0, r, 0), 0.02)
    for s in (-1, 0, 1):
        bloco((s * 0.38, -0.67, 0.34), (0.09, 0.03, 0.09), lume, 33, (0, 0.785, 0), 0.02); bloco((s * 0.38, 0.67, 0.34), (0.09, 0.03, 0.09), lume, 33, (0, 0.785, 0), 0.02)
    enfeite(tema, 0.66, 0.72, enf); enfeite(tema, 1.8, 0.62, enf)
    if tema == "vulcao":
        for (x, z) in [(-0.5, 0.4), (0.45, 1.3), (0.3, 0.25)]:
            for yy in (-0.63, 0.63): tubo([Vector((x, yy, z)), Vector((x + 0.07, yy, z - 0.12)), Vector((x - 0.02, yy, z - 0.25))], 0.018, luz("lava", "ff7a1a", 1.4))
    bloco((0, 0, 1.86), (0.28, 0.26, 0.07), p1, 12); gema(Vector((0, 0, 2.28)), 0.78, 0.25, cor, bri)
    if rachado:
        for (x, z, s) in [(-0.35, 1.75, 1), (0.42, 1.35, -1), (0.1, 0.55, 1), (-0.5, 0.95, -1)]:
            for yy in (-0.64, 0.64): tubo([Vector((x, yy, z)), Vector((x + 0.1 * s, yy, z - 0.14)), Vector((x - 0.03 * s, yy, z - 0.26)), Vector((x + 0.09 * s, yy, z - 0.42))], 0.028, esc, [0.4, 1, 1, 0.3])

def coracao(lado, tema, rachado=False, caido=False):
    c1, c2, enf = TEMAS[tema]; cor, bri = LADO[lado]
    p1, p2 = toon("p1", c1), toon("p2", c2); lume = luz("lume", bri, 1.2); esc = toon("esc", "2a2c2e")
    for (z, r, h, m) in [(0.14, 1.35, 0.28, p2), (0.38, 1.08, 0.22, p1)]:
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=r, depth=h, location=(0, 0, z)); o = bpy.context.object; o.data.materials.append(m)
        bv = o.modifiers.new("c", "BEVEL"); bv.width = 0.05; bv.segments = 2
    for k in range(10):
        ang = k / 10 * math.tau + 0.31
        bola(Vector((math.cos(ang) * 1.2, math.sin(ang) * 1.2, 0.29)), (0.08, 0.08, 0.03), lume)
    for k in range(4):      # garras de pedra que seguram o cristal
        ang = k / 4 * math.tau + 0.785
        x, y = math.cos(ang), math.sin(ang)
        tubo([Vector((x * 0.95, y * 0.95, 0.4)), Vector((x * 0.98, y * 0.98, 0.85)), Vector((x * 0.62, y * 0.62, 1.15))], 0.15, p2, [1.2, 0.9, 0.25])
    enfeite(tema, 0.3, 1.25, enf); enfeite(tema, 0.5, 0.95, enf)
    if caido:
        for k in range(6):
            ang = k * 1.1; gema(Vector((math.cos(ang) * 0.4, math.sin(ang) * 0.35, 0.62)), 0.4 + 0.1 * (k % 2), 0.14, cor, bri, k)
        return
    gema(Vector((0, 0, 1.72)), 2.1, 0.62, cor, bri)
    for (x, y, z, s) in [(-0.95, -0.2, 1.6, 0.42), (0.98, -0.1, 1.45, 0.38), (0.55, -0.55, 2.35, 0.3)]: gema(Vector((x, y, z)), s, s * 0.32, cor, bri)
    if rachado:
        for (x, z, s) in [(-0.1, 2.35, 1), (0.22, 1.9, -1), (-0.2, 1.5, 1)]:
            tubo([Vector((x, -0.6, z)), Vector((x + 0.13 * s, -0.64, z - 0.2)), Vector((x - 0.05 * s, -0.62, z - 0.38)), Vector((x + 0.08 * s, -0.5, z - 0.6))], 0.03, esc, [0.4, 1, 1, 0.3])

def motor(sc):
    for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = e; return
        except TypeError: pass

PEDIDOS = []
for l in (0, 1):
    for est in ("", "_rachado", "_caido"):
        PEDIDOS.append(("totem", l, est, False)); PEDIDOS.append(("coracao", l, est, False))
        if l == 0 and est != "_caido": PEDIDOS.append(("totem", l, est, True))
for tema in TEMAS:
    if SO_T and tema not in SO_T: continue
    for (tipo, lado, est, costas) in PEDIDOS:
        random.seed(7)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene; motor(sc)
        sc.render.resolution_x = sc.render.resolution_y = 512; sc.render.film_transparent = True
        try: sc.view_settings.view_transform = 'Standard'
        except TypeError: pass
        (totem if tipo == "totem" else coracao)(lado, tema, est == "_rachado", est == "_caido")
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.type = 'ORTHO'
        esc_t = 1.0 if tipo == "totem" else 0.93      # tamanho no mundo → casas
        cam.data.ortho_scale = 256 / 48.0 / (1.0 if tipo == "totem" else 1.0) * (1.0 if tipo == "totem" else 1.12)
        el = math.radians(32); s = 1 if costas else -1
        d = Vector((0.0, s * math.cos(el), math.sin(el)))
        # o pé da peça (0,0,0) cai em y = 200 de 256 na imagem
        up = Vector((0, -s * math.sin(el), math.cos(el)))
        cam.location = d * 30 + up * ((200 - 128) / 256 * cam.data.ortho_scale)
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", 'SUN')); sol.data.energy = 4.0; sc.collection.objects.link(sol)
        sol.rotation_euler = (math.radians(48), 0, math.radians(215 if costas else 35))
        w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
        bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[1].default_value = 0.4
        sc.render.filepath = os.path.join(OUT, "%s_%s%d%s%s.png" % (tema, tipo, lado, est, "_costas" if costas else ""))
        bpy.ops.render.render(write_still=True)
print("OK")
