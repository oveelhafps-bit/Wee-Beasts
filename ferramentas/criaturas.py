# Criaturas de elemento do Wee Beasts, modeladas com formas simples no Blender.
# Estilo: formas grandes e robustas, sombreado suave de desenho, olhos que brilham. Desenhos próprios.
# blender -b --factory-startup -P ferramentas/criaturas.py -- <saida_pasta> [chave1,chave2]
import bpy, sys, os, math, random
from mathutils import Vector, Euler, noise

a = sys.argv[sys.argv.index("--") + 1:]
OUT = a[0]
SO = a[1].split(",") if len(a) > 1 and a[1] else None

def lin(h): return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)

ACABAMENTO = os.environ.get("ACABAMENTO", "1") != "0"
def toon(nome, hx, emis=0.0, pinta=1.0):
    """sombreado de desenho suave: sombra fria, meio-tom e luz, com passagem curta entre eles"""
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    s2r = nt.nodes.new("ShaderNodeShaderToRGB")
    rp = nt.nodes.new("ShaderNodeValToRGB"); rp.color_ramp.interpolation = 'EASE'
    e = rp.color_ramp.elements
    b = Vector(lin(hx)[:3])
    sombra = Vector((b.x * 0.45, b.y * 0.5, b.z * 0.62))       # sombra puxando para o azul
    e[0].position = 0.08; e[0].color = tuple(sombra) + (1,)
    e[1].position = 0.32; e[1].color = tuple(b * 0.9) + (1,)
    e3 = e.new(0.55); e3.color = tuple(b) + (1,)
    e4 = e.new(0.85); e4.color = tuple(min(1, c * 1.18 + 0.04) for c in b) + (1,)
    nt.links.new(dif.outputs[0], s2r.inputs[0]); nt.links.new(s2r.outputs["Color"], rp.inputs["Fac"])
    em = nt.nodes.new("ShaderNodeEmission"); em.inputs["Strength"].default_value = 1.0 + emis
    cor = rp.outputs["Color"]
    if ACABAMENTO:
        # acabamento (25/12): sombra nas dobras, barriga mais escura e luz de borda por cima, para a fera ter volume no campo
        def conta(op, x, y=None, z=None, prende=False):
            n = nt.nodes.new("ShaderNodeMath"); n.operation = op; n.use_clamp = prende
            for i, e in enumerate((x, y, z)):
                if e is None: continue
                if isinstance(e, (int, float)): n.inputs[i].default_value = e
                else: nt.links.new(e, n.inputs[i])
            return n.outputs[0]
        def vet(op, x, y=None, esc=None):
            n = nt.nodes.new("ShaderNodeVectorMath"); n.operation = op
            for i, e in enumerate((x, y)):
                if e is None: continue
                if isinstance(e, tuple): n.inputs[i].default_value = e
                else: nt.links.new(e, n.inputs[i])
            if esc is not None: nt.links.new(esc, n.inputs["Scale"])
            return n.outputs[0]
        def faixa(x, de, ate):
            n = nt.nodes.new("ShaderNodeMapRange"); n.interpolation_type = 'SMOOTHSTEP'; n.inputs["From Min"].default_value = de; n.inputs["From Max"].default_value = ate
            nt.links.new(x, n.inputs["Value"]); return n.outputs["Result"]
        if pinta > 0:
            # pintura: manchas largas de claro e escuro e um salpicado miúdo, presos à peça (andam com ela)
            tc = nt.nodes.new("ShaderNodeTexCoord")
            def ruido(esc, det):
                n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = esc; n.inputs["Detail"].default_value = det
                nt.links.new(tc.outputs["Object"], n.inputs["Vector"]); return n.outputs[0]
            mancha = conta('MULTIPLY_ADD', faixa(ruido(2.6, 2.0), 0.3, 0.7), 0.3 * pinta, 1 - 0.15 * pinta)
            salpico = conta('SUBTRACT', 1.0, conta('MULTIPLY', faixa(ruido(9.0, 1.0), 0.62, 0.78), 0.07 * pinta))
            cor = vet('SCALE', cor, esc=conta('MULTIPLY', mancha, salpico))
        geo = nt.nodes.new("ShaderNodeNewGeometry"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(geo.outputs["Normal"], sep.inputs[0]); nz = sep.outputs["Z"]
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.45
        dobra = conta('MULTIPLY_ADD', faixa(ao.outputs["AO"], 0.25, 0.95), 0.34, 0.66)
        baixo = conta('SUBTRACT', 1.0, conta('MULTIPLY', conta('MULTIPLY', nz, -1.0, prende=True), 0.26))
        cor = vet('SCALE', cor, esc=conta('MULTIPLY', dobra, baixo))
        lw = nt.nodes.new("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.5
        aro = conta('MULTIPLY', faixa(lw.outputs["Facing"], 0.42, 0.72), conta('MULTIPLY_ADD', nz, 1.3, 0.25, prende=True))
        clara = tuple(c * 0.5 + 0.5 for c in b)
        cor = vet('ADD', cor, vet('SCALE', clara, esc=conta('MULTIPLY', aro, 0.75)))
    nt.links.new(cor, em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs[0])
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

def pinta_em(c, raios, d, tam, mat, alto=0.35, fundo=0.96):
    """mancha ou calombo colado na superfície de uma bola: c e raios da bola, d para que lado"""
    d = Vector(d).normalized(); n = Vector((d.x / raios[0], d.y / raios[1], d.z / raios[2])).normalized()
    pos = Vector(c) + Vector((d.x * raios[0], d.y * raios[1], d.z * raios[2])) * fundo
    return bola(pos, (tam, tam, tam * alto), mat, rot=tuple(n.to_track_quat('Z', 'Y').to_euler()), n=1)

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
    PARTES.clear(); parte("tudo"); f()
    if os.environ.get("DETALHES", "1") != "0" and f.__name__ in DETALHES: DETALHES[f.__name__]()
    if os.environ.get("RICAS", "1") != "0" and f.__name__ in RICAS: RICAS[f.__name__]()
    parte("tudo")

# ---------------------------------------------------------------- criaturas
def fagulhas():
    """espírito de fogo pequeno: cabeça de labaredas, olhos ocos claros e capa com fivela"""
    rosto = toon("rosto", "ffa02a", 0.5)
    parte("cabeca", (0, 0, 0.72), "corpo")
    bola(Vector((0, 0, 0.95)), (0.5, 0.42, 0.48), rosto)
    for i, (x, alt, tam, lado) in enumerate([(0, 1.15, 0.42, 0.0), (-0.3, 1.0, 0.3, -0.5), (0.32, 1.05, 0.32, 0.6), (-0.12, 1.2, 0.24, -0.3), (0.18, 1.2, 0.22, 0.4)]):
        parte("fogo%d" % i, (x, 0.05, alt), "cabeca")
        chama(Vector((x, 0.05, alt)), tam, lado=lado)
    parte("cabeca")
    brasa = luz("brasa", "ffd05a", 2.2); face = (0.5, 0.42, 0.48)
    for lado in (-1, 1): pinta_em((0, 0, 0.95), face, (lado * 0.62, -0.7, -0.22), 0.075, luz("bochecha", "ff5a2a", 1.0), alto=0.25)
    for i, (x, z, s) in enumerate([(-0.62, 1.5, 0.045), (0.66, 1.62, 0.04), (-0.38, 1.95, 0.035), (0.44, 1.98, 0.045), (0.6, 1.9, 0.035), (-0.7, 1.15, 0.03), (0.74, 1.22, 0.03)]):
        bola(Vector((x, -0.1 + 0.05 * (i % 3), z)), (s, s, s * 1.5), brasa)
    parte("olhos", (0, -0.42, 0.95), "cabeca")
    olhos_luz(Vector((0, -0.42, 0.95)), 0.18, 0.13, "fff0b0", forma=(0.8, 1.0))
    if ANIMA:      # bocona de mordida
        parte("x_boca", (0, -0.4, 0.8), "cabeca")
        bola(Vector((0, -0.43, 0.76)), (0.24, 0.07, 0.17), toon("goela", "5a1210"))
        for i in range(4): dente_cone(Vector((-0.135 + i * 0.09, -0.48, 0.86)), 0.045, 0.11, toon("dente", "fff4d0"))
    parte("corpo", (0, 0, 0.1))
    capa = toon("capa", "b0302a"); couro = toon("couro", "6a3a22"); ouro = toon("ouro", "f2b23a")
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.72, radius2=0.32, depth=0.7, location=(0, 0.02, 0.35))
    o = bpy.context.object; o.data.materials.append(capa)
    for v in o.data.vertices:
        if v.co.z < 0: v.co.x *= 1 + 0.08 * math.sin(math.atan2(v.co.y, v.co.x) * 7)
    liso(o, 1)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.36, minor_radius=0.1, location=(0, 0, 0.68)); o = bpy.context.object; o.data.materials.append(capa); liso(o, 1)
    bola(Vector((0, -0.42, 0.68)), (0.1, 0.05, 0.1), ouro)
    bola(Vector((0, -0.4, 0.3)), (0.3, 0.12, 0.07), couro)
    bola(Vector((0, -0.5, 0.3)), (0.09, 0.03, 0.07), ouro)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.43, minor_radius=0.04, location=(0, 0.02, 0.1)); o = bpy.context.object; o.data.materials.append(ouro); liso(o, 1)      # barra dourada da capa
    remendo = toon("remendo", "d8603a")
    for (a, z, s) in [(-2.2, 0.36, 0.1), (-0.8, 0.2, 0.08), (-1.2, 0.5, 0.06)]:
        rr = (0.72 - (z / 0.7) * 0.4) * 0.6; bola(Vector((math.cos(a) * rr, math.sin(a) * rr + 0.02, z)), (s, s, s * 0.9), remendo)
    for lado in (-1, 1):
        parte("pe" + ld(lado), (lado * 0.17, 0, 0.3))
        bola(Vector((lado * 0.17, -0.12, 0.03)), (0.11, 0.14, 0.08), couro)

def pedregao():
    """golem de pedra: cabeça-bloco, punhos enormes, olhos de brasa e cinto com runa"""
    p = toon("pedra", "5f7358"); p2 = toon("pedra2", "4a5c4c"); cinto = toon("cinto", "8a5a3a"); runa = luz("runa", "ff9a3a", 1.4)
    parte("corpo", (0, 0, 0.6))
    pedra((0, 0, 1.0), (0.75, 0.6, 0.62), p, sem=1)                       # tronco
    parte("cabeca", (0, 0, 1.45), "corpo")
    pedra((0, -0.05, 1.72), (0.55, 0.48, 0.45), p2, sem=2)                # cabeça
    pedra((0, -0.4, 1.86), (0.42, 0.12, 0.1), p, sem=8, forca=0.1)        # sobrancelha brava
    parte("olhos", (0, -0.5, 1.68), "cabeca")
    olhos_luz(Vector((0, -0.5, 1.68)), 0.22, 0.13, "ff8a1a", forma=(1.0, 0.9))
    if ANIMA:      # bocarra do golpe
        parte("x_boca", (0, -0.5, 1.46), "cabeca")
        bola(Vector((0, -0.5, 1.45)), (0.27, 0.1, 0.12), toon("goela", "2a1a16")); bola(Vector((0, -0.55, 1.41)), (0.16, 0.08, 0.06), runa)
    for lado in (-1, 1):
        parte("braco" + ld(lado), (lado * 0.85, 0, 1.35), "corpo")
        pedra((lado * 0.95, 0, 1.35), (0.38, 0.38, 0.36), p2, sem=3 + lado)       # ombro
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
    musgo = toon("musgo", "7fb83a"); musgo2 = toon("musgo2", "a8d04a"); claro = toon("seixo", "8fa088")
    tubo([Vector((-0.2, -0.6, 1.28)), Vector((-0.05, -0.66, 1.12)), Vector((-0.16, -0.68, 0.98)), Vector((0.0, -0.64, 0.84))], 0.028, runa, [0.4, 1, 1, 0.3])      # racha acesa no peito
    tubo([Vector((-0.05, -0.66, 1.12)), Vector((0.14, -0.63, 1.16))], 0.022, runa, [1, 0.3])
    for (x, y, z, s) in [(0.42, -0.42, 1.2, 0.09), (-0.5, -0.36, 0.95, 0.07), (0.3, -0.52, 0.9, 0.06)]: pedra((x, y, z), (s, s * 0.7, s), claro, sem=int(x * 10) + 20)
    parte("cabeca")
    pedra((-0.12, -0.05, 2.13), (0.36, 0.3, 0.09), musgo, sem=31, forca=0.3); pedra((0.2, -0.2, 2.1), (0.16, 0.14, 0.07), musgo2, sem=32, forca=0.3)
    for (x, y) in [(-0.2, 0.0), (0.0, -0.1), (-0.05, 0.12)]: cristal((x, y, 2.24), 0.16, 0.035, musgo2, rot=(x * 1.2, y * 2, 0))      # tufos de capim
    for lado in (-1, 1):
        parte("braco" + ld(lado))
        pedra((lado * 0.98, 0.02, 1.68), (0.26, 0.24, 0.08), musgo, sem=33 + lado, forca=0.3)
        parte("punho" + ld(lado))
        for i in range(3): bola(Vector((lado * 1.08 + (i - 1) * 0.16, -0.56, 0.36)), (0.045, 0.02, 0.09), runa)      # marcas acesas nos nós do punho
    parte("corpo")
    bola(Vector((0, -0.64, 0.62)), (0.08, 0.02, 0.08), runa)

def nevasco():
    """golem de gelo: corpanzil facetado, grandes cristais nas costas e nos punhos, boca de dentes"""
    gelo = toon("gelo", "4a8ed0"); gelo2 = toon("gelo2", "6aaee8"); cris = toon("cristal", "9ae0ff", 0.35); dente = toon("dente", "e8eef4")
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
    olhos_luz(Vector((0, -0.86, 1.3)), 0.15, 0.05, "ffffff")
    parte("corpo")
    for (x, y, z, h, r, rx) in [(0, 0.3, 1.6, 1.2, 0.28, -0.35), (-0.42, 0.3, 1.5, 0.9, 0.22, -0.3), (0.45, 0.3, 1.52, 1.0, 0.24, -0.3), (-0.15, 0.55, 1.4, 0.7, 0.18, -0.6), (0.25, 0.6, 1.35, 0.6, 0.16, -0.7), (-0.65, 0.1, 1.35, 0.55, 0.15, -0.2), (0.7, 0.1, 1.38, 0.6, 0.15, -0.2)]:
        cristal((x, y, z), h, r, cris, rot=(rx, x * 0.5, 0))
    for lado in (-1, 1):
        parte("braco" + ld(lado), (lado * 0.85, -0.08, 1.2), "corpo")
        pedra((lado * 0.95, -0.1, 1.2), (0.36, 0.36, 0.34), gelo2, sem=15 + lado)
        parte("punho" + ld(lado), (lado * 1.0, -0.17, 0.98), "braco" + ld(lado))
        pedra((lado * 1.05, -0.25, 0.7), (0.28, 0.28, 0.4), gelo, sem=17 + lado)
        pedra((lado * 1.1, -0.35, 0.28), (0.42, 0.4, 0.32), gelo2, sem=19 + lado)
        cristal((lado * 1.25, -0.3, 0.55), 0.7, 0.16, cris, rot=(0, lado * 0.7, 0))
        parte("braco" + ld(lado))
        cristal((lado * 1.0, -0.1, 1.5), 0.55, 0.14, cris, rot=(0, lado * 0.4, 0))
        parte("perna" + ld(lado), (lado * 0.42, 0.05, 0.5))
        pedra((lado * 0.42, 0.05, 0.25), (0.3, 0.32, 0.28), gelo, sem=21 + lado)

def faiscol():
    """sapo elétrico mal-humorado: barrigão, olhos amarelos semicerrados, faíscas nas costas"""
    pele = toon("pele", "3a6ae0"); barriga = toon("barriga", "f4e2c0"); olho = toon("olho", "ffd23a"); preto = luz("preto", "111111", 1.0)
    maos = toon("maos", "b8e04a"); raio = luz("raio", "fff27a", 3.0)
    parte("corpo", (0, 0, 0.08))
    bola(Vector((0, 0, 0.62)), (0.72, 0.62, 0.58), pele)
    parte("barriga", (0, -0.2, 0.5), "corpo")
    bola(Vector((0, -0.28, 0.52)), (0.6, 0.38, 0.45), barriga)
    if ANIMA:      # bocarra aberta, só na hora do choque
        parte("x_boca", (0, -0.5, 0.86), "corpo")
        bola(Vector((0, -0.5, 0.84)), (0.42, 0.14, 0.17), toon("goela", "22103a"))
        bola(Vector((0, -0.58, 0.75)), (0.26, 0.09, 0.08), toon("lingua", "f06a8a"))
    for lado in (-1, 1):
        parte("olho" + ld(lado), (lado * 0.36, -0.1, 0.95), "corpo")
        bola(Vector((lado * 0.36, -0.15, 1.12)), (0.24, 0.22, 0.24), olho)
        parte("tedio" + ld(lado), (lado * 0.36, -0.36, 1.15), "olho" + ld(lado))
        bola(Vector((lado * 0.36, -0.36, 1.15)), (0.15, 0.02, 0.025), preto)      # pálpebra de tédio
        if ANIMA:      # olho arregalado do choque
            parte("x_pupila" + ld(lado), (lado * 0.36, -0.36, 1.13), "olho" + ld(lado))
            bola(Vector((lado * 0.36, -0.355, 1.13)), (0.075, 0.03, 0.1), preto)
        parte("palpebra" + ld(lado), (lado * 0.36, -0.1, 1.12), "olho" + ld(lado))
        bola(Vector((lado * 0.36, -0.1, 1.22)), (0.25, 0.2, 0.12), pele)          # pálpebra de cima
        parte("mao" + ld(lado), (lado * 0.55, -0.1, 0.72), "corpo")
        bola(Vector((lado * 0.62, -0.25, 0.48)), (0.16, 0.18, 0.2), maos)
        parte("pe" + ld(lado), (lado * 0.4, 0.0, 0.2))
        bola(Vector((lado * 0.45, -0.3, 0.08)), (0.28, 0.24, 0.08), maos)
        if ANIMA: tubo([Vector((lado * 0.42, -0.12, 0.1)), Vector((lado * 0.42, 0.06, 0.32)), Vector((lado * 0.3, 0.05, 0.62))], 0.12, pele, [0.7, 1.0, 1.1])      # coxa: escondida no corpo, aparece no pulo
        parte("corpo")
        bola(Vector((lado * 0.08, -0.6, 0.92)), (0.015, 0.01, 0.015), preto)
    for k in range(3):
        x = -0.3 + k * 0.3
        parte("raio%d" % k, (x, 0.45, 0.95), "corpo")
        tubo([Vector((x, 0.45, 0.95)), Vector((x + 0.12, 0.55, 1.12)), Vector((x - 0.04, 0.58, 1.2)), Vector((x + 0.1, 0.62, 1.4))], 0.035, raio, [1, 0.8, 0.8, 0.2])

def espinheiro():
    """árvore viva: tronco com rosto, copa de folhas grandes, braços de galho e raízes nos pés"""
    casca = toon("casca", "8a5a34"); casca2 = toon("casca2", "6a4226"); folha = toon("folha", "7ac83a"); folha2 = toon("folha2", "a8e04a")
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
    olhos_luz(Vector((0, -0.42, 1.12)), 0.15, 0.06, "ffd0e8")
    parte("corpo")
    bola(Vector((0, -0.4, 1.28)), (0.3, 0.06, 0.05), casca2, rot=(0, 0.2, 0))
    parte("boca", (0, -0.42, 0.8), "corpo")
    tubo([Vector((-0.15, -0.42, 0.82)), Vector((0, -0.45, 0.76)), Vector((0.15, -0.42, 0.82))], 0.03, toon("boca", "2a1a10"))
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
    pele = toon("pele", "c8303a"); escuro = toon("escuro", "3a3442"); osso = toon("osso", "b8b0a0"); dente = toon("dente", "fff4d0"); boca_m = toon("bocam", "4a1a3a")
    parte("corpo", (0, 0, 0.45))
    bola(Vector((0, 0, 0.75)), (0.32, 0.28, 0.4), pele)
    bola(Vector((0, -0.18, 0.72)), (0.2, 0.12, 0.25), toon("barriga", "a8a08a"))
    parte("cabeca", (0, 0, 1.05), "corpo")
    c = Vector((0, -0.05, 1.32)); r = 0.42
    bola(c, (r * 1.05, r * 0.92, r * 0.85), pele)
    bola(c + Vector((0, -r * 0.62, -r * 0.25)), (r * 0.62, r * 0.32, r * 0.3), boca_m)
    for i in range(5):
        x = -0.2 + i * 0.1
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.04, radius2=0, depth=0.14 if i in (0, 4) else 0.09, location=c + Vector((x, -r * 0.88, -r * 0.08)))
        o = bpy.context.object; o.rotation_euler = (math.pi, 0, 0); o.data.materials.append(dente)
    olhos_luz(c + Vector((0, -r * 0.8, r * 0.28)), 0.17, 0.08, "fff6e0", forma=(1, 1))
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
        asa(lado, Vector((lado * 0.2, 0.25, 0.95)), 0.75, 0.55, escuro, rot=0.3)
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
    carvao = toon("carvao", "3a2a2e"); brasa = toon("brasa", "ff6a2a", 0.8); asa_m = toon("asa", "5a2a2a")
    parte("corpo", (0, 0, 0.9))
    bola(Vector((0, 0, 0.9)), (0.48, 0.42, 0.48), carvao)
    parte("focinho", (0, -0.2, 0.85), "corpo")
    bola(Vector((0, -0.25, 0.85)), (0.3, 0.18, 0.3), brasa)
    if ANIMA:      # goela acesa na hora de cuspir
        parte("x_goela", (0, -0.4, 0.8), "corpo")
        bola(Vector((0, -0.42, 0.79)), (0.24, 0.1, 0.24), toon("goela", "7a1408"))
        bola(Vector((0, -0.48, 0.76)), (0.15, 0.08, 0.15), luz("fogo", "ffe07a", 2.0))
    parte("corpo")
    olhos_luz(Vector((0, -0.42, 1.05)), 0.18, 0.08, "ffd23a", forma=(1, 0.8))
    for lado in (-1, 1):
        parte("corpo")
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.15, radius2=0, depth=0.45, location=(lado * 0.28, 0, 1.4))
        o = bpy.context.object; o.rotation_euler = (0, lado * 0.3, 0); o.data.materials.append(carvao)
        parte("asa" + ld(lado), (lado * 0.35, 0.05, 1.0), "corpo")
        asa(lado, Vector((lado * 0.35, 0.05, 1.0)), 1.0, 0.75, asa_m, rot=0.15)
        for k in range(3):
            tubo([Vector((lado * 0.4, 0, 1.3)), Vector((lado * (0.6 + k * 0.18), -0.05, 1.0 - k * 0.12)), Vector((lado * (0.7 + k * 0.22), -0.08, 0.72 - k * 0.1))], 0.02, brasa, [1, 0.7, 0.3])
        parte("pe" + ld(lado), (lado * 0.15, -0.02, 0.5), "corpo")
        bola(Vector((lado * 0.15, -0.05, 0.4)), (0.07, 0.08, 0.1), carvao)
    parte("presas", (0, -0.42, 0.86), "corpo")
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.05, radius2=0, depth=0.12, location=(-0.1, -0.44, 0.78)); o = bpy.context.object; o.rotation_euler = (math.pi, 0, 0); o.data.materials.append(toon("d", "fff4d0"))
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.05, radius2=0, depth=0.12, location=(0.1, -0.44, 0.78)); o = bpy.context.object; o.rotation_euler = (math.pi, 0, 0); o.data.materials.append(toon("d", "fff4d0"))
    parte("fogo", (0, 0.05, 1.28), "corpo")
    chama(Vector((0, 0.05, 1.3)), 0.22)

def fornalha():
    """fornalha viva: torre de tijolos com boca de fogo, olhos de brasa e chaminé soltando chama"""
    tijolo = toon("tijolo", "a0523a"); tijolo2 = toon("tijolo2", "7a3a2a"); ferro = toon("ferro", "3a3a44"); fogo = luz("fogo", "ffb03a", 3.0)
    parte("corpo", (0, 0, 0.05))
    pedra((0, 0, 0.55), (0.62, 0.58, 0.58), tijolo, sem=31, forca=0.06)
    parte("topo", (0, 0, 0.95), "corpo")
    pedra((0, 0, 1.15), (0.5, 0.48, 0.42), tijolo2, sem=32, forca=0.06)
    parte("chamine", (0.15, 0.1, 1.42), "topo")
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.2, depth=0.6, location=(0.15, 0.1, 1.7)); bpy.context.object.data.materials.append(ferro)
    parte("fogo", (0.15, 0.1, 1.98), "chamine")
    chama(Vector((0.15, 0.1, 2.0)), 0.25)
    parte("boca", (0, -0.5, 0.6), "corpo")
    bola(Vector((0, -0.52, 0.6)), (0.34, 0.1, 0.26), fogo)
    if ANIMA:      # labareda que sai da boca no tiro
        parte("x_jorro", (0, -0.55, 0.6), "corpo")
        for (tam, y, cor) in [(0.36, -0.72, "ff6a1a"), (0.27, -0.86, "ffa02a"), (0.17, -0.98, "fff0a0")]:
            bola(Vector((0, y, 0.6)), (tam, 0.3, tam * 0.85), toon("jorro%s" % cor, cor, 0.6))
    parte("grade", (0, -0.55, 0.6), "corpo")
    for i in range(5):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-0.24 + i * 0.12, -0.58, 0.6)); o = bpy.context.object; o.scale = (0.03, 0.03, 0.5); o.data.materials.append(ferro)
    parte("topo")
    olhos_luz(Vector((0, -0.48, 1.2)), 0.18, 0.08, "ffd23a")
    parte("aba", (0, -0.46, 1.33), "topo")
    bola(Vector((0, -0.46, 1.36)), (0.4, 0.06, 0.05), ferro, rot=(0, 0, 0))
    for lado in (-1, 1):
        parte("pe" + ld(lado), (lado * 0.55, -0.1, 0.0))
        pedra((lado * 0.55, -0.1, 0.2), (0.22, 0.22, 0.2), tijolo2, sem=33 + lado)
        parte("argola" + ld(lado), (lado * 0.6, -0.1, 1.0), "topo")
        bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.03, location=(lado * 0.6, -0.1, 0.9)); o = bpy.context.object; o.rotation_euler = (0, math.pi / 2, 0); o.data.materials.append(ferro)

def coralina():
    """axolote d'água: cabeça larga, guelras de coral nas laterais, sorriso e rabinho de remo"""
    pele = toon("pele", "f59ab8"); barriga = toon("barriga", "ffe0e6"); coral = toon("coral", "e8486e", 0.2)
    parte("corpo", (0, 0.05, 0.3))
    bola(Vector((0, 0.05, 0.55)), (0.42, 0.5, 0.38), pele)
    bola(Vector((0, -0.2, 0.5)), (0.3, 0.25, 0.25), barriga)
    parte("cabeca", (0, -0.1, 0.72), "corpo")
    c = Vector((0, -0.25, 1.0)); r = 0.5
    bola(c, (r * 1.15, r * 0.85, r * 0.75), pele)
    olhos(c, r, "1a3a7a") if False else None
    for lado in (-1, 1):
        parte("olho" + ld(lado), c + Vector((lado * r * 0.48, -r * 0.7, r * 0.12)), "cabeca")
        bola(c + Vector((lado * r * 0.48, -r * 0.7, r * 0.12)), (0.09, 0.05, 0.1), luz("oj", "101018", 1.0))
        bola(c + Vector((lado * r * 0.45, -r * 0.76, r * 0.2)), (0.03, 0.02, 0.03), luz("br", "ffffff", 2.0))
        parte("guelra" + ld(lado), c + Vector((lado * r * 0.9, 0, r * 0.1)), "cabeca")
        for k in range(3):
            ang = (k - 1) * 0.5
            tubo([c + Vector((lado * r * 0.95, 0, r * 0.1)), c + Vector((lado * (r * 1.25 + 0.05 * k), 0.05, r * 0.1 + math.sin(ang) * 0.35)), c + Vector((lado * (r * 1.45), 0.1, r * 0.1 + math.sin(ang) * 0.5))], 0.06, coral, [1, 0.8, 0.3])
        parte("pe" + ld(lado), (lado * 0.25, -0.05, 0.35))
        bola(Vector((lado * 0.25, -0.16, 0.16)), (0.15, 0.2, 0.13), pele)
        parte("cabeca")
        bola(c + Vector((lado * r * 0.75, -r * 0.55, -r * 0.2)), (0.07, 0.02, 0.04), luz("bo", "ff9ab0", 0.9))
    parte("cabeca")
    pinta = toon("pinta", "e06a98", pinta=0.3); ponta = toon("ponta", "ffb0c4", 0.2); rc = (r * 1.15, r * 0.85, r * 0.75)
    for (dx, dy, dz, s) in [(-0.35, -0.2, 1, 0.075), (0.3, -0.35, 1, 0.06), (0.05, 0.1, 1, 0.085), (-0.6, 0.1, 0.8, 0.05), (0.62, -0.05, 0.75, 0.055), (0.0, -0.6, 0.85, 0.04), (-0.2, 0.5, 0.9, 0.06), (0.3, 0.45, 0.9, 0.045)]:
        pinta_em(c, rc, (dx, dy, dz), s, pinta, alto=0.2)
    for lado in (-1, 1):
        parte("guelra" + ld(lado))
        for k in range(3):
            ang = (k - 1) * 0.5; bola(c + Vector((lado * (r * 1.45), 0.1, r * 0.1 + math.sin(ang) * 0.5)), (0.055, 0.05, 0.055), ponta)
            bola(c + Vector((lado * (r * 1.22 + 0.04 * k), 0.04, r * 0.1 + math.sin(ang) * 0.33 + 0.07)), (0.035, 0.03, 0.05), coral)
        parte("pe" + ld(lado))
        for i in range(3): bola(Vector((lado * 0.25 + (i - 1) * 0.09, -0.34, 0.11)), (0.045, 0.05, 0.04), barriga)
    parte("corpo")
    for (dx, dy, dz, s) in [(-0.5, 0.5, 0.7, 0.06), (0.45, 0.6, 0.65, 0.07), (0.0, 0.8, 0.6, 0.05)]: pinta_em((0, 0.05, 0.55), (0.42, 0.5, 0.38), (dx, dy, dz), s, pinta, alto=0.2)
    parte("boca", c + Vector((0, -r * 0.82, -r * 0.25)), "cabeca")
    tubo([c + Vector((-r * 0.35, -r * 0.82, -r * 0.2)), c + Vector((0, -r * 0.88, -r * 0.32)), c + Vector((r * 0.35, -r * 0.82, -r * 0.2))], 0.02, toon("bc", "1a2a4a"))
    if ANIMA:      # boca redonda cuspindo água
        parte("x_boca", c + Vector((0, -r * 0.8, -r * 0.2)), "cabeca")
        bola(c + Vector((0, -r * 0.82, -r * 0.22)), (0.2, 0.09, 0.19), toon("goela", "7a1a3a"))
        parte("x_agua", c + Vector((0, -r * 0.95, -r * 0.2)), "cabeca")
        bola(c + Vector((0, -r * 1.05, -r * 0.22)), (0.15, 0.12, 0.15), toon("agua", "7ad8ff", 0.5))
    parte("cauda", (0, 0.42, 0.5), "corpo")
    tubo([Vector((0, 0.5, 0.5)), Vector((0, 0.9, 0.55)), Vector((0, 1.15, 0.7))], 0.12, pele, [1, 0.8, 0.3])
    bola(Vector((0, 0.9, 0.7)), (0.04, 0.35, 0.18), barriga)

def orvalha():
    """água-viva curandeira: sino translúcido que brilha, tentáculos ondulados e carinha serena"""
    sino = toon("sino", "7ad8ff", 0.5); dentro = luz("dentro", "c8f4ff", 1.2); tent = toon("tent", "a8e4ff", 0.4)
    parte("corpo", (0, 0, 0.95))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=(0, 0, 1.0))
    o = bpy.context.object; o.data.materials.append(sino)
    for v in o.data.vertices:
        if v.co.z < -0.1: v.co.z = -0.1 - 0.06 * math.sin(math.atan2(v.co.y, v.co.x) * 8)
    o.scale = (0.6, 0.6, 0.55); liso(o, 1)
    bola(Vector((0, 0, 1.05)), (0.32, 0.32, 0.25), dentro)
    parte("olhos", (0, -0.57, 1.1), "corpo")
    olhos_luz(Vector((0, -0.57, 1.1)), 0.19, 0.11, "e8f8ff", forma=(0.9, 1.0))
    parte("corpo")
    for lado in (-1, 1):
        bola(Vector((lado * 0.3, -0.52, 0.92)), (0.07, 0.02, 0.04), luz("bo", "ff9ab0", 0.8))
    if ANIMA:      # clarão embaixo do sino no tiro
        parte("x_luz", (0, 0, 0.86), "corpo")
        bola(Vector((0, -0.1, 0.8)), (0.34, 0.3, 0.2), luz("clarao", "e8fcff", 1.6))
    for k in range(7):
        ang = k / 7 * math.tau; x, y = math.cos(ang) * 0.35, math.sin(ang) * 0.35
        parte("tent%d" % k, (x, y, 0.95), "corpo")
        tubo([Vector((x, y, 0.95)), Vector((x * 1.1 + 0.05, y, 0.6)), Vector((x * 0.9 - 0.05, y, 0.35)), Vector((x * 1.05, y, 0.1))], 0.04, tent, [1, 0.8, 0.6, 0.2])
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
    for (x, y, z, h) in [(-0.5, -0.2, 0.42, 0.14), (-0.3, -0.45, 0.3, 0.1), (0.48, -0.3, 0.25, 0.12), (0.2, -0.5, 0.55, 0.08)]:
        bola(Vector((x * s, y * s, z * s)), (0.06 * s, 0.06 * s, h * s), gosma)
        bola(Vector((x * s, y * s, (z - h) * s)), (0.075 * s, 0.075 * s, 0.075 * s), gosma)
    parte("poca", (0.6 * s, -0.25 * s, 0))
    bola(Vector((0.85 * s, -0.25 * s, 0.02)), (0.16 * s, 0.12 * s, 0.02), gosma)
    parte("corpo")
    bola(Vector((-0.38 * s, -0.3 * s, 0.8 * s)), (0.06 * s, 0.03 * s, 0.14 * s), brilho, rot=(0, 0.6, 0))
    bola(Vector((-0.18 * s, -0.48 * s, 0.68 * s)), (0.03 * s, 0.02 * s, 0.03 * s), brilho)
    parte("olhos", (0.12 * s, -0.52 * s, 0.66 * s), "corpo")
    olhos_luz(Vector((0.12 * s, -0.52 * s, 0.66 * s)), 0.17 * s, 0.09 * s, "ffffff", forma=(1, 1))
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
    slime("3aa8f0", "e0f6ff", 1.0)

def bolhuda():
    """slime d'água grande, que se divide em bolhinhas: mais alto, com coroa de gotas e bolhas por dentro"""
    slime("2a8ae0", "d0f0ff", 1.0, coroa=True)

def cogumago():
    """mago cogumelo: chapéu grande pintado, barba de musgo e cajado com esporo que brilha"""
    chapeu = toon("chapeu", "d84a4a"); pinta = toon("pinta", "fff4e0"); caule = toon("caule", "e8c890"); musgo = toon("musgo", "c8c8c0"); madeira = toon("mad", "7a4a2a")
    parte("corpo", (0, 0, 0.05))
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.32, depth=0.8, location=(0, 0, 0.45)); o = bpy.context.object; o.data.materials.append(caule)
    for v in o.data.vertices: v.co.x *= 1 + 0.25 * (v.co.z < 0); v.co.y *= 1 + 0.25 * (v.co.z < 0)
    liso(o, 1)
    parte("chapeu", (0, 0, 0.92), "corpo")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=(0, 0, 1.0))
    o = bpy.context.object; o.data.materials.append(chapeu)
    for v in o.data.vertices: v.co.z = max(v.co.z, -0.05) * (1.0 if v.co.z > 0 else 1)
    o.scale = (0.85, 0.8, 0.55); liso(o, 1)
    for k in range(7):
        ang = k / 7 * math.tau + 0.3; rr = 0.5 if k % 2 else 0.3
        bola(Vector((math.cos(ang) * rr * 0.85, math.sin(ang) * rr * 0.8, 1.0 + 0.48 * math.sqrt(max(0, 1 - rr * rr)))), (0.11, 0.11, 0.05), pinta, rot=(math.sin(ang) * rr, -math.cos(ang) * rr, 0))
    bola(Vector((0, 0, 0.98)), (0.82, 0.78, 0.08), toon("lamina", "f4d8b8"))
    parte("ponta", (0, 0, 1.35), "chapeu")
    tubo([Vector((0, 0, 1.3)), Vector((0.02, 0, 1.75)), Vector((0.2, 0, 2.02)), Vector((0.42, 0, 1.94))], 0.34, chapeu, [1.0, 0.62, 0.36, 0.12])
    parte("corpo")
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.52, radius2=0.3, depth=0.62, location=(0, 0.02, 0.3)); mt = bpy.context.object; mt.data.materials.append(toon("manto", "5a5a34")); liso(mt, 1)
    parte("olhos", (0, -0.36, 0.74), "corpo")
    olhos_luz(Vector((0, -0.36, 0.74)), 0.13, 0.09, "c8f07a", forma=(0.9, 1.0))
    parte("barba", (0, -0.32, 0.64), "corpo")
    bola(Vector((0, -0.36, 0.5)), (0.2, 0.12, 0.24), musgo); bola(Vector((0, -0.4, 0.63)), (0.06, 0.06, 0.05), caule)
    parte("cajado", (0.36, -0.25, 0.55), "corpo")
    tubo([Vector((0.45, -0.2, 0.0)), Vector((0.48, -0.22, 0.6)), Vector((0.42, -0.2, 1.05))], 0.04, madeira)
    parte("esporo", (0.42, -0.2, 1.12), "cajado")
    bola(Vector((0.42, -0.2, 1.12)), (0.1, 0.1, 0.1), luz("esporo", "b0ff7a", 3.0))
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
    bola(Vector((-0.36, -0.2, 0.45)), (0.08, 0.08, 0.08), caule)

def cogulinhos():
    """brotinho de cogumelo: chapeuzinho de bolinhas, corpo de raiz e carinha valente"""
    chapeu = toon("chapeu", "e8a03a"); pinta = toon("pinta", "fff4e0"); caule = toon("caule", "f4e8d0"); raiz = toon("raiz", "a8784a")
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
    parte("corpo")
    olhos_luz(Vector((0, -0.3, 0.55)), 0.11, 0.06, "202020", forma=(0.8, 1.1))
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
    pena = toon("pena", "5a6ae0"); creme = toon("creme", "fff2c8"); raio = luz("raio", "fff27a", 3.0); bico = toon("bico", "ffb83a")
    parte("corpo", (0, 0, 0.75))
    bola(Vector((0, 0, 0.75)), (0.5, 0.45, 0.6), pena)
    bola(Vector((0, -0.25, 0.7)), (0.32, 0.2, 0.4), creme)
    parte("cabeca", (0, 0, 1.1), "corpo")
    c = Vector((0, -0.05, 1.38)); r = 0.46
    bola(c, (r * 1.15, r, r * 0.9), pena)
    for lado in (-1, 1):
        parte("cabeca")
        bola(c + Vector((lado * r * 0.42, -r * 0.80, 0)), (r * 0.44, r * 0.2, r * 0.46), creme)
        bola(c + Vector((lado * r * 0.40, -r * 0.98, 0)), (r * 0.27, r * 0.07, r * 0.28 * (0.12 if PISCA else 1)), luz("olho", "ffc21a", 1.1))
        PISCA or bola(c + Vector((lado * r * 0.36, -r * 1.04, 0)), (r * 0.13, r * 0.03, r * 0.17), luz("pu", "101018", 1))
        PISCA or bola(c + Vector((lado * r * 0.36 - r * 0.05, -r * 1.07, r * 0.07)), (r * 0.045, r * 0.02, r * 0.05), luz("bri", "ffffff", 1.6))
        parte("tufo" + ld(lado), c + Vector((lado * r * 0.6, 0, r * 0.6)), "cabeca")
        tubo([c + Vector((lado * r * 0.6, 0, r * 0.6)), c + Vector((lado * r * 0.85, -0.02, r * 0.95)), c + Vector((lado * r * 0.7, -0.02, r * 1.05)), c + Vector((lado * r * 1.0, -0.03, r * 1.45))], 0.06, raio, [1, 0.8, 0.7, 0.2])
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
    amarelo = toon("amarelo", "ffd23a"); preto = toon("preto", "2a2a3a"); asa_m = toon("asa", "e0f4ff", 0.6); raio = luz("raio", "fff27a", 3.0)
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
        parte("antena" + ld(lado), c + Vector((lado * r * 0.3, 0, r * 0.8)), "cabeca")
        tubo([c + Vector((lado * r * 0.3, 0, r * 0.8)), c + Vector((lado * r * 0.5, -0.05, r * 1.3)), c + Vector((lado * r * 0.7, -0.1, r * 1.5))], 0.025, preto)
        bola(c + Vector((lado * r * 0.7, -0.1, r * 1.55)), (0.06, 0.06, 0.06), raio)
        parte("asa" + ld(lado), (lado * 0.12, 0.12, 1.02), "corpo")
        bola(Vector((lado * 0.35, 0.15, 1.15)), (0.3, 0.05, 0.18), asa_m, rot=(0, lado * -0.5, lado * 0.3))
    parte("ferrao", (0, 0.5, 0.65), "corpo")
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.08, radius2=0, depth=0.25, location=(0, 0.6, 0.65)); o = bpy.context.object; o.rotation_euler = (math.radians(-90), 0, 0); o.data.materials.append(raio)

def colmeia():
    """colmeia elétrica: casa de favo em camadas, bobina de cobre em cima soltando raios, porta que brilha"""
    favo = toon("favo", "f0b83a"); favo2 = toon("favo2", "d8962a"); cobre = toon("cobre", "c87a3a"); raio = luz("raio", "fff27a", 3.0); madeira = toon("mad", "6a4a2a")
    parte("corpo")
    for i, (z, r) in enumerate([(0.25, 0.7), (0.65, 0.78), (1.05, 0.7), (1.4, 0.55), (1.68, 0.36)]):
        parte("anel%d" % i, (0, 0, z), "corpo")
        bpy.ops.mesh.primitive_torus_add(major_radius=r * 0.8, minor_radius=r * 0.28, location=(0, 0, z)); o = bpy.context.object; o.data.materials.append(favo if i % 2 else favo2); liso(o, 1)
    parte("miolo", (0, 0, 0.9), "corpo")
    bola(Vector((0, 0, 0.9)), (0.62, 0.62, 0.8), favo2)
    parte("porta", (0, -0.88, 0.5), "corpo")
    bola(Vector((0, -0.93, 0.5)), (0.17, 0.05, 0.17), luz("porta", "3a1a08", 1.0))
    bola(Vector((0, -0.88, 0.5)), (0.25, 0.08, 0.25), madeira)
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
    pele = toon("pele", "8aa86a"); pele2 = toon("pele2", "6a8a4a"); casco = toon("casco", "8a7a6a"); casco2 = toon("casco2", "6a5e52"); musgo = toon("musgo", "5ab83a")
    parte("corpo", (0, 0.05, 0.25))
    bola(Vector((0, 0.05, 0.45)), (0.7, 0.72, 0.38), pele2)
    parte("casco", (0, 0.1, 0.6), "corpo")
    pedra((0, 0.1, 0.75), (0.72, 0.7, 0.42), casco, sem=41, forca=0.08)
    for k in range(5):
        ang = k / 5 * math.tau
        pedra((math.cos(ang) * 0.35, 0.1 + math.sin(ang) * 0.35, 1.05), (0.2, 0.2, 0.14), casco2, sem=42 + k, forca=0.1)
    pedra((0, 0.1, 1.18), (0.22, 0.22, 0.12), casco2, sem=48, forca=0.1)
    bola(Vector((-0.3, 0.3, 1.1)), (0.14, 0.12, 0.05), musgo)
    if ANIMA:      # pescoço: some dentro da cabeça e do corpo quando a fera está parada
        parte("x_pescoco", (0, -0.45, 0.55), "corpo")
        tubo([Vector((0, -0.4, 0.52)), Vector((0, -0.95, 0.58))], 0.2, pele, [1.05, 0.9])
    parte("cabeca", (0, -0.5, 0.55), "corpo")
    c = Vector((0, -0.75, 0.62)); r = 0.32
    bola(c, (r, r * 1.05, r * 0.9), pele)
    olhos_luz(c + Vector((0, -r * 0.8, r * 0.3)), 0.13, 0.06, "ffd23a")
    bola(c + Vector((0, -r * 0.85, r * 0.48)), (0.22, 0.04, 0.04), casco2, rot=(0, 0, 0))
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
            bola(Vector((lx * 0.55, 0.05 + ly * 0.4, 0.15)), (0.2, 0.2, 0.18), pele)

def rolapedra():
    """pedra que rola: bola de rocha com rachaduras de brasa, rostinho bravo e poeira em volta"""
    rocha = toon("rocha", "9a8a7a"); rocha2 = toon("rocha2", "7a6a5a"); veio = luz("veio", "ffb84a", 2.2)
    parte("corpo", (0, 0, 0.62))
    pedra((0, 0, 0.62), (0.62, 0.6, 0.6), rocha, sem=51, forca=0.12)
    for k in range(6):
        ang = k / 6 * math.tau
        pedra((math.cos(ang) * 0.52, math.sin(ang) * 0.45, 0.62 + math.sin(ang * 2) * 0.3), (0.18, 0.16, 0.16), rocha2, sem=52 + k)
    for k in range(3):
        tubo([Vector((-0.3 + k * 0.2, -0.52, 0.95 - k * 0.05)), Vector((-0.2 + k * 0.2, -0.56, 0.8)), Vector((-0.28 + k * 0.22, -0.55, 0.62))], 0.015, veio)
    olhos_luz(Vector((0.05, -0.58, 0.62)), 0.16, 0.07, "ffe6a0")
    pedra((0.05, -0.58, 0.75), (0.3, 0.06, 0.05), rocha2, sem=60, forca=0.05, rot=(0, 0.15, 0))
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
    metal = toon("metal", "8a9098"); metal2 = toon("metal2", "5a6068"); osso = toon("osso", "f4ead0"); couro = toon("couro", "8a5a34"); escuro = luz("esc", "101014", 1)
    parte("cabeca", (0, 0, 0.85), "corpo")
    c = Vector((0, -0.05, 1.2)); r = 0.44
    bola(c, (r, r * 0.92, r * 0.88), osso)
    for lado in (-1, 1):
        bola(c + Vector((lado * r * 0.38, -r * 0.78, 0)), (0.12, 0.05, 0.1), escuro, rot=(0, lado * 0.3, 0))
        bola(c + Vector((lado * r * 0.38, -r * 0.82, 0)), (0.04, 0.02, 0.04), luz("brasa", "ff7a3a", 3))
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
    parte("corpo", (0, 0, 0.42))
    bola(Vector((0, 0, 0.62)), (0.24, 0.2, 0.25), osso)
    bola(Vector((0, -0.02, 0.72)), (0.32, 0.25, 0.14), metal)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.06, location=(0, 0, 0.42)); bpy.context.object.data.materials.append(couro)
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
    bola(Vector((-0.55, -0.3, 0.55)), (0.1, 0.02, 0.1), osso)

# ---------------------------------------------------------------- detalhes (25/12): enfeites e marcas por cima de cada fera, sem mudar o formato; cada um preso à parte que o carrega
def aro(pos, R, r, mat, rot=(0, 0, 0), esc=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=pos); o = bpy.context.object; o.rotation_euler = Euler(rot); o.scale = esc; o.data.materials.append(mat); liso(o, 1); return o
def faiscas(pts, mat, s=0.035):
    for i, p in enumerate(pts): t = s * (1.0 + 0.3 * (i % 3)); bola(Vector(p), (t, t, t * 1.4), mat)

def d_nevasco():
    neve = toon("neve", "f0f8ff", pinta=0.4); frio = luz("frio", "c8f4ff", 1.8); cris = toon("cristal2", "bff0ff", 0.4)
    parte("corpo")
    parte("cabeca")
    pedra((0, -0.45, 1.56), (0.34, 0.3, 0.07), neve, sem=71, forca=0.3)
    for i in range(3): cristal((-0.2 + i * 0.2, -0.86, 0.86), 0.2, 0.04, cris, rot=(math.pi, 0, 0))      # pingentes no queixo
    for lado in (-1, 1):
        parte("braco" + ld(lado))
        pedra((lado * 0.92, -0.12, 1.54), (0.26, 0.26, 0.07), neve, sem=72 + lado, forca=0.3)
        parte("punho" + ld(lado))
        for i in range(3): cristal((lado * 1.1 + (i - 1) * 0.2, -0.68, 0.38), 0.24, 0.055, cris, rot=(1.25, 0, 0))
        parte("perna" + ld(lado))
        pedra((lado * 0.42, -0.2, 0.06), (0.2, 0.14, 0.06), neve, sem=75 + lado, forca=0.3)

def d_faiscol():
    mancha = toon("mancha", "2848b8", pinta=0.3); maos = toon("maos2", "c8ec5a"); raio = luz("raio2", "fff27a", 2.6); c = (0, 0, 0.62); rc = (0.72, 0.62, 0.58)
    parte("corpo")
    for (dx, dy, dz, s) in [(-0.7, 0.1, 0.6, 0.1), (0.75, 0.0, 0.5, 0.09), (-0.9, -0.2, 0.1, 0.07), (0.9, -0.3, 0.05, 0.08), (0.1, 0.6, 0.8, 0.11), (-0.4, 0.7, 0.5, 0.08), (0.5, 0.7, 0.4, 0.07), (0.0, -0.3, 1.0, 0.06)]:
        pinta_em(c, rc, (dx, dy, dz), s, mancha, alto=0.2)
    for lado in (-1, 1):
        parte("corpo")
        parte("pe" + ld(lado))
        for i in range(3): bola(Vector((lado * 0.45 + (i - 1) * 0.19, -0.52, 0.07)), (0.09, 0.09, 0.06), maos)
    parte("corpo"); faiscas([(-0.68, 0.3, 1.3), (0.7, 0.35, 1.2), (-0.5, 0.4, 1.5), (0.55, 0.4, 1.55)], raio, 0.03)

def d_espinheiro():
    casca2 = toon("no", "5a3820"); flor = toon("flor", "ff8ab8", 0.2); miolo = luz("miolo", "ffe25a", 1.6); fruta = toon("fruta", "e83a3a"); musgo = toon("musgo", "6ab03a"); chap = toon("chap", "e8503a"); pe = toon("pe", "f4e8d0")
    parte("corpo")
    for (x, z0, z1) in [(-0.24, 0.42, 0.7), (0.26, 0.5, 0.85), (-0.05, 0.3, 0.55), (0.12, 0.92, 1.05)]:
        tubo([Vector((x, -0.42 if z0 > 0.5 else -0.47, z0)), Vector((x + 0.03, -0.42, z1))], 0.018, casca2, [1, 0.3])
    bola(Vector((-0.2, -0.4, 0.95)), (0.07, 0.03, 0.09), casca2)      # nó da madeira
    for (x, y, s) in [(-0.45, -0.3, 0.16), (0.5, -0.2, 0.14), (0.1, -0.5, 0.12)]: bola(Vector((x, y, 0.06)), (s, s * 0.8, 0.05), musgo)
    for (x, y, s) in [(0.62, -0.5, 1.0), (0.74, -0.42, 0.7)]:
        tubo([Vector((x, y, 0.0)), Vector((x, y, 0.1 * s))], 0.03 * s, pe); bola(Vector((x, y, 0.12 * s)), (0.08 * s, 0.08 * s, 0.05 * s), chap)
    parte("copa")
    for i, (x, y, z) in enumerate([(-0.62, -0.5, 1.72), (0.58, -0.55, 1.9), (0.05, -0.52, 2.28), (-0.3, -0.72, 1.98), (0.3, -0.75, 1.62), (-0.75, -0.1, 2.05), (0.8, -0.1, 1.7), (0.0, 0.3, 2.36)]):
        if i % 3 == 2: bola(Vector((x, y, z)), (0.07, 0.07, 0.07), fruta); continue
        for k in range(5): a = k / 5 * math.tau; bola(Vector((x + math.cos(a) * 0.06, y - 0.01, z + math.sin(a) * 0.06)), (0.045, 0.03, 0.045), flor)
        bola(Vector((x, y - 0.03, z)), (0.035, 0.03, 0.035), miolo)

def d_javabrasa():
    sarda = toon("sarda", "9a1a2a", pinta=0.3); escuro = toon("escuro2", "3a3442"); brasa = luz("brasa", "ffb03a", 2.2); c = Vector((0, -0.05, 1.32)); r = 0.42; rc = (r * 1.05, r * 0.92, r * 0.85)
    parte("cabeca")
    for (dx, dy, dz, s) in [(-0.3, -0.3, 1, 0.05), (0.25, -0.2, 1, 0.045), (0.0, 0.2, 1, 0.06), (-0.6, -0.5, 0.5, 0.035), (0.6, -0.5, 0.5, 0.035)]: pinta_em(c, rc, (dx, dy, dz), s, sarda, alto=0.2)
    parte("corpo")
    for i in range(3): bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.06, radius2=0, depth=0.16, location=(0, 0.27, 0.95 - i * 0.17)); o = bpy.context.object; o.rotation_euler = (-1.2, 0, 0); o.data.materials.append(escuro)
    for i in range(3): bola(Vector((0, -0.3, 0.84 - i * 0.1)), (0.13 - i * 0.02, 0.02, 0.012), toon("risca", "8a8270"))
    faiscas([(-0.75, 0.1, 1.75), (0.8, 0.15, 1.6), (-0.5, 0.2, 2.0), (0.45, 0.2, 2.05)], brasa, 0.028)
    parte("cauda"); chama(Vector((0.6, 0.35, 0.95)), 0.12)
    for lado in (-1, 1):
        parte("perna" + ld(lado))
        for d in range(3): bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=0.022, radius2=0, depth=0.08, location=(lado * 0.22 + (d - 1) * 0.045, -0.2, 0.03)); o = bpy.context.object; o.rotation_euler = (1.5, 0, 0); o.data.materials.append(toon("garra", "e8e0d0"))

def d_cinzalada():
    brasa = luz("veio", "ff8a2a", 2.0); pelo = toon("pelo", "5a464c"); fa = luz("fa", "ffd05a", 2.2); c = (0, 0, 0.9); rc = (0.48, 0.42, 0.48)
    parte("corpo")
    for (dx, dy, dz, s) in [(-0.8, -0.3, 0.5, 0.045), (0.8, -0.2, 0.55, 0.05), (-0.5, 0.2, 0.9, 0.04), (0.45, 0.3, 0.9, 0.035), (-0.9, -0.1, -0.2, 0.04), (0.9, -0.15, -0.25, 0.045), (0.0, 0.9, 0.3, 0.05)]:
        pinta_em(c, rc, (dx, dy, dz), s, brasa, alto=0.3)
    for lado in (-1, 1):
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.08, radius2=0, depth=0.3, location=(lado * 0.28, -0.06, 1.38)); o = bpy.context.object; o.rotation_euler = (0, lado * 0.3, 0); o.data.materials.append(toon("orelha", "ff6a2a", 0.5))
    faiscas([(-0.7, -0.05, 1.5), (0.75, 0.0, 1.45), (-0.35, 0.05, 1.68), (0.4, 0.05, 1.72), (0.6, 0.05, 1.2)], fa, 0.028)

def d_fornalha():
    ferro = toon("ferro2", "3a3a44"); rebite = toon("rebite", "c8a04a"); fogo = luz("fresta", "ffb03a", 2.4); carvao = toon("carvao", "2a2428"); argam = toon("argam", "d8b89a"); fa = luz("fa", "ffd05a", 2.2)
    parte("corpo")
    aro((0, 0, 0.2), 0.62, 0.045, ferro, esc=(1, 0.94, 1))
    for i in range(7): a = math.pi + (i + 0.5) / 7 * math.pi; bola(Vector((math.cos(a) * 0.66, math.sin(a) * 0.62, 0.2)), (0.04, 0.04, 0.04), rebite)
    for (x, z, w) in [(-0.42, 0.42, 0.14), (0.44, 0.45, 0.13), (-0.48, 0.78, 0.12), (0.47, 0.8, 0.13), (0.0, 0.93, 0.16)]: bola(Vector((x, -0.5 + abs(x) * 0.25, z)), (w, 0.02, 0.012), argam)      # juntas dos tijolos
    for lado in (-1, 1): bola(Vector((lado * 0.6, -0.12, 0.6)), (0.03, 0.09, 0.12), fogo)      # frestas acesas dos lados
    for (x, y, s) in [(-0.3, -0.72, 0.09), (-0.14, -0.78, 0.07), (0.28, -0.74, 0.08)]: pedra((x, y, 0.06), (s, s, s * 0.8), carvao, sem=int(x * 20) + 80); bola(Vector((x, y - s * 0.6, 0.09)), (0.025, 0.02, 0.025), fogo)
    parte("topo")
    aro((0, 0, 0.98), 0.5, 0.04, ferro, esc=(1, 0.96, 1))
    for i in range(6): a = math.pi + (i + 0.5) / 6 * math.pi; bola(Vector((math.cos(a) * 0.54, math.sin(a) * 0.52, 0.98)), (0.035, 0.035, 0.035), rebite)
    parte("chamine"); aro((0.15, 0.1, 1.98), 0.2, 0.04, ferro); aro((0.15, 0.1, 1.6), 0.2, 0.03, rebite)
    parte("fogo"); faiscas([(-0.08, 0.05, 2.3), (0.4, 0.05, 2.4), (0.34, 0.05, 2.15)], fa, 0.03)

def d_orvalha():
    claro = luz("pinta", "e8fcff", 1.3); rosa = toon("babado", "c8a8ff", 0.4); c = (0, 0, 1.0); rc = (0.6, 0.6, 0.55)
    parte("corpo")
    for (dx, dy, dz, s) in [(-0.4, -0.3, 1, 0.055), (0.35, -0.4, 1, 0.045), (0.0, 0.1, 1, 0.07), (-0.7, -0.4, 0.55, 0.04), (0.7, -0.35, 0.6, 0.045), (0.1, -0.7, 0.75, 0.03), (-0.3, 0.6, 0.8, 0.05), (0.4, 0.5, 0.85, 0.04)]:
        pinta_em(c, rc, (dx, dy, dz), s, claro, alto=0.25)
    for k in range(12): a = k / 12 * math.tau; bola(Vector((math.cos(a) * 0.58, math.sin(a) * 0.58, 0.93)), (0.075, 0.075, 0.06), rosa)      # babado da borda do sino
    for k in range(7):
        ang = k / 7 * math.tau; x, y = math.cos(ang) * 0.35, math.sin(ang) * 0.35
        parte("tent%d" % k); bola(Vector((x * 1.05, y, 0.09)), (0.032, 0.032, 0.032), claro)

def d_slime(s=1.0, coroa=False):
    bolha = toon("bolha", "9adcff", 0.3); rosa = luz("bochecha", "ff9ab8", 0.9); br = luz("brilho2", "ffffff", 1.6)
    parte("corpo")
    for (x, z, t) in [(-0.3, 0.32, 0.07), (0.42, 0.75, 0.05), (-0.05, 0.95, 0.045), (0.5, 0.42, 0.04)]: bola(Vector((x * s, (-0.5 + abs(x) * 0.25) * s, z * s)), (t * s, t * 0.5 * s, t * s), bolha); bola(Vector(((x - t * 0.3) * s, (-0.53 + abs(x) * 0.25) * s, (z + t * 0.3) * s)), (t * 0.25 * s,) * 3, br)
    for lado in (-1, 1): bola(Vector(((0.12 + lado * 0.3) * s, (-0.5 if lado < 0 else -0.44) * s, 0.55 * s)), (0.06 * s, 0.02 * s, 0.035 * s), rosa)
def d_bolhinha(): d_slime(1.0)
def d_bolhuda(): d_slime(1.0, True)

def d_cogumago():
    ouro = toon("ouro", "e8b83a"); estrela = luz("estrela", "ffe88a", 1.6); folha = toon("folha", "7ac83a"); barra = toon("barra", "c8a84a")
    parte("ponta"); aro((0.0, 0, 1.36), 0.34, 0.05, ouro); bola(Vector((0, -0.36, 1.36)), (0.07, 0.03, 0.07), estrela)
    parte("chapeu")
    for k in range(9): a = k / 9 * math.tau; bola(Vector((math.cos(a) * 0.8, math.sin(a) * 0.75, 1.0)), (0.05, 0.05, 0.045), toon("pinta2", "fff4e0"))      # bolinhas na aba
    parte("corpo"); aro((0, 0.02, 0.06), 0.4, 0.035, barra)
    for (x, z, t) in [(-0.3, 0.2, 0.04), (0.22, 0.14, 0.035), (-0.12, 0.3, 0.03), (0.34, 0.3, 0.03)]: bola(Vector((x, -0.42 + abs(x) * 0.3 + z * 0.3, z)), (t, 0.015, t), estrela)
    parte("cajado")
    for (z, lado) in [(0.3, 1), (0.75, -1), (0.92, 1)]: bola(Vector((0.47 + lado * 0.07, -0.22, z)), (0.07, 0.025, 0.04), folha, rot=(0, -lado * 0.6, 0))

def d_cogulinhos():
    creme = toon("aba", "fff0c8"); rosa = luz("bochecha", "ff9a8a", 0.9); folha = toon("broto", "7ac83a")
    parte("chapeu"); aro((0, 0, 0.79), 0.5, 0.028, creme, esc=(1, 0.95, 1))
    for k in range(6): a = k / 6 * math.tau + 0.5; bola(Vector((math.cos(a) * 0.45, math.sin(a) * 0.43, 0.93)), (0.05, 0.05, 0.03), toon("pinta2", "fff4e0"))
    tubo([Vector((0, 0, 1.2)), Vector((0.02, 0, 1.3))], 0.02, folha)
    for lado in (-1, 1): bola(Vector((lado * 0.07, 0, 1.32)), (0.08, 0.03, 0.045), folha, rot=(0, -lado * 0.5, 0))
    parte("corpo")
    for lado in (-1, 1): bola(Vector((lado * 0.2, -0.26, 0.46)), (0.045, 0.02, 0.03), rosa)

def d_zunivolt():
    pena2 = toon("pena2", "3a4ac0", pinta=0.4); claro = toon("pena3", "8a9af4"); raio = luz("raio2", "fff27a", 2.6); c = (0, -0.25, 0.7); rc = (0.32, 0.2, 0.4)
    parte("corpo")
    for i in range(3): bola(Vector(((i - 1) * 0.14, 0.4, 0.3)), (0.07, 0.04, 0.16), pena2, rot=(0.5, 0, (i - 1) * 0.3))      # cauda
    faiscas([(-0.95, 0.0, 1.55), (0.95, 0.0, 1.5), (-0.6, 0.0, 0.35), (0.65, 0.0, 0.3)], raio, 0.028)
    parte("cabeca")
    for i in range(3): bola(Vector(((i - 1) * 0.1, -0.1, 1.82)), (0.05, 0.05, 0.1), claro, rot=(0, (i - 1) * 0.4, 0))
    for lado in (-1, 1):
        parte("pe" + ld(lado))
        for d in range(3): bola(Vector((lado * 0.18 + (d - 1) * 0.07, -0.24, 0.1)), (0.035, 0.05, 0.035), toon("unha", "e89a2a"))

def d_zangao():
    pelo = toon("pelo", "fff0b0"); rosa = luz("bochecha", "ff9a6a", 0.9); raio = luz("raio2", "fff27a", 2.4); preto = toon("preto2", "2a2a3a")
    parte("corpo")
    aro((0, 0.42, 0.7), 0.26, 0.05, preto, rot=(math.pi / 2, 0, 0)); aro((0, 0.16, 0.7), 0.4, 0.018, raio, rot=(math.pi / 2, 0, 0))
    parte("cabeca")
    for lado in (-1, 1): bola(Vector((lado * 0.26, -0.66, 0.8)), (0.05, 0.02, 0.03), rosa)
    for lado in (-1, 1):
        parte("asa" + ld(lado)); bola(Vector((lado * 0.3, 0.3, 1.08)), (0.2, 0.04, 0.12), toon("asa2", "e0f4ff", 0.6), rot=(0, lado * -0.3, lado * 0.5))

def d_colmeia():
    cela = toon("cela", "b87a1a"); mel = toon("mel", "ffc83a", 0.4); br = luz("brilho2", "fff6c8", 1.6); tabua = toon("tabua", "5a3c20"); rebite = toon("rebite", "e8a04a")
    for i, (z, r) in enumerate([(0.25, 0.7), (0.65, 0.78), (1.05, 0.7), (1.4, 0.55), (1.68, 0.36)]):
        parte("anel%d" % i)
        for k in range(5):
            a = -math.pi / 2 + (k - 2) * 0.42 + (0.2 if i % 2 else 0); x, y = math.cos(a) * r * 1.07, math.sin(a) * r * 1.07
            if i == 0 and abs(k - 2) < 1 or i == 2 and abs(k - 2) < 2: continue      # porta e olhos ficam livres
            bola(Vector((x, y, z)), (0.07, 0.03, 0.07), cela, rot=(0, 0, a + math.pi / 2))
        if i in (1, 3):
            for (a, h) in [(-2.1, 0.16), (-1.0, 0.22)]: x, y = math.cos(a) * r * 1.0, math.sin(a) * r * 1.0; bola(Vector((x, y, z - r * 0.26 - h * 0.5)), (0.05, 0.05, h), mel); bola(Vector((x - 0.02, y - 0.04, z - r * 0.26 - h * 0.3)), (0.015, 0.012, 0.03), br)
    parte("porta"); aro((0, -0.9, 0.5), 0.25, 0.035, tabua, rot=(math.pi / 2, 0, 0))
    parte("bobina"); aro((0, 0, 1.9), 0.17, 0.04, rebite)
    parte("corpo")
    for (x, y, s) in [(-0.8, -0.5, 0.1), (0.85, -0.4, 0.08)]: bola(Vector((x, y, 0.04)), (s, s * 0.8, 0.03), mel)      # mel escorrido no chão

def d_cascudo():
    pinta = toon("pinta", "5a7a3a", pinta=0.3); unha = toon("unha", "f0e8c8"); musgo = toon("musgo2", "6ac83a"); flor = toon("flor", "ffe25a", 0.3); branca = toon("petala", "fff4f0"); c = Vector((0, -0.75, 0.62)); r = 0.32
    parte("cabeca")
    for (dx, dy, dz, s) in [(-0.4, -0.2, 1, 0.045), (0.35, 0.0, 1, 0.04), (0.0, 0.4, 1, 0.05), (-0.8, 0.2, 0.4, 0.035), (0.8, 0.1, 0.45, 0.035)]: pinta_em(c, (r, r * 1.05, r * 0.9), (dx, dy, dz), s, pinta, alto=0.2)
    parte("casco")
    pedra((0.3, -0.2, 1.12), (0.2, 0.16, 0.05), musgo, sem=91, forca=0.3); pedra((-0.1, 0.45, 1.1), (0.16, 0.14, 0.05), musgo, sem=92, forca=0.3)
    for (x, y) in [(-0.32, 0.28), (-0.24, 0.36), (-0.36, 0.38)]: cristal((x, y, 1.2), 0.14, 0.03, musgo, rot=(x, y * 0.5, 0))
    for k in range(5): a = k / 5 * math.tau; bola(Vector((0.3 + math.cos(a) * 0.045, -0.2 + math.sin(a) * 0.045, 1.19)), (0.035, 0.035, 0.015), branca)
    bola(Vector((0.3, -0.2, 1.2)), (0.03, 0.03, 0.02), flor)
    aro((0, 0.1, 0.62), 0.72, 0.05, toon("borda", "5a4e44"), esc=(1, 0.97, 1))
    for lx in (-1, 1):
        for ly in (-1, 1):
            parte("pata" + ld(lx) + ("f" if ly < 0 else "t"))
            for d in range(3): bola(Vector((lx * 0.6 + (d - 1) * 0.1, 0.05 + ly * 0.4 - 0.17, 0.06)), (0.045, 0.05, 0.045), unha)

def d_rolapedra():
    veio = luz("veio2", "ffb84a", 2.2); musgo = toon("musgo", "7ab03a"); ouro = luz("ouro", "ffd86a", 1.5); claro = toon("seixo", "b8aa98")
    parte("corpo")
    pedra((-0.2, 0.0, 1.2), (0.26, 0.24, 0.06), musgo, sem=95, forca=0.3)
    for (x, y, z, s) in [(0.48, -0.36, 0.86, 0.05), (-0.36, -0.5, 0.82, 0.04), (0.1, -0.6, 0.32, 0.045)]: pedra((x, y, z), (s, s, s), ouro, sem=int(x * 10) + 96)
    for (x, y, z, s) in [(-0.2, -0.56, 0.4, 0.07), (0.5, -0.3, 0.55, 0.06)]: pedra((x, y, z), (s, s * 0.6, s), claro, sem=int(x * 10) + 99)

def d_dentuco():
    pano = toon("pano", "c83a3a"); ouro = toon("ouro", "e8b83a"); metal = toon("metal3", "aab0b8"); c = Vector((0, -0.05, 1.2)); r = 0.44
    parte("elmo")
    tubo([c + Vector((0, 0.0, r * 1.1)), c + Vector((0, 0.2, r * 1.32)), c + Vector((0, 0.5, r * 1.25)), c + Vector((0, 0.62, r * 0.95))], 0.11, pano, [0.6, 1.0, 0.9, 0.3])      # penacho
    for k in range(6): a = math.pi + (k + 0.5) / 6 * math.pi; bola(c + Vector((math.cos(a) * r * 1.07, 0.02 + math.sin(a) * r, r * 0.12)), (0.03, 0.03, 0.03), ouro)
    parte("corpo")
    bola(Vector((0, 0.2, 0.5)), (0.3, 0.04, 0.34), pano, rot=(0.25, 0, 0))      # capa curta nas costas
    bola(Vector((0, -0.25, 0.42)), (0.06, 0.03, 0.06), ouro)
    for i in range(3): bola(Vector((0, -0.26, 0.78 - i * 0.045)), (0.2 - i * 0.03, 0.02, 0.012), toon("friso", "5a6068"))
    parte("escudo")
    aro((-0.55, -0.27, 0.55), 1.0, 0.1, metal, rot=(math.pi / 2, 0, 0), esc=(0.25, 0.3, 0.25)); bola(Vector((-0.55, -0.31, 0.55)), (0.08, 0.04, 0.08), ouro)
    for (dx, dz) in [(0, 0.17), (0, -0.17), (0.14, 0), (-0.14, 0)]: bola(Vector((-0.55 + dx, -0.3, 0.55 + dz)), (0.025, 0.02, 0.025), ouro)
    parte("espada")
    bola(Vector((0.46, -0.26, 0.55)), (0.05, 0.03, 0.05), ouro)

DETALHES = {"nevasco": d_nevasco, "faiscol": d_faiscol, "espinheiro": d_espinheiro, "javabrasa": d_javabrasa, "cinzalada": d_cinzalada, "fornalha": d_fornalha, "orvalha": d_orvalha, "bolhinha": d_bolhinha, "bolhuda": d_bolhuda,
    "cogumago": d_cogumago, "cogulinhos": d_cogulinhos, "zunivolt": d_zunivolt, "zangao": d_zangao, "colmeia": d_colmeia, "cascudo": d_cascudo, "rolapedra": d_rolapedra, "dentuco": d_dentuco}

# ---------------------------------------------------------------- formas próprias (25/12): braços, focinho, franjas… por cima do boneco
def r_coralina():
    pele = toon("pele2", "f59ab8"); clara = toon("clara", "ffd0dc"); barriga = toon("barriga2", "ffe6ea"); coral = toon("coral2", "e8486e", 0.2)
    franja = toon("franja", "ff7e9c", 0.25); escura = toon("escura", "d9608c", pinta=0.3); barb = toon("barb", "ffb6cc", 0.3)
    c = Vector((0, -0.25, 1.0)); r = 0.5
    # barbatana embaixo da cauda e crista em cima
    parte("cauda")
    bola(Vector((0, 0.86, 0.4)), (0.02, 0.24, 0.1), barb, (-0.2, 0, 0))
    for i in range(4): bola(Vector((0, 0.66 + i * 0.13, 0.7 + i * 0.012)), (0.026, 0.07, 0.06), franja)
    # crista baixa da nuca até a cauda
    parte("corpo")
    for i in range(5): bola(Vector((0, 0.12 + i * 0.09, 0.93 - i * 0.045)), (0.03, 0.065, 0.05), franja)
    # barriga em gomos e coxas ligando os pés
    for i in range(3): tubo([Vector((-0.2 + 0.03 * i, -0.4 + 0.02 * i, 0.62 - i * 0.11)), Vector((0, -0.46 + 0.02 * i, 0.6 - i * 0.11)), Vector((0.2 - 0.03 * i, -0.4 + 0.02 * i, 0.62 - i * 0.11))], 0.014, clara)
    for lado in (-1, 1):
        parte("pe" + ld(lado)); bola(Vector((lado * 0.27, -0.02, 0.3)), (0.17, 0.2, 0.19), pele)
        # braço curto com mão de três dedos
        parte("braco" + ld(lado), (lado * 0.36, -0.12, 0.66), "corpo")
        m = Vector((lado * 0.56, -0.36, 0.5))
        tubo([Vector((lado * 0.34, -0.1, 0.68)), Vector((lado * 0.5, -0.24, 0.6)), m], 0.085, pele, [1, 0.85, 0.7])
        bola(m, (0.085, 0.08, 0.075), pele)
        for i in range(3): bola(m + Vector((lado * 0.03 + (i - 1) * 0.055, -0.08, -0.035)), (0.034, 0.045, 0.032), barriga)
        # guelras: franja de lóbulos ao longo de cada haste
        parte("guelra" + ld(lado))
        for k in range(3):
            ang = (k - 1) * 0.5; a = c + Vector((lado * r * 0.95, 0, r * 0.1)); b = c + Vector((lado * r * 1.45, 0.1, r * 0.1 + math.sin(ang) * 0.5))
            for j in range(1, 5):
                p = a.lerp(b, j / 5.0); s = 0.045 - j * 0.004
                bola(p + Vector((0, 0.01, 0.075)), (s * 0.8, s * 0.6, s * 1.9), franja); bola(p + Vector((0, 0.01, -0.07)), (s * 0.9, s * 0.7, s * 1.3), franja)
        # olho com íris azul, brilho pequeno e pálpebra
        parte("olho" + ld(lado)); o = c + Vector((lado * r * 0.48, -r * 0.7, r * 0.12))
        bola(o + Vector((0, 0.012, 0)), (0.118, 0.05, 0.128), luz("iris", "3f7fe0", 1.2)); bola(o + Vector((lado * -0.03, -0.035, -0.04)), (0.02, 0.012, 0.02), luz("br2", "bfe0ff", 2.0))
        # sardas na bochecha e narina
        parte("cabeca")
        for (dx, dz) in [(0.62, -0.02), (0.7, -0.1), (0.56, -0.12)]: bola(c + Vector((lado * r * dx, -r * (0.72 - (dx - 0.56) * 1.1), r * dz)), (0.016, 0.01, 0.016), escura)
        bola(c + Vector((lado * 0.06, -r * 0.95, -r * 0.02)), (0.014, 0.01, 0.012), escura)
    # focinho arredondado e queixo claro
    parte("cabeca")
    bola(c + Vector((0, -r * 0.62, -r * 0.14)), (0.27, 0.16, 0.17), pele)

def r_cascudo():
    pele = toon("pele", "8aa86a"); pele2 = toon("pele2", "6a8a4a"); casco2 = toon("casco2", "6a5e52"); beira = toon("beira", "a8967e"); bico = toon("bico", "d8c890"); unha = toon("unha", "f0e8c8")
    c = Vector((0, -0.75, 0.62)); r = 0.32
    # casco: beirada de placas em volta e espinhaço de pontas
    parte("casco")
    for k in range(12):
        a = k / 12 * math.tau; pedra((math.cos(a) * 0.7, 0.1 + math.sin(a) * 0.68, 0.62), (0.16, 0.16, 0.07), beira, rot=(0, 0, a), sem=120 + k, forca=0.12)
    for k in range(8):      # segunda fileira, menor, mais acima
        a = (k + 0.5) / 8 * math.tau; pedra((math.cos(a) * 0.56, 0.1 + math.sin(a) * 0.54, 0.86), (0.11, 0.11, 0.05), casco2, rot=(0, 0, a), sem=160 + k, forca=0.12)
    # rabo curto e pontudo
    parte("rabo", (0, 0.72, 0.4), "corpo")
    tubo([Vector((0, 0.68, 0.4)), Vector((0, 0.95, 0.34)), Vector((0, 1.12, 0.38))], 0.11, pele, [1, 0.6, 0.15])
    # cabeça: bico, bochechas, sobrancelha de pedra e rugas do pescoço
    parte("cabeca")
    bola(c + Vector((0, -r * 0.92, r * 0.02)), (0.1, 0.07, 0.05), bico)      # ponta de bico, acima da boca
    for lado in (-1, 1):
        bola(c + Vector((lado * r * 0.72, -r * 0.3, -r * 0.25)), (0.1, 0.12, 0.1), pele)
        pedra(c + Vector((lado * 0.13, -r * 0.8, r * 0.56)), (0.09, 0.05, 0.035), casco2, rot=(0, lado * -0.35, 0), sem=140 + lado, forca=0.15)
    for i in range(2): aro(c + Vector((0, r * 0.55 + i * 0.09, 0)), r * 0.92, 0.018, pele2, rot=(math.pi / 2, 0, 0), esc=(1, 1, 0.9))
    # patas: escamas no joelho e unhas maiores
    for lx in (-1, 1):
        for ly in (-1, 1):
            parte("pata" + ld(lx) + ("f" if ly < 0 else "t")); b = Vector((lx * 0.55, 0.05 + ly * 0.4, 0.15))
            for i in range(3): pedra(b + Vector((lx * 0.13, (i - 1) * 0.09, 0.1 - abs(i - 1) * 0.03)), (0.06, 0.06, 0.04), pele2, sem=150 + i, forca=0.15)

def r_nevasco():
    gelo3 = toon("gelo3", "8cc6f4"); fundo = toon("gelo4", "2f6aa8"); cris = toon("cristal2", "b8ecff", 0.4); neve = toon("neve", "f4faff", 0.15); veio = luz("veio", "aef0ff", 1.3)
    # peito: placa clara com veios de luz e cinturão de cristais
    parte("corpo")
    pedra((0, -0.5, 0.82), (0.5, 0.16, 0.3), gelo3, sem=201, forca=0.1)
    for (x0, z0, x1, z1) in [(-0.3, 0.98, -0.08, 0.78), (-0.08, 0.78, 0.05, 0.9), (0.05, 0.9, 0.3, 0.7), (-0.08, 0.78, -0.02, 0.6)]:
        tubo([Vector((x0, -0.68, z0)), Vector((x1, -0.69, z1))], 0.016, veio)
    for k in range(9):
        a = math.pi * (0.08 + k * 0.105); cristal((math.cos(a) * 0.74, 0.1 + math.sin(a) * 0.62, 0.62), 0.2, 0.07, cris, rot=(math.pi, 0, 0))
    for lado in (-1, 1):
        pedra((lado * 0.5, 0.05, 0.42), (0.26, 0.3, 0.2), fundo, sem=203 + lado, forca=0.12)      # quadril facetado
        bola(Vector((lado * 0.4, 0.2, 1.68)), (0.2, 0.18, 0.07), neve)
        # ombreira de placas com cristais e neve
        parte("braco" + ld(lado))
        pedra((lado * 0.98, -0.08, 1.5), (0.34, 0.34, 0.14), gelo3, rot=(0, lado * 0.35, 0), sem=206 + lado, forca=0.12)
        for i in range(3): cristal((lado * (0.86 + i * 0.13), -0.05 + (i - 1) * 0.12, 1.62 - i * 0.04), 0.3 - i * 0.05, 0.08, cris, rot=(0, lado * (0.3 + i * 0.25), 0))
        bola(Vector((lado * 0.95, 0.12, 1.6)), (0.2, 0.16, 0.06), neve)
        # chifres de gelo e sobrancelha
        parte("cabeca")
        cristal((lado * 0.3, -0.42, 1.52), 0.42, 0.1, cris, rot=(-0.25, lado * 0.6, 0)); cristal((lado * 0.42, -0.36, 1.42), 0.24, 0.07, cris, rot=(-0.2, lado * 1.0, 0))
    bola(Vector((0, -0.45, 1.56)), (0.26, 0.24, 0.07), neve)

def r_pedregao():
    p = toon("pedra", "5f7358"); p2 = toon("pedra2", "4a5c4c"); clara = toon("pedra3", "7c8f76"); funda = toon("pedra4", "38463c"); dente = toon("dente", "d8d4c0"); runa = luz("runa2", "ff9a3a", 1.2)
    # queixada de pedra com dentes para cima
    parte("cabeca")
    pedra((0, -0.38, 1.42), (0.4, 0.2, 0.13), p, sem=301, forca=0.1)
    for i in range(4): dente_cone((-0.24 + i * 0.16, -0.52, 1.52), 0.06, 0.13, dente)
    for lado in (-1, 1):
        pedra((lado * 0.5, -0.05, 1.78), (0.12, 0.2, 0.2), funda, sem=303 + lado, forca=0.15)          # orelha de laje
        pedra((lado * 0.2, 0.05, 2.14), (0.16, 0.18, 0.09), clara, sem=305 + lado, forca=0.2)          # lascas no alto da cabeça
    # peito: duas placas e veio de brasa entre elas; costas com fileira de pedras
    parte("corpo")
    for lado in (-1, 1):
        pedra((lado * 0.3, -0.5, 1.16), (0.3, 0.14, 0.24), clara, rot=(0, 0, lado * 0.15), sem=307 + lado, forca=0.12)
        pedra((lado * 0.25, -0.5, 0.86), (0.2, 0.1, 0.12), p2, sem=309 + lado, forca=0.1)
    tubo([Vector((0, -0.6, 1.36)), Vector((0.03, -0.62, 1.15)), Vector((-0.02, -0.61, 0.95))], 0.022, runa)
    for i in range(4): pedra((0, 0.52 - i * 0.03, 1.5 - i * 0.24), (0.2 - i * 0.02, 0.16, 0.14), funda, rot=(0.3, 0, i), sem=311 + i, forca=0.2)
    for lado in (-1, 1):
        # ombro: pilha de pedras e laje por cima
        parte("braco" + ld(lado))
        pedra((lado * 1.0, 0.02, 1.7), (0.3, 0.3, 0.12), clara, rot=(0, lado * 0.3, 0.4), sem=315 + lado, forca=0.15)
        pedra((lado * 1.12, 0.1, 1.82), (0.14, 0.14, 0.1), p, sem=317 + lado, forca=0.2); pedra((lado * 0.86, -0.12, 1.8), (0.1, 0.1, 0.08), funda, sem=319 + lado, forca=0.2)
        # antebraço: braçadeira de lajes; punho: nós dos dedos em bloco
        parte("punho" + ld(lado))
        for k in range(5):
            a = k / 5 * math.tau; pedra((lado * 1.05 + math.cos(a) * 0.27, -0.05 + math.sin(a) * 0.27, 0.72), (0.1, 0.1, 0.13), funda, rot=(0, 0, a), sem=321 + k, forca=0.12)
        # pé: três dedos de pedra e joelheira
        parte("perna" + ld(lado))
        for i in range(3): pedra((lado * 0.38 + (i - 1) * 0.17, -0.3, 0.1), (0.1, 0.13, 0.09), p2, sem=331 + i, forca=0.12)
        pedra((lado * 0.38, -0.28, 0.42), (0.16, 0.08, 0.13), clara, sem=335 + lado, forca=0.12)

def r_fagulhas():
    capa2 = toon("capa2", "8a2220"); ouro = toon("ouro", "f2b23a"); costura = toon("costura", "5a1614"); lenco = toon("lenco", "e8743a")
    # gola de pontas, cachecol com duas pontas soltas atrás e tachas douradas na capa
    parte("corpo")
    aro((0, 0, 0.74), 0.33, 0.07, lenco)
    for lado in (-1, 1): tubo([Vector((lado * 0.1, 0.3, 0.74)), Vector((lado * 0.22, 0.6, 0.6)), Vector((lado * 0.3, 0.78, 0.36))], 0.075, lenco, [1, 0.9, 0.5])
    for k in range(10):
        a = (k + 0.5) / 10 * math.tau; bola(Vector((math.cos(a) * 0.5, math.sin(a) * 0.5 + 0.02, 0.4)), (0.03, 0.03, 0.03), ouro)
    for k in range(10):      # segunda fileira de tachas, perto da barra
        a = k / 10 * math.tau; bola(Vector((math.cos(a) * 0.57, math.sin(a) * 0.57 + 0.02, 0.2)), (0.03, 0.03, 0.03), ouro)
    bola(Vector((0.28, -0.42, 0.3)), (0.09, 0.06, 0.1), toon("bolsa", "7a4a2a")); bola(Vector((0.28, -0.47, 0.34)), (0.03, 0.02, 0.03), ouro)
    # labaredas menores nas laterais e atrás da cabeça
    parte("cabeca")
    for (x, y, z, s, l) in [(-0.46, 0.1, 0.92, 0.2, -0.9), (0.46, 0.1, 0.92, 0.2, 0.9), (-0.2, 0.3, 1.05, 0.26, -0.3), (0.22, 0.3, 1.02, 0.26, 0.4)]: chama(Vector((x, y, z)), s, lado=l)

def r_dentuco():
    metal = toon("metal", "8a9098"); metal2 = toon("metal2", "5a6068"); claro = toon("metal3", "b8c0c8"); osso = toon("osso", "f4ead0"); pano = toon("pano", "7a2030"); pano2 = toon("pano2", "58141f")
    c = Vector((0, -0.05, 1.2)); r = 0.44
    # elmo: rebites na aba, protetor de nariz e guardas de bochecha
    parte("elmo")
    for k in range(12):
        a = k / 12 * math.tau; bola(c + Vector((math.cos(a) * r * 1.08, 0.02 + math.sin(a) * r * 1.08, r * 0.12)), (0.035, 0.035, 0.035), claro)
    bola(c + Vector((0, -r * 1.02, r * 0.3)), (0.04, 0.035, 0.13), metal2)
    for lado in (-1, 1):
        bola(c + Vector((lado * r * 0.98, -0.08, -r * 0.2)), (0.05, 0.17, 0.16), metal)
        cristal(c + Vector((lado * r * 0.95, 0.05, r * 0.75)), 0.26, 0.07, osso, rot=(0, lado * 0.9, 0))      # chifre curto de osso
    # corpo: costelas à mostra, fivela e capa rasgada nas costas
    parte("corpo")
    for i in range(3): tubo([Vector((-0.2, -0.1, 0.6 - i * 0.065)), Vector((0, -0.215, 0.58 - i * 0.065)), Vector((0.2, -0.1, 0.6 - i * 0.065))], 0.02, osso)
    bola(Vector((0, -0.3, 0.42)), (0.07, 0.03, 0.06), claro)
    bola(Vector((0, 0.24, 0.52)), (0.3, 0.035, 0.34), pano)
    for i in range(4): cristal((-0.21 + i * 0.14, 0.25, 0.2), 0.2, 0.07, pano2 if i % 2 else pano, rot=(math.pi, 0, 0))
    for lado in (-1, 1):
        parte("braco" + ld(lado)); cristal((lado * 0.44, 0, 0.9), 0.16, 0.05, claro, rot=(0, lado * 0.7, 0))      # ponta na ombreira
        parte("perna" + ld(lado)); bola(Vector((lado * 0.165, -0.05, 0.24)), (0.065, 0.05, 0.065), metal)

def r_faiscol():
    pele2 = toon("pele2", "2c52b8"); verruga = toon("verruga", "8ab8ff", 0.2); papo = toon("papo", "fff2d8"); maos = toon("maos", "b8e04a"); raio = toon("raiz", "ffe25a", 0.6)
    parte("corpo"); corpo = ((0, 0, 0.62), (0.72, 0.62, 0.58))
    for (dx, dy, dz, s) in [(-0.6, 0.5, 0.5, 0.07), (0.55, 0.6, 0.45, 0.06), (-0.85, 0.0, 0.3, 0.06), (0.88, 0.1, 0.25, 0.065), (-0.3, 0.8, 0.5, 0.05), (0.25, 0.85, 0.4, 0.055), (-0.75, 0.3, -0.2, 0.05), (0.78, 0.35, -0.15, 0.05), (0.0, 0.6, 0.8, 0.05)]:
        pinta_em(corpo[0], corpo[1], (dx, dy, dz), s, verruga, alto=0.55)
    for i in range(5): cristal((0, 0.2 + i * 0.1, 1.17 - i * 0.07), 0.2 - i * 0.02, 0.06, raio, rot=(-0.5 - i * 0.2, 0, 0))      # crista de raios nas costas
    for lado in (-1, 1):
        bola(Vector((lado * 0.6, 0.16, 0.26)), (0.2, 0.25, 0.2), pele2)                    # coxa
        parte("pe" + ld(lado))
        for i in range(3): bola(Vector((lado * 0.45 + (i - 1) * 0.18, -0.52 + abs(i - 1) * 0.05, 0.07)), (0.08, 0.09, 0.06), maos)
        parte("mao" + ld(lado))
        for i in range(3): bola(Vector((lado * 0.62 + (i - 1) * 0.1, -0.33, 0.3)), (0.05, 0.05, 0.07), maos)

def r_espinheiro():
    casca2 = toon("casca2", "6a4226"); casca3 = toon("casca3", "a8703e"); cipo = toon("cipo", "4a9a2a"); folha = toon("folha3", "8fd83e"); fruta = toon("fruta", "e8483a", 0.2); chapeu = toon("chapeu", "e86a3a"); pe = toon("pe_cog", "f4ead0")
    parte("corpo")
    for (x, y, z, s) in [(0.36, -0.2, 0.62, 0.1), (0.4, -0.05, 0.48, 0.075), (-0.38, -0.16, 0.74, 0.085)]:      # cogumelos no tronco
        bola(Vector((x, y, z)), (s * 0.45, s * 0.45, s * 0.6), pe); bola(Vector((x * 1.04, y * 1.04, z + s * 0.6)), (s, s, s * 0.5), chapeu)
    bola(Vector((-0.2, -0.4, 0.55)), (0.09, 0.04, 0.11), toon("oco", "2a160c"))
    parte("copa")
    for i in range(11):
        a = i / 11 * math.tau + 0.3; rr = 0.72 + 0.1 * (i % 2); bola(Vector((math.cos(a) * rr, math.sin(a) * rr * 0.8, 1.72 + 0.22 * math.sin(i * 2.3))), (0.07, 0.07, 0.07), fruta)
    for (x, y) in [(0.2, -0.3), (-0.25, -0.2), (0.05, 0.3)]: bola(Vector((x, y, 2.3)), (0.07, 0.07, 0.07), fruta)

def r_javabrasa():
    escuro = toon("escuro", "3a3442"); risca = toon("risca", "8a1a26", pinta=0.3); brasa = luz("brasa2", "ffb03a", 1.6); c = Vector((0, -0.05, 1.32)); r = 0.42
    parte("cabeca")
    for lado in (-1, 1):
        bola(c + Vector((lado * 0.17, -r * 0.84, r * 0.52)), (0.12, 0.04, 0.035), escuro, rot=(0, lado * -0.45, 0))      # sobrancelha
        for (dx, dy, dz, s) in [(0.5, 0.0, 0.85, 0.07), (0.75, 0.2, 0.55, 0.06), (0.25, 0.4, 0.9, 0.06)]: pinta_em(c, (r * 1.05, r * 0.92, r * 0.85), (lado * dx, dy, dz), s, risca, alto=0.2)
    cristal(c + Vector((0, -0.1, r * 0.8)), 0.16, 0.05, escuro, rot=(-0.3, 0, 0)); cristal(c + Vector((0, 0.1, r * 0.82)), 0.13, 0.045, escuro, rot=(0.3, 0, 0))      # crista
    parte("corpo")
    aro((0, 0, 1.03), 0.25, 0.045, escuro)
    for k in range(7):
        a = k / 7 * math.tau + 0.45; cristal((math.cos(a) * 0.28, math.sin(a) * 0.26, 1.02), 0.14, 0.04, escuro, rot=(math.sin(a) * 1.5, -math.cos(a) * 1.5, 0))
    for i in range(4): cristal((0, 0.2 + 0.07 * (1 - abs(i - 1.5) / 1.5), 0.98 - i * 0.15), 0.17, 0.05, escuro, rot=(-1.15, 0, 0))      # espinhos nas costas
    for lado in (-1, 1):
        bola(Vector((lado * 0.29, -0.08, 0.8)), (0.025, 0.03, 0.08), brasa, rot=(0, lado * 0.3, 0)); bola(Vector((lado * 0.26, -0.1, 0.62)), (0.02, 0.025, 0.05), brasa)
        parte("braco" + ld(lado)); aro((lado * 0.47, -0.24, 0.62), 0.075, 0.03, escuro, rot=(0.9, lado * 0.4, 0))
def r_cinzalada():
    carvao2 = toon("carvao2", "2a1e22"); brasa = toon("brasa", "ff6a2a", 0.8); veio = luz("veio_b", "ff9a3a", 1.4); osso = toon("garra", "d8d0c0")
    parte("corpo")
    for k in range(10):      # gola de tufos de carvão
        a = k / 10 * math.tau; cristal((math.cos(a) * 0.4, math.sin(a) * 0.36, 0.62), 0.22, 0.09, carvao2, rot=(math.pi - math.sin(a) * 0.9, math.cos(a) * 0.9, 0))
    for (pts) in [[(0.0, 0.42, 1.1), (0.08, 0.46, 0.95), (-0.04, 0.44, 0.8)]]:
        tubo([Vector(q) for q in pts], 0.016, veio)      # rachas em brasa
    for i in range(3): cristal((0, 0.36 - i * 0.02, 1.25 - i * 0.16), 0.16, 0.05, carvao2, rot=(-1.0, 0, 0))
    tubo([Vector((0, 0.4, 0.62)), Vector((0, 0.6, 0.5)), Vector((0, 0.72, 0.56))], 0.05, carvao2, [1, 0.7, 0.3]); bola(Vector((0, 0.74, 0.58)), (0.05, 0.05, 0.06), brasa)
    for lado in (-1, 1):
        bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.08, radius2=0, depth=0.3, location=(lado * 0.28, -0.06, 1.38)); o = bpy.context.object; o.rotation_euler = (0, lado * 0.3, 0); o.data.materials.append(brasa)      # miolo da orelha
        parte("asa" + ld(lado)); cristal((lado * 0.42, 0.02, 1.34), 0.16, 0.04, osso, rot=(0, lado * 0.5, 0))      # garra no alto da asa
        parte("pe" + ld(lado))
        for i in range(3): dente_cone(Vector((lado * 0.15 + (i - 1) * 0.05, -0.1, 0.33)), 0.025, 0.07, osso)

def r_fornalha():
    ferro = toon("ferro", "3a3a44"); ferro2 = toon("ferro2", "5a5a68"); massa = toon("massa", "5a2a20"); claro = toon("tijolo3", "c06a4a"); carvao = toon("carvao", "2a2226"); brasa = luz("brasa_f", "ff8a2a", 1.6)
    parte("corpo")
    for i in range(14):      # tijolos salientes, alternados
        a = i / 14 * math.tau + (0.22 if i % 2 else 0); z = 0.42 if i % 2 else 0.68
        if abs(math.sin(a) + 1) > 0.25: pedra((math.cos(a) * 0.6, math.sin(a) * 0.56, z), (0.11, 0.06, 0.07), claro, rot=(0, 0, a + math.pi / 2), sem=400 + i, forca=0.05)
    aro((0, -0.56, 0.6), 0.36, 0.035, ferro, rot=(math.pi / 2, 0, 0), esc=(1, 1, 0.76))      # moldura da boca
    for (x, y, s) in [(-0.5, -0.5, 0.11), (-0.32, -0.66, 0.09), (0.48, -0.55, 0.1), (0.62, -0.38, 0.08)]:      # carvão caído na frente
        pedra((x, y, s * 0.6), (s, s, s * 0.7), carvao, sem=420 + int(x * 10), forca=0.25); bola(Vector((x, y - s * 0.5, s * 0.9)), (s * 0.3, s * 0.2, s * 0.2), brasa)
    parte("topo")
    parte("chamine"); aro((0.15, 0.1, 1.98), 0.2, 0.04, ferro2); aro((0.15, 0.1, 1.62), 0.2, 0.025, ferro2)

def r_orvalha():
    claro = toon("sino2", "c8f2ff", 0.5); rosa = toon("rosa_o", "ffb8d8", 0.5); bracos = toon("bracos", "e0f8ff", 0.5); conta = luz("conta", "e8fcff", 1.5)
    parte("corpo"); sino = ((0, 0, 1.0), (0.6, 0.6, 0.55))
    for k in range(14): a = k / 14 * math.tau; bola(Vector((math.cos(a) * 0.59, math.sin(a) * 0.59, 0.93)), (0.07, 0.07, 0.06), claro)      # babado da beira
    for (dx, dy, dz, s) in [(-0.5, -0.3, 0.7, 0.07), (0.45, -0.2, 0.75, 0.06), (0.0, 0.0, 1, 0.09), (-0.2, 0.5, 0.7, 0.07), (0.5, 0.45, 0.6, 0.06), (-0.7, 0.3, 0.4, 0.05), (0.75, -0.5, 0.3, 0.045), (0.2, -0.6, 0.72, 0.05)]:
        pinta_em(sino[0], sino[1], (dx, dy, dz), s, rosa, alto=0.2)
    for k in range(4):      # braços grossos e franzidos no meio
        a = k / 4 * math.tau + 0.4; x, y = math.cos(a) * 0.14, math.sin(a) * 0.14
        tubo([Vector((x, y, 0.9)), Vector((x * 1.6, y * 1.6, 0.7)), Vector((x * 0.7, y * 0.7, 0.5)), Vector((x * 1.4, y * 1.4, 0.32))], 0.075, bracos, [1, 0.9, 0.7, 0.4])
    for k in range(7):
        a = k / 7 * math.tau; x, y = math.cos(a) * 0.35, math.sin(a) * 0.35
        parte("tent%d" % k); bola(Vector((x * 1.05, y, 0.1)), (0.05, 0.05, 0.05), conta)

def r_slime(s, grande):
    bolha = toon("bolha", "bfe8ff", 0.35); gosma = toon("gosma2", "2f8ee0", 0.15); luzinha = luz("luzinha", "f0fbff", 1.6)
    parte("corpo"); corpo = ((0, 0, 0.42 * s), (0.62 * s, 0.56 * s, 0.5 * s))
    for (dx, dy, dz, r) in [(0.55, -0.5, 0.45, 0.07), (0.7, -0.2, 0.1, 0.05), (-0.6, -0.55, 0.0, 0.055), (0.3, -0.75, 0.55, 0.04), (-0.2, -0.6, 0.75, 0.05), (0.6, 0.5, 0.5, 0.06), (-0.6, 0.5, 0.4, 0.07), (0.0, 0.8, 0.5, 0.05), (0.4, -0.35, 0.85, 0.035)]:
        pinta_em(corpo[0], corpo[1], (dx, dy, dz), r * s * (1.3 if grande else 1.0), bolha, alto=0.5)
    bola(Vector((0, 0, 0.02)), (0.7 * s, 0.63 * s, 0.03), gosma)      # poça em volta
    for (x, y, z, r) in [(-0.8, -0.3, 0.22, 0.05), (0.75, 0.35, 0.3, 0.04), (-0.55, 0.6, 0.16, 0.045), (0.7, -0.55, 0.12, 0.035)]:
        bola(Vector((x * s, y * s, z * s)), (r * s, r * s, r * s * 1.3), gosma); bola(Vector(((x - 0.02) * s, (y - 0.03) * s, (z + 0.02) * s)), (r * s * 0.3, r * s * 0.2, r * s * 0.3), luzinha)

def r_bolhinha(): r_slime(1.0, False)
def r_bolhuda(): r_slime(1.0, True)

def r_cogumago():
    ouro = toon("ouro", "f2b23a"); musgo = toon("musgo", "c8c8c0"); faixa = toon("faixa", "5a2a4a"); lamela = toon("lamela", "e0b890"); mini = toon("mini", "f08a5a"); pe = toon("pe_c", "f4ead0"); remendo = toon("remendo_c", "b83a3a")
    parte("chapeu")
    for k in range(16):      # lamelas embaixo do chapéu
        a = k / 16 * math.tau; tubo([Vector((math.cos(a) * 0.3, math.sin(a) * 0.28, 0.94)), Vector((math.cos(a) * 0.8, math.sin(a) * 0.76, 0.95))], 0.016, lamela)
    aro((0, 0, 1.33), 0.33, 0.05, faixa); bola(Vector((0, -0.36, 1.33)), (0.07, 0.03, 0.07), ouro)
    pinta_em((0, 0, 1.0), (0.85, 0.8, 0.55), (-0.6, -0.5, 0.55), 0.1, remendo, alto=0.15)
    for (x, y, s) in [(0.62, -0.3, 0.09), (-0.5, 0.45, 0.07), (0.7, 0.2, 0.06)]:      # cogumelinhos na aba
        z = 1.0 + 0.5 * math.sqrt(max(0.0, 1 - (x / 0.85) ** 2 - (y / 0.8) ** 2)); bola(Vector((x, y, z + s * 0.5)), (s * 0.4, s * 0.4, s * 0.6), pe); bola(Vector((x, y, z + s * 1.1)), (s, s, s * 0.5), mini)
    parte("corpo")
    aro((0, 0.02, 0.03), 0.4, 0.035, ouro); aro((0, 0.01, 0.42), 0.37, 0.03, faixa)
    bola(Vector((0.3, -0.24, 0.36)), (0.08, 0.06, 0.09), toon("bolsa_c", "7a4a2a"))
    parte("barba")
    for (x, z, s) in [(-0.12, 0.36, 0.1), (0.12, 0.36, 0.1), (0.0, 0.28, 0.09)]: bola(Vector((x, -0.4, z)), (s, s * 0.7, s * 1.4), musgo)
    for lado in (-1, 1): bola(Vector((lado * 0.11, -0.43, 0.6)), (0.1, 0.045, 0.04), musgo, rot=(0, lado * 0.35, 0))
def r_cogulinhos():
    lamela = toon("lamela2", "d8a868"); pinta = toon("pinta", "fff4e0"); folha = toon("folha_c", "7ac83a"); raiz = toon("raiz", "a8784a"); rosa = luz("bo_c", "ff9a8a", 0.8)
    parte("chapeu")
    for k in range(14): a = k / 14 * math.tau; tubo([Vector((math.cos(a) * 0.2, math.sin(a) * 0.19, 0.73)), Vector((math.cos(a) * 0.52, math.sin(a) * 0.49, 0.75))], 0.014, lamela)
    for (dx, dy, dz, s) in [(-0.7, -0.5, 0.35, 0.055), (0.75, -0.4, 0.3, 0.05), (0.0, -0.85, 0.4, 0.045), (-0.8, 0.3, 0.3, 0.05), (0.7, 0.5, 0.35, 0.055), (0.0, 0.0, 1, 0.07)]: pinta_em((0, 0, 0.82), (0.55, 0.52, 0.45), (dx, dy, dz), s, pinta, alto=0.25)
    tubo([Vector((0.05, 0.05, 1.24)), Vector((0.07, 0.06, 1.36))], 0.018, folha)
    for lado in (-1, 1): bola(Vector((0.07 + lado * 0.09, 0.06, 1.39)), (0.1, 0.05, 0.025), folha, rot=(0, lado * -0.5, 0))
    parte("corpo")
    aro((0, 0, 0.7), 0.26, 0.035, folha)
    for lado in (-1, 1): bola(Vector((lado * 0.2, -0.24, 0.42)), (0.05, 0.02, 0.035), rosa)
    for k in range(5): a = -2.4 + k * 0.42; tubo([Vector((math.cos(a) * 0.22, math.sin(a) * 0.22, 0.16)), Vector((math.cos(a) * 0.36, math.sin(a) * 0.36, 0.05))], 0.035, raiz, [1, 0.4])

def r_zunivolt():
    pena2 = toon("pena2", "3f4cc0"); creme2 = toon("creme2", "f0d898"); raio = luz("raio_z", "fff27a", 2.0); c = Vector((0, -0.05, 1.38)); r = 0.46
    parte("corpo")
    for i, z in enumerate((0.95, 0.8, 0.65, 0.5)):      # penas do peito em escamas
        n = 4 - (i % 2)
        for j in range(n): pinta_em((0, -0.25, 0.7), (0.32, 0.2, 0.4), ((j - (n - 1) / 2) * 0.42, -1.0, (z - 0.7) / 0.4 * 1.1), 0.06, creme2, alto=0.3)
    for x in (-0.16, 0, 0.16): bola(Vector((x, 0.42, 0.34)), (0.09, 0.22, 0.04), pena2, rot=(-0.7, 0, x * 2))      # cauda
    for (dx, dy, dz, s) in [(-0.8, 0.3, 0.3, 0.07), (0.8, 0.3, 0.3, 0.07), (-0.5, 0.8, 0.2, 0.07), (0.5, 0.8, 0.2, 0.07), (0, 0.9, 0.4, 0.08), (-0.7, 0.5, -0.3, 0.06), (0.7, 0.5, -0.3, 0.06)]: pinta_em((0, 0, 0.75), (0.5, 0.45, 0.6), (dx, dy, dz), s, pena2, alto=0.25)
    parte("cabeca")
    for x in (-0.1, 0, 0.1): cristal(c + Vector((x, -0.05, r * 0.82)), 0.16 - abs(x) * 0.4, 0.05, pena2, rot=(-0.25, x * 3, 0))
    for lado in (-1, 1): aro(c + Vector((lado * r * 0.42, -r * 0.86, 0)), r * 0.42, 0.016, pena2, rot=(math.pi / 2, 0, 0), esc=(1, 1, 1.05))
    tubo([c + Vector((-0.05, -r * 0.2, r * 0.9)), c + Vector((0.04, -r * 0.5, r * 0.82)), c + Vector((-0.03, -r * 0.62, r * 0.7))], 0.014, raio)

def r_zangao():
    preto = toon("preto", "2a2a3a"); pelo = toon("pelo", "ffe88a"); rosa = luz("bo_z", "ff9a6a", 0.8); c = Vector((0, -0.38, 0.9)); r = 0.38
    parte("corpo")
    for k in range(12): a = k / 12 * math.tau; bola(Vector((math.cos(a) * 0.3, -0.16, 0.78 + math.sin(a) * 0.28)), (0.08, 0.07, 0.08), pelo)      # gola felpuda
    for lado in (-1, 1):
        for i in range(3): tubo([Vector((lado * 0.24, -0.02 + i * 0.16, 0.42)), Vector((lado * 0.33, -0.06 + i * 0.16, 0.3)), Vector((lado * 0.29, -0.12 + i * 0.16, 0.21))], 0.022, preto)
        parte("cabeca"); bola(c + Vector((lado * r * 0.62, -r * 0.62, -r * 0.22)), (0.05, 0.02, 0.035), rosa)
        parte("corpo")
    for (dx, dy, dz, s) in [(-0.5, 0.6, 0.6, 0.05), (0.5, 0.7, 0.5, 0.05), (0, 0.9, 0.5, 0.045)]: pinta_em((0, 0.1, 0.7), (0.4, 0.48, 0.4), (dx, dy, dz), s, pelo, alto=0.5)

def r_colmeia():
    favo3 = toon("favo3", "b87a1e"); mel = toon("mel", "ffb020", 0.35); madeira = toon("mad", "6a4a2a"); telha = toon("telha", "8a5a2a")
    for i, (z, r) in enumerate([(0.25, 0.7), (0.65, 0.78), (1.05, 0.7), (1.4, 0.55)]):
        parte("anel%d" % i); R = r * 1.07; n = 9 if i < 3 else 7
        for k in range(n):
            a = k / n * math.tau + i * 0.35
            if i < 2 and abs(a % math.tau - 1.5 * math.pi) < 0.6: continue      # deixa a porta livre
            bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.085, depth=0.05, location=(math.cos(a) * R, math.sin(a) * R, z)); o = bpy.context.object; o.rotation_euler = (math.pi / 2, 0, a + math.pi / 2); o.data.materials.append(favo3)
            if (k + i) % 3 == 0:      # mel escorrendo
                x, y = math.cos(a) * R * 1.01, math.sin(a) * R * 1.01; tubo([Vector((x, y, z - 0.03)), Vector((x, y, z - 0.2))], 0.03, mel, [1, 0.6]); bola(Vector((x, y, z - 0.22)), (0.04, 0.04, 0.05), mel)
    parte("porta")
    aro((0, -0.9, 0.5), 0.25, 0.035, telha, rot=(math.pi / 2, 0, 0)); bola(Vector((0, -0.94, 0.8)), (0.3, 0.1, 0.045), telha); bola(Vector((0.1, -0.97, 0.5)), (0.025, 0.02, 0.025), mel)

def r_rolapedra():
    rocha3 = toon("rocha3", "b4a492"); rocha2 = toon("rocha2", "7a6a5a"); brasa = toon("brasa_r", "ff9a2a", 0.9); veio = luz("veio_r", "ffb84a", 1.8)
    parte("corpo")
    for (x, y, z, h, rx, ry) in [(0.1, 0.25, 1.12, 0.3, -0.4, 0.2), (-0.2, 0.35, 1.02, 0.24, -0.7, -0.4), (0.32, 0.4, 0.95, 0.22, -0.8, 0.6), (-0.05, 0.5, 0.9, 0.2, -1.1, 0), (-0.38, 0.1, 1.0, 0.2, -0.2, -0.8)]:
        cristal((x, y, z), h, 0.07, brasa, rot=(rx, ry, 0))      # cristais de brasa saindo do alto
    for k in range(7):
        a = k / 7 * math.tau + 0.4; pedra((math.cos(a) * 0.36, math.sin(a) * 0.34, 1.08 - 0.1 * (k % 2)), (0.13, 0.12, 0.08), rocha3, rot=(0, 0, a), sem=500 + k, forca=0.2)
    for (x, y, s) in [(-0.45, -0.4, 0.08), (0.5, -0.3, 0.07), (-0.2, -0.55, 0.05), (0.3, -0.52, 0.06)]: pedra((x, y, s * 0.7), (s, s, s * 0.8), rocha2, sem=510 + int(x * 10), forca=0.25)
RICAS = {"coralina": r_coralina, "cascudo": r_cascudo, "nevasco": r_nevasco, "pedregao": r_pedregao, "fagulhas": r_fagulhas, "dentuco": r_dentuco, "faiscol": r_faiscol, "espinheiro": r_espinheiro, "javabrasa": r_javabrasa, "cinzalada": r_cinzalada, "fornalha": r_fornalha, "orvalha": r_orvalha, "bolhinha": r_bolhinha, "bolhuda": r_bolhuda, "cogumago": r_cogumago, "cogulinhos": r_cogulinhos, "zunivolt": r_zunivolt, "zangao": r_zangao, "colmeia": r_colmeia, "rolapedra": r_rolapedra}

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
