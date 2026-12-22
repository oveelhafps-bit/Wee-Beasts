# ponte de raízes, cristal da maré, baú de desenho com moedas e efeitos dos feitiços, com as funções das feras.
# blender -b --factory-startup -P extras.py -- <criaturas.py> <estruturas.py> <saida>
import bpy, sys, os, math, random
from mathutils import Vector, Euler
ARGS = sys.argv[sys.argv.index("--") + 1:]
fonte = open(ARGS[0], encoding="utf-8").read().split("# ---------------------------------------------------------------- criaturas")[0]
sys.argv = ["x", "--", ARGS[2]]
exec(compile(fonte, "criaturas_base", "exec"))
OUT = ARGS[2]
f2 = open(ARGS[1], encoding="utf-8").read(); i0 = f2.index("def bloco("); i1 = f2.index("def enfeite(")
exec(compile(f2[i0:i1], "estr_base", "exec"))

def motor(sc):
    for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = e; return
        except TypeError: pass

def cena(w, h):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; motor(sc)
    sc.render.resolution_x, sc.render.resolution_y = w, h; sc.render.film_transparent = True
    try: sc.view_settings.view_transform = 'Standard'
    except TypeError: pass
    sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", 'SUN')); sol.data.energy = 4.0; sc.collection.objects.link(sol)
    sol.rotation_euler = (math.radians(48), 0, math.radians(35))
    wd = bpy.data.worlds.new("w"); sc.world = wd; wd.use_nodes = True
    next(n for n in wd.node_tree.nodes if n.type == 'BACKGROUND').inputs[1].default_value = 0.45
    return sc

def foto(sc, nome, alvo, elev, escala):
    """câmera ortográfica de frente, 'elev' graus acima do chão; escala = casas no lado maior"""
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = escala
    e = math.radians(elev); d = Vector((0, -math.cos(e), math.sin(e)))
    cam.location = Vector(alvo) + d * 40; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(OUT, nome + ".png"); bpy.ops.render.render(write_still=True); print("OK", nome)

def ponte():
    """raízes grossas trançadas de uma margem à outra, com brotos; 2,6 x 3 casas vistas a 50 graus do chão"""
    random.seed(3); K = 1 / math.sin(math.radians(50))
    casca = toon("casca", "8a5f38"); casca2 = toon("casca2", "6e4828"); folha = toon("folha", "7ac83a"); musgo = toon("musgo", "5a9a34")
    for i in range(7):
        x = -0.9 + i * 0.3
        pts = []
        for k in range(6):
            t = k / 5; y = (1.45 - 2.9 * t) * K
            pts.append(Vector((x + 0.16 * math.sin(t * 9 + i * 1.7), y, 0.1 + 0.32 * math.sin(t * math.pi) + 0.06 * math.sin(t * 12 + i))))
        tubo(pts, 0.17, casca if i % 2 else casca2, [1.25, 1.0, 0.9, 0.9, 1.0, 1.25])
    for k in range(6):
        t = (k + 0.7) / 6.4; y = (1.45 - 2.9 * t) * K; z = 0.24 + 0.32 * math.sin(t * math.pi)
        tubo([Vector((-1.12, y + 0.05, z - 0.12)), Vector((-0.4, y - 0.06, z + 0.06)), Vector((0.4, y + 0.07, z + 0.06)), Vector((1.12, y - 0.05, z - 0.12))], 0.075, casca2 if k % 2 else casca, [0.7, 1, 1, 0.7])
    for i in range(10):
        s = random.choice((-1, 1)); y = random.uniform(-1.35, 1.35) * K
        bola(Vector((s * random.uniform(0.95, 1.15), y, 0.35)), (0.15, 0.08, 0.05), folha if i % 2 else musgo, rot=(0, 0.3 * s, random.uniform(-1, 1)))

sc = cena(312, 360); ponte(); foto(sc, "ponte_raizes", (0, 0, 0.15), 50, 3.6)
sc = cena(256, 256); gema(Vector((0, 0, 1.0)), 1.9, 0.62, "e8e8e8", "ffffff"); foto(sc, "cristal_mare", (0, 0, 1.25), 20, 2.6)

def reto(pos, esc, mat, ch=0.05):
    """bloco sem torção, para as peças do baú ficarem alinhadas"""
    bpy.ops.mesh.primitive_cube_add(size=2, location=pos); o = bpy.context.object; o.scale = esc; o.data.materials.append(mat)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bv = o.modifiers.new("chanfro", "BEVEL"); bv.width = ch; bv.segments = 3
    return o

def bau(aberto):
    """baú de desenho: madeira quente, cintas douradas e, aberto, um monte de moedas de verdade"""
    mad = toon("mad", "a8622e"); mad2 = toon("mad2", "8a4c22"); ouro = toon("ouro", "ffc53a"); ouro2 = toon("ouro2", "e09a1e"); esc = toon("esc", "3a2418")
    reto((0, 0, 0.5), (1.05, 0.7, 0.48), mad, 0.08)
    for x in (-0.72, 0.72): reto((x, 0, 0.5), (0.1, 0.76, 0.5), ouro, 0.03)
    reto((0, 0, 0.93), (1.1, 0.78, 0.07), ouro2, 0.03); reto((0, 0, 0.08), (1.1, 0.78, 0.08), ouro2, 0.03)
    ang = math.radians(-68) if aberto else 0.0
    pe = bpy.data.objects.new("eixo", None); bpy.context.scene.collection.objects.link(pe); pe.location = (0, 0.7, 1.0); pe.rotation_euler = (ang, 0, 0)
    def tampa(xc, meia, raio, m):
        bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=raio, depth=meia * 2, location=(0, 0, 0)); o = bpy.context.object
        for v in o.data.vertices: v.co.y = max(v.co.y, 0.0)
        o.data.materials.append(m); o.rotation_euler = (math.pi / 2, 0, math.pi / 2); o.scale = (1, 0.8, 1)
        o.parent = pe; o.location = (xc, -0.7, 0); return o
    tampa(0, 1.05, 0.7, mad2)
    for x in (-0.72, 0.72): tampa(x, 0.1, 0.75, ouro)
    f = bola(Vector((0, -1.42, 0.02)), (0.16, 0.07, 0.2), ouro); f.parent = pe
    if aberto:
        reto((0, 0, 0.97), (0.95, 0.6, 0.05), esc, 0.02)
        random.seed(4)
        for i in range(70):
            r = random.random() ** 0.6; a2 = random.uniform(0, math.tau); x, y = math.cos(a2) * r * 0.85, math.sin(a2) * r * 0.5
            z = 1.0 + 0.42 * (1 - r) + random.uniform(0, 0.06)
            bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.15, depth=0.05, location=(x, y, z)); o = bpy.context.object
            o.rotation_euler = (random.uniform(-0.7, 0.7), random.uniform(-0.7, 0.7), 0); o.data.materials.append(ouro if i % 3 else ouro2)
            bv = o.modifiers.new("c", "BEVEL"); bv.width = 0.015
for ab in (False, True):
    sc = cena(512, 512); bau(ab)
    for o in list(sc.objects):
        if o.parent is None and o.type != 'LIGHT': pass
    foto(sc, "bau_aberto" if ab else "bau", (0, 0, 1.215), 24, 3.7)
