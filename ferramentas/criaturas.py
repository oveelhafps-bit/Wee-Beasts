# Criaturas de elemento do Wee Beasts, modeladas com formas simples no Blender.
# Estilo: formas grandes e robustas, sombreado suave de desenho, olhos que brilham. Desenhos próprios.
# blender -b --factory-startup -P ferramentas/criaturas.py -- <saida_pasta> [chave1,chave2]
import bpy, sys, os, math, random
from mathutils import Vector, Euler, noise

a = sys.argv[sys.argv.index("--") + 1:]
OUT = a[0]
SO = a[1].split(",") if len(a) > 1 and a[1] else None

def lin(h): return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)

def toon(nome, hx, emis=0.0):
    """sombreado de desenho pintado: sombra fria, meio-tom e luz com passagem curta, mais escuro perto do chão, um brilho curto
    de verniz e uma luz de contorno clara do lado de cima (é o que solta a fera do fundo)"""
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear(); N = nt.nodes.new; L = nt.links.new
    out = N("ShaderNodeOutputMaterial")
    dif = N("ShaderNodeBsdfDiffuse")
    s2r = N("ShaderNodeShaderToRGB")
    rp = N("ShaderNodeValToRGB"); rp.color_ramp.interpolation = 'EASE'
    e = rp.color_ramp.elements
    b = Vector(lin(hx)[:3])
    sombra = Vector((b.x * 0.36, b.y * 0.42, b.z * 0.6))       # sombra puxando para o azul
    e[0].position = 0.08; e[0].color = tuple(sombra) + (1,)
    e[1].position = 0.30; e[1].color = tuple(b * 0.82) + (1,)
    e3 = e.new(0.52); e3.color = tuple(b) + (1,)
    e4 = e.new(0.86); e4.color = tuple(min(1, c * 1.22 + 0.05) for c in b) + (1,)
    L(dif.outputs[0], s2r.inputs[0]); L(s2r.outputs["Color"], rp.inputs["Fac"])
    # mais escuro e frio perto do chão
    geo = N("ShaderNodeNewGeometry"); sep = N("ShaderNodeSeparateXYZ"); L(geo.outputs["Position"], sep.inputs[0])
    alt = N("ShaderNodeMapRange"); alt.inputs[1].default_value = 0.0; alt.inputs[2].default_value = 0.85; alt.inputs[3].default_value = 0.68; alt.inputs[4].default_value = 1.0
    L(sep.outputs["Z"], alt.inputs[0])
    chao = N("ShaderNodeMixRGB"); chao.blend_type = 'MULTIPLY'; chao.inputs[0].default_value = 1.0
    cz = N("ShaderNodeCombineRGB") if hasattr(bpy.types, "ShaderNodeCombineRGB") else None
    frio = N("ShaderNodeMixRGB"); frio.inputs[1].default_value = (0.62, 0.68, 0.9, 1); frio.inputs[2].default_value = (1, 1, 1, 1)
    quanto = N("ShaderNodeMapRange"); quanto.inputs[1].default_value = 0.68; quanto.inputs[2].default_value = 1.0
    L(alt.outputs[0], quanto.inputs[0]); L(quanto.outputs[0], frio.inputs[0])
    L(rp.outputs["Color"], chao.inputs[1]); L(frio.outputs[0], chao.inputs[2])
    # brilho curto de verniz
    gl = N("ShaderNodeBsdfGlossy"); gl.inputs["Roughness"].default_value = 0.32
    g2 = N("ShaderNodeShaderToRGB"); L(gl.outputs[0], g2.inputs[0])
    gr = N("ShaderNodeValToRGB"); gr.color_ramp.elements[0].position = 0.55; gr.color_ramp.elements[1].position = 0.75
    L(g2.outputs["Color"], gr.inputs["Fac"])
    soma = N("ShaderNodeMixRGB"); soma.blend_type = 'ADD'; soma.inputs[0].default_value = 0.16
    L(chao.outputs[0], soma.inputs[1]); L(gr.outputs["Color"], soma.inputs[2])
    # luz de contorno: só onde a face foge da câmera E olha para cima
    lw = N("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.42
    rr = N("ShaderNodeValToRGB"); rr.color_ramp.elements[0].position = 0.5; rr.color_ramp.elements[1].position = 0.72
    L(lw.outputs["Facing"], rr.inputs["Fac"])
    nz = N("ShaderNodeSeparateXYZ"); L(geo.outputs["Normal"], nz.inputs[0])
    cima = N("ShaderNodeMapRange"); cima.inputs[1].default_value = -0.15; cima.inputs[2].default_value = 0.55
    L(nz.outputs["Z"], cima.inputs[0])
    vez = N("ShaderNodeMath"); vez.operation = 'MULTIPLY'; L(rr.outputs["Color"], vez.inputs[0]); L(cima.outputs[0], vez.inputs[1])
    forca = N("ShaderNodeMath"); forca.operation = 'MULTIPLY'; forca.inputs[1].default_value = 0.5; L(vez.outputs[0], forca.inputs[0])
    aro = N("ShaderNodeMixRGB"); aro.blend_type = 'SCREEN'; aro.inputs[2].default_value = tuple(min(1, c * 0.5 + 0.55) for c in b) + (1,)
    L(forca.outputs[0], aro.inputs[0]); L(soma.outputs[0], aro.inputs[1])
    em = N("ShaderNodeEmission"); em.inputs["Strength"].default_value = 1.0 + emis
    L(aro.outputs[0], em.inputs["Color"]); L(em.outputs[0], out.inputs[0])
    if cz: nt.nodes.remove(cz)
    return m

def luz(nome, hx, forca=2.5):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(hx); em.inputs["Strength"].default_value = forca
    nt.links.new(em.outputs[0], out.inputs[0]); return m

def liso(o, n=1, suave=True):
    for p in o.data.polygons: p.use_smooth = suave
    if n:
        md = o.modifiers.new("liso", "SUBSURF"); md.levels = n; md.render_levels = n

def bola(pos, esc, mat, rot=(0, 0, 0), n=1):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, location=pos)
    o = bpy.context.object; o.scale = esc; o.rotation_euler = Euler(rot); o.data.materials.append(mat); liso(o, n); return o

def pedra(pos, esc, mat, rot=(0, 0, 0), sem=0, forca=0.22):
    """bloco de pedra facetado: icosfera deformada com ruído, faces chapadas e cantos chanfrados"""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=pos)
    o = bpy.context.object
    off = Vector((sem * 3.1, sem * 1.7, sem * 2.3))
    for v in o.data.vertices:
        d = noise.noise(v.co * 1.3 + off)
        v.co *= 1 + d * forca
        v.co.z = max(v.co.z, -0.75)      # base mais reta
    o.scale = esc; o.rotation_euler = Euler(rot); o.data.materials.append(mat)
    bv = o.modifiers.new("chanfro", "BEVEL"); bv.width = 0.04; bv.segments = 2
    for p in o.data.polygons: p.use_smooth = False
    return o

def cristal(pos, alt, larg, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=larg, radius2=larg * 0.25, depth=alt, location=pos)
    o = bpy.context.object; o.rotation_euler = Euler(rot); o.data.materials.append(mat)
    # ponta facetada
    for v in o.data.vertices:
        if v.co.z > 0: v.co.z += larg * 0.6 if abs(v.co.x) < 0.01 else 0
    bv = o.modifiers.new("chanfro", "BEVEL"); bv.width = 0.02
    return o

def tubo(pts, raio, mat, raios=None):
    cu = bpy.data.curves.new("t", 'CURVE'); cu.dimensions = '3D'
    sp = cu.splines.new('BEZIER'); sp.bezier_points.add(len(pts) - 1)
    for i, (p, c) in enumerate(zip(sp.bezier_points, pts)):
        p.co = c; p.handle_left_type = p.handle_right_type = 'AUTO'; p.radius = raios[i] if raios else 1.0
    cu.bevel_depth = raio; cu.bevel_resolution = 5; cu.use_fill_caps = True
    o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o); o.data.materials.append(mat); return o

def dente_cone(pos, larg, alt, mat):
    """dente em cone, de ponta para baixo"""
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=larg, radius2=0, depth=alt, location=pos)
    o = bpy.context.object; o.rotation_euler = (math.pi, 0, 0); o.data.materials.append(mat); return o

PISCA = False

def olhos_luz(c, sep, tam, cor, bravo=0.0, forma=(1.0, 0.75)):
    """olhos que brilham; 'bravo' inclina uma sobrancelha de pedra por cima"""
    m = luz("olho", cor, 1.15)
    pu = luz("pupila", "14101c", 1.0); br = luz("brilho", "ffffff", 1.6)
    for lado in (-1, 1):
        o = c + Vector((lado * sep, 0, 0)); rx, rz = tam * forma[0] * 1.15, tam * forma[1] * 1.15
        bola(o, (rx, tam * 0.4, rz * (0.12 if PISCA else 1)), m, n=1)
        if PISCA: continue
        bola(o + Vector((-lado * rx * 0.12, -tam * 0.34, -rz * 0.05)), (rx * 0.46, tam * 0.12, rz * 0.56), pu, n=1)
        bola(o + Vector((-lado * rx * 0.12 - rx * 0.16, -tam * 0.44, rz * 0.22)), (rx * 0.17, tam * 0.06, rz * 0.2), br, n=1)

def chama(base, tam, cores=("ff5a1a", "ff9a2a", "ffe25a"), lado=0.0):
    for i, (cor, s) in enumerate(zip(cores, (1.0, 0.74, 0.48))):
        m = toon("chama%d" % i, cor, emis=0.5)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16)
        o = bpy.context.object; o.data.materials.append(m)
        for v in o.data.vertices:
            z = v.co.z
            if z > 0:
                k = (1 - z) ** 1.3
                v.co.x = v.co.x * k + lado * z * z * 0.6; v.co.y *= k; v.co.z = z * 2.4
        o.scale = (tam * s, tam * s * 0.8, tam * s); o.location = base + Vector((0, -0.06 * i, tam * 0.1 * i)); liso(o, 1)
    return o

# ---- partes que se mexem: nas imagens paradas não mudam nada; animacoes.py gira, move e estica cada uma em volta do pivô
ANIMA = False        # animacoes.py liga: algumas feras ganham peças que só aparecem em movimento (nome começando em "x_")
PARTES = {}          # nome -> (pivô, parte mãe); cada objeto guarda em "parte" o nome da sua
PARTE = "tudo"
def parte(nome, pivo=(0, 0, 0), mae="tudo"):
    """o que for modelado daqui em diante é desta parte; "tudo" é a fera inteira e "corpo" costuma ser mãe do resto"""
    global PARTE
    for o in bpy.context.scene.objects:
        if "parte" not in o: o["parte"] = PARTE
    PARTE = nome
    if nome not in PARTES: PARTES[nome] = (Vector(pivo), mae)
def ld(lado): return "_e" if lado < 0 else "_d"      # esquerda ou direita de quem olha a imagem de frente
def monta(f):
    """modela uma fera do zero, com as partes marcadas"""
    PARTES.clear(); parte("tudo"); f(); parte("tudo")

# ---------------------------------------------------------------- criaturas
def fagulhas():
    """espírito de fogo pequeno: cabeça de labaredas, olhos ocos claros e capa com fivela"""
    rosto = toon("rosto", "f4762a", 0.35)
    parte("cabeca", (0, 0, 0.72), "corpo")
    bola(Vector((0, 0, 0.95)), (0.5, 0.42, 0.48), rosto)
    for lado_o in (-1, 1):      # orelhas pontudas
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.15, radius2=0, depth=0.46, location=(lado_o * 0.56, 0.02, 0.98))
        o = bpy.context.object; o.rotation_euler = (0, lado_o * math.radians(72), 0); o.scale = (1, 0.4, 1); o.data.materials.append(rosto); liso(o, 1)
    for i, (x, alt, tam, lado) in enumerate([(0, 1.15, 0.42, 0.0), (-0.3, 1.0, 0.3, -0.5), (0.32, 1.05, 0.32, 0.6), (-0.12, 1.2, 0.24, -0.3), (0.18, 1.2, 0.22, 0.4)]):
        parte("fogo%d" % i, (x, 0.05, alt), "cabeca")
        chama(Vector((x, 0.05, alt)), tam, lado=lado)
    parte("cabeca")
    tubo([Vector((-0.14, -0.4, 0.75)), Vector((0.0, -0.43, 0.71)), Vector((0.17, -0.39, 0.79))], 0.018, toon("bc", "5a1a10"))
    parte("olhos", (0, -0.42, 0.95), "cabeca")
    olhos_luz(Vector((0, -0.42, 0.95)), 0.18, 0.13, "ffd84a", forma=(0.8, 1.0))
    for lado_s in (-1, 1): bola(Vector((lado_s * 0.18, -0.42, 1.12)), (0.13, 0.03, 0.035), toon("sobr", "a03a14"), rot=(0, -lado_s * 0.45, 0))
    if ANIMA:      # bocona de mordida
        parte("x_boca", (0, -0.4, 0.8), "cabeca")
        bola(Vector((0, -0.43, 0.76)), (0.24, 0.07, 0.17), toon("goela", "5a1210"))
        for i in range(4): dente_cone(Vector((-0.135 + i * 0.09, -0.48, 0.86)), 0.045, 0.11, toon("dente", "fff4d0"))
    parte("corpo", (0, 0, 0.1))
    capa = toon("capa", "a02228"); couro = toon("couro", "6a3a22"); ouro = toon("ouro", "f2b23a")
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.72, radius2=0.32, depth=0.7, location=(0, 0.02, 0.35))
    o = bpy.context.object; o.data.materials.append(capa)
    for v in o.data.vertices:
        if v.co.z < 0: v.co.x *= 1 + 0.08 * math.sin(math.atan2(v.co.y, v.co.x) * 7)
    liso(o, 1)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.36, minor_radius=0.1, location=(0, 0, 0.68)); o = bpy.context.object; o.data.materials.append(capa); liso(o, 1)
    bola(Vector((0, -0.42, 0.68)), (0.1, 0.05, 0.1), ouro)
    bola(Vector((0, -0.4, 0.3)), (0.3, 0.12, 0.07), couro)
    bola(Vector((0, -0.5, 0.3)), (0.09, 0.03, 0.07), ouro)
    for lado_b in (-1, 1):
        tubo([Vector((lado_b * 0.3, -0.05, 0.62)), Vector((lado_b * 0.52, -0.2, 0.5)), Vector((lado_b * 0.58, -0.32, 0.58))], 0.06, rosto, [1, 0.9, 0.85])
        bola(Vector((lado_b * 0.59, -0.34, 0.6)), (0.075, 0.075, 0.075), rosto)
    chama(Vector((0.59, -0.36, 0.68)), 0.13)
    for lado in (-1, 1):
        parte("pe" + ld(lado), (lado * 0.17, 0, 0.3))
        bola(Vector((lado * 0.17, -0.12, 0.03)), (0.11, 0.14, 0.08), couro)

def pedregao():
    """golem de pedra: cabeça-bloco, punhos enormes, olhos de brasa e cinto com runa"""
    p = toon("pedra", "4a6650"); p2 = toon("pedra2", "36493e"); cinto = toon("cinto", "7a4a2e"); runa = luz("runa", "ff9a3a", 1.4); musgo = toon("musgo", "6a9a3a"); marfim = toon("marfim", "f2e2b8")
    parte("corpo", (0, 0, 0.6))
    pedra((0, 0, 1.0), (0.75, 0.6, 0.62), p, sem=1)                       # tronco
    parte("cabeca", (0, 0, 1.45), "corpo")
    pedra((0, -0.05, 1.72), (0.55, 0.48, 0.45), p2, sem=2)                # cabeça
    pedra((0, -0.4, 1.86), (0.42, 0.12, 0.1), p, sem=8, forca=0.1)        # sobrancelha brava
    for ladop in (-1, 1):      # presas que sobem do queixo
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.075, radius2=0, depth=0.3, location=(ladop * 0.23, -0.47, 1.5))
        o = bpy.context.object; o.rotation_euler = (math.radians(-12), ladop * 0.2, 0); o.data.materials.append(marfim)
    parte("olhos", (0, -0.5, 1.68), "cabeca")
    olhos_luz(Vector((0, -0.5, 1.68)), 0.22, 0.13, "ff8a1a", forma=(1.0, 0.9))
    if ANIMA:      # bocarra do golpe
        parte("x_boca", (0, -0.5, 1.46), "cabeca")
        bola(Vector((0, -0.5, 1.45)), (0.27, 0.1, 0.12), toon("goela", "2a1a16")); bola(Vector((0, -0.55, 1.41)), (0.16, 0.08, 0.06), runa)
    for lado in (-1, 1):
        parte("braco" + ld(lado), (lado * 0.85, 0, 1.35), "corpo")
        pedra((lado * 0.95, 0, 1.35), (0.38, 0.38, 0.36), p2, sem=3 + lado)       # ombro
        bola(Vector((lado * 0.98, 0.0, 1.62)), (0.3, 0.3, 0.13), musgo)
        parte("punho" + ld(lado), (lado * 1.0, -0.03, 1.1), "braco" + ld(lado))
        pedra((lado * 1.05, -0.05, 0.85), (0.28, 0.28, 0.4), p, sem=5 + lado)     # braço
        pedra((lado * 1.08, -0.15, 0.32), (0.42, 0.42, 0.36), p2, sem=7 + lado)   # punho
        parte("perna" + ld(lado), (lado * 0.38, 0, 0.55))
        pedra((lado * 0.38, 0, 0.28), (0.3, 0.32, 0.32), p, sem=9 + lado)         # perna
        parte("braco" + ld(lado))
        bola(Vector((lado * 0.95, -0.36, 1.4)), (0.06, 0.02, 0.06), runa)
    parte("corpo")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.66, minor_radius=0.09, location=(0, 0, 0.62)); o = bpy.context.object; o.scale = (1, 0.82, 1); o.data.materials.append(cinto)
    pedra((0, -0.55, 0.62), (0.2, 0.08, 0.2), toon("fivela", "a0703a"), sem=4, forca=0.05)
    bola(Vector((0, -0.64, 0.62)), (0.08, 0.02, 0.08), runa)

def nevasco():
    """golem de gelo: corpanzil facetado, grandes cristais nas costas e nos punhos, boca de dentes"""
    gelo = toon("gelo", "3a78b8"); gelo2 = toon("gelo2", "5a9ad8"); cris = toon("cristal", "b4ecff", 0.5); dente = toon("dente", "e8eef4")
    parte("corpo", (0, 0.05, 0.55))
    pedra((0, 0.1, 1.05), (0.85, 0.7, 0.7), gelo, sem=11, forca=0.12)
    parte("cabeca", (0, -0.35, 1.2), "corpo")
    pedra((0, -0.5, 1.2), (0.46, 0.4, 0.36), gelo2, sem=12, forca=0.1)
    parte("queixo", (0, -0.55, 1.08), "cabeca")
    pedra((0, -0.75, 1.0), (0.38, 0.2, 0.16), gelo, sem=13, forca=0.08)
    if ANIMA:      # goela escura para o rugido
        parte("x_goela", (0, -0.75, 1.02), "cabeca")
        bola(Vector((0, -0.8, 0.98)), (0.3, 0.1, 0.16), toon("goela", "14264a"))
    parte("cabeca")
    pedra((0, -0.78, 1.38), (0.36, 0.12, 0.08), gelo, sem=14, forca=0.05)
    for i in range(6):
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.055, radius2=0, depth=0.16, location=(-0.25 + i * 0.1, -0.9, 1.12))
        o = bpy.context.object; o.rotation_euler = (math.pi, 0, 0); o.data.materials.append(dente)
    parte("olhos", (0, -0.86, 1.3), "cabeca")
    olhos_luz(Vector((0, -0.86, 1.3)), 0.16, 0.075, "c4f6ff")
    parte("corpo")
    for (x, y, z, h, r, rx) in [(0, 0.3, 1.6, 1.2, 0.28, -0.35), (-0.42, 0.3, 1.5, 0.9, 0.22, -0.3), (0.45, 0.3, 1.52, 1.0, 0.24, -0.3), (-0.15, 0.55, 1.4, 0.7, 0.18, -0.6), (0.25, 0.6, 1.35, 0.6, 0.16, -0.7), (-0.65, 0.1, 1.35, 0.55, 0.15, -0.2), (0.7, 0.1, 1.38, 0.6, 0.15, -0.2)]:
        cristal((x, y, z), h, r, cris, rot=(rx, x * 0.5, 0))
    for lado in (-1, 1):
        parte("braco" + ld(lado), (lado * 0.85, -0.08, 1.2), "corpo")
        pedra((lado * 0.95, -0.1, 1.2), (0.36, 0.36, 0.34), gelo2, sem=15 + lado)
        parte("punho" + ld(lado), (lado * 1.0, -0.17, 0.98), "braco" + ld(lado))
        pedra((lado * 1.05, -0.25, 0.7), (0.28, 0.28, 0.4), gelo, sem=17 + lado)
        pedra((lado * 1.1, -0.35, 0.28), (0.42, 0.4, 0.32), gelo2, sem=19 + lado)
        for d in range(3):
            bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=0.085, radius2=0, depth=0.34, location=(lado * (1.1 + (d - 1) * 0.22), -0.76, 0.2))
            o = bpy.context.object; o.rotation_euler = (math.radians(104), 0, 0); o.data.materials.append(cris)
        cristal((lado * 1.25, -0.3, 0.55), 0.7, 0.16, cris, rot=(0, lado * 0.7, 0))
        parte("braco" + ld(lado))
        cristal((lado * 1.0, -0.1, 1.5), 0.55, 0.14, cris, rot=(0, lado * 0.4, 0))
        parte("perna" + ld(lado), (lado * 0.42, 0.05, 0.5))
        pedra((lado * 0.42, 0.05, 0.25), (0.3, 0.32, 0.28), gelo, sem=21 + lado)

def faiscol():
    """sapo elétrico mal-humorado: barrigão, olhos amarelos semicerrados, faíscas nas costas"""
    pele = toon("pele", "2c6266"); barriga = toon("barriga", "f0e2b8"); olho = toon("olho", "d2dc52"); laranja = toon("laranja", "f2902a", 0.3); verruga = toon("verruga", "1e4a4e"); preto = luz("preto", "111111", 1.0)
    maos = toon("maos", "5c9a48"); raio = luz("raio", "fff27a", 3.0)
    parte("corpo", (0, 0, 0.08))
    bola(Vector((0, 0, 0.62)), (0.72, 0.62, 0.58), pele)
    parte("barriga", (0, -0.2, 0.5), "corpo")
    bola(Vector((0, -0.28, 0.5)), (0.6, 0.38, 0.43), barriga)
    parte("corpo")
    tubo([Vector((-0.46, -0.44, 0.86)), Vector((-0.2, -0.6, 0.9)), Vector((0.2, -0.6, 0.9)), Vector((0.46, -0.44, 0.86))], 0.022, toon("bocao", "12282c"))      # bocão fechado, caído nos cantos
    for (vx, vy, vz, vt) in [(-0.5, 0.25, 0.95, 0.07), (0.45, 0.3, 0.98, 0.06), (0.1, 0.45, 1.08, 0.075), (-0.2, 0.5, 0.9, 0.05), (0.55, 0.05, 0.8, 0.05), (-0.6, 0.0, 0.75, 0.055)]:
        bola(Vector((vx, vy, vz)), (vt, vt, vt * 0.6), verruga)
    for lado_a in (-1, 1):      # antenas
        tubo([Vector((lado_a * 0.2, 0.05, 1.15)), Vector((lado_a * 0.3, 0.0, 1.5)), Vector((lado_a * 0.46, -0.05, 1.62))], 0.03, pele, [1, 0.8, 0.7])
        bola(Vector((lado_a * 0.48, -0.06, 1.66)), (0.085, 0.085, 0.085), laranja)
    if ANIMA:      # bocarra aberta, só na hora do choque
        parte("x_boca", (0, -0.5, 0.86), "corpo")
        bola(Vector((0, -0.5, 0.84)), (0.42, 0.14, 0.17), toon("goela", "22103a"))
        bola(Vector((0, -0.58, 0.75)), (0.26, 0.09, 0.08), toon("lingua", "f06a8a"))
    for lado in (-1, 1):
        parte("olho" + ld(lado), (lado * 0.36, -0.1, 0.95), "corpo")
        bola(Vector((lado * 0.36, -0.15, 1.1)), (0.2, 0.19, 0.2), olho)
        parte("tedio" + ld(lado), (lado * 0.36, -0.36, 1.15), "olho" + ld(lado))
        bola(Vector((lado * 0.36, -0.335, 1.11)), (0.12, 0.02, 0.025), preto)      # pálpebra de tédio
        if ANIMA:      # olho arregalado do choque
            parte("x_pupila" + ld(lado), (lado * 0.36, -0.36, 1.13), "olho" + ld(lado))
            bola(Vector((lado * 0.36, -0.33, 1.1)), (0.065, 0.03, 0.085), preto)
        parte("palpebra" + ld(lado), (lado * 0.36, -0.1, 1.12), "olho" + ld(lado))
        bola(Vector((lado * 0.36, -0.1, 1.19)), (0.22, 0.19, 0.12), pele)          # pálpebra de cima
        parte("mao" + ld(lado), (lado * 0.55, -0.1, 0.72), "corpo")
        bola(Vector((lado * 0.62, -0.25, 0.48)), (0.16, 0.18, 0.2), maos)
        parte("pe" + ld(lado), (lado * 0.4, 0.0, 0.2))
        bola(Vector((lado * 0.45, -0.3, 0.08)), (0.28, 0.24, 0.08), maos)
        for d in range(3): bola(Vector((lado * (0.45 + (d - 1) * 0.17), -0.52, 0.07)), (0.075, 0.09, 0.06), maos)
        if ANIMA: tubo([Vector((lado * 0.42, -0.12, 0.1)), Vector((lado * 0.42, 0.06, 0.32)), Vector((lado * 0.3, 0.05, 0.62))], 0.12, pele, [0.7, 1.0, 1.1])      # coxa: escondida no corpo, aparece no pulo
        parte("corpo")
        bola(Vector((lado * 0.08, -0.6, 0.92)), (0.015, 0.01, 0.015), preto)
    for k in range(3):
        x = -0.3 + k * 0.3
        parte("raio%d" % k, (x, 0.45, 0.95), "corpo")
        tubo([Vector((x, 0.45, 0.95)), Vector((x + 0.12, 0.55, 1.12)), Vector((x - 0.04, 0.58, 1.2)), Vector((x + 0.1, 0.62, 1.4))], 0.035, raio, [1, 0.8, 0.8, 0.2])

def espinheiro():
    """árvore viva: tronco com rosto, copa de folhas grandes, braços de galho e raízes nos pés"""
    casca = toon("casca", "70492a"); casca2 = toon("casca2", "4c3220"); folha = toon("folha", "3c8a2c"); folha2 = toon("folha2", "5aaa38")
    parte("corpo", (0, 0, 0.25))
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.42, depth=1.3, location=(0, 0, 0.85))
    o = bpy.context.object; o.data.materials.append(casca)
    for v in o.data.vertices:
        v.co.x *= 1 + 0.2 * (v.co.z < 0) ; v.co.y *= 1 + 0.2 * (v.co.z < 0)
    liso(o, 1)
    parte("copa", (0, 0, 1.45), "corpo")
    for i in range(14):
        ang = i / 14 * math.tau; rr = 0.5 + 0.15 * (i % 3)
        parte("folha%d" % i, (math.cos(ang) * rr * 0.3, math.sin(ang) * rr * 0.24, 1.7), "copa")
        bola(Vector((math.cos(ang) * rr, math.sin(ang) * rr * 0.8, 1.75 + 0.2 * math.sin(i * 1.7))), (0.32, 0.28, 0.26), folha if i % 2 else folha2, rot=(0, 0, ang))
    parte("copa")
    bola(Vector((0, 0, 1.95)), (0.55, 0.5, 0.4), folha2)
    parte("olhos", (0, -0.42, 1.12), "corpo")
    olhos_luz(Vector((0, -0.42, 1.12)), 0.15, 0.065, "ffb83a")
    parte("corpo")
    for lado_s in (-1, 1): bola(Vector((lado_s * 0.17, -0.41, 1.27)), (0.19, 0.07, 0.06), casca2, rot=(0, -lado_s * 0.45, 0))
    bola(Vector((0, -0.46, 0.98)), (0.075, 0.09, 0.13), casca2)      # nariz
    for (kx, kz, kt) in [(-0.3, 0.62, 0.07), (0.28, 0.5, 0.06), (0.32, 0.95, 0.05)]: bola(Vector((kx, -0.36, kz)), (kt, 0.04, kt), casca2)
    for i in range(7):      # segunda fileira da copa, mais alta
        ang = i / 7 * math.tau + 0.3
        bola(Vector((math.cos(ang) * 0.36, math.sin(ang) * 0.3, 2.08 + 0.08 * math.sin(i * 2.1))), (0.3, 0.27, 0.25), folha2 if i % 2 else folha, rot=(0, 0, ang))
    bola(Vector((0, 0, 2.3)), (0.36, 0.33, 0.26), folha2)
    parte("boca", (0, -0.42, 0.8), "corpo")
    tubo([Vector((-0.17, -0.42, 0.74)), Vector((0, -0.45, 0.81)), Vector((0.17, -0.42, 0.74))], 0.032, toon("boca", "2a1a10"))
    if ANIMA:      # boca aberta e espinhos que saltam da copa na hora do tiro
        parte("x_boca", (0, -0.42, 0.78), "corpo")
        bola(Vector((0, -0.46, 0.76)), (0.17, 0.08, 0.15), toon("goela", "2a120a"))
        for i in range(13):
            ang = (i / 8 if i < 8 else i / 5 + 0.1) * math.tau + 0.2; d = Vector((math.cos(ang), math.sin(ang) * 0.8, 0.12 if i < 8 else 1.1)).normalized()
            parte("x_espinho%d" % i, Vector((0, 0, 1.75)) + d * 0.6, "copa")
            bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.1, radius2=0, depth=0.55, location=Vector((0, 0, 1.75)) + d * (1.0 if i < 8 else 0.72))
            o = bpy.context.object; o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); o.data.materials.append(toon("espinho", "f4e8b0"))
    for lado in (-1, 1):
        parte("braco" + ld(lado), (lado * 0.35, 0, 1.15), "corpo")
        tubo([Vector((lado * 0.35, 0, 1.15)), Vector((lado * 0.75, -0.1, 1.0)), Vector((lado * 0.85, -0.2, 0.65))], 0.13, casca, [1, 0.9, 0.8])
        bola(Vector((lado * 0.88, -0.22, 0.55)), (0.2, 0.2, 0.2), casca2)
        bola(Vector((lado * 0.72, -0.1, 1.05)), (0.15, 0.12, 0.1), folha)
        parte("raiz")
        for r in range(3):
            ang = lado * (0.3 + r * 0.45)
            tubo([Vector((lado * 0.25, 0, 0.3)), Vector((math.sin(ang) * 0.55, -math.cos(ang) * 0.35, 0.08)), Vector((math.sin(ang) * 0.75, -math.cos(ang) * 0.5, 0.0))], 0.08, casca2, [1, 0.6, 0.2])

def asa(lado, pos, larg, alt, mat, rot=0.0):
    """asa de membrana: três gomos achatados em leque, saindo do ombro, com nervuras"""
    p = Vector(pos)
    for k, (ang, comp) in enumerate([(0.55, 1.0), (0.05, 0.85), (-0.45, 0.65)]):
        dx = math.cos(ang) * larg * comp * 0.5; dz = math.sin(ang) * alt * comp * 0.6
        bola(p + Vector((lado * dx, 0.05, dz)), (larg * comp * 0.5, 0.025, alt * 0.32), mat, rot=(0, -lado * ang, 0))
        tubo([p, p + Vector((lado * dx * 2, 0.02, dz * 2))], 0.022, mat, [1.0, 0.3])
    return None
def chifre(base, lado, tam, mat, curva=0.6):
    tubo([base, base + Vector((lado * tam * 0.4, 0, tam * 0.5)), base + Vector((lado * tam * curva, 0.05, tam * 0.95))], tam * 0.16, mat, [1.0, 0.6, 0.1])

def javabrasa():
    """diabinho alado de fogo: sorriso de dentes, chifres curvos, garras escuras e cauda de ponta"""
    pele = toon("pele", "c42828"); escuro = toon("escuro", "3a2a30"); osso = toon("osso", "3c2a2a"); dente = toon("dente", "fff4d0"); boca_m = toon("bocam", "4a1a3a")
    parte("corpo", (0, 0, 0.45))
    bola(Vector((0, 0, 0.75)), (0.32, 0.28, 0.4), pele)
    bola(Vector((0, -0.18, 0.72)), (0.2, 0.12, 0.25), toon("barriga", "e2603a"))
    parte("cabeca", (0, 0, 1.05), "corpo")
    c = Vector((0, -0.05, 1.32)); r = 0.42
    bola(c, (r * 1.05, r * 0.92, r * 0.85), pele)
    bola(c + Vector((0, -r * 0.62, -r * 0.25)), (r * 0.62, r * 0.32, r * 0.3), boca_m)
    for i in range(5):
        x = -0.2 + i * 0.1
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.04, radius2=0, depth=0.14 if i in (0, 4) else 0.09, location=c + Vector((x, -r * 0.88, -r * 0.08)))
        o = bpy.context.object; o.rotation_euler = (math.pi, 0, 0); o.data.materials.append(dente)
    olhos_luz(c + Vector((0, -r * 0.8, r * 0.28)), 0.17, 0.1, "ffd23a", forma=(1, 1))
    for lado_s in (-1, 1): bola(c + Vector((lado_s * 0.17, -r * 0.84, r * 0.62)), (0.15, 0.035, 0.04), osso, rot=(0, -lado_s * 0.5, 0))
    chama(c + Vector((0, -0.05, r * 0.72)), 0.17, cores=("8a1418", "c02222", "ee4a2a"))
    if ANIMA:      # bocarra do ataque
        parte("x_boca", (0, -0.35, 1.2), "cabeca")
        bola(c + Vector((0, -r * 0.72, -r * 0.42)), (r * 0.6, r * 0.3, r * 0.42), boca_m)
        for i in range(5): dente_cone(c + Vector((-0.2 + i * 0.1, -r * 0.98, -r * 0.12)), 0.045, 0.15, dente)
    for lado in (-1, 1):
        parte("cabeca")
        chifre(c + Vector((lado * r * 0.5, 0, r * 0.6)), lado, 0.55, osso)
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.2, radius2=0.0, depth=0.5, location=c + Vector((lado * r * 1.05, 0.05, r * 0.15)))
        o = bpy.context.object; o.rotation_euler = (0, lado * math.radians(80), 0); o.scale = (1, 0.35, 1); o.data.materials.append(pele); liso(o, 1)
        parte("asa" + ld(lado), (lado * 0.2, 0.25, 0.95), "corpo")
        asa(lado, Vector((lado * 0.2, 0.25, 0.95)), 0.98, 0.72, toon("asav", "7c1c26"), rot=0.3)
        parte("braco" + ld(lado), (lado * 0.25, -0.05, 0.95), "corpo")
        tubo([Vector((lado * 0.25, -0.05, 0.95)), Vector((lado * 0.45, -0.2, 0.7)), Vector((lado * 0.5, -0.3, 0.5))], 0.06, pele)
        for d in range(3):
            tubo([Vector((lado * 0.5, -0.3, 0.5)), Vector((lado * (0.5 + (d - 1) * 0.06), -0.42, 0.42)), Vector((lado * (0.5 + (d - 1) * 0.1), -0.45, 0.36))], 0.025, escuro, [1, 0.7, 0.1])
        parte("perna" + ld(lado), (lado * 0.15, 0, 0.5))
        tubo([Vector((lado * 0.15, 0, 0.45)), Vector((lado * 0.2, -0.05, 0.2)), Vector((lado * 0.22, -0.12, 0.05))], 0.07, escuro)
        if ANIMA: tubo([Vector((lado * 0.16, -0.01, 0.4)), Vector((lado * 0.13, 0, 0.58))], 0.075, escuro, [1, 1.1])      # coxa: escondida no corpo
    parte("cauda", (0, 0.22, 0.5), "corpo")
    tubo([Vector((0, 0.25, 0.5)), Vector((0.3, 0.5, 0.3)), Vector((0.55, 0.45, 0.55)), Vector((0.6, 0.35, 0.8))], 0.05, pele, [1, 0.8, 0.6, 0.4])
    bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.12, radius2=0, depth=0.2, location=(0.6, 0.35, 0.9)); bpy.context.object.data.materials.append(escuro)

def cinzalada():
    """morcego de brasa: corpo redondo de carvão, asas largas com veios em brasa e olhos acesos"""
    carvao = toon("carvao", "2a252e"); brasa = toon("brasa", "f58a2a", 0.25); asa_m = toon("asa", "f0792a", 0.15)
    parte("corpo", (0, 0, 0.9))
    bola(Vector((0, 0, 0.9)), (0.48, 0.42, 0.48), carvao)
    parte("focinho", (0, -0.2, 0.85), "corpo")
    bola(Vector((0, -0.2, 0.74)), (0.34, 0.26, 0.3), brasa)
    if ANIMA:      # goela acesa na hora de cuspir
        parte("x_goela", (0, -0.4, 0.8), "corpo")
        bola(Vector((0, -0.42, 0.79)), (0.24, 0.1, 0.24), toon("goela", "7a1408"))
        bola(Vector((0, -0.48, 0.76)), (0.15, 0.08, 0.15), luz("fogo", "ffe07a", 2.0))
    parte("corpo")
    olhos_luz(Vector((0, -0.42, 1.05)), 0.18, 0.085, "ff3a2a", forma=(1, 0.9))
    for lado in (-1, 1):
        parte("corpo")
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.15, radius2=0, depth=0.45, location=(lado * 0.28, 0, 1.4))
        o = bpy.context.object; o.rotation_euler = (0, lado * 0.3, 0); o.data.materials.append(carvao)
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.09, radius2=0, depth=0.3, location=(lado * 0.28, -0.07, 1.37))
        o = bpy.context.object; o.rotation_euler = (0, lado * 0.3, 0); o.data.materials.append(brasa)
        parte("asa" + ld(lado), (lado * 0.35, 0.05, 1.0), "corpo")
        asa(lado, Vector((lado * 0.35, 0.05, 1.0)), 1.0, 0.75, asa_m, rot=0.15)
        for k in range(3):
            tubo([Vector((lado * 0.4, 0, 1.3)), Vector((lado * (0.6 + k * 0.18), -0.05, 1.0 - k * 0.12)), Vector((lado * (0.7 + k * 0.22), -0.08, 0.72 - k * 0.1))], 0.02, toon("veio", "a8481c"), [1, 0.7, 0.3])
        parte("pe" + ld(lado), (lado * 0.15, -0.02, 0.5), "corpo")
        bola(Vector((lado * 0.15, -0.05, 0.4)), (0.07, 0.08, 0.1), carvao)
    parte("presas", (0, -0.42, 0.86), "corpo")
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.05, radius2=0, depth=0.12, location=(-0.1, -0.44, 0.78)); o = bpy.context.object; o.rotation_euler = (math.pi, 0, 0); o.data.materials.append(toon("d", "fff4d0"))
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.05, radius2=0, depth=0.12, location=(0.1, -0.44, 0.78)); o = bpy.context.object; o.rotation_euler = (math.pi, 0, 0); o.data.materials.append(toon("d", "fff4d0"))
    parte("fogo", (0, 0.05, 1.28), "corpo")
    chama(Vector((0, 0.05, 1.3)), 0.11)

def fornalha():
    """fera de fornalha: barriga de ferro com grade acesa, cabeça de focinho e dentes, espinhos nas costas, garras e chaminé soltando chama"""
    tijolo = toon("ferro1", "4c4c58"); tijolo2 = toon("ferro2", "393942"); ferro = toon("ferro", "24242b"); fogo = luz("fogo", "ff8424", 3.0); dente = toon("dente", "f0e6c8")
    parte("corpo", (0, 0, 0.05))
    pedra((0, 0, 0.6), (0.68, 0.62, 0.6), tijolo, sem=31, forca=0.05)
    for (ex, ey, ez, eh) in [(0, 0.5, 1.0, 0.46), (-0.32, 0.45, 0.8, 0.36), (0.32, 0.45, 0.8, 0.36), (0, 0.58, 0.58, 0.4), (-0.3, 0.5, 0.42, 0.3), (0.3, 0.5, 0.42, 0.3)]:      # espinhos de ferro nas costas
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.14, radius2=0, depth=eh, location=(ex, ey + eh * 0.3, ez))
        o = bpy.context.object; o.rotation_euler = (math.radians(-62), 0, 0); o.data.materials.append(ferro)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.37, minor_radius=0.065, location=(0, -0.53, 0.6)); o = bpy.context.object; o.rotation_euler = (math.pi / 2, 0, 0); o.scale = (1, 0.86, 1); o.data.materials.append(ferro)
    for k in range(8):      # rebites em volta da grade
        ang = k / 8 * math.tau + 0.39
        bola(Vector((math.cos(ang) * 0.5, -0.5 + 0.1 * abs(math.cos(ang)), 0.6 + math.sin(ang) * 0.44)), (0.045, 0.03, 0.045), tijolo2)
    tubo([Vector((0, 0.5, 0.35)), Vector((0.25, 0.85, 0.2)), Vector((0.55, 0.95, 0.32))], 0.13, tijolo2, [1, 0.7, 0.3])      # rabo
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.1, radius2=0, depth=0.3, location=(0.66, 0.98, 0.42)); o = bpy.context.object; o.rotation_euler = (0, math.radians(60), 0); o.data.materials.append(ferro)
    for lado in (-1, 1):      # braços curtos com garras
        tubo([Vector((lado * 0.56, -0.1, 0.88)), Vector((lado * 0.78, -0.3, 0.72)), Vector((lado * 0.74, -0.5, 0.52))], 0.12, tijolo2, [1, 0.9, 0.8])
        for d in range(3):
            bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=0.045, radius2=0, depth=0.2, location=(lado * (0.74 + (d - 1) * 0.08), -0.6, 0.44))
            o = bpy.context.object; o.rotation_euler = (math.radians(125), 0, 0); o.data.materials.append(dente)
    parte("topo", (0, 0, 0.95), "corpo")
    pedra((0, -0.06, 1.2), (0.48, 0.46, 0.36), tijolo2, sem=32, forca=0.05)
    pedra((0, -0.5, 1.1), (0.3, 0.24, 0.17), tijolo, sem=36, forca=0.04)      # focinho
    for i in range(5): dente_cone(Vector((-0.2 + i * 0.1, -0.66, 0.97)), 0.045, 0.13 if i % 2 == 0 else 0.09, dente)
    for (ex, ez, eh) in [(0, 1.6, 0.34), (-0.22, 1.54, 0.26), (0.22, 1.54, 0.26)]:
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.1, radius2=0, depth=eh, location=(ex, 0.02, ez)); o = bpy.context.object; o.rotation_euler = (math.radians(-12), ex * 1.2, 0); o.data.materials.append(ferro)
    parte("chamine", (0.15, 0.1, 1.42), "topo")
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.17, depth=0.6, location=(0.2, 0.3, 1.7)); bpy.context.object.data.materials.append(ferro)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.18, minor_radius=0.045, location=(0.2, 0.3, 1.98)); bpy.context.object.data.materials.append(tijolo)
    parte("fogo", (0.2, 0.3, 1.98), "chamine")
    chama(Vector((0.2, 0.3, 2.0)), 0.22)
    parte("boca", (0, -0.5, 0.6), "corpo")
    bola(Vector((0, -0.5, 0.6)), (0.34, 0.1, 0.3), fogo)
    if ANIMA:      # labareda que sai da boca no tiro
        parte("x_jorro", (0, -0.55, 0.6), "corpo")
        for (tam, y, cor) in [(0.36, -0.72, "ff6a1a"), (0.27, -0.86, "ffa02a"), (0.17, -0.98, "fff0a0")]:
            bola(Vector((0, y, 0.6)), (tam, 0.3, tam * 0.85), toon("jorro%s" % cor, cor, 0.6))
    parte("grade", (0, -0.55, 0.6), "corpo")
    for i in range(4):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-0.2 + i * 0.133, -0.59, 0.6)); o = bpy.context.object; o.scale = (0.035, 0.035, 0.56); o.data.materials.append(ferro)
    for z in (0.47, 0.73):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.6, z)); o = bpy.context.object; o.scale = (0.6, 0.035, 0.035); o.data.materials.append(ferro)
    parte("topo")
    olhos_luz(Vector((0, -0.5, 1.3)), 0.19, 0.085, "ffb82a", forma=(1.0, 0.8))
    parte("aba", (0, -0.46, 1.4), "topo")
    for lado in (-1, 1): bola(Vector((lado * 0.2, -0.5, 1.42)), (0.19, 0.06, 0.05), ferro, rot=(0, -lado * 0.42, 0))      # sobrancelhas bravas
    for lado in (-1, 1):
        parte("pe" + ld(lado), (lado * 0.5, -0.1, 0.0))
        pedra((lado * 0.5, -0.15, 0.2), (0.26, 0.3, 0.2), tijolo2, sem=33 + lado)
        for d in range(3):
            bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=0.055, radius2=0, depth=0.2, location=(lado * (0.5 + (d - 1) * 0.13), -0.46, 0.08))
            o = bpy.context.object; o.rotation_euler = (math.radians(100), 0, 0); o.data.materials.append(dente)
        parte("argola" + ld(lado), (lado * 0.5, 0.0, 1.25), "topo")
        bpy.ops.mesh.primitive_torus_add(major_radius=0.11, minor_radius=0.03, location=(lado * 0.56, 0.0, 1.12)); o = bpy.context.object; o.rotation_euler = (0, math.pi / 2, 0); o.data.materials.append(dente)

def coralina():
    """axolote d'água de pé: cabeça larga com focinho, guelras de cristal, bracinhos erguidos, pintas e rabo comprido de remo"""
    pele = toon("pele", "ee84a6"); barriga = toon("barriga", "ffd4de"); coral = toon("coral", "d6346a", 0.25); coral2 = toon("coral2", "ff7aa0", 0.35); escura = toon("pinta", "d45684")
    parte("corpo", (0, 0.05, 0.3))
    bola(Vector((0, 0.02, 0.62)), (0.35, 0.33, 0.44), pele)
    bola(Vector((0, -0.17, 0.58)), (0.25, 0.2, 0.3), barriga)
    for lado in (-1, 1):
        bola(Vector((lado * 0.2, 0.02, 0.32)), (0.16, 0.18, 0.2), pele)      # coxa
        tubo([Vector((lado * 0.28, -0.08, 0.8)), Vector((lado * 0.46, -0.24, 0.74)), Vector((lado * 0.52, -0.36, 0.86))], 0.075, pele, [1, 0.9, 0.8])      # bracinho erguido
        for d in range(3):
            tubo([Vector((lado * 0.52, -0.36, 0.86)), Vector((lado * (0.52 + (d - 1) * 0.07), -0.42, 0.97))], 0.03, pele, [1, 0.6])
    parte("cabeca", (0, -0.05, 0.95), "corpo")
    c = Vector((0, -0.12, 1.24)); r = 0.44
    bola(c, (r * 1.2, r * 0.9, r * 0.8), pele)
    bola(c + Vector((0, -r * 0.5, -r * 0.2)), (r * 0.82, r * 0.55, r * 0.46), pele)      # focinho
    bola(c + Vector((0, -r * 0.62, -r * 0.42)), (r * 0.6, r * 0.4, r * 0.24), barriga)
    for lado in (-1, 1):
        parte("olho" + ld(lado), c + Vector((lado * r * 0.6, -r * 0.7, r * 0.18)), "cabeca")
        bola(c + Vector((lado * r * 0.6, -r * 0.68, r * 0.18)), (0.1, 0.05, 0.115), luz("iris", "2a66c8", 1.0))
        bola(c + Vector((lado * r * 0.6, -r * 0.75, r * 0.17)), (0.062, 0.03, 0.075), luz("oj", "10142c", 1.0))
        bola(c + Vector((lado * r * 0.55, -r * 0.82, r * 0.27)), (0.03, 0.02, 0.03), luz("br", "ffffff", 2.0))
        parte("guelra" + ld(lado), c + Vector((lado * r * 1.0, 0, r * 0.15)), "cabeca")
        for k, (ang, comp, mt) in enumerate([(0.95, 0.5, coral2), (0.35, 0.62, coral), (-0.3, 0.5, coral2), (0.65, 0.34, coral)]):      # guelras de cristal
            d = Vector((lado * math.cos(ang), 0.12 + 0.1 * (k % 2), math.sin(ang))).normalized()
            bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=0.085, radius2=0, depth=comp, location=c + Vector((lado * r * 1.0, 0.02, r * 0.15)) + d * comp * 0.5)
            o = bpy.context.object; o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); o.data.materials.append(mt)
        parte("pe" + ld(lado), (lado * 0.2, -0.05, 0.3))
        bola(Vector((lado * 0.21, -0.15, 0.1)), (0.15, 0.21, 0.1), pele)
        parte("cabeca")
        bola(c + Vector((lado * r * 0.84, -r * 0.5, -r * 0.2)), (0.07, 0.02, 0.04), luz("bo", "ff9ab0", 0.9))
    for (px, py, pt) in [(-0.24, -0.14, 0.05), (0.06, -0.06, 0.06), (0.28, -0.16, 0.045), (-0.04, -0.22, 0.035), (0.16, 0.1, 0.04)]:      # pintas do alto da cabeça
        bola(c + Vector((px, py, r * 0.8 * math.sqrt(max(0.0, 1 - (px / (r * 1.2)) ** 2 - (py / (r * 0.9)) ** 2)))), (pt, pt, 0.015), escura)
    parte("boca", c + Vector((0, -r * 1.0, -r * 0.3)), "cabeca")
    tubo([c + Vector((-r * 0.36, -r * 0.96, -r * 0.22)), c + Vector((0, -r * 1.06, -r * 0.34)), c + Vector((r * 0.36, -r * 0.96, -r * 0.22))], 0.02, toon("bc", "7a2a4a"))
    if ANIMA:      # boca redonda cuspindo água
        parte("x_boca", c + Vector((0, -r * 0.98, -r * 0.28)), "cabeca")
        bola(c + Vector((0, -r * 1.0, -r * 0.3)), (0.19, 0.09, 0.17), toon("goela", "7a1a3a"))
        parte("x_agua", c + Vector((0, -r * 1.12, -r * 0.28)), "cabeca")
        bola(c + Vector((0, -r * 1.22, -r * 0.3)), (0.15, 0.12, 0.15), toon("agua", "7ad8ff", 0.5))
    parte("cauda", (0, 0.3, 0.42), "corpo")
    tubo([Vector((0, 0.28, 0.42)), Vector((0.1, 0.7, 0.26)), Vector((0.34, 0.98, 0.3)), Vector((0.52, 1.08, 0.52))], 0.15, pele, [1, 0.8, 0.5, 0.15])
    bola(Vector((0.2, 0.86, 0.42)), (0.05, 0.3, 0.13), coral2, rot=(0, 0, -0.5))

def orvalha():
    """água-viva curandeira: sino translúcido que brilha, tentáculos ondulados e carinha serena"""
    sino = toon("sino", "46a6f2", 0.3); dentro = luz("dentro", "b4e6ff", 1.1); tent = toon("tent", "5ab6f6", 0.3)
    parte("corpo", (0, 0, 0.95))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=(0, 0, 1.0))
    o = bpy.context.object; o.data.materials.append(sino)
    for v in o.data.vertices:
        if v.co.z < -0.1: v.co.z = -0.1 - 0.06 * math.sin(math.atan2(v.co.y, v.co.x) * 8)
    o.scale = (0.6, 0.6, 0.55); liso(o, 1)
    bola(Vector((0, 0, 1.05)), (0.32, 0.32, 0.25), dentro)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.55, minor_radius=0.075, location=(0, 0, 0.94)); o = bpy.context.object; o.data.materials.append(tent); liso(o, 1)
    for k in range(7):
        ang = k / 7 * math.tau + 0.2; rr = 0.36 if k % 2 else 0.2
        bola(Vector((math.cos(ang) * rr, math.sin(ang) * rr, 1.0 + 0.55 * math.sqrt(max(0.0, 1 - (rr / 0.6) ** 2)))), (0.06, 0.06, 0.025), dentro)
    tubo([Vector((-0.09, -0.6, 0.985)), Vector((0, -0.615, 0.955)), Vector((0.09, -0.6, 0.985))], 0.014, toon("bc", "14246a"))
    parte("olhos", (0, -0.57, 1.1), "corpo")
    olhos_luz(Vector((0, -0.57, 1.1)), 0.19, 0.1, "1c2c74", forma=(0.9, 1.0))
    parte("corpo")
    for lado in (-1, 1):
        bola(Vector((lado * 0.3, -0.52, 0.92)), (0.07, 0.02, 0.04), luz("bo", "ff9ab0", 0.8))
    if ANIMA:      # clarão embaixo do sino no tiro
        parte("x_luz", (0, 0, 0.86), "corpo")
        bola(Vector((0, -0.1, 0.8)), (0.34, 0.3, 0.2), luz("clarao", "e8fcff", 1.6))
    for k in range(7):
        ang = k / 7 * math.tau; x, y = math.cos(ang) * 0.35, math.sin(ang) * 0.35
        parte("tent%d" % k, (x, y, 0.95), "corpo")
        tubo([Vector((x, y, 0.95)), Vector((x * 1.1 + 0.05, y, 0.6)), Vector((x * 0.9 - 0.05, y, 0.35)), Vector((x * 1.05, y, 0.1)), Vector((x * 1.2 + 0.04, y, -0.08))], 0.062, tent, [1, 0.85, 0.7, 0.45, 0.15])
        for (tz, tx) in [(0.62, 1.1), (0.36, 0.9)]: bola(Vector((x * tx, y - 0.04 * (1 if y <= 0 else -1), tz)), (0.028, 0.028, 0.028), dentro)
    for k in range(5):
        parte("gota%d" % k, (-0.6 + k * 0.3, -0.2, 1.6 + 0.1 * (k % 2)))
        bola(Vector((-0.6 + k * 0.3, -0.2, 1.6 + 0.1 * (k % 2))), (0.04, 0.04, 0.04), dentro)

def slime(cor, brilho_cor, s=1.0, coroa=False):
    gosma = toon("gosma", cor, 0.15); brilho = luz("brilho", brilho_cor, 1.6)
    parte("corpo")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=24, location=(0, 0, 0))
    o = bpy.context.object; o.data.materials.append(gosma)
    for v in o.data.vertices:
        x, y, z = v.co
        if z > 0: v.co.z = z * 1.25; v.co.x *= 1 - z * 0.18; v.co.y *= 1 - z * 0.18
        else:
            ondas = 1 + 0.12 * math.sin(math.atan2(y, x) * 5)
            v.co.x *= (1.1 - z * 0.25) * ondas; v.co.y *= (1.1 - z * 0.25) * ondas; v.co.z = z * 0.55
        if z > 0.95: v.co.z += 0.12; v.co.x += 0.05
    o.scale = (0.62 * s, 0.55 * s, 0.62 * s); o.location = (0, 0, 0.36 * s); liso(o, 2)
    bola(Vector((0, 0, 0.03)), (0.8 * s, 0.72 * s, 0.04), gosma)
    bolha = toon("bolha", brilho_cor, 0.2)
    for (bx, by, bz, bt) in [(0.36, -0.1, 1.08, 0.075), (-0.2, 0.0, 1.22, 0.05), (0.52, -0.2, 0.9, 0.04)]: bola(Vector((bx * s, by * s, bz * s)), (bt * s,) * 3, bolha)
    for (x, y, z, h) in [(-0.5, -0.2, 0.42, 0.14), (-0.3, -0.45, 0.3, 0.1), (0.48, -0.3, 0.25, 0.12), (0.2, -0.5, 0.55, 0.08)]:
        bola(Vector((x * s, y * s, z * s)), (0.06 * s, 0.06 * s, h * s), gosma)
        bola(Vector((x * s, y * s, (z - h) * s)), (0.075 * s, 0.075 * s, 0.075 * s), gosma)
    parte("poca", (0.6 * s, -0.25 * s, 0))
    bola(Vector((0.85 * s, -0.25 * s, 0.02)), (0.16 * s, 0.12 * s, 0.02), gosma)
    parte("corpo")
    bola(Vector((-0.38 * s, -0.3 * s, 0.8 * s)), (0.08 * s, 0.03 * s, 0.18 * s), brilho, rot=(0, 0.6, 0))
    bola(Vector((-0.18 * s, -0.48 * s, 0.68 * s)), (0.03 * s, 0.02 * s, 0.03 * s), brilho)
    parte("olhos", (0.12 * s, -0.52 * s, 0.66 * s), "corpo")
    olhos_luz(Vector((0.12 * s, -0.52 * s, 0.66 * s)), 0.17 * s, 0.1 * s, "ffffff", forma=(1, 1))
    for dx_ in (-0.3, 0.3): bola(Vector(((0.12 + dx_) * s, (-0.57 + 0.06 * abs(dx_ + 0.12)) * s, 0.55 * s)), (0.06 * s, 0.02 * s, 0.035 * s), luz("bo", "ff9ac0", 0.9))
    if ANIMA:      # boca aberta do bote
        parte("x_boca", (0.14 * s, -0.55 * s, 0.46 * s), "corpo")
        bola(Vector((0.14 * s, -0.57 * s, 0.44 * s)), (0.17 * s, 0.06 * s, 0.12 * s), toon("goela", "0a2a5a"))
    parte("boca", (0.14 * s, -0.56 * s, 0.49 * s), "corpo")
    tubo([Vector((0.0, -0.56 * s, 0.48 * s)), Vector((0.1 * s, -0.58 * s, 0.51 * s)), Vector((0.2 * s, -0.57 * s, 0.47 * s)), Vector((0.3 * s, -0.54 * s, 0.5 * s))], 0.012 * s, toon("bc", "0a2a4a"))
    parte("corpo")
    if coroa:
        parte("coroa", (0, -0.05 * s, 1.05 * s), "corpo")
        for k in range(5):
            ang = (k - 2) * 0.35
            bola(Vector((math.sin(ang) * 0.35 * s, -0.1 * s, 1.15 * s + math.cos(ang) * 0.12 * s)), (0.07 * s, 0.07 * s, 0.11 * s), gosma)
        parte("corpo")
        for k in range(3):
            bola(Vector(((-0.2 + k * 0.2) * s, -0.15 * s, 0.25 * s)), (0.1 * s, 0.08 * s, 0.1 * s), brilho)

def bolhinha():
    """slime d'água pequeno"""
    slime("22b6c6", "e8fffb", 1.0)

def bolhuda():
    """slime d'água grande, que se divide em bolhinhas: mais alto, com coroa de gotas e bolhas por dentro"""
    slime("2a78d2", "d8f2ff", 1.0, coroa=True)

def cogumago():
    """mago cogumelo: chapéu grande pintado, barba de musgo e cajado com esporo que brilha"""
    chapeu = toon("chapeu", "c2383a"); pinta = toon("pinta", "fff4e0"); caule = toon("caule", "bcae70"); musgo = toon("musgo", "c8c8c0"); madeira = toon("mad", "7a4a2a")
    parte("corpo", (0, 0, 0.05))
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.32, depth=0.8, location=(0, 0, 0.45)); o = bpy.context.object; o.data.materials.append(caule)
    for v in o.data.vertices: v.co.x *= 1 + 0.25 * (v.co.z < 0); v.co.y *= 1 + 0.25 * (v.co.z < 0)
    liso(o, 1)
    parte("chapeu", (0, 0, 0.92), "corpo")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=(0, 0, 1.0))
    o = bpy.context.object; o.data.materials.append(chapeu)
    for v in o.data.vertices: v.co.z = max(v.co.z, -0.05) * (1.0 if v.co.z > 0 else 1)
    o.scale = (0.7, 0.66, 0.5); liso(o, 1)
    for k in range(7):
        ang = k / 7 * math.tau + 0.3; rr = 0.5 if k % 2 else 0.3
        bola(Vector((math.cos(ang) * rr * 0.7, math.sin(ang) * rr * 0.66, 1.0 + 0.44 * math.sqrt(max(0, 1 - rr * rr)))), (0.1, 0.1, 0.05), pinta, rot=(math.sin(ang) * rr, -math.cos(ang) * rr, 0))
    bola(Vector((0, 0, 0.98)), (0.68, 0.64, 0.07), toon("lamina", "e8c8a0"))
    parte("ponta", (0, 0, 1.35), "chapeu")
    tubo([Vector((0, 0, 1.3)), Vector((0.02, 0, 1.75)), Vector((0.2, 0, 2.02)), Vector((0.42, 0, 1.94))], 0.3, chapeu, [1.0, 0.62, 0.36, 0.12])
    parte("corpo")
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.56, radius2=0.3, depth=0.74, location=(0, 0.02, 0.36)); mt = bpy.context.object; mt.data.materials.append(toon("manto", "33522e")); liso(mt, 1)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.37, minor_radius=0.045, location=(0, 0.02, 0.3)); o = bpy.context.object; o.data.materials.append(madeira)
    bola(Vector((0, -0.39, 0.3)), (0.06, 0.03, 0.06), toon("fivela", "e0b03a"))
    parte("olhos", (0, -0.36, 0.74), "corpo")
    olhos_luz(Vector((0, -0.36, 0.76)), 0.14, 0.095, "c8f07a", forma=(0.9, 1.0))
    for lado_s in (-1, 1): bola(Vector((lado_s * 0.14, -0.38, 0.88)), (0.13, 0.04, 0.04), musgo, rot=(0, lado_s * 0.4, 0))      # sobrancelhas grossas
    parte("barba", (0, -0.32, 0.64), "corpo")
    bola(Vector((0, -0.37, 0.5)), (0.19, 0.11, 0.24), musgo); bola(Vector((0, -0.4, 0.3)), (0.09, 0.06, 0.12), musgo); bola(Vector((0, -0.4, 0.63)), (0.06, 0.06, 0.05), caule)
    parte("cajado", (0.36, -0.25, 0.55), "corpo")
    tubo([Vector((0.45, -0.2, 0.0)), Vector((0.48, -0.22, 0.6)), Vector((0.42, -0.2, 1.05))], 0.04, madeira)
    parte("esporo", (0.42, -0.2, 1.12), "cajado")
    bola(Vector((0.42, -0.2, 1.12)), (0.1, 0.1, 0.1), luz("esporo", "ffd24a", 3.0))
    if ANIMA:      # magia: bola verde na ponta do cajado e esporos em volta
        parte("x_magia", (0.42, -0.2, 1.12), "cajado")
        bola(Vector((0.42, -0.2, 1.12)), (0.16, 0.16, 0.16), toon("magia", "8af05a", 0.45)); bola(Vector((0.38, -0.33, 1.17)), (0.07, 0.04, 0.07), luz("miolo", "f4ffd8", 1.3))
        for i in range(4):
            ang = i / 4 * math.tau + 0.5
            parte("x_esporo%d" % i, (0.42, -0.2, 1.12), "cajado")
            bola(Vector((0.42 + math.cos(ang) * 0.34, -0.2, 1.12 + math.sin(ang) * 0.34)), (0.055 + 0.015 * (i % 2),) * 3, toon("esp", "c8ff8a", 0.45))
    parte("cajado")
    bola(Vector((0.36, -0.25, 0.55)), (0.08, 0.08, 0.08), caule)
    parte("mao_e", (-0.24, -0.1, 0.5), "corpo")
    tubo([Vector((-0.26, -0.05, 0.62)), Vector((-0.42, -0.2, 0.52)), Vector((-0.44, -0.3, 0.6))], 0.09, toon("manga", "2c4828"), [1, 0.95, 1.1])
    bola(Vector((-0.44, -0.34, 0.63)), (0.08, 0.08, 0.08), caule)
    chama(Vector((-0.44, -0.34, 0.72)), 0.1)

def cogulinhos():
    """brotinho de cogumelo: chapeuzinho de bolinhas, corpo de raiz e carinha valente"""
    chapeu = toon("chapeu", "ea8e28"); pinta = toon("pinta", "ffe8c0"); caule = toon("caule", "e2c69a"); raiz = toon("raiz", "9a6c40")
    parte("corpo", (0, 0, 0.12))
    bola(Vector((0, 0, 0.42)), (0.32, 0.3, 0.38), caule)
    parte("chapeu", (0, 0, 0.72), "corpo")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=(0, 0, 0.82))
    o = bpy.context.object; o.data.materials.append(chapeu)
    for v in o.data.vertices: v.co.z = max(v.co.z, -0.1)
    o.scale = (0.55, 0.52, 0.45); liso(o, 1)
    for k in range(5):
        ang = k / 5 * math.tau
        bola(Vector((math.cos(ang) * 0.3, math.sin(ang) * 0.3, 1.05)), (0.08, 0.08, 0.04), pinta)
    bola(Vector((0, 0, 0.775)), (0.53, 0.5, 0.06), toon("lamina", "f6dcae"))
    parte("corpo")
    olhos_luz(Vector((0, -0.3, 0.52)), 0.125, 0.085, "202020", forma=(0.85, 1.1))
    bola(Vector((0, -0.31, 0.36)), (0.04, 0.02, 0.028), toon("bc", "5a3418"))
    bola(Vector((0, -0.31, 0.66)), (0.22, 0.03, 0.03), raiz, rot=(0, 0.15, 0))
    if ANIMA:      # boquinha de grito na cabeçada
        parte("x_boca", (0, -0.3, 0.38), "corpo")
        bola(Vector((0, -0.31, 0.36)), (0.11, 0.05, 0.09), toon("goela", "5a2410"))
    for lado in (-1, 1):
        parte("perna" + ld(lado), (lado * 0.13, 0, 0.2))
        tubo([Vector((lado * 0.15, 0, 0.15)), Vector((lado * 0.25, -0.1, 0.05)), Vector((lado * 0.35, -0.15, 0.0))], 0.05, raiz, [1, 0.7, 0.2])
        if ANIMA: tubo([Vector((lado * 0.155, -0.01, 0.13)), Vector((lado * 0.1, 0, 0.25))], 0.052, raiz)      # coxa: escondida no corpo
        parte("braco" + ld(lado), (lado * 0.28, -0.05, 0.45), "corpo")
        tubo([Vector((lado * 0.28, -0.05, 0.45)), Vector((lado * 0.42, -0.15, 0.35)), Vector((lado * 0.45, -0.22, 0.25))], 0.04, raiz, [1, 0.8, 0.5])

def zunivolt():
    """coruja de tempestade: corpo redondo de penas, tufos de raio, asas abertas com faíscas"""
    pena = toon("pena", "2f6474"); creme = toon("creme", "f6e8c4"); raio = luz("raio", "fff27a", 3.0); bico = toon("bico", "f0902a"); ambar = toon("ambar", "e8a22a"); anel = toon("anel", "3a4a2a")
    parte("corpo", (0, 0, 0.75))
    bola(Vector((0, 0, 0.75)), (0.5, 0.45, 0.6), pena)
    bola(Vector((0, -0.2, 0.68)), (0.41, 0.3, 0.47), creme)
    parte("cabeca", (0, 0, 1.1), "corpo")
    c = Vector((0, -0.05, 1.38)); r = 0.46
    bola(c, (r * 1.15, r, r * 0.9), pena)
    for lado in (-1, 1):
        parte("cabeca")
        bola(c + Vector((lado * r * 0.42, -r * 0.80, 0)), (r * 0.44, r * 0.2, r * 0.46), creme)
        bola(c + Vector((lado * r * 0.40, -r * 0.98, 0)), (r * 0.27, r * 0.07, r * 0.28 * (0.12 if PISCA else 1)), luz("olho", "e8791a", 1.1))
        PISCA or bola(c + Vector((lado * r * 0.36, -r * 1.04, 0)), (r * 0.13, r * 0.03, r * 0.17), luz("pu", "101018", 1))
        PISCA or bola(c + Vector((lado * r * 0.36 - r * 0.05, -r * 1.07, r * 0.07)), (r * 0.045, r * 0.02, r * 0.05), luz("bri", "ffffff", 1.6))
        parte("tufo" + ld(lado), c + Vector((lado * r * 0.6, 0, r * 0.6)), "cabeca")
        tubo([c + Vector((lado * r * 0.55, 0, r * 0.6)), c + Vector((lado * r * 0.95, -0.02, r * 0.95)), c + Vector((lado * r * 0.78, -0.03, r * 1.42))], 0.085, ambar, [1, 0.75, 0.12])
        tubo([c + Vector((lado * r * 0.57, 0, r * 0.62)), c + Vector((lado * r * 0.7, -0.01, r * 0.74))], 0.1, anel, [1, 1])
        parte("asa" + ld(lado), (lado * 0.4, 0.05, 0.9), "corpo")
        asa(lado, Vector((lado * 0.4, 0.05, 0.9)), 0.8, 0.6, pena, rot=0.2)
        parte("raio" + ld(lado), (lado * 0.8, -0.1, 0.9), "asa" + ld(lado))
        tubo([Vector((lado * 0.8, -0.1, 0.9)), Vector((lado * 1.0, -0.12, 0.75)), Vector((lado * 0.95, -0.12, 0.65)), Vector((lado * 1.15, -0.12, 0.5))], 0.03, raio, [1, 0.8, 0.7, 0.2])
        parte("pe" + ld(lado), (lado * 0.18, 0, 0.25), "corpo")
        bola(Vector((lado * 0.18, -0.1, 0.12)), (0.1, 0.14, 0.06), bico)
    parte("bico", c + Vector((0, -r * 1.0, -r * 0.2)), "cabeca")
    cone("bico", c + Vector((0, -r * 0.95, -r * 0.25)), 0.07, 0.0, 0.14, bico, rot=(math.radians(110), 0, 0)) if False else None
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.07, radius2=0, depth=0.14, location=c + Vector((0, -r * 1.12, -r * 0.22)))
    o = bpy.context.object; o.scale = (1.5, 1.5, 1.3); o.rotation_euler = (math.radians(110), 0, 0); o.data.materials.append(bico)

def zangao():
    """abelhinha elétrica: corpo listrado com faixas que brilham, asinhas de vidro e ferrão de faísca"""
    amarelo = toon("amarelo", "f6a81e"); preto = toon("preto", "2a2230"); asa_m = toon("asa", "e0f4ff", 0.6); raio = luz("raio", "fff27a", 3.0)
    parte("corpo", (0, 0.05, 0.7))
    bola(Vector((0, 0.1, 0.7)), (0.4, 0.48, 0.4), amarelo)
    for k in range(2):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.36, minor_radius=0.07, location=(0, 0.05 + k * 0.22, 0.7)); o = bpy.context.object; o.rotation_euler = (math.pi / 2, 0, 0); o.data.materials.append(preto)
    parte("cabeca", (0, -0.2, 0.82), "corpo")
    c = Vector((0, -0.38, 0.9)); r = 0.38
    bola(c, (r, r * 0.9, r * 0.9), amarelo)
    for lado in (-1, 1):
        parte("cabeca")
        bola(c + Vector((lado * r * 0.42, -r * 0.7, r * 0.1)), (0.13, 0.06, 0.15), luz("o", "101018", 1))
        bola(c + Vector((lado * r * 0.36, -r * 0.78, r * 0.22)), (0.04, 0.02, 0.04), luz("b", "ffffff", 2))
        bola(c + Vector((lado * r * 0.42, -r * 0.72, r * 0.6)), (0.11, 0.024, 0.026), preto, rot=(0, -lado * 0.5, 0))      # sobrancelha brava
        parte("antena" + ld(lado), c + Vector((lado * r * 0.3, 0, r * 0.8)), "cabeca")
        tubo([c + Vector((lado * r * 0.3, 0, r * 0.8)), c + Vector((lado * r * 0.5, -0.05, r * 1.3)), c + Vector((lado * r * 0.7, -0.1, r * 1.5))], 0.025, preto)
        bola(c + Vector((lado * r * 0.7, -0.1, r * 1.55)), (0.06, 0.06, 0.06), raio)
        parte("asa" + ld(lado), (lado * 0.12, 0.12, 1.02), "corpo")
        bola(Vector((lado * 0.35, 0.15, 1.15)), (0.3, 0.05, 0.18), asa_m, rot=(0, lado * -0.5, lado * 0.3))
        bola(Vector((lado * 0.3, 0.32, 1.02)), (0.21, 0.04, 0.12), asa_m, rot=(0, lado * -0.25, lado * 0.6))
    parte("ferrao", (0, 0.5, 0.65), "corpo")
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.08, radius2=0, depth=0.25, location=(0, 0.6, 0.65)); o = bpy.context.object; o.rotation_euler = (math.radians(-90), 0, 0); o.data.materials.append(raio)
    parte("corpo")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.3, minor_radius=0.075, location=(0, -0.14, 0.78)); o = bpy.context.object; o.rotation_euler = (math.pi / 2, 0, 0); o.data.materials.append(toon("gola", "fff0c0")); liso(o, 1)
    for lado_p in (-1, 1):
        for k in range(3):
            tubo([Vector((lado_p * 0.25, -0.1 + k * 0.2, 0.45)), Vector((lado_p * 0.4, -0.14 + k * 0.2, 0.3)), Vector((lado_p * 0.36, -0.18 + k * 0.2, 0.18))], 0.024, preto, [1, 0.9, 0.5])
    parte("cabeca")
    tubo([c + Vector((-0.08, -r * 0.86, -r * 0.3)), c + Vector((0.0, -r * 0.9, -r * 0.37)), c + Vector((0.1, -r * 0.85, -r * 0.27))], 0.013, preto)

def colmeia():
    """colmeia elétrica: casa de favo em camadas, bobina de cobre em cima soltando raios, porta que brilha"""
    favo = toon("favo", "eaa828"); favo2 = toon("favo2", "c8841c"); cobre = toon("cobre", "c87a3a"); raio = luz("raio", "fff27a", 3.0); madeira = toon("mad", "6a4a2a")
    parte("corpo")
    for k in range(3):
        ang = k / 3 * math.tau - math.pi / 2
        bola(Vector((math.cos(ang) * 0.62, math.sin(ang) * 0.55, 0.06)), (0.2, 0.2, 0.11), madeira)
    for i, (z, r) in enumerate([(0.25, 0.7), (0.65, 0.78), (1.05, 0.7), (1.4, 0.55), (1.68, 0.36)]):
        parte("anel%d" % i, (0, 0, z), "corpo")
        bpy.ops.mesh.primitive_torus_add(major_radius=r * 0.8, minor_radius=r * 0.28, location=(0, 0, z)); o = bpy.context.object; o.data.materials.append(favo if i % 2 else favo2); liso(o, 1)
    parte("miolo", (0, 0, 0.9), "corpo")
    bola(Vector((0, 0, 0.9)), (0.62, 0.62, 0.8), favo2)
    for (mx, my, mz, mh) in [(0.52, -0.7, 0.8, 0.14), (-0.6, -0.6, 1.2, 0.12), (0.28, -0.62, 1.42, 0.1), (-0.3, -0.84, 0.74, 0.1)]:      # mel escorrendo
        bola(Vector((mx, my, mz)), (0.055, 0.045, mh), toon("mel", "ffb428", 0.4)); bola(Vector((mx, my - 0.01, mz - mh)), (0.07, 0.06, 0.07), toon("mel", "ffb428", 0.4))
    parte("porta", (0, -0.88, 0.5), "corpo")
    bola(Vector((0, -0.93, 0.5)), (0.2, 0.05, 0.2), luz("porta", "2a1206", 1.0))
    bola(Vector((0, -0.88, 0.5)), (0.28, 0.08, 0.28), madeira)
    parte("olhos", (0, -0.8, 1.06), "corpo"); olhos_luz(Vector((0, -0.80, 1.06)), 0.24, 0.13, "fff6d0", forma=(0.9, 1.0))
    parte("bobina", (0, 0, 1.85), "corpo")
    for k in range(4):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.035, location=(0, 0, 1.95 + k * 0.09)); bpy.context.object.data.materials.append(cobre)
    parte("raios", (0, 0, 2.35), "bobina")
    bola(Vector((0, 0, 2.35)), (0.1, 0.1, 0.1), raio)
    for lado in (-1, 1):
        parte("raios")
        tubo([Vector((0, 0, 2.35)), Vector((lado * 0.25, -0.05, 2.45)), Vector((lado * 0.2, -0.05, 2.55)), Vector((lado * 0.45, -0.05, 2.65))], 0.025, raio, [1, 0.8, 0.7, 0.2])
        parte("miolo")
        bola(Vector((lado * 0.35, -0.55, 1.05)), (0.08, 0.05, 0.08), raio)

def cascudo():
    """tartaruga de rocha: casco de pedras facetadas, cabeça robusta e patas grossas"""
    pele = toon("pele", "528e34"); pele2 = toon("pele2", "3e6c2a"); casco = toon("casco", "705c44"); casco2 = toon("casco2", "54422e"); musgo = toon("musgo", "5ab83a")
    parte("corpo", (0, 0.05, 0.25))
    bola(Vector((0, 0.05, 0.45)), (0.7, 0.72, 0.38), pele2)
    parte("casco", (0, 0.1, 0.6), "corpo")
    pedra((0, 0.1, 0.75), (0.72, 0.7, 0.42), casco, sem=41, forca=0.08)
    for k in range(9):      # aba do casco em placas
        ang = k / 9 * math.tau + 0.2
        pedra((math.cos(ang) * 0.7, 0.1 + math.sin(ang) * 0.68, 0.62), (0.24, 0.22, 0.11), casco2 if k % 2 else casco, sem=80 + k, forca=0.08, rot=(0, 0, ang))
    tubo([Vector((0, 0.7, 0.4)), Vector((0, 0.98, 0.3)), Vector((0, 1.15, 0.36))], 0.11, pele, [1, 0.6, 0.15])      # rabo
    for k in range(5):
        ang = k / 5 * math.tau
        pedra((math.cos(ang) * 0.35, 0.1 + math.sin(ang) * 0.35, 1.05), (0.2, 0.2, 0.14), casco2, sem=42 + k, forca=0.1)
    pedra((0, 0.1, 1.18), (0.22, 0.22, 0.12), casco2, sem=48, forca=0.1)
    bola(Vector((-0.3, 0.3, 1.1)), (0.14, 0.12, 0.05), musgo)
    if ANIMA:      # pescoço: some dentro da cabeça e do corpo quando a fera está parada
        parte("x_pescoco", (0, -0.45, 0.55), "corpo")
        tubo([Vector((0, -0.4, 0.52)), Vector((0, -0.95, 0.58))], 0.2, pele, [1.05, 0.9])
    parte("cabeca", (0, -0.5, 0.55), "corpo")
    c = Vector((0, -0.78, 0.66)); r = 0.4
    bola(c, (r * 1.08, r * 1.0, r * 0.86), pele)
    bola(c + Vector((0, -r * 0.3, -r * 0.42)), (r * 0.98, r * 0.86, r * 0.42), pele2)      # queixo largo
    for lado_n in (-1, 1): bola(c + Vector((lado_n * r * 0.22, -r * 0.98, r * 0.12)), (0.03, 0.02, 0.03), toon("narina", "24401c"))
    olhos_luz(c + Vector((0, -r * 0.84, r * 0.3)), 0.17, 0.09, "ff962a")
    for lado_s in (-1, 1): pedra(c + Vector((lado_s * r * 0.42, -r * 0.7, r * 0.7)), (0.2, 0.1, 0.07), casco2, sem=70 + lado_s, forca=0.06, rot=(0, -lado_s * 0.38, 0))      # testa pesada
    parte("boca", c + Vector((0, -r * 0.95, -0.1)), "cabeca")
    tubo([c + Vector((-0.12, -r * 0.95, -0.08)), c + Vector((0, -r * 1.0, -0.12)), c + Vector((0.12, -r * 0.95, -0.08))], 0.02, toon("bc", "1a2a1a"))
    if ANIMA:      # bocada
        parte("x_boca", c + Vector((0, -r * 0.8, -0.1)), "cabeca")
        bola(c + Vector((0, -r * 0.86, -0.11)), (0.2, 0.1, 0.13), toon("goela", "4a1a20"))
        for i in range(3): dente_cone(c + Vector((-0.1 + i * 0.1, -r * 1.12, -0.03)), 0.045, 0.1, toon("dente", "f4ead0"))
    for lx in (-1, 1):
        for ly in (-1, 1):
            parte("pata" + ld(lx) + ("f" if ly < 0 else "t"), (lx * 0.5, 0.05 + ly * 0.36, 0.35))
            if ANIMA: bola(Vector((lx * 0.46, 0.05 + ly * 0.33, 0.27)), (0.15, 0.15, 0.15), pele)      # coxa: quase toda dentro do corpo
            bola(Vector((lx * 0.57, 0.05 + ly * 0.42, 0.16)), (0.23, 0.24, 0.19), pele)
            for d in range(3):
                bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=0.05, radius2=0, depth=0.16, location=(lx * (0.57 + (d - 1) * 0.11), 0.05 + ly * 0.42 - 0.22, 0.06))
                o = bpy.context.object; o.rotation_euler = (math.radians(100), 0, 0); o.data.materials.append(toon("garra", "f0e6c8"))

def rolapedra():
    """pedra que rola: bola de rocha com rachaduras de brasa, rostinho bravo e poeira em volta"""
    rocha = toon("rocha", "886a4a"); rocha2 = toon("rocha2", "644c36"); veio = luz("veio", "ff9a2a", 2.2)
    parte("corpo", (0, 0, 0.62))
    pedra((0, 0, 0.62), (0.62, 0.6, 0.6), rocha, sem=51, forca=0.12)
    for k in range(6):
        ang = k / 6 * math.tau
        pedra((math.cos(ang) * 0.52, math.sin(ang) * 0.45, 0.62 + math.sin(ang * 2) * 0.3), (0.18, 0.16, 0.16), rocha2, sem=52 + k)
    for k in range(3):
        tubo([Vector((-0.3 + k * 0.2, -0.52, 0.95 - k * 0.05)), Vector((-0.2 + k * 0.2, -0.56, 0.8)), Vector((-0.28 + k * 0.22, -0.55, 0.62))], 0.019, veio)
    olhos_luz(Vector((0.05, -0.58, 0.62)), 0.16, 0.075, "ffb03a")
    for lado_s in (-1, 1): pedra((0.05 + lado_s * 0.17, -0.58, 0.78), (0.19, 0.07, 0.065), rocha2, sem=60 + lado_s, forca=0.05, rot=(0, -lado_s * 0.4, 0))
    tubo([Vector((-0.12, -0.6, 0.42)), Vector((0.05, -0.63, 0.46)), Vector((0.22, -0.6, 0.42))], 0.022, toon("bocar", "2e2014"))
    for (a0, b0, a1, b1) in [(-0.9, 0.5, -1.4, 0.1), (0.9, 0.55, 1.5, 0.2), (-0.5, -0.5, -1.1, -0.2), (0.6, -0.55, 1.2, -0.15), (2.4, 0.3, 2.9, -0.2), (-2.5, 0.4, -2.0, 0.75)]:      # rachaduras em volta: ângulo e altura no começo e no fim
        pts = []
        for i in range(6):
            u = i / 5; aa = a0 + (a1 - a0) * u; bb = b0 + (b1 - b0) * u + 0.07 * math.sin(u * 9)
            rr = 0.585 * math.cos(bb)
            pts.append(Vector((math.sin(aa) * rr, -math.cos(aa) * rr * 0.97, 0.62 + 0.57 * math.sin(bb))))
        tubo(pts, 0.024, veio, [0.5, 1, 1, 0.9, 0.7, 0.3])
    poeira = toon("poeira", "c8b89a")
    for k in range(2):
        parte("po%d" % k, (0.36 + k * 0.13, 0.45 + k * 0.05, 0.0))
        bola(Vector((0.36 + k * 0.13, 0.45 + k * 0.05, 0.08 + k * 0.03)), (0.12 - k * 0.02,) * 3, poeira)
    if ANIMA:      # poeira do rolo e do tombo, em volta do pé
        for k in range(8):
            ang = k / 8 * math.tau + 0.35
            parte("x_po%d" % k, (math.cos(ang) * 0.5, math.sin(ang) * 0.45, 0.0))
            for (d, z, t2) in [(0.72, 0.1, 0.13), (0.86, 0.07, 0.09), (0.74, 0.2, 0.08)]: bola(Vector((math.cos(ang + d * 0.2) * d, math.sin(ang + d * 0.2) * d * 0.87, z)), (t2 * (1.1 if k % 2 else 0.85),) * 3, poeira)

def dentuco():
    """cavaleiro-esqueleto: capacete grande, crânio de dentes à mostra, espada lascada e escudinho"""
    metal = toon("metal", "4e5c72"); metal2 = toon("metal2", "d2a23a"); osso = toon("osso", "f4ead0"); couro = toon("couro", "8a5a34"); escuro = luz("esc", "101014", 1)
    parte("cabeca", (0, 0, 0.85), "corpo")
    c = Vector((0, -0.05, 1.2)); r = 0.44
    bola(c, (r, r * 0.92, r * 0.88), osso)
    for lado in (-1, 1):
        bola(c + Vector((lado * r * 0.38, -r * 0.78, 0)), (0.15, 0.05, 0.14), escuro, rot=(0, lado * 0.3, 0))
        bola(c + Vector((lado * r * 0.38, -r * 0.82, 0)), (0.05, 0.02, 0.05), luz("brasa", "ff7a3a", 3))
    bola(c + Vector((0, -r * 0.9, -r * 0.22)), (0.04, 0.03, 0.05), escuro)
    parte("dentes", c + Vector((0, -r * 0.8, -r * 0.4)), "cabeca")
    for i in range(5):
        bpy.ops.mesh.primitive_cube_add(size=1, location=c + Vector((-0.16 + i * 0.08, -r * 0.82, -r * 0.48))); o = bpy.context.object; o.scale = (0.06, 0.05, 0.09); o.data.materials.append(osso)
    if ANIMA:      # queixo aberto no golpe
        parte("x_boca", c + Vector((0, -r * 0.7, -r * 0.6)), "cabeca")
        bola(c + Vector((0, -r * 0.72, -r * 0.66)), (0.2, 0.1, 0.12), escuro)
        bola(c + Vector((0, -r * 0.72, -r * 0.92)), (0.22, 0.13, 0.07), osso)
    parte("elmo", c, "cabeca")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=c + Vector((0, 0.02, r * 0.25)))
    o = bpy.context.object; o.data.materials.append(metal)
    for v in o.data.vertices: v.co.z = max(v.co.z, -0.15)
    o.scale = (r * 1.12, r * 1.05, r * 0.95); liso(o, 1)
    bpy.ops.mesh.primitive_torus_add(major_radius=r * 1.05, minor_radius=0.05, location=c + Vector((0, 0.02, r * 0.12))); bpy.context.object.data.materials.append(metal2)
    bola(c + Vector((0, 0.05, r * 1.05)), (0.06, 0.3, 0.12), metal2)
    bola(c + Vector((0, -r * 1.0, r * 0.32)), (0.045, 0.04, 0.19), metal2)
    for lado_e in (-1, 1): bola(c + Vector((lado_e * r * 0.98, -r * 0.2, -r * 0.2)), (0.06, 0.16, 0.2), metal)      # protetores do rosto
    parte("corpo", (0, 0, 0.42))
    bola(Vector((0, 0, 0.62)), (0.22, 0.18, 0.25), toon("vao", "3a3038"))
    tubo([Vector((0, -0.19, 0.42)), Vector((0, -0.21, 0.68))], 0.03, osso)
    for zc in (0.5, 0.57, 0.64):
        tubo([Vector((-0.23, -0.02, zc + 0.03)), Vector((-0.14, -0.19, zc)), Vector((0, -0.23, zc - 0.01)), Vector((0.14, -0.19, zc)), Vector((0.23, -0.02, zc + 0.03))], 0.026, osso)
    bola(Vector((0, -0.02, 0.72)), (0.32, 0.25, 0.14), metal)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.06, location=(0, 0, 0.42)); bpy.context.object.data.materials.append(couro)
    for (sx_, sz_, sw_) in [(-0.1, 0.27, 0.11), (0.03, 0.24, 0.12), (0.14, 0.28, 0.09)]:      # saiote em tiras
        bola(Vector((sx_, -0.22, sz_)), (sw_, 0.03, 0.16), toon("pano", "6a4428"))
    for lado in (-1, 1):
        parte("braco" + ld(lado), (lado * 0.36, 0, 0.78), "corpo")
        bola(Vector((lado * 0.38, 0, 0.8)), (0.16, 0.15, 0.1), metal2)
        parte("perna" + ld(lado), (lado * 0.15, 0, 0.4))
        tubo([Vector((lado * 0.15, 0, 0.35)), Vector((lado * 0.18, -0.02, 0.1))], 0.05, osso)
        bola(Vector((lado * 0.18, -0.08, 0.06)), (0.1, 0.14, 0.07), metal2)
        if ANIMA: tubo([Vector((lado * 0.15, 0, 0.3)), Vector((lado * 0.12, 0, 0.6))], 0.052, osso)      # coxa: escondida no cinto
        parte("braco" + ld(lado))
        tubo([Vector((lado * 0.38, 0, 0.75)), Vector((lado * 0.45, -0.15, 0.55))], 0.045, osso)
        bola(Vector((lado * 0.46, -0.18, 0.5)), (0.09, 0.09, 0.09), couro)
    parte("espada", (0.46, -0.18, 0.5), "braco_d")
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.5, -0.25, 0.95)); o = bpy.context.object; o.scale = (0.08, 0.03, 0.75); o.rotation_euler = (0, -0.25, 0); o.data.materials.append(metal)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.46, -0.22, 0.55)); o = bpy.context.object; o.scale = (0.28, 0.06, 0.05); o.data.materials.append(metal2)
    if ANIMA:      # rastro do golpe: meia-lua clara que começa fina no alto e engrossa até a espada
        parte("x_rastro", (0.1, -0.3, 0.95))
        me = bpy.data.meshes.new("rastro"); vs = []; fs = []; n = 24
        for i in range(n + 1):
            u = i / n; ang = math.radians(62 + 150 * u); g = 0.42 * u ** 0.8 * min(1.0, (1 - u) * 9 + 0.15)
            for rr in (1.12, 1.12 - g): vs.append((0.1 + math.cos(ang) * rr, -0.3 - 0.25 * u, 0.95 + math.sin(ang) * rr))
            if i: fs.append((2 * i - 2, 2 * i - 1, 2 * i + 1, 2 * i))
        me.from_pydata(vs, [], fs); o = bpy.data.objects.new("rastro", me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(luz("rastro", "e8f4ff", 1.0))
    parte("escudo", (-0.46, -0.18, 0.5), "braco_e")
    bola(Vector((-0.55, -0.25, 0.55)), (0.25, 0.05, 0.3), metal2)
    bola(Vector((-0.55, -0.285, 0.55)), (0.2, 0.03, 0.245), toon("tabua", "7a4e2c"))
    bola(Vector((-0.55, -0.32, 0.55)), (0.08, 0.02, 0.08), metal2)

CRIATURAS = {"fagulhas": fagulhas, "pedregao": pedregao, "nevasco": nevasco, "bolhinha": bolhinha, "faiscol": faiscol, "espinheiro": espinheiro,
    "javabrasa": javabrasa, "cinzalada": cinzalada, "fornalha": fornalha, "coralina": coralina, "orvalha": orvalha, "bolhuda": bolhuda,
    "cogumago": cogumago, "cogulinhos": cogulinhos, "zunivolt": zunivolt, "zangao": zangao, "colmeia": colmeia, "cascudo": cascudo, "rolapedra": rolapedra, "dentuco": dentuco}

def motor(sc):
    for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = e; return
        except TypeError: pass

EL = {"fagulhas": "ff7a2a", "javabrasa": "ff7a2a", "cinzalada": "ff7a2a", "fornalha": "ff7a2a", "coralina": "3aa8ff", "bolhuda": "3aa8ff", "orvalha": "3aa8ff", "bolhinha": "3aa8ff", "nevasco": "8ad8ff",
      "cogumago": "7ae04a", "espinheiro": "7ae04a", "cogulinhos": "7ae04a", "zunivolt": "ffe23a", "zangao": "ffe23a", "colmeia": "ffe23a", "faiscol": "ffe23a",
      "pedregao": "e0a86a", "cascudo": "e0a86a", "rolapedra": "e0a86a", "dentuco": "e0a86a"}
VISTAS = os.environ.get("VISTAS", "frente,pisca,costas").split(",")

DIR = {"frente": Vector((0.4, -1.0, 0.32)).normalized(), "costas": Vector((-0.4, 1.0, 0.45)).normalized()}      # de que lado a câmera olha
def caixa(sc):
    """centro, maior lado e cantos da fera parada (é o que decide o enquadramento); as peças só de movimento ficam de fora"""
    bpy.context.view_layer.update()
    mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
    for o in sc.objects:
        if o.type in ('MESH', 'CURVE') and not o.get("parte", "").startswith("x_"):
            for cc in o.bound_box:
                w = o.matrix_world @ Vector(cc); mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    return (mn + mx) / 2, max(mx - mn), mn, mx

def luzes(sc, costas):
    sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", 'SUN')); sol.data.energy = 4.0; sc.collection.objects.link(sol)
    sol.rotation_euler = (math.radians(48), 0, math.radians(215 if costas else 35))
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[1].default_value = 0.4
    return sol

for k, f in CRIATURAS.items():
    if SO and k not in SO: continue
    for vista in VISTAS:
        PISCA = vista == "pisca"
        random.seed(5)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene; motor(sc)
        sc.render.resolution_x = sc.render.resolution_y = 512; sc.render.film_transparent = True
        try: sc.view_settings.view_transform = 'Standard'
        except TypeError: pass
        monta(f)
        ctr, size, mn, mx = caixa(sc)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        if vista == "retrato":
            # retrato da carta: perspectiva, de perto e um pouco de baixo, focando a parte de cima (rosto)
            sc.render.resolution_x = sc.render.resolution_y = 768
            cam.data.lens = 50
            alvo = Vector((ctr.x, ctr.y, mn.z + (mx.z - mn.z) * 0.62))
            d = Vector((0.45, -1.0, 0.3)).normalized()
            cam.location = alvo + d * size * 1.45
            ctr = alvo
            for i, (ang, z) in enumerate([(150, 0.9), (210, 0.6)]):
                r = bpy.data.objects.new("aro%d" % i, bpy.data.lights.new("aro%d" % i, 'SUN')); sc.collection.objects.link(r)
                r.data.energy = 5.0; r.data.color = lin(EL.get(k, "ffffff"))[:3]
                r.rotation_euler = (math.radians(70), 0, math.radians(ang))
        else:
            cam.data.type = 'ORTHO'; cam.data.ortho_scale = size * 1.12
            cam.location = ctr + DIR["costas" if vista == "costas" else "frente"] * size * 5
        cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
        luzes(sc, vista == "costas")
        sc.render.filepath = os.path.join(OUT, k + {"frente": "", "pisca": "_pisca", "costas": "_costas", "retrato": "_retrato"}[vista] + ".png")
        bpy.ops.render.render(write_still=True)
        print("OK", k, vista)
