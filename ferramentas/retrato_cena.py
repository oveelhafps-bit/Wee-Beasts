# Ilustração das cartas que não têm pintura, feita com os MESMOS modelos que andam no vale (criaturas.py), na pose de golpe
# de animacoes.py, dentro de um cenário do elemento (cenarios_carta.py); os feitiços vêm de render_feiticos.py.
# Cada carta passa por três etapas:
#   1. cena em Cycles a 1024 px (névoa de verdade, luz de contorno, fundo desfocado) gravada crua em <saida>/_cru/<chave>.exr,
#      com o recorte da fera no canal alfa;
#   2. pintura no compositor: brilho (Glare), curva de tons, grão, pincelada (Kuwahara), nitidez, cor e vinheta;
#   3. redução pela média para 512 px em <saida>/<chave>.png (RGB), que é o arquivo de godot/arte/cartas.
# blender -b --factory-startup -P retrato_cena.py -- <criaturas.py> <render_feiticos.py> <natureza_glb> <saida> [chaves] [opções]
# Opções (nome=valor): lado=1024 amostras=128 pintura=1 (refaz só as etapas 2 e 3 com o .exr que já existe) previa=1 (rápido e pequeno: 5 s)
# depura=1 (mostra o que a câmera mediu). Sem chaves, faz as 17.
# O jogo corta as laterais (a carta é em pé: mostra de 68 % a 90 % da largura) e a placa do nome tapa o quinto de baixo:
# o rosto fica na faixa do meio e acima do meio. Uns 25 s por carta numa RTX 4060.
import bpy, bmesh, sys, os, math, random, zlib, struct, time
import numpy as np
from mathutils import Vector, Euler, Matrix, noise
from bpy_extras.object_utils import world_to_camera_view
ARGS = sys.argv[sys.argv.index("--") + 1:]
AQUI = os.path.dirname(os.path.abspath(ARGS[0]))
fonte = open(ARGS[0], encoding="utf-8").read(); sys.argv = ["x", "--", ARGS[3]]
exec(compile(fonte[:fonte.index("for k, f in CRIATURAS.items():")], "criaturas_base", "exec"))
an = open(os.path.join(AQUI, "animacoes.py"), encoding="utf-8").read()
exec(compile(an[an.index("# ---------------------------------------------------------------- poses"):an.index("# ---------------------------------------------------------------- imagem")], "animacoes_base", "exec"))
ANIMA = True          # as feras ganham as peças de movimento (boca aberta, pescoço, poeira): a pose de golpe precisa delas
NAT = ARGS[2]; OUT = ARGS[3]; SO = ARGS[4].split(",") if len(ARGS) > 4 and ARGS[4] and "=" not in ARGS[4] else None
OPC = dict(a.split("=", 1) for a in ARGS[4:] if "=" in a)
PREVIA = OPC.get("previa") == "1"
LADO = int(OPC.get("lado", 512 if PREVIA else 1024)); AMOSTRAS = int(OPC.get("amostras", 40 if PREVIA else 128)); SO_PINTURA = OPC.get("pintura") == "1"

# ---------------------------------------------------------------- nós (servem ao material, ao céu e ao compositor)
def cor4(c):
    if isinstance(c, str): return lin(c)
    if isinstance(c, (int, float)): return (c, c, c, 1)
    c = tuple(c); return c if len(c) == 4 else c + (1,)
def vezes(c, f): c = cor4(c); return (c[0] * f, c[1] * f, c[2] * f, 1)
def liga(nt, v, entrada):
    if hasattr(v, "is_output"): nt.links.new(v, entrada)
    elif entrada.type == 'RGBA': entrada.default_value = cor4(v)
    else: entrada.default_value = v
def mistura(nt, modo, a, b, fac=1.0):
    n = nt.nodes.new("ShaderNodeMix"); n.data_type = 'RGBA'; n.blend_type = modo; n.clamp_result = False
    liga(nt, fac, n.inputs[0]); liga(nt, a, n.inputs[6]); liga(nt, b, n.inputs[7]); return n.outputs[2]
def conta(nt, op, a, b=None, c=None, trava=False):
    n = nt.nodes.new("ShaderNodeMath"); n.operation = op; n.use_clamp = trava
    for i, v in enumerate((a, b, c)):
        if v is not None: liga(nt, v, n.inputs[i])
    return n.outputs[0]
def vetor(nt, op, a, b=None, escala=None):
    n = nt.nodes.new("ShaderNodeVectorMath"); n.operation = op; liga(nt, a, n.inputs[0])
    if b is not None: liga(nt, b, n.inputs[1])
    if escala is not None: liga(nt, escala, n.inputs[3])
    return n.outputs[1] if op in ('LENGTH', 'DISTANCE', 'DOT_PRODUCT') else n.outputs[0]
def rampa(nt, fac, paradas, interp='LINEAR'):
    n = nt.nodes.new("ShaderNodeValToRGB"); r = n.color_ramp; r.interpolation = interp
    r.elements[0].position = paradas[0][0]; r.elements[1].position = paradas[-1][0]
    for p, _ in paradas[1:-1]: r.elements.new(p)
    for el, (_, c) in zip(r.elements, paradas): el.color = cor4(c)
    if fac is not None: nt.links.new(fac, n.inputs[0])
    return n.outputs[0]
def ruido(nt, vet, escala, detalhe=2.0, rug=0.5, distorce=0.0):
    n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = escala; n.inputs["Detail"].default_value = detalhe
    n.inputs["Roughness"].default_value = rug; n.inputs["Distortion"].default_value = distorce
    if vet is not None: nt.links.new(vet, n.inputs["Vector"])
    return n.outputs["Factor"]
def mapa(nt, vet, escala=(1, 1, 1), lugar=(0, 0, 0)):
    n = nt.nodes.new("ShaderNodeMapping"); n.inputs["Scale"].default_value = escala; n.inputs["Location"].default_value = lugar
    nt.links.new(vet, n.inputs["Vector"]); return n.outputs[0]
def celulas(nt, vet, escala, tipo='F1', aleat=1.0):
    n = nt.nodes.new("ShaderNodeTexVoronoi"); n.feature = tipo; n.inputs["Scale"].default_value = escala; n.inputs["Randomness"].default_value = aleat
    nt.links.new(vet, n.inputs["Vector"]); return n.outputs["Distance"]

# ---------------------------------------------------------------- materiais pintados
GRAD = []                 # nós do degradê de baixo para cima: recebem a altura da fera depois de montada
BORDA_COR = "ffffff"      # cor da luz de contorno da cena (entra no brilho de borda dos materiais)
CHAVE = ""                # carta que está sendo feita (algumas receitas mudam de fera para fera)
def pintado(nome, hx, emis=0.0, rough=0.55, sss=0.12, relevo=0.25, grao=4.0, metal=0.0, varia=0.3, detalhe=None, coat=0.0, sheen=0.0, trans=0.0,
            borda=1.0, cor2=None, mundo=False, grad=True, oclusao=True, alfa=1.0, filme=0.0, ior=1.45, det_forca=0.45, det_grao=None, emis_cor=None, ar=None):
    """material com cara de tinta: manchas claras e escuras da mesma cor, sombra puxando para o azul, fresta escura, base mais
    escura que o topo, relevo fino e um fio de luz na borda. detalhe: penas, escamas, rachado, pintas, veios, favo, pelo.
    ar = (cor, de, até, quanto): o que está longe da câmera vai tomando a cor do ar (cenário do fundo)"""
    m = bpy.data.materials.new(nome); m.use_nodes = True; nt = m.node_tree; N = nt.nodes.new; L = nt.links.new
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    c = Vector(lin(hx)[:3]); geo = N("ShaderNodeNewGeometry"); tc = N("ShaderNodeTexCoord")
    onde = geo.outputs["Position"] if mundo else tc.outputs["Object"]
    esc = (c.x * (1 - varia), c.y * (1 - varia * 0.88), c.z * (1 - varia * 0.6)); cla = tuple(min(1.0, v * (1 + varia * 0.7) + 0.012) for v in c)
    meio = tuple(c) if cor2 is None else tuple(lin(cor2)[:3])
    n1 = ruido(nt, onde, grao * 0.42, 2.5, 0.55, 0.3)
    cor = rampa(nt, n1, [(0.28, esc), (0.5, meio), (0.74, cla)])
    n2 = ruido(nt, onde, grao * 2.3, 4.0, 0.6)
    altura = n2
    dg = det_grao or grao
    if detalhe in ("penas", "escamas"):
        d = celulas(nt, mapa(nt, onde, (1.0, 1.0, 0.55 if detalhe == "penas" else 1.0)), dg * 2.2)
        f = rampa(nt, d, [(0.0, 1.0), (0.42, 0.93), (0.62, 1.0 - det_forca)])
        cor = mistura(nt, 'MULTIPLY', cor, f); altura = conta(nt, 'ADD', conta(nt, 'MULTIPLY', n2, 0.4), conta(nt, 'MULTIPLY', d, -1.2))
    elif detalhe in ("rachado", "favo"):
        d = celulas(nt, onde, dg * (1.1 if detalhe == "rachado" else 3.2), 'DISTANCE_TO_EDGE', 1.0 if detalhe == "rachado" else 0.25)
        f = rampa(nt, d, [(0.0, 1.0 - det_forca), (0.045 if detalhe == "rachado" else 0.11, 1.0)])
        cor = mistura(nt, 'MULTIPLY', cor, f); altura = conta(nt, 'ADD', conta(nt, 'MULTIPLY', n2, 0.5), conta(nt, 'MULTIPLY', f, 0.9))
    elif detalhe == "pintas":
        d = celulas(nt, onde, dg * 1.5)
        f = rampa(nt, d, [(0.0, 1.0 - det_forca), (0.2, 1.0 - det_forca), (0.3, 1.0)])
        cor = mistura(nt, 'MULTIPLY', cor, f)
    elif detalhe in ("veios", "pelo"):
        d = ruido(nt, mapa(nt, onde, (1.0, 1.0, 0.12) if detalhe == "veios" else (1.0, 1.0, 0.3)), dg * 3.0, 3.0, 0.65, 0.6)
        f = rampa(nt, d, [(0.3, 1.0 - det_forca), (0.62, 1.04)])
        cor = mistura(nt, 'MULTIPLY', cor, f); altura = conta(nt, 'ADD', conta(nt, 'MULTIPLY', n2, 0.35), conta(nt, 'MULTIPLY', d, 0.9))
    if oclusao:      # fresta e encontro de peças mais escuros e azulados, como sombra pintada
        ao = N("ShaderNodeAmbientOcclusion"); ao.samples = 6; ao.inputs["Distance"].default_value = 0.45
        cor = mistura(nt, 'MULTIPLY', cor, rampa(nt, ao.outputs["AO"], [(0.25, (0.34, 0.36, 0.5)), (0.9, (1, 1, 1))]))
    if grad:
        sep = N("ShaderNodeSeparateXYZ"); L(geo.outputs["Position"], sep.inputs[0])
        mr = N("ShaderNodeMapRange"); mr.inputs["To Min"].default_value = 0.66; mr.inputs["To Max"].default_value = 1.1; GRAD.append(mr)
        L(sep.outputs["Z"], mr.inputs["Value"]); cor = mistura(nt, 'MULTIPLY', cor, mr.outputs["Result"])
    L(cor, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal; b.inputs["IOR"].default_value = ior
    b.inputs["Subsurface Weight"].default_value = sss; b.inputs["Subsurface Radius"].default_value = (0.5, 0.3, 0.2); b.inputs["Subsurface Scale"].default_value = 0.25
    b.inputs["Coat Weight"].default_value = coat; b.inputs["Coat Roughness"].default_value = 0.08
    b.inputs["Sheen Weight"].default_value = sheen; b.inputs["Sheen Roughness"].default_value = 0.4; b.inputs["Sheen Tint"].default_value = cor4(cla)
    b.inputs["Transmission Weight"].default_value = trans; b.inputs["Alpha"].default_value = alfa
    if filme: b.inputs["Thin Film Thickness"].default_value = filme
    if relevo:
        bp = N("ShaderNodeBump"); bp.inputs["Strength"].default_value = relevo; bp.inputs["Distance"].default_value = 0.06
        L(altura, bp.inputs["Height"]); L(bp.outputs["Normal"], b.inputs["Normal"])
    if emis:
        L(cor, b.inputs["Emission Color"]) if emis_cor is None else liga(nt, emis_cor, b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = emis
    sup = b.outputs[0]
    if borda:        # fio de luz na borda, só do lado de cima: a luz de contorno nunca falha, mesmo com a fera virada
        lw = N("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.22
        sn = N("ShaderNodeSeparateXYZ"); L(geo.outputs["Normal"], sn.inputs[0])
        f = conta(nt, 'MULTIPLY', conta(nt, 'POWER', lw.outputs["Facing"], 4.0), conta(nt, 'MULTIPLY_ADD', sn.outputs["Z"], 0.6, 0.5, trava=True))
        em = N("ShaderNodeEmission"); em.inputs["Color"].default_value = lin(BORDA_COR); L(conta(nt, 'MULTIPLY', f, borda * 1.3), em.inputs["Strength"])
        ad = N("ShaderNodeAddShader"); L(b.outputs[0], ad.inputs[0]); L(em.outputs[0], ad.inputs[1]); sup = ad.outputs[0]
    if ar:
        cd = N("ShaderNodeCameraData"); mr = N("ShaderNodeMapRange"); mr.inputs["From Min"].default_value = ar[1]; mr.inputs["From Max"].default_value = ar[2]; mr.inputs["To Max"].default_value = ar[3]
        L(cd.outputs["View Distance"], mr.inputs["Value"]); em = N("ShaderNodeEmission"); em.inputs["Color"].default_value = lin(ar[0])
        mx = N("ShaderNodeMixShader"); L(mr.outputs["Result"], mx.inputs[0]); L(sup, mx.inputs[1]); L(em.outputs[0], mx.inputs[2]); sup = mx.outputs[0]
    L(sup, out.inputs["Surface"])
    return m
def brilha(nome, hx, forca=2.5, alfa=1.0, some_borda=False, anel=False):
    """luz pura; some_borda: transparente nas bordas (fumaça, clarão, feixe); anel: só a borda aparece (bolha)"""
    m = bpy.data.materials.new(nome); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); N = nt.nodes.new; L = nt.links.new
    out = N("ShaderNodeOutputMaterial"); em = N("ShaderNodeEmission"); em.inputs["Color"].default_value = lin(hx); em.inputs["Strength"].default_value = forca
    if alfa >= 1.0 and not some_borda and not anel: L(em.outputs[0], out.inputs[0]); return m
    tr = N("ShaderNodeBsdfTransparent"); mx = N("ShaderNodeMixShader"); L(tr.outputs[0], mx.inputs[1]); L(em.outputs[0], mx.inputs[2]); L(mx.outputs[0], out.inputs[0])
    if some_borda or anel:
        lw = N("ShaderNodeLayerWeight"); lw.inputs["Blend"].default_value = 0.5
        f = conta(nt, 'POWER', lw.outputs["Facing"], 2.2) if anel else conta(nt, 'POWER', conta(nt, 'SUBTRACT', 1.0, lw.outputs["Facing"]), 2.0)
        L(conta(nt, 'MULTIPLY', f, alfa), mx.inputs[0])
    else: mx.inputs[0].default_value = alfa
    return m

# jeito de pintar cada material de criaturas.py (pelo nome dele; "fera:nome" vale só para aquela fera)
RECEITA = {
    "pena": dict(detalhe="penas", rough=0.7, sheen=0.2, grao=4.0, det_forca=0.4, sss=0.03, det_grao=3.2), "creme": dict(detalhe="penas", rough=0.75, sss=0.2, grao=4.0, det_forca=0.25, det_grao=3.2),
    "bico": dict(rough=0.28, coat=0.6, varia=0.15, relevo=0.1),
    "amarelo": dict(detalhe="pelo", rough=0.75, sheen=0.9, sss=0.25, det_forca=0.3, grao=6.0), "zangao:preto": dict(detalhe="pelo", rough=0.6, sheen=0.7, varia=0.2, grao=6.0),
    "asa": dict(rough=0.12, alfa=0.45, filme=420.0, coat=0.6, varia=0.05, relevo=0.0, sss=0.0, emis=0.1, oclusao=False),
    "favo": dict(detalhe="favo", rough=0.32, sss=0.55, coat=0.35, det_grao=5.5, det_forca=0.4), "favo2": dict(detalhe="favo", rough=0.32, sss=0.55, coat=0.35, det_grao=5.5, det_forca=0.4),
    "cobre": dict(metal=1.0, rough=0.25, varia=0.25, relevo=0.1), "mad": dict(detalhe="veios", rough=0.85, relevo=0.6),
    "faiscol:pele": dict(detalhe="pintas", rough=0.22, coat=0.7, sss=0.2, det_grao=3.2, det_forca=0.35), "barriga": dict(rough=0.4, sss=0.35, coat=0.3, varia=0.18),
    "faiscol:olho": dict(rough=0.1, coat=1.0, sss=0.3, varia=0.12, relevo=0.0, emis=0.25), "maos": dict(rough=0.3, coat=0.5, sss=0.3),
    "goela": dict(rough=0.5, varia=0.2, borda=0.0), "lingua": dict(rough=0.25, coat=0.6, sss=0.5),
    "cascudo:pele": dict(detalhe="escamas", rough=0.5, sss=0.15, det_grao=4.5, det_forca=0.35), "pele2": dict(detalhe="escamas", rough=0.6, det_grao=4.0, det_forca=0.35),
    "casco": dict(detalhe="rachado", rough=0.9, relevo=0.8, varia=0.42, sss=0.0, det_grao=2.2), "casco2": dict(detalhe="rachado", rough=0.9, relevo=0.8, varia=0.42, sss=0.0, det_grao=2.2),
    "musgo": dict(rough=1.0, sheen=1.0, relevo=0.9, grao=9.0), "dente": dict(rough=0.25, coat=0.5, sss=0.3, varia=0.1),
    "rocha": dict(detalhe="rachado", rough=0.92, relevo=0.9, varia=0.45, sss=0.0, det_grao=1.6), "rocha2": dict(detalhe="rachado", rough=0.92, relevo=0.9, varia=0.45, sss=0.0, det_grao=1.6),
    "poeira": dict(rough=1.0, sss=0.6, relevo=0.5, varia=0.2, alfa=0.82),
    "metal": dict(metal=1.0, rough=0.34, varia=0.3, relevo=0.35, grao=7.0, sss=0.0), "metal2": dict(metal=1.0, rough=0.42, varia=0.3, relevo=0.35, grao=7.0, sss=0.0),
    "osso": dict(rough=0.5, sss=0.3, varia=0.2, detalhe="rachado", det_grao=1.3, det_forca=0.2), "couro": dict(rough=0.6, relevo=0.6, grao=8.0),
    "gosma": dict(rough=0.06, trans=0.55, sss=0.35, coat=1.0, ior=1.33, varia=0.16, relevo=0.0, emis=0.22, oclusao=False),
    "gelo": dict(detalhe="rachado", rough=0.16, trans=0.3, sss=0.4, coat=0.6, relevo=0.5, det_grao=1.8, det_forca=0.25, ior=1.31),
    "gelo2": dict(detalhe="rachado", rough=0.16, trans=0.3, sss=0.4, coat=0.6, relevo=0.5, det_grao=1.8, det_forca=0.25, ior=1.31),
    "cristal": dict(rough=0.08, trans=0.5, coat=1.0, sss=0.2, relevo=0.0, varia=0.12, emis=0.6, ior=1.31, oclusao=False),
    "chapeu": dict(rough=0.3, coat=0.5, sss=0.3, varia=0.3, grao=3.0), "pinta": dict(rough=0.6, sss=0.3, varia=0.1), "caule": dict(detalhe="veios", rough=0.6, sss=0.5, det_forca=0.16, varia=0.18),
    "raiz": dict(detalhe="veios", rough=0.85, relevo=0.7), "casca": dict(detalhe="veios", rough=0.9, relevo=0.9, det_forca=0.5, varia=0.4), "casca2": dict(detalhe="veios", rough=0.9, relevo=0.9, det_forca=0.5, varia=0.4),
    "folha": dict(rough=0.45, sss=0.5, sheen=0.5, varia=0.4, grao=7.0, relevo=0.5), "folha2": dict(rough=0.45, sss=0.5, sheen=0.5, varia=0.4, grao=7.0, relevo=0.5),
    "espinho": dict(rough=0.35, coat=0.4, varia=0.15), "boca": dict(rough=0.6, borda=0.0), "bc": dict(rough=0.6, borda=0.0),
}
def toon(nome, hx, emis=0.0):      # criaturas.py chama toon() e luz(): aqui eles pintam em vez de chapar a cor
    r = dict(RECEITA.get(CHAVE + ":" + nome) or RECEITA.get(nome) or {})
    if emis and "emis" not in r: r["emis"] = emis * 0.8
    return pintado(nome, hx, **r)
def luz(nome, hx, forca=2.5):
    if nome == "olho": return pintado(nome, hx, emis=0.5, rough=0.1, coat=1.0, sss=0.3, varia=0.06, relevo=0.0, borda=0.3, oclusao=False, grad=False)
    if nome in ("pupila", "pu", "o", "esc", "preto", "porta"): return pintado(nome, hx, rough=0.06, coat=1.0, sss=0.0, varia=0.0, relevo=0.0, borda=0.0, oclusao=False, grad=False)
    if nome in ("raio", "veio", "brasa"): return brilha(nome, hx, forca * FORCA_RAIO)
    if nome == "rastro": return brilha(nome, hx, 2.2, alfa=0.55)
    return brilha(nome, hx, forca)
FORCA_RAIO = 2.0          # quanto os raios e brasas das feras passam do branco (é o que o Glare espalha)

# ---------------------------------------------------------------- cenário, luz e câmera
exec(compile(open(os.path.join(AQUI, "cenarios_carta.py"), encoding="utf-8").read(), "cenarios_carta", "exec"))
exec(compile(open(ARGS[1], encoding="utf-8").read(), "render_feiticos", "exec"))

def pontos(objs):
    """pontos de tudo o que aparece: malhas pelos vértices, curvas pelos nós com a grossura em volta
    (a caixa pronta da curva não serve: sem a curva avaliada ela vem como um cubo de 2 m)"""
    ps = []
    for o in objs:
        if o.hide_render: continue
        if o.type == 'MESH':
            mw = o.matrix_world; vs = o.data.vertices; passo = max(1, len(vs) // 400)
            ps.extend(mw @ vs[i].co for i in range(0, len(vs), passo))
        else:
            mw = o.matrix_world; esc = max(mw.to_scale()); cu = o.data
            for sp in cu.splines:
                for pt in (sp.bezier_points if sp.type == 'BEZIER' else sp.points):
                    c = mw @ Vector(pt.co[:3]); r = (cu.bevel_depth + cu.extrude) * pt.radius * esc
                    ps.extend(c + Vector(d) * r for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)))
    return ps
def caixa_de(ps): return Vector([min(p[i] for p in ps) for i in range(3)]), Vector([max(p[i] for p in ps) for i in range(3)])

def monta_fera(sc, k, pose, alt=2.0, lugar=(0, 0, 0), giro=0.0, marca=1):
    """modela a fera, põe na pose, leva para o lugar com a altura pedida (medida parada) e devolve as peças dela"""
    global PISCA, CHAVE
    PISCA = False; CHAVE = k; guarda = list(sc.collection.objects)
    for o in guarda: sc.collection.objects.unlink(o)
    monta(CRIATURAS[k]); ctr, size, mn, mx = caixa(sc); b = Boneco(); b.posa(pose)
    s = alt / max(mx.z - mn.z, (mx.x - mn.x) * 0.8)
    raiz = bpy.data.objects.new("fera_" + k, None); sc.collection.objects.link(raiz); b.v["tudo"].parent = raiz
    rot = Matrix.Rotation(giro, 3, 'Z'); raiz.scale = (s, s, s); raiz.rotation_euler.z = giro
    raiz.location = Vector(lugar) - rot @ Vector((ctr.x, ctr.y, mn.z)) * s
    bpy.context.view_layer.update()
    objs = [o for o in sc.objects if o.type in ('MESH', 'CURVE') and not o.hide_render]
    for o in objs: o.pass_index = marca
    for o in [o for o in sc.objects if o.type in ('MESH', 'CURVE') and o.hide_render]: bpy.data.objects.remove(o)
    cmn, cmx = caixa_de(pontos(objs))
    for mr in GRAD: mr.inputs["From Min"].default_value = cmn.z; mr.inputs["From Max"].default_value = cmn.z + (cmx.z - cmn.z) * 0.8
    GRAD.clear()
    for o in guarda: sc.collection.objects.link(o)
    return objs

def camera(sc, objs, alt=0.70, larg=0.80, dx=0.0, dy=0.0, lente=45.0, de=(0.30, -1.0, 0.06), fstop=0.8, foco=0.0, fora=()):
    """aproxima até o assunto ocupar 'alt' da altura (ou 'larg' da largura) do quadro, com o meio dele um pouco acima do meio;
    fora = começo do nome das partes que não contam na medida (raios, rastro, poeira: podem sair do quadro)"""
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = lente
    bpy.context.view_layer.update()      # as peças recém-criadas ainda não têm a posição no mundo
    ps = pontos([o for o in objs if not str(o.get("parte", "")).startswith(tuple(fora))] if fora else objs)
    mn, mx = caixa_de(ps); alvo = (mn + mx) / 2; d = Vector(de).normalized(); dist = 7.0
    for _ in range(8):
        cam.location = alvo + d * dist; cam.rotation_euler = (alvo - cam.location).to_track_quat('-Z', 'Y').to_euler(); bpy.context.view_layer.update()
        v = [world_to_camera_view(sc, cam, p) for p in ps]; x0, x1 = min(p.x for p in v), max(p.x for p in v); y0, y1 = min(p.y for p in v), max(p.y for p in v)
        dist *= max((y1 - y0) / alt, (x1 - x0) / larg)
        erro = Vector(((x0 + x1) / 2 - (0.5 + dx), (y0 + y1) / 2 - (0.585 + dy)))
        alvo = alvo + cam.matrix_world.to_3x3() @ Vector((erro.x, erro.y, 0)) * dist * 36 / lente
    cam.location = alvo + d * dist; cam.rotation_euler = (alvo - cam.location).to_track_quat('-Z', 'Y').to_euler(); bpy.context.view_layer.update()
    cam.data.dof.use_dof = True; cam.data.dof.focus_distance = ((mn + mx) / 2 - cam.location).dot(-d) + foco; cam.data.dof.aperture_fstop = fstop
    cam.data.clip_start = 0.05; cam.data.clip_end = 400
    if OPC.get("depura"):
        for o in objs:
            a, b = caixa_de(pontos([o])); print("DEP %s %s" % (o.name, o.get("parte")), [round(c, 2) for c in a], [round(c, 2) for c in b], "escala", [round(c, 2) for c in o.matrix_world.to_scale()])
    if OPC.get("depura"): print("CAM caixa", [round(a, 2) for a in mn], [round(a, 2) for a in mx], "dist %.2f" % dist, "tela x %.2f-%.2f y %.2f-%.2f" % (x0, x1, y0, y1), "pecas", len(objs), sorted(set(str(o.get("parte", "?")) for o in objs)))
    return cam

def prepara(sc):
    sc.render.engine = 'CYCLES'; cy = sc.cycles; cy.samples = AMOSTRAS; cy.use_adaptive_sampling = True; cy.adaptive_threshold = 0.015; cy.use_denoising = True
    try: cy.denoiser = 'OPENIMAGEDENOISE'; cy.denoising_use_gpu = True
    except Exception: pass
    try:
        pr = bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
        for dv in pr.devices: dv.use = dv.type == 'OPTIX'
        cy.device = 'GPU'
    except Exception as ex: print("sem placa de vídeo, vai pelo processador:", ex)
    cy.max_bounces = 6; cy.diffuse_bounces = 3; cy.glossy_bounces = 3; cy.transmission_bounces = 6; cy.volume_bounces = 0; cy.transparent_max_bounces = 16
    cy.sample_clamp_indirect = 3.0; cy.caustics_reflective = False; cy.caustics_refractive = False
    sc.render.resolution_x = sc.render.resolution_y = LADO; sc.render.resolution_percentage = 100; sc.render.film_transparent = False
    bpy.context.view_layer.use_pass_object_index = True

def grava(sc, caminho, formato):
    st = sc.render.image_settings
    try: st.media_type = 'IMAGE'
    except Exception: pass
    st.file_format = formato
    if formato == 'OPEN_EXR': st.color_mode = 'RGBA'; st.color_depth = '16'; st.exr_codec = 'ZIP'
    else: st.color_mode = 'RGB'; st.color_depth = '8'; st.compression = 15
    sc.render.filepath = caminho; bpy.ops.render.render(write_still=True)

def cena_crua(sc, caminho):
    """etapa 1: a cena em luz de verdade, sem curva de tons, com o recorte do assunto (peças de marca 1) no alfa"""
    ng = bpy.data.node_groups.new("cru", "CompositorNodeTree"); sc.compositing_node_group = ng
    ng.interface.new_socket("Image", in_out='OUTPUT', socket_type='NodeSocketColor')
    rl = ng.nodes.new("CompositorNodeRLayers"); im = ng.nodes.new("CompositorNodeIDMask"); im.inputs["Index"].default_value = 1; im.inputs["Anti-Alias"].default_value = True
    sa = ng.nodes.new("CompositorNodeSetAlpha"); so = ng.nodes.new("NodeGroupOutput")
    for i in sa.inputs:
        if i.name == "Type": i.default_value = "Replace Alpha"
    ng.links.new(rl.outputs["Object Index"], im.inputs[0]); ng.links.new(rl.outputs["Image"], sa.inputs["Image"]); ng.links.new(im.outputs[0], sa.inputs["Alpha"]); ng.links.new(sa.outputs[0], so.inputs[0])
    sc.view_settings.view_transform = 'Standard'; grava(sc, caminho, 'OPEN_EXR')

# ---------------------------------------------------------------- pintura (etapas 2 e 3)
PINTURA = dict(expo=1.5, branco=5.0, brilho=0.4, brilho_limiar=1.1, brilho_tam=0.55, grao=0.11, pincel=9.0, pincel_fera=5.0, nitidez=0.55, sat=1.15,
               contraste=1.0, sombra=(0.96, 0.98, 1.06), luzes=(1.04, 1.0, 0.95), vinheta=0.6, raios=0.0, raios_de=(0.3, 0.85))
def pinta(sc, cru, png, P):
    """etapa 2: do .exr cru para a imagem pintada, tudo no compositor (sem refazer a cena)"""
    ng = bpy.data.node_groups.new("pintura", "CompositorNodeTree"); sc.compositing_node_group = ng; N = ng.nodes.new; L = ng.links.new
    ng.interface.new_socket("Image", in_out='OUTPUT', socket_type='NodeSocketColor')
    def poe(no, **v):
        for i in no.inputs:
            if i.name in v and not i.is_linked:
                try: i.default_value = v.pop(i.name)
                except Exception as ex: print("  aviso:", no.bl_idname, i.name, ex)
        return no
    img = N("CompositorNodeImage"); img.image = bpy.data.images.load(cru, check_existing=False); x = img.outputs["Image"]; fera = img.outputs["Alpha"]
    if P["brilho"] > 0:      # o que passa do branco espalha luz em volta (raio, brasa, cristal, céu)
        g = poe(N("CompositorNodeGlare"), Type="Bloom", Quality="High", Threshold=P["brilho_limiar"], Smoothness=0.4, Strength=P["brilho"], Size=P["brilho_tam"], Saturation=1.15); L(x, g.inputs["Image"]); x = g.outputs["Image"]
    if P["raios"] > 0:       # feixes saindo de um ponto claro do céu
        g = poe(N("CompositorNodeGlare"), Type="Sun Beams", Threshold=1.4, Strength=P["raios"], Size=0.5); L(x, g.inputs["Image"])
        for i in g.inputs:
            if i.name == "Sun Position": i.default_value = P["raios_de"]
        x = g.outputs["Image"]
    # curva de tons: x(1 + x/b²)/(1 + x) canal a canal; o que estoura vai para o branco aos poucos, como no filme
    v = vetor(ng, 'SCALE', x, escala=P["expo"])
    x = vetor(ng, 'DIVIDE', vetor(ng, 'MULTIPLY', v, vetor(ng, 'ADD', vetor(ng, 'SCALE', v, escala=1.0 / (P["branco"] ** 2)), (1.0, 1.0, 1.0))), vetor(ng, 'ADD', v, (1.0, 1.0, 1.0)))
    cs = N("CompositorNodeConvertColorSpace"); cs.from_color_space = 'Linear Rec.709'; cs.to_color_space = 'sRGB'; L(x, cs.inputs[0]); x = cs.outputs[0]
    # daqui em diante a imagem já está como vai para a tela
    if P["contraste"]:       # curva em S: sombra mais funda e luz mais alta, sem estourar
        n = N("CompositorNodeCurveRGB"); cv = n.mapping.curves[3]; cv.points.new(0.25, 0.25 - 0.1 * P["contraste"]); cv.points.new(0.75, 0.75 + 0.1 * P["contraste"]); n.mapping.update()
        L(x, n.inputs["Image"]); x = n.outputs["Image"]
    px = LADO / 1024.0       # as medidas em pontos valem para 1024
    if P["grao"] > 0:        # grão antes da pincelada: é ele que vira mancha de pincel nas áreas lisas
        ic = N("CompositorNodeImageCoordinates"); L(x, ic.inputs[0])
        g1 = ruido(ng, ic.outputs["Uniform"], 150.0, 2.0, 0.6); g2 = ruido(ng, ic.outputs["Uniform"], 46.0, 2.0, 0.5)
        f = conta(ng, 'ADD', conta(ng, 'MULTIPLY', conta(ng, 'SUBTRACT', g1, 0.5), P["grao"] * 2.0), conta(ng, 'MULTIPLY_ADD', conta(ng, 'SUBTRACT', g2, 0.5), P["grao"] * 1.4, 1.0))
        x = vetor(ng, 'SCALE', x, escala=f)
    if P["pincel"] > 0:      # pincelada larga no cenário, curta na fera (o recorte dela está no alfa)
        ku = poe(N("CompositorNodeKuwahara"), Type="Anisotropic", Uniformity=4, Sharpness=0.8, Eccentricity=1.2); L(x, ku.inputs["Image"])
        tam = conta(ng, 'ADD', conta(ng, 'MULTIPLY', fera, (P["pincel_fera"] - P["pincel"]) * px), P["pincel"] * px)
        try: L(tam, ku.inputs["Size"])
        except Exception: ku.inputs["Size"].default_value = P["pincel"] * px
        x = ku.outputs["Image"]
    if P["nitidez"] > 0: n = poe(N("CompositorNodeFilter"), Type="Diamond Sharpen", Factor=P["nitidez"]); L(x, n.inputs["Image"]); x = n.outputs["Image"]
    n = poe(N("CompositorNodeHueSat"), Saturation=P["sat"]); L(x, n.inputs["Image"]); x = n.outputs["Image"]
    cb = N("CompositorNodeColorBalance"); L(x, cb.inputs["Image"])
    for i in cb.inputs:
        if i.type == 'RGBA' and i.name == "Lift": i.default_value = tuple(P["sombra"]) + (1,)
        if i.type == 'RGBA' and i.name == "Gain": i.default_value = tuple(P["luzes"]) + (1,)
    x = cb.outputs["Image"]
    if P["vinheta"] > 0:
        el = poe(N("CompositorNodeEllipseMask"), Size=(0.92, 0.92), Position=(0.5, 0.56)); bl = poe(N("CompositorNodeBlur"), Size=(LADO * 0.22, LADO * 0.22)); L(el.outputs[0], bl.inputs["Image"])
        x = vetor(ng, 'SCALE', x, escala=conta(ng, 'MULTIPLY_ADD', bl.outputs["Image"], P["vinheta"], 1.0 - P["vinheta"]))
    so = N("NodeGroupOutput"); L(x, so.inputs[0])
    sc.view_settings.view_transform = 'Raw'; grava(sc, png, 'PNG')

def le_png(caminho):
    im = bpy.data.images.load(caminho, check_existing=False); im.colorspace_settings.name = 'Non-Color'; w, h = im.size
    a = np.empty(w * h * 4, dtype=np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[::-1, :, :3].copy()
def grava_png(caminho, a):
    """PNG RGB de 8 bits; cada linha com o filtro que comprime melhor (nenhum, esquerda, cima, média ou Paeth)"""
    b = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8); h, w = b.shape[:2]; linhas = []; ant = np.zeros((w, 3), dtype=np.int16)
    for y in range(h):
        r = b[y].astype(np.int16); esq = np.zeros_like(r); esq[1:] = r[:-1]; dia = np.zeros_like(r); dia[1:] = ant[:-1]
        p = esq + ant - dia; pa, pb, pc = np.abs(p - esq), np.abs(p - ant), np.abs(p - dia)
        paeth = np.where((pa <= pb) & (pa <= pc), esq, np.where(pb <= pc, ant, dia))
        cands = [(0, r), (1, r - esq), (2, r - ant), (3, r - (esq + ant) // 2), (4, r - paeth)]
        t, m = min(cands, key=lambda o: int(np.abs(((o[1] + 128) % 256) - 128).sum()))
        linhas.append(bytes([t]) + (m % 256).astype(np.uint8).tobytes()); ant = r
    def bloco(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    with open(caminho, "wb") as arq: arq.write(b"\x89PNG\r\n\x1a\n" + bloco(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + bloco(b"IDAT", zlib.compress(b"".join(linhas), 9)) + bloco(b"IEND", b""))
def reduz(grande, pequeno, lado=512):
    """etapa 3: média dos pontos (feita na luz, não no número da tela, para o claro não escurecer)"""
    a = le_png(grande); f = a.shape[0] // lado
    if f > 1: a = (a ** 2.2).reshape(lado, f, lado, f, 3).mean(axis=(1, 3)) ** (1 / 2.2)
    grava_png(pequeno, a)

# ---------------------------------------------------------------- as 17 cartas
# cena: cenário (cenarios_carta.py); sem e espelha: variação dele (espelha troca os lados e a câmera passa para o outro);
# voa: altura de quem voa; pose: recebe os golpes [prepara, golpe, termina] e a função do andar; quadro: ver camera();
# extras: outras feras na cena (chave, pose, altura, lugar, giro) - a Colmeia solta zangões, a Bolhuda vira bolhinhas, os Cogulinhos são dois;
# pintura: troca valores de PINTURA só nesta carta; depois: função chamada com a câmera pronta. O resto (clarao, nevoa, sem_raio) é lido pelo cenário.
CARTAS = {
    "zunivolt": dict(cena="eletrico", sem=3, voa=0.55, pose=lambda g, anda: {**g[1], **par("asa", rx=-8, abre=34, vira=10, s=1.3, x=0.05), "corpo": q(rx=8, z=0.06, y=-0.1, sz=1.05), "cabeca": q(rx=-6, rz=-7, ry=4, s=1.1), **par("raio", s=1.15), **par("tufo", abre=16, sz=1.3, sx=1.25, sy=1.25)},
                     quadro=dict(alt=0.74, larg=1.25, fora=("raio",))),
    "zangao": dict(cena="eletrico", sem=5, espelha=True, voa=0.7, giro=-0.62, pose=lambda g, anda: {**g[2], "corpo": q(rx=-40, z=0.06, y=-0.08), "cabeca": q(rx=28, rz=-8), **par("asa", rx=36, abre=30, s=1.75), "ferrao": q(s=2.2, y=0.04)},
                   quadro=dict(alt=0.7, larg=0.86)),
    "colmeia": dict(cena="eletrico", sem=8, pose=lambda g, anda: g[1], quadro=dict(alt=0.82, larg=0.8),
                    extras=[("zangao", lambda g, anda: {**anda(0.1), "corpo": q(rx=-14)}, 0.5, (-0.85, -0.2, 1.85), 0.6), ("zangao", lambda g, anda: anda(0.6), 0.44, (1.0, -0.4, 0.85), -0.7)]),
    "faiscol": dict(cena="eletrico", sem=11, espelha=True, pose=lambda g, anda: g[1], quadro=dict(alt=0.7, larg=0.85, fora=("raio",), dy=-0.025)),
    "cascudo": dict(cena="pedra", sem=2, giro=0.45, pose=lambda g, anda: g[1], quadro=dict(alt=0.6, larg=0.84)),
    "rolapedra": dict(cena="pedra", sem=5, espelha=True, pose=lambda g, anda: {"corpo": q(rx=-16, z=0.3), "po0": q(s=0.9), "po1": q(s=0.9), **{"x_po%d" % i: q(s=0.7, z=0.02) for i in (2, 3, 4, 5, 6)}},
                      quadro=dict(alt=0.66, larg=0.84, fora=("po", "x_po"))),
    "dentuco": dict(cena="pedra", sem=9, pose=lambda g, anda: {**g[0], "x_boca": q()}, quadro=dict(alt=0.8, larg=0.9, fora=("espada",), dx=0.02)),
    "bolhinha": dict(cena="agua", sem=2, pose=lambda g, anda: g[1], quadro=dict(alt=0.66, larg=0.8, fora=("poca",))),
    "bolhuda": dict(cena="agua", sem=6, espelha=True, pose=lambda g, anda: {**g[1], "corpo": q(rx=12, z=0.06, **massa(1.2)), "coroa": q(rx=-14, sz=1.25)}, quadro=dict(alt=0.7, larg=0.8, fora=("poca",), dx=-0.04),
                    extras=[("bolhinha", lambda g, anda: anda(0.3), 0.5, (1.22, -0.45, 0.0), -0.4)]),
    "nevasco": dict(cena="gelo", sem=4, pose=lambda g, anda: g[0], quadro=dict(alt=0.76, larg=0.98)),
    "cogulinhos": dict(cena="planta", sem=3, pose=lambda g, anda: {**anda(0.2), "x_boca": q(s=1.2), **par("braco", rx=40, abre=70)}, quadro=dict(alt=0.66, larg=0.8, dx=-0.1),
                       extras=[("cogulinhos", lambda g, anda: g[1], 1.5, (0.95, 0.7, 0.02), -0.45)]),
    "espinheiro": dict(cena="planta", sem=7, espelha=True, pose=lambda g, anda: g[1], quadro=dict(alt=0.8, larg=1.0, fora=("x_espinho",))),
}
CARTAS.update(CARTAS_FEITICOS)
ORDEM = list(CARTAS)

os.makedirs(os.path.join(OUT, "_cru"), exist_ok=True); os.makedirs(os.path.join(OUT, "_1024"), exist_ok=True)
for k in ORDEM:
    if SO and k not in SO: continue
    t0 = time.time(); CT = CARTAS[k]; cru = os.path.join(OUT, "_cru", k + ".exr"); grande = os.path.join(OUT, "_1024", k + ".png")
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; GLB.clear(); GRAD.clear(); random.seed(CT.get("sem", 1))
    P = dict(PINTURA); E = CENARIOS[CT["cena"]]; P.update(E.get("pintura", {})); P.update(CT.get("pintura", {}))
    if not SO_PINTURA or not os.path.exists(cru):
        prepara(sc); BORDA_COR = E["borda"]; Q = dict(CT.get("quadro", {}))
        if CT.get("espelha") and "de" not in Q: Q["de"] = (-0.30, -1.0, 0.06)
        if k in CRIATURAS:
            r = A[k][0](); objs = monta_fera(sc, k, CT["pose"](r[1], r[0]), alt=CT.get("alt", 2.0), lugar=(0, 0, CT.get("voa", 0.0)), giro=CT.get("giro", 0.0))
            for (ek, ep, ealt, elugar, egiro) in CT.get("extras", ()):
                r = A[ek][0](); monta_fera(sc, ek, ep(r[1], r[0]), alt=ealt, lugar=elugar, giro=egiro)
        else:
            objs = FEITICOS[k](sc, CT)
        mede = objs
        if isinstance(objs, tuple): objs, mede = objs      # feitiço grande demais para o quadro: mede-se só um pedaço dele
        cam = camera(sc, mede, **Q)
        E["monta"](sc, CT, objs, cam)
        if "depois" in CT: CT["depois"](sc, CT, objs, cam)      # o que precisa da câmera pronta (brilhos virados para ela)
        cena_crua(sc, cru)
    pinta(sc, cru, grande, P); reduz(grande, os.path.join(OUT, k + ".png"))
    print("OK %s em %.0f s" % (k, time.time() - t0))
