# peças dos feitiços com fundo transparente (jato, raiz, raio, onda, folha), no mesmo estilo das feras.
# blender -b --factory-startup -P efeitos.py -- <criaturas.py> <extras.py> <saida>
import bpy, sys, os, math, random
from mathutils import Vector, Euler
ARGS = sys.argv[sys.argv.index("--") + 1:]
fonte = open(ARGS[0], encoding="utf-8").read().split("# ---------------------------------------------------------------- criaturas")[0]
sys.argv = ["x", "--", ARGS[2]]
exec(compile(fonte, "criaturas_base", "exec")); OUT = ARGS[2]
f2 = open(ARGS[1], encoding="utf-8").read(); exec(compile(f2[f2.index("def motor("):f2.index("def ponte(")], "extras_base", "exec"))

def jato():
    """coluna de água com miolo branco, copa de espuma e gotas; pé em z=0, 3 casas de altura"""
    agua = toon("agua", "3aa8f0", 0.15); claro = toon("claro", "a8e8ff", 0.35); esp = toon("espuma", "f4fcff", 0.35)
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.62, radius2=0.34, depth=2.4, location=(0, 0, 1.2)); o = bpy.context.object
    for v in o.data.vertices: v.co.x *= 1 + 0.1 * math.sin(math.atan2(v.co.y, v.co.x) * 6)
    o.data.materials.append(agua); liso(o, 2)
    for (x, s) in [(-0.2, 0.09), (0.05, 0.13), (0.24, 0.07)]: bola(Vector((x, -0.42, 1.25)), (s, 0.06, 1.05), claro)
    for i in range(11):
        ang = i / 11 * math.tau; r = 0.42 + 0.16 * (i % 2)
        bola(Vector((math.cos(ang) * r, math.sin(ang) * r * 0.7, 2.45 + 0.18 * (i % 3))), (0.3, 0.28, 0.27), esp if i % 3 else claro)
    bola(Vector((0, 0, 2.8)), (0.42, 0.4, 0.36), esp)
    for i in range(12):
        ang = i / 12 * math.tau + 0.2; bola(Vector((math.cos(ang) * 0.72, math.sin(ang) * 0.5, 0.08 + 0.05 * (i % 2))), (0.24, 0.2, 0.17), esp if i % 2 else claro)
    for (x, z, s) in [(-0.95, 2.3, 0.11), (0.98, 2.1, 0.13), (-0.8, 1.6, 0.08), (0.85, 1.4, 0.07), (-1.1, 2.75, 0.07), (1.05, 2.8, 0.08)]: bola(Vector((x, -0.1, z)), (s, s, s * 1.25), claro)

def raiz():
    """uma raiz grossa que sai do chão e se enrola, com espinhos e uma folha"""
    c1 = toon("c1", "8a5a32"); c2 = toon("c2", "6a4226"); fo = toon("fo", "86d64a"); terra = toon("terra", "6a4a30")
    tubo([Vector((0, 0, -0.1)), Vector((-0.12, -0.02, 0.6)), Vector((0.1, -0.05, 1.2)), Vector((0.42, -0.05, 1.55)), Vector((0.62, -0.05, 1.3))], 0.24, c1, [1.35, 1.0, 0.75, 0.5, 0.12])
    tubo([Vector((0.2, -0.05, -0.1)), Vector((0.32, -0.12, 0.35)), Vector((0.2, -0.16, 0.75)), Vector((-0.06, -0.2, 0.95))], 0.13, c2, [1.2, 1.0, 0.7, 0.15])
    for (x, z, s) in [(-0.3, 0.55, -1), (0.26, 0.95, 1), (-0.1, 1.05, -1)]:
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.07, radius2=0, depth=0.26, location=(x, -0.05, z)); o = bpy.context.object; o.rotation_euler = (0, s * 1.2, 0); o.data.materials.append(c2)
    bola(Vector((0.42, -0.1, 1.72)), (0.2, 0.05, 0.1), fo, rot=(0, -0.5, 0))
    for i in range(8):
        ang = i / 8 * math.tau; bola(Vector((math.cos(ang) * 0.42, math.sin(ang) * 0.3, 0.0)), (0.15, 0.13, 0.1), terra)

def raio():
    """raio grosso em três quebras, miolo branco e borda amarela; ponta em z=0, 5 casas de altura"""
    def placa(pts, y, mat, esp):
        me = bpy.data.meshes.new("raio"); me.from_pydata([(x, y, z) for x, z in pts], [], [list(range(len(pts)))])
        o = bpy.data.objects.new("raio", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(mat)
        md = o.modifiers.new("s", "SOLIDIFY"); md.thickness = esp; return o
    fora = [(0.55, 5.0), (-0.75, 2.85), (-0.12, 2.95), (-0.72, 1.35), (-0.2, 1.42), (-0.1, 0.0), (0.62, 1.95), (0.12, 1.85), (0.85, 3.5), (0.2, 3.35), (1.25, 5.0)]
    placa(fora, 0, luz("am", "ffc81a", 1.0), 0.1)
    cx = [(x * 0.62 + 0.09, 0.45 + z * 0.9) for x, z in fora]; placa(cx, -0.12, luz("br", "fffbe0", 1.3), 0.02)

def onda():
    """frente de onda quebrando, vista de quem ataca: parede de água com crista de espuma, 5 casas de largura"""
    agua = toon("agua", "2a90e0", 0.1); claro = toon("claro", "7ad4ff", 0.3); esp = toon("espuma", "f4fcff", 0.35)
    n = 25; vs = []; fs = []; per = [(-0.5, 0.0), (0.1, 0.35), (0.3, 0.95), (0.05, 1.55), (-0.35, 1.8), (-0.62, 1.62)]
    for i in range(n):
        x = -2.4 + 4.8 * i / (n - 1); k = 1.0 - 0.5 * (abs(x) / 2.4) ** 2
        for (y, z) in per: vs.append((x, y * k + 0.25 * (x / 2.4) ** 2, z * k))
    m = len(per)
    for i in range(n - 1):
        for j in range(m - 1): fs.append([i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j])
    me = bpy.data.meshes.new("onda"); me.from_pydata(vs, [], fs); o = bpy.data.objects.new("onda", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(agua); liso(o, 2)
    for i in range(23):
        x = -2.35 + 4.7 * i / 22; k = 1.0 - 0.5 * (abs(x) / 2.4) ** 2
        bola(Vector((x, -0.6 * k, 1.66 * k)), (0.22, 0.2, 0.2 + 0.07 * (i % 2)), esp)
        bola(Vector((x, -0.55, 0.05)), (0.24, 0.18, 0.13), esp if i % 2 else claro)
    for i in range(9):
        x = -2.0 + 0.5 * i; k = 1.0 - 0.5 * (abs(x) / 2.4) ** 2
        bola(Vector((x, -0.3 * k, 0.85 * k)), (0.05, 0.04, 0.42 * k), claro)

for nome, f, w, h, alvo, elev, esc in (("jato", jato, 288, 384, (0, 0, 1.5), 22, 3.7), ("raiz", raiz, 256, 256, (0.12, 0, 0.78), 25, 2.3), ("raio", raio, 256, 512, (0.2, 0, 2.5), 0, 5.2), ("onda", onda, 512, 256, (0, 0, 0.85), 30, 5.3)):
    sc = cena(w, h); random.seed(5); f(); foto(sc, nome, alvo, elev, esc)
