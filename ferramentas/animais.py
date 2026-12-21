# Modela e renderiza os animais do Wee Beasts no Blender, a partir de formas simples:
# corpo e cabeça redondos, olhos grandes de anime, sombreado de desenho (toon) e um detalhe do elemento.
# Tudo original. blender -b --factory-startup -P ferramentas/animais.py -- <saida_pasta> [chave1,chave2]
import bpy, sys, os, math
from mathutils import Vector, Euler

a = sys.argv[sys.argv.index("--") + 1:]
OUT = a[0]
SO = a[1].split(",") if len(a) > 1 and a[1] else None

def lin(h): return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)

def toon(nome, hx, emis=0.0, brilho=True):
    """sombreado de desenho: luz em 3 faixas + borda clara"""
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse"); dif.inputs["Color"].default_value = (1, 1, 1, 1)
    s2r = nt.nodes.new("ShaderNodeShaderToRGB")
    rp = nt.nodes.new("ShaderNodeValToRGB"); rp.color_ramp.interpolation = 'CONSTANT'
    e = rp.color_ramp.elements
    base = Vector(lin(hx)[:3])
    e[0].position = 0.0; e[0].color = tuple(base * 0.55) + (1,)
    e[1].position = 0.18; e[1].color = tuple(base * 0.82) + (1,)
    m3 = e.new(0.45); m3.color = tuple(base) + (1,)
    if brilho:
        m4 = e.new(0.9); m4.color = tuple(min(1, c * 1.25 + 0.05) for c in base) + (1,)
    nt.links.new(dif.outputs[0], s2r.inputs[0]); nt.links.new(s2r.outputs["Color"], rp.inputs["Fac"])
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(rp.outputs["Color"], em.inputs["Color"]); em.inputs["Strength"].default_value = 1.0 + emis
    nt.links.new(em.outputs[0], out.inputs[0])
    return m

def chapado(nome, hx, forca=1.0):
    m = bpy.data.materials.new(nome); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(hx); em.inputs["Strength"].default_value = forca
    nt.links.new(em.outputs[0], out.inputs[0]); return m

def liso(o, nivel=2):
    for p in o.data.polygons: p.use_smooth = True
    md = o.modifiers.new("liso", "SUBSURF"); md.levels = nivel; md.render_levels = nivel

def bola(nome, pos, esc, mat, rot=(0, 0, 0), nivel=2):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, location=pos)
    o = bpy.context.object; o.name = nome; o.scale = esc; o.rotation_euler = Euler(rot)
    o.data.materials.append(mat); liso(o, 1); return o

def cone(nome, pos, r1, r2, alt, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=r1, radius2=r2, depth=alt, location=pos)
    o = bpy.context.object; o.name = nome; o.rotation_euler = Euler(rot); o.data.materials.append(mat); liso(o, 1); return o

def tubo(nome, pts, raio, mat, raios=None):
    cu = bpy.data.curves.new(nome, 'CURVE'); cu.dimensions = '3D'
    sp = cu.splines.new('BEZIER'); sp.bezier_points.add(len(pts) - 1)
    for i, (p, c) in enumerate(zip(sp.bezier_points, pts)):
        p.co = c; p.handle_left_type = p.handle_right_type = 'AUTO'
        p.radius = raios[i] if raios else 1.0
    cu.bevel_depth = raio; cu.bevel_resolution = 6; cu.use_fill_caps = True
    o = bpy.data.objects.new(nome, cu); bpy.context.scene.collection.objects.link(o); o.data.materials.append(mat); return o

def olhos(cab, r, cor_iris, sep=0.42, alt=0.08, tam=0.36, fechado=False):
    """olhos grandes de anime coladas na frente da cabeça (cab = centro, r = raio)"""
    branco = chapado("branco", "ffffff"); preto = chapado("preto", "17131c"); iris = chapado("iris", cor_iris)
    for lado in (-1, 1):
        x = cab.x + lado * r * sep
        p = Vector((x, cab.y - r * 0.86, cab.z + r * alt))
        if fechado:
            tubo("palpebra", [p + Vector((-r * tam * 0.6, -0.01, 0)), p + Vector((0, -0.02, -r * tam * 0.25)), p + Vector((r * tam * 0.6, -0.01, 0))], r * 0.04, preto)
            continue
        bola("olho", p, (r * tam * 0.62, r * 0.12, r * tam), preto, nivel=1)
        bola("iris", p + Vector((0, -r * 0.07, -r * tam * 0.25)), (r * tam * 0.45, r * 0.06, r * tam * 0.55), iris)
        bola("pupila", p + Vector((0, -r * 0.1, -r * tam * 0.1)), (r * tam * 0.28, r * 0.05, r * tam * 0.4), preto)
        bola("brilho", p + Vector((lado * -r * tam * 0.15, -r * 0.13, r * tam * 0.38)), (r * tam * 0.2, r * 0.04, r * tam * 0.22), branco)
        bola("brilho2", p + Vector((lado * r * tam * 0.2, -r * 0.13, -r * tam * 0.45)), (r * tam * 0.09, r * 0.03, r * tam * 0.09), branco)

def boca(c, r, aberta=False):
    preto = chapado("boca", "3a1a22")
    if aberta:
        bola("boca", c + Vector((0, -r * 0.93, -r * 0.3)), (r * 0.13, r * 0.05, r * 0.1), preto)
    else:
        tubo("boca", [c + Vector((-r * 0.12, -r * 0.95, -r * 0.26)), c + Vector((-r * 0.05, -r * 0.97, -r * 0.32)), c + Vector((0, -r * 0.97, -r * 0.27)),
                      c + Vector((r * 0.05, -r * 0.97, -r * 0.32)), c + Vector((r * 0.12, -r * 0.95, -r * 0.26))], r * 0.025, preto)

def bochechas(c, r, cor="ff8a9a"):
    m = chapado("bochecha", cor, 0.9)
    for lado in (-1, 1):
        bola("bochecha", c + Vector((lado * r * 0.68, -r * 0.7, -r * 0.2)), (r * 0.14, r * 0.04, r * 0.09), m, rot=(0, 0, lado * 0.6))

def chama(base, tam, cores=("ff4a1a", "ff8a1a", "ffe04a")):
    for i, (cor, s) in enumerate(zip(cores, (1.0, 0.72, 0.45))):
        m = toon("chama%d" % i, cor, emis=0.25, brilho=False)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, location=base + Vector((0, -0.02 * i, tam * 0.15 * i)))
        o = bpy.context.object; o.data.materials.append(m)
        o.location = base + Vector((0, -0.08 * i, tam * 0.12 * i))
        for v in o.data.vertices:
            z = v.co.z
            if z > 0: v.co.x *= (1 - z) ** 1.2; v.co.y *= (1 - z) ** 1.2; v.co.z = z * 2.2
        o.scale = (tam * 0.55 * s, tam * 0.55 * s, tam * 0.6 * s); liso(o, 1)

# ---------------------------------------------------------------- animais
def fagulhas():
    """raposinha de fogo: grandes orelhas, peito creme e cauda que termina em chama"""
    pelo = toon("pelo", "ff7a3a"); creme = toon("creme", "fff0d8"); escuro = toon("escuro", "4a2a2a")
    bola("corpo", (0, 0.05, 0.55), (0.42, 0.38, 0.45), pelo)
    bola("peito", (0, -0.2, 0.55), (0.27, 0.2, 0.3), creme)
    c = Vector((0, -0.05, 1.22)); r = 0.55
    bola("cabeca", c, (r, r * 0.92, r * 0.9), pelo)
    bola("focinho", c + Vector((0, -r * 0.62, -r * 0.3)), (r * 0.45, r * 0.38, r * 0.3), creme)
    bola("nariz", c + Vector((0, -r * 0.98, -r * 0.18)), (0.05, 0.035, 0.04), escuro)
    for lado in (-1, 1):
        cone("orelha", c + Vector((lado * r * 0.55, 0.02, r * 0.82)), 0.2, 0.0, 0.58, pelo, rot=(0.15, lado * 0.42, 0))
        cone("orelha_d", c + Vector((lado * r * 0.55, -0.06, r * 0.78)), 0.12, 0.0, 0.4, creme, rot=(0.15, lado * 0.42, 0))
        bola("pata", (lado * 0.2, -0.12, 0.1), (0.13, 0.16, 0.1), escuro)
        bola("braco", (lado * 0.33, -0.2, 0.48), (0.1, 0.1, 0.16), pelo, rot=(0.3, 0, lado * 0.3))
    olhos(c, r, "6a3a1a"); boca(c, r); bochechas(c, r)
    tubo("cauda", [Vector((0, 0.35, 0.4)), Vector((0.25, 0.65, 0.65)), Vector((0.35, 0.7, 1.05))], 0.16, pelo, [1.0, 1.25, 0.9])
    chama(Vector((0.36, 0.72, 1.1)), 0.55)

def coralina():
    """lontrinha d'água: corpo comprido, barbatana na cabeça e cauda de remo"""
    pelo = toon("pelo", "3aa8ff"); creme = toon("creme", "dff4ff"); escuro = toon("escuro", "1a3a5a")
    bola("corpo", (0, 0.05, 0.6), (0.4, 0.36, 0.55), pelo)
    bola("barriga", (0, -0.2, 0.55), (0.28, 0.18, 0.4), creme)
    c = Vector((0, -0.05, 1.3)); r = 0.5
    bola("cabeca", c, (r, r * 0.95, r * 0.88), pelo)
    bola("focinho", c + Vector((0, -r * 0.7, -r * 0.3)), (r * 0.48, r * 0.3, r * 0.3), creme)
    bola("nariz", c + Vector((0, -r * 0.98, -r * 0.15)), (0.06, 0.04, 0.045), escuro)
    for lado in (-1, 1):
        bola("orelha", c + Vector((lado * r * 0.78, 0.05, r * 0.55)), (0.12, 0.06, 0.12), pelo)
        bola("pata", (lado * 0.2, -0.12, 0.1), (0.13, 0.17, 0.1), escuro)
        bola("braco", (lado * 0.32, -0.22, 0.62), (0.1, 0.1, 0.16), pelo, rot=(0.5, 0, lado * 0.4))
        for k in range(3):
            bola("bigode", c + Vector((lado * r * 0.55, -r * 0.92, -r * (0.2 + k * 0.08))), (0.12, 0.01, 0.008), escuro, rot=(0, lado * (k - 1) * 0.2, 0))
    olhos(c, r, "1a5aa0", tam=0.38); boca(c, r, aberta=True); bochechas(c, r, "ff9ab0")
    agua = toon("agua", "7ae0ff", emis=0.5)
    cone("barbatana", c + Vector((0, 0.1, r * 0.95)), 0.22, 0.02, 0.4, agua, rot=(-0.5, 0, 0))
    tubo("cauda", [Vector((0, 0.4, 0.3)), Vector((0, 0.8, 0.25)), Vector((0, 1.05, 0.35))], 0.13, pelo, [1.0, 0.9, 0.5])
    bola("remo", (0, 1.15, 0.38), (0.28, 0.08, 0.18), agua)
    for i in range(4):
        bola("gota", (0.5 - i * 0.12, -0.1, 1.7 + i * 0.12), (0.05, 0.05, 0.07), agua)

def brotinho():
    """coelhinho de planta: orelhas que são folhas e um broto com flor na cabeça"""
    pelo = toon("pelo", "a8e070"); creme = toon("creme", "f4ffe0"); folha = toon("folha", "3fa84a"); escuro = toon("escuro", "2a4a2a")
    bola("corpo", (0, 0.05, 0.52), (0.42, 0.4, 0.45), pelo)
    bola("barriga", (0, -0.22, 0.5), (0.28, 0.18, 0.3), creme)
    c = Vector((0, -0.05, 1.18)); r = 0.56
    bola("cabeca", c, (r, r * 0.92, r * 0.88), pelo)
    bola("focinho", c + Vector((0, -r * 0.7, -r * 0.32)), (r * 0.35, r * 0.25, r * 0.22), creme)
    bola("nariz", c + Vector((0, -r * 0.93, -r * 0.22)), (0.045, 0.03, 0.035), toon("rosa", "ff7a9a"))
    for lado in (-1, 1):
        o = bola("orelha", c + Vector((lado * r * 0.42, 0.05, r * 1.25)), (0.14, 0.06, 0.48), folha, rot=(0.15, lado * 0.35, 0))
        bola("nervura", c + Vector((lado * r * 0.43, -0.01, r * 1.25)), (0.02, 0.02, 0.4), creme, rot=(0.15, lado * 0.35, 0))
        bola("pata", (lado * 0.2, -0.14, 0.1), (0.14, 0.17, 0.1), creme)
        bola("braco", (lado * 0.34, -0.22, 0.5), (0.1, 0.1, 0.15), pelo, rot=(0.3, 0, lado * 0.3))
    olhos(c, r, "2a7a2a"); boca(c, r); bochechas(c, r)
    tubo("caule", [c + Vector((0, 0.0, r * 0.85)), c + Vector((0.05, 0, r * 1.1)), c + Vector((0.15, 0, r * 1.25))], 0.025, folha)
    flor = toon("flor", "ff7ac0")
    for k in range(5):
        ang = k / 5 * math.tau
        bola("petala", c + Vector((0.15 + math.cos(ang) * 0.09, -0.02, r * 1.3 + math.sin(ang) * 0.09)), (0.07, 0.03, 0.05), flor, rot=(0, -ang, 0))
    bola("miolo", c + Vector((0.15, -0.05, r * 1.3)), (0.05, 0.03, 0.05), toon("miolo", "ffe04d"))
    bola("rabo", (0, 0.45, 0.42), (0.16, 0.16, 0.16), creme)

def zunivolt():
    """corujinha elétrica: penas de raio no alto da cabeça e nas asas, olhos enormes"""
    pena = toon("pena", "ffd23a"); creme = toon("creme", "fff6dc"); escuro = toon("escuro", "3a2a5a"); azul = toon("azul", "4a5ad0")
    raio = toon("raio", "fff27a", emis=0.6)
    bola("corpo", (0, 0.05, 0.7), (0.5, 0.46, 0.62), pena)
    bola("barriga", (0, -0.25, 0.62), (0.34, 0.2, 0.42), creme)
    for k in range(3):
        bola("pintinha", (-0.1 + k * 0.1, -0.43, 0.55 + (k % 2) * 0.12), (0.04, 0.02, 0.03), azul)
    c = Vector((0, -0.08, 1.38)); r = 0.48
    bola("cabeca", c, (r * 1.15, r, r * 0.95), pena)
    bola("disco", c + Vector((0, -r * 0.55, -r * 0.05)), (r * 0.9, r * 0.45, r * 0.7), creme)
    olhos(c + Vector((0, -r * 0.12, 0)), r, "3a4ad0", sep=0.4, alt=0.05, tam=0.48)
    cone("bico", c + Vector((0, -r * 0.98, -r * 0.3)), 0.07, 0.0, 0.12, toon("bico", "ff9a3a"), rot=(math.radians(110), 0, 0))
    bochechas(c, r, "ffb0a0")
    for lado in (-1, 1):
        # penas em raio no alto da cabeça (como sobrancelhas pontudas)
        tubo("tufo", [c + Vector((lado * r * 0.45, 0, r * 0.62)), c + Vector((lado * r * 0.62, -0.02, r * 0.9)), c + Vector((lado * r * 0.5, -0.02, r * 1.0)), c + Vector((lado * r * 0.78, -0.03, r * 1.32))], 0.06, raio, [1.0, 0.8, 0.7, 0.2])
        bola("asa", (lado * 0.5, 0.0, 0.75), (0.14, 0.26, 0.42), azul, rot=(0.2, lado * -0.25, 0))
        for k in range(3):
            tubo("raio_asa", [Vector((lado * 0.6, -0.05, 0.6 + k * 0.15)), Vector((lado * 0.75, -0.05, 0.52 + k * 0.15)), Vector((lado * 0.72, -0.05, 0.45 + k * 0.15)), Vector((lado * 0.9, -0.05, 0.35 + k * 0.15))], 0.025, raio, [1, 0.8, 0.7, 0.2])
        bola("pe", (lado * 0.18, -0.15, 0.08), (0.1, 0.14, 0.06), toon("pe", "ff9a3a"))
    for k in range(3):
        cone("cauda", (-0.12 + k * 0.12, 0.45, 0.25), 0.07, 0.0, 0.3, azul, rot=(math.radians(-60), 0, 0))

ANIMAIS = {"fagulhas": fagulhas, "coralina": coralina, "brotinho": brotinho, "zunivolt": zunivolt}

def motor(sc):
    for e in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
        try: sc.render.engine = e; return
        except TypeError: pass

for k, f in ANIMAIS.items():
    if SO and k not in SO: continue
    for vista in ("frente", "costas"):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene; motor(sc)
        sc.render.resolution_x = sc.render.resolution_y = 512; sc.render.film_transparent = True
        try: sc.view_settings.view_transform = 'Standard'
        except TypeError: pass
        f()
        bpy.context.view_layer.update()
        mn = Vector((1e9,) * 3); mx = Vector((-1e9,) * 3)
        for o in sc.objects:
            if o.type in ('MESH', 'CURVE'):
                for cc in o.bound_box:
                    w = o.matrix_world @ Vector(cc); mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
        ctr = (mn + mx) / 2; size = max(mx - mn)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
        cam.data.type = 'ORTHO'; cam.data.ortho_scale = size * 1.15
        d = Vector((0.35, -1.0, 0.3) if vista == "frente" else (-0.35, 1.0, 0.45)).normalized()
        cam.location = ctr + d * size * 5
        cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", 'SUN')); sol.data.energy = 4.0; sc.collection.objects.link(sol)
        sol.rotation_euler = (math.radians(50), 0, math.radians(30 if vista == "frente" else 210))
        w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
        bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[1].default_value = 0.4
        sc.render.filepath = os.path.join(OUT, k + ("_costas" if vista == "costas" else "") + ".png")
        bpy.ops.render.render(write_still=True)
        print("OK", k, vista)
