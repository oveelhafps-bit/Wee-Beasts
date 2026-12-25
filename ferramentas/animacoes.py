# Quadros de animação das feras, feitos com os MESMOS modelos de criaturas.py: anda (ou bate asa, pula, pulsa, rola), prepara o
# golpe, golpeia e termina o golpe, de frente e de costas. Cada fera vira duas folhas com contorno escuro (arte/feras/anim/<k>.png
# e <k>_costas.png) e duas linhas em jogo/quadros.gd com os recortes, no mesmo lugar e tamanho das imagens paradas.
# blender -b --factory-startup -P ferramentas/animacoes.py -- ferramentas/criaturas.py godot [chaves] [pasta das prévias]
# Uns 2 minutos para as 20. Depois: Godot --headless --path godot --import . (folha de fera nova: no .import, compress/mode=1,
# lossy_quality=0.9 e mipmaps/generate=true, como as outras). Pose nova: uma função a_<chave> aqui e as partes marcadas em criaturas.py.
# Pele 3D: com ferramentas/peles/<chave>.glb (modelo gerado da pintura pelo TripoSR, em ia_local/tres_d) e <chave>.json (juntas dos braços e
# pernas marcadas na figura de frente: [junta x, junta y, ponta x, ponta y, raio, 1 se o braço é colado ao tronco]), a folha sai desse modelo,
# movido pelas mesmas poses. Para a fera aparecer assim na partida, não pode haver pintura dela em godot/arte/feras/m.
# A pele do Pedregão foi reprovada pelo Junior em 25/12 (borrada e escura), então a pele só entra com PELES=1.
# PELE_COR=1 pinta os pesos dos membros na prévia, para conferir as juntas.
import bpy, sys, os, math, re, zlib, struct, tempfile
import numpy as np
from mathutils import Vector, Euler, Matrix, Quaternion, noise
ARGS = sys.argv[sys.argv.index("--") + 1:]
fonte = open(ARGS[0], encoding="utf-8").read(); sys.argv = ["x", "--", ""]
exec(compile(fonte[:fonte.index("for k, f in CRIATURAS.items():")], "criaturas_base", "exec"))
ANIMA = True
GODOT = os.path.abspath(ARGS[1]); SO = ARGS[2].split(",") if len(ARGS) > 2 and ARGS[2] else None; PREVIA = ARGS[3] if len(ARGS) > 3 else None
TMP = os.path.join(tempfile.gettempdir(), "feras_anim_%d.png" % os.getpid())
CASA = 60.0          # pontos por casa num celular comum (1080 de largura / 18 casas): a folha sai quase nesse tamanho
SS = 2               # desenha maior e reduz pela média
CONTORNO = 2.1       # grossura do contorno, em pontos da imagem parada de 256 (a mesma de converte_artes.gd)

# ---------------------------------------------------------------- poses
# Uma pose é {parte: q(...)}. A fera olha para -y e x cresce para a direita da imagem de frente. Ângulos em graus:
# rx > 0 inclina para a frente (numa perna, leva o pé para trás); ry > 0 tomba para a direita; rz > 0 vira o rosto para a direita.
def q(rx=0.0, ry=0.0, rz=0.0, x=0.0, y=0.0, z=0.0, s=1.0, sx=1.0, sy=1.0, sz=1.0, dobra=None, mira=None):
    """mira = (eixo da peça em repouso, para onde ela aponta no fim): vale por cima dos giros das partes mães"""
    return {"r": (rx, ry, rz), "m": (x, y, z), "e": (s * sx, s * sy, s * sz), "d": dobra, "a": mira}
def par(nome, rx=0.0, abre=0.0, vira=0.0, x=0.0, y=0.0, z=0.0, s=1.0, sx=1.0, sy=1.0, sz=1.0):
    """os dois lados espelhados: abre levanta para fora, vira torce para fora, x afasta do corpo"""
    return {nome + "_e": q(rx, abre, -vira, -x, y, z, s, sx, sy, sz), nome + "_d": q(rx, -abre, vira, x, y, z, s, sx, sy, sz)}
def mistura(a, b, t):
    """pose no meio do caminho entre duas (t de 0 a 1); as peças só de movimento ("x_") crescem do nada"""
    out = {}
    for nome in set(a) | set(b):
        nada = q(s=0) if nome.startswith("x_") else q(); pa, pb = a.get(nome) or nada, b.get(nome) or nada; perto = pb if t >= 0.5 else pa
        L = lambda u, w: tuple(u[i] + (w[i] - u[i]) * t for i in range(3))
        mira = perto["a"]
        if pa["a"] and pb["a"] and tuple(pa["a"][0]) == tuple(pb["a"][0]): mira = (pa["a"][0], tuple(Vector(pa["a"][1]).normalized().lerp(Vector(pb["a"][1]).normalized(), t)))
        out[nome] = {"r": L(pa["r"], pb["r"]), "m": L(pa["m"], pb["m"]), "e": L(pa["e"], pb["e"]), "d": perto["d"], "a": mira}
    return out
def extras(parado, prep, gol, seg):
    """poses a mais (25/12), na ordem que o jogo espera: meio do armar, meio do golpe, meio do assentar, volta, respiração e susto de quem apanha"""
    def com(base, **tudo): return {**base, "tudo": q(**tudo)} if "tudo" not in base else base
    return [mistura(parado, prep, 0.55), mistura(prep, gol, 0.6), mistura(gol, seg, 0.5), mistura(seg, parado, 0.55),
            com(parado, sz=1.045, sx=0.98, sy=0.98), com(parado, rx=-11, y=0.07, sz=0.9, sx=1.07, sy=1.07)]
def S(f): return math.sin(f * math.tau)
def C(f): return math.cos(f * math.tau)
def massa(sz): return dict(sz=sz, sx=1 / math.sqrt(sz), sy=1 / math.sqrt(sz))      # amassa ou estica sem perder volume
COSTAS = False
def v(frente, costas): return costas if COSTAS else frente      # pose diferente de costas: ali o golpe vai para longe da câmera
MEDE = {"amp": 0.0}      # maior passada usada no ciclo (o jogo tira daqui quantas casas a fera anda por ciclo)

def ginga(f, rola, bobe, z=0.0, **o):
    """corpo que tomba para o pé do chão e sobe e desce a cada passo"""
    return q(ry=-rola * S(f), z=z - bobe * C(2 * f), **o)

def pisada(f, amp, alto):
    """pé no ciclo f: metade do tempo no chão, indo para trás em linha reta; metade no ar, voltando para a frente"""
    f %= 1.0; MEDE["amp"] = max(MEDE["amp"], amp)
    if f < 0.5: return -amp + 4 * amp * f, 0.0
    k = (f - 0.5) * 2
    return amp * math.cos(math.pi * k), alto * math.sin(math.pi * k)
def perna(f, comp, amp, alto, **o):
    """perna dura que gira no quadril: o pé acompanha a pisada sem sair do chão"""
    y, z = pisada(f, amp, alto); ang = math.asin(max(-0.95, min(0.95, y / comp)))
    return q(rx=math.degrees(ang), z=z - comp * (1 - math.cos(ang)), **o)
def pata(f, amp, alto, ponta=25.0, **o):
    """pé solto (bolinha): só desliza e levanta, apontando a ponta para baixo no ar"""
    y, z = pisada(f, amp, alto); return q(rx=ponta * (z / alto if alto else 0), y=y, z=z, **o)
def onda(amp, f, fase=0.0, comp=1.0, junta=0.0):
    """tentáculo que ondula: quanto mais longe do pivô (para baixo), mais mexe"""
    def d(p):
        t = max(0.0, -p.z) / comp
        return Vector((p.x * (1 - junta * t) + amp * t * math.sin(f * math.tau - t * 3.2 + fase), p.y * (1 - junta * t) + 0.4 * amp * t * math.cos(f * math.tau - t * 3.2 + fase), p.z))
    return d
def pulo(f, mola=1.0):
    """quem anda aos pulos: (altura de 0 a 1, esticão). Encolhe no chão, sai esticado, voa e cai; a altura mesmo o jogo é que dá, sem degraus"""
    p = min(f, 1 - f)
    if p < 0.12: return 0.0, 1.0 - 0.24 * mola * math.cos(math.pi * p / 0.24)
    return math.sin(math.pi * (f - 0.12) / 0.76), 1.0 + 0.2 * mola * math.sin(math.pi * (p - 0.12) / 0.38)
def asada(f, cima, baixo, fecha=0.3):
    """batida de asa: em cima no 0, desce aberta, embaixo no 0.5, sobe meio recolhida"""
    return dict(abre=(cima + baixo) / 2 + (cima - baixo) / 2 * C(f), vira=-16 * S(f), sx=1 - fecha * max(0.0, -S(f)))

# n: quadros do ciclo; cadencia: teto de ciclos por segundo andando; laco: ciclos por segundo de quem se mexe parado (e não tem quadro parado);
# salto: altura do pulo e boia: sobe e desce de quem flutua, em unidades do Blender; dens: nitidez (1 = um ponto da folha por ponto do celular);
# guia: a parte que o olho segue (a cabeça). O jogo recebe onde ela está em cada quadro e a leva lisa de um para o outro, girando e esticando em
# volta do pé (mole: engorda quando encolhe; solta: flutua ou rola, então só muda de lugar)
A = {}
def fera(**info):
    def reg(f): A[f.__name__[2:]] = (f, info); return f
    return reg

@fera(n=8, cadencia=3.3, dens=1.15, guia="cabeca")
def a_fagulhas():
    def anda(f):
        # corre aos saltinhos, com a capa erguida: com ela no chão os pés sumiam e só se via a chama balançar
        p = {"corpo": ginga(f, 15, 0.08, z=0.12, rx=14), "cabeca": q(ry=7 * S(f), rz=-8 * C(f)), "pe_e": pata(f, 0.27, 0.24, 40, s=1.4), "pe_d": pata(f + 0.5, 0.27, 0.24, 40, s=1.4)}
        for i in range(5): p["fogo%d" % i] = q(rx=v(-24, -12), ry=17 * S(f + 0.12 * i), sz=1.05 + 0.18 * C(2 * f + 0.2 * i))
        return p
    prep = {"corpo": q(rx=v(-20, -4), y=v(0.1, 0), z=v(-0.04, 0.05), **massa(0.84)), "cabeca": q(rx=v(-10, 0)), "olhos": q(sz=0.6), "pe_e": q(y=-0.12), "pe_d": q(y=0.1)}
    for i in range(5): prep["fogo%d" % i] = q(rx=v(26, 6), ry=(-10, -30, 30, -22, 22)[i], sz=0.72, sx=1.15)
    gol = {"corpo": q(rx=v(34, 26), y=-0.42, z=v(0.2, 0.3), sz=1.12, sx=0.96), "cabeca": q(rx=-14, s=1.16), "x_boca": q(s=1.25), "olhos": q(z=0.06, sz=1.1), "pe_e": q(y=v(-0.2, -0.32), z=v(0.22, 0.42), rx=60), "pe_d": q(y=v(-0.12, -0.26), z=v(0.16, 0.36), rx=60)}
    for i in range(5): gol["fogo%d" % i] = q(rx=v(-52, -30), ry=(0, -18, 18, -8, 8)[i], sz=1.5, sx=1.05)
    seg = {"corpo": q(rx=16, y=-0.2, z=-0.04, **massa(0.8)), "cabeca": q(rx=4, s=1.06), "x_boca": q(sx=1.1, sz=0.45), "pe_e": q(y=-0.24), "pe_d": q(y=-0.06)}
    for i in range(5): seg["fogo%d" % i] = q(rx=10, ry=(6, -34, 34, -20, 20)[i], sz=1.15, sx=1.2)
    return anda, [prep, gol, seg]

@fera(n=12, cadencia=1.05, dens=0.7, guia="cabeca")
def a_pedregao():
    def anda(f):
        return {"corpo": ginga(f, 10, 0.08, z=0.05, rx=7, rz=-13 * C(f)), "cabeca": q(rx=-3 + 5 * C(2 * f), ry=5 * S(f), rz=10 * C(f)), "perna_e": perna(f, 0.55, 0.23, 0.36), "perna_d": perna(f + 0.5, 0.55, 0.23, 0.36),
                "braco_e": q(rx=30 * C(f) - 4, ry=6 + 6 * S(f)), "braco_d": q(rx=-30 * C(f) - 4, ry=-6 + 6 * S(f)), "punho_e": q(rx=-12 - 14 * C(f)), "punho_d": q(rx=-12 + 14 * C(f))}
    prep = {"corpo": q(rx=v(-15, -9), z=0.07, y=0.08), "cabeca": q(rx=v(-8, 2), z=0.02), "x_boca": q(s=1.1), "olhos": q(s=1.1), **par("braco", rx=-168, abre=-4), **par("punho", rx=-8, s=1.08), **par("perna", y=-0.05, sz=1.1)}
    gol = {"corpo": q(rx=v(36, 42), z=v(-0.16, -0.05), y=-0.2, sz=0.94), "cabeca": q(rx=-10, y=-0.04), "x_boca": q(s=1.25), "olhos": q(s=1.15), **par("braco", rx=-68, vira=v(4, 46), s=1.06), **par("punho", rx=v(-4, 14), s=1.26), **par("perna", x=0.08, y=0.08)}
    seg = {"corpo": q(rx=v(22, 26), z=-0.05, y=-0.1), "cabeca": q(rx=-14), "x_boca": q(s=0.8), **par("braco", rx=v(-44, -52), abre=v(22, 10), vira=v(0, 40)), **par("punho", rx=-14, s=1.12), **par("perna", x=0.05, y=0.04)}
    return anda, [prep, gol, seg]

@fera(n=12, cadencia=1.25, dens=0.82, guia="corpo")
def a_nevasco():
    def anda(f):
        return {"corpo": ginga(f, 10, 0.06, z=0.04, rx=5, rz=-13 * C(f)), "cabeca": q(rx=-2 + 5 * C(2 * f), ry=6 * S(f), rz=11 * C(f)), "queixo": q(z=-0.03 + 0.03 * C(2 * f)), "perna_e": perna(f, 0.5, 0.29, 0.28), "perna_d": perna(f + 0.5, 0.5, 0.29, 0.28),
                "braco_e": q(rx=30 * C(f) + 2, ry=5 + 6 * S(f), z=0.06 * max(0, -S(f))), "braco_d": q(rx=-30 * C(f) + 2, ry=-5 + 6 * S(f), z=0.06 * max(0, S(f))), "punho_e": q(rx=-8 - 10 * C(f)), "punho_d": q(rx=-8 + 10 * C(f))}
    prep = {"corpo": q(rx=v(-16, -10), z=0.04, sz=1.05), "cabeca": q(rx=v(-14, 0), z=0.03), "queixo": q(z=-0.17, rx=14), "x_goela": q(), "olhos": q(s=1.5), **par("braco", rx=v(-24, 0), abre=122, z=0.04), **par("punho", abre=16, s=1.1), **par("perna", x=0.06, z=0.06, sz=1.16)}
    gol = {"corpo": q(rx=v(30, 24), z=v(-0.3, -0.16), y=-0.12, sx=1.1, sy=1.05, sz=0.9), "cabeca": q(rx=-16, y=-0.06), "queixo": q(z=-0.2, rx=16), "x_goela": q(sz=1.2), "olhos": q(s=1.5), **par("braco", rx=v(-48, -30), abre=v(40, 50), x=0.05), **par("punho", abre=10, s=1.24), **par("perna", x=0.18, y=0.12)}
    seg = {"corpo": q(rx=16, z=-0.14, y=-0.06, sx=1.04), "cabeca": q(rx=-10), "queixo": q(z=-0.06), **par("braco", rx=-30, abre=32), **par("punho", s=1.08), **par("perna", x=0.1, y=0.05)}
    return anda, [prep, gol, seg]

@fera(n=10, cadencia=1.75, salto=0.4, dens=1.0, guia="corpo", mole=True)
def a_faiscol():
    def anda(f):
        h, e = pulo(f); sobe = S(f)      # subindo (+) ou caindo (-)
        p = {"corpo": q(rx=10 - 12 * sobe, **massa(e)), "barriga": q(z=0.03 * h), **par("pe", rx=58 * h, y=0.1 * h + 0.2 * max(0, sobe) - 0.16 * max(0, -sobe), z=-0.02 * h, x=0.03 * h), **par("mao", rx=-34 * h + 18, abre=40 * h, z=0.02), **par("olho", z=-0.03 + 0.06 * h)}
        for i in range(3): p["raio%d" % i] = q(rx=-18 * h, sz=0.85 + 0.35 * h)
        return p
    prep = {"corpo": q(rx=v(-10, -4), y=0.05, **massa(0.78)), "barriga": q(s=1.08), **par("mao", rx=30, abre=-6, y=0.06), **par("olho", z=-0.05), **par("palpebra", z=-0.07, sz=1.2)}
    for i in range(3): prep["raio%d" % i] = q(s=0.62)
    gol = {"corpo": q(rx=-5, y=-0.08, z=0.05, **massa(1.14)), "barriga": q(z=-0.09, sz=0.92), "x_boca": q(s=1.15), **par("mao", rx=-16, abre=112, x=0.05, z=0.1, s=1.25), **par("olho", z=0.1, s=1.22), **par("tedio", s=0), **par("x_pupila", s=0.9), **par("palpebra", z=0.12, y=0.1, s=0.55), **par("pe", x=0.08, rx=-6)}
    for i in range(3): gol["raio%d" % i] = q(sz=2.0, sx=1.7, sy=1.5, rx=-6, ry=(-24, 0, 24)[i])
    seg = {"corpo": q(rx=4, **massa(0.9)), "x_boca": q(sx=0.7, sz=0.5), **par("mao", rx=-24, abre=48, s=1.08), **par("olho", s=1.06), **par("tedio", s=0), **par("x_pupila", s=0.8), **par("palpebra", z=0.05)}
    for i in range(3): seg["raio%d" % i] = q(sz=1.35, sx=1.35, sy=1.2, ry=(-12, 0, 12)[i])
    return anda, [prep, gol, seg], {**par("palpebra", z=-0.13, y=-0.1, sz=1.75, s=1.03), **par("tedio", z=-0.12, y=-0.035)}

@fera(n=8, laco=0.75, guia="copa")
def a_espinheiro():
    def anda(f):      # plantada: a copa balança com o vento e respira
        p = {"corpo": q(ry=2.5 * S(f), sz=1 + 0.02 * C(f)), "copa": q(ry=4 * S(f - 0.12), sx=1 + 0.03 * C(f), sy=1 + 0.03 * C(f), sz=1 - 0.04 * C(f)), "braco_e": q(rx=-6 * S(f), ry=5 + 6 * S(f - 0.1)), "braco_d": q(rx=6 * S(f), ry=-5 + 6 * S(f - 0.1))}
        for i in range(14): p["folha%d" % i] = q(s=1 + 0.05 * S(f + i * 0.29))
        return p
    prep = {"corpo": q(rx=-9, **massa(0.92)), "copa": q(z=-0.1, rx=-8, sx=0.8, sy=0.8, sz=0.92), "olhos": q(sz=0.55), **par("braco", rx=38, abre=-8)}
    gol = {"corpo": q(rx=v(9, 4), sz=1.06), "copa": q(z=0.06, rx=v(8, -4), s=1.14), "olhos": q(s=1.4), "boca": q(s=0), "x_boca": q(s=1.15), **par("braco", rx=v(-34, -10), abre=92, s=1.1)}
    for i in range(13): gol["x_espinho%d" % i] = q(s=1.2)
    seg = {"corpo": q(rx=4, sz=0.97), "copa": q(z=-0.02, rx=3, sx=1.07, sy=1.07, sz=0.93), "boca": q(s=0), "x_boca": q(s=0.7), "olhos": q(s=1.1), **par("braco", rx=-24, abre=44)}
    for i in range(13): seg["x_espinho%d" % i] = q(s=0.62)
    return anda, [prep, gol, seg]

@fera(n=10, cadencia=2.6, guia="cabeca")
def a_javabrasa():
    def anda(f):
        return {"corpo": ginga(f, 7, 0.06, z=0.02, rx=17, rz=-13 * C(f)), "cabeca": q(rx=-12 + 3 * C(2 * f), ry=5 * S(f), rz=10 * C(f)), "perna_e": perna(f, 0.45, 0.33, 0.24), "perna_d": perna(f + 0.5, 0.45, 0.33, 0.24),
                "braco_e": q(rx=54 * C(f) - 16, ry=14), "braco_d": q(rx=-54 * C(f) - 16, ry=-14), **par("asa", rx=-8, abre=8 + 18 * C(2 * f + 0.15), vira=-14), "cauda": q(rz=24 * S(f), rx=-8 * C(2 * f))}
    prep = {"corpo": q(rx=v(-15, -8), z=0.05, y=0.06), "cabeca": q(rx=v(-6, 2)), **par("braco", rx=34, abre=122, s=1.25), **par("asa", abre=40, s=1.18), "cauda": q(rx=v(-26, 8), rz=16), **par("perna", rx=-8)}
    gol = {"corpo": q(rx=v(33, 14), z=-0.06, y=v(-0.3, -0.12)), "cabeca": q(rx=v(-18, -4), s=1.08), "x_boca": q(s=1.12), **par("braco", rx=v(-78, -62), abre=v(-16, 0), vira=v(0, 44), s=1.32), **par("asa", rx=16, abre=v(-34, 20), vira=-20, s=1.14), "cauda": q(rx=v(38, 20), rz=16), "perna_e": q(rx=v(-34, -26), z=-0.03), "perna_d": q(rx=v(36, 16), z=-0.03)}
    seg = {"corpo": q(rx=v(22, 12), z=-0.09, y=v(-0.18, -0.08)), "cabeca": q(rx=v(-8, 0)), "x_boca": q(sz=0.55, sx=0.9), **par("braco", rx=v(-14, -30), abre=v(-26, 10), vira=v(0, 24), s=1.16), **par("asa", abre=-14, vira=-10), "cauda": q(rx=14, rz=-14), "perna_e": q(rx=-18), "perna_d": q(rx=18)}
    return anda, [prep, gol, seg]

@fera(n=10, laco=2.3, boia=0.1, guia="corpo", solta=True)
def a_cinzalada():
    def anda(f):
        return {"corpo": q(rx=6 + 5 * S(f)), **par("asa", **asada(f, 42, -50)), **par("pe", rx=-14 - 14 * S(f)), "fogo": q(rx=v(-10, 6), sz=1 + 0.18 * S(f), ry=8 * C(f)), "focinho": q(s=1 + 0.03 * S(f))}
    prep = {"corpo": q(rx=v(-26, -10), z=0.05, y=0.12, **massa(0.93)), **par("asa", abre=56, vira=v(-20, 0), s=1.08), "focinho": q(s=0.86), "fogo": q(rx=v(26, 0), sz=0.75), **par("pe", rx=20)}
    gol = {"corpo": q(rx=22, z=-0.05, y=-0.26, s=1.05), **par("asa", rx=v(-20, 0), abre=v(-30, -6), vira=v(36, 14), s=1.14), "focinho": q(s=1.28, y=-0.04), "presas": q(z=0.07, y=-0.12, s=1.5), "x_goela": q(s=1.15, y=-0.12), "fogo": q(rx=v(-34, -12), sz=1.8, sx=1.2, sy=1.2), **par("pe", rx=-50)}
    seg = {"corpo": q(rx=8, z=-0.05, y=-0.08), **par("asa", abre=-46, vira=8), "focinho": q(s=1.08), "presas": q(z=0.02, y=-0.05, s=1.15), "x_goela": q(s=0.6, y=-0.05), "fogo": q(rx=-10, sz=1.25), **par("pe", rx=-20)}
    return anda, [prep, gol, seg]

@fera(n=8, laco=1.6, dens=1.0, guia="topo")
def a_fornalha():
    def anda(f):      # o fogo tremula, a boca pulsa e o corpo bufa
        i = int(round(f * 4)) % 4
        return {"corpo": q(sz=1 + 0.018 * S(f), sx=1 - 0.012 * S(f)), "topo": q(z=0.012 * S(f), rz=1.5 * C(f)), "fogo": q(ry=(9, -12, 6, -8)[i], sz=(1.0, 1.22, 0.9, 1.12)[i], sx=(1.0, 0.92, 1.1, 0.96)[i]), "boca": q(sx=1 + 0.05 * S(f), sz=1 + 0.09 * S(f)), **par("argola", rx=8 * S(f))}
    prep = {"corpo": q(rz=v(0, 10), **massa(0.86)), "topo": q(z=-0.05, rx=-8), "aba": q(z=-0.06), "fogo": q(s=0.55), "boca": q(sx=0.62, sz=0.45), **par("argola", rx=-26)}
    gol = {"corpo": q(rx=5, y=-0.05, rz=v(0, -48), **massa(1.12)), "topo": q(z=0.06, rx=9),      # de costas o corpo gira no tiro, para a boca acesa aparecer do lado
            "aba": q(z=0.1, rx=-8), "fogo": q(sz=2.0, sx=1.3, sy=1.3), "boca": q(sx=1.3, sz=1.35, y=-0.02), "grade": q(sx=1.45, sz=1.2, y=-0.04), "x_jorro": q(s=1.1), **par("argola", rx=40, abre=26)}
    seg = {"corpo": q(rz=v(0, -20), **massa(0.95)), "topo": q(z=-0.01), "aba": q(z=0.03), "fogo": q(sz=1.4, ry=12), "boca": q(sx=1.12, sz=1.1), "grade": q(sx=1.15), "x_jorro": q(s=0.6, sy=0.5), **par("argola", rx=-16, abre=8)}
    return anda, [prep, gol, seg]

@fera(n=10, cadencia=2.3, dens=1.1, guia="cabeca")
def a_coralina():
    def anda(f):
        return {"braco_e": q(rx=22 * S(f), rz=6 * C(f)), "braco_d": q(rx=-22 * S(f), rz=-6 * C(f)), "corpo": ginga(f, 9, 0.05, z=0.03, rx=3, rz=-9 * C(f)), "cabeca": q(ry=6 * S(f - 0.1), rz=6 * C(f), rx=4 * C(2 * f)), "pe_e": pata(f, 0.2, 0.18), "pe_d": pata(f + 0.5, 0.2, 0.18), "guelra_e": q(ry=-15 * C(2 * f + 0.3), rz=6 * S(f)), "guelra_d": q(ry=15 * C(2 * f + 0.3), rz=6 * S(f)), "cauda": q(rz=30 * S(f + 0.1))}
    prep = {"braco_e": q(rx=-32, ry=-14), "braco_d": q(rx=-32, ry=14), "corpo": q(rx=v(-9, -4), y=0.04, sz=1.03), "cabeca": q(rx=v(-20, -12), y=0.07, sx=1.12, sz=1.08), "boca": q(sx=0.55, sz=1.6), **par("guelra", abre=-26, vira=-24), "cauda": q(rx=v(-12, 0), rz=-22), **par("olho", sz=0.55), **par("pe", y=-0.05)}
    gol = {"braco_e": q(rx=48, ry=18), "braco_d": q(rx=48, ry=-18), "corpo": q(rx=13, y=-0.12), "cabeca": q(rx=v(12, 20), y=-0.16, z=v(0, 0.05), sx=0.95, sz=1.04), "boca": q(s=0), "x_boca": q(s=1.25), "x_agua": v(q(s=1.35, y=-0.05), q(s=1.8, y=-0.35, z=0.78)), **par("guelra", abre=30, vira=v(30, 0), s=1.4), **par("olho", s=1.1), "cauda": q(rx=v(8, -28), rz=26), "pe_e": q(y=-0.16), "pe_d": q(y=0.06)}
    seg = {"braco_e": q(rx=14), "braco_d": q(rx=14), "corpo": q(rx=3, y=-0.04, sz=0.97), "cabeca": q(rx=-7, y=-0.02), "boca": q(s=0), "x_boca": q(s=0.7), **par("guelra", abre=8, vira=8, s=1.12), "cauda": q(rx=6, rz=-10), "pe_e": q(y=-0.08), "pe_d": q(y=0.04)}
    return anda, [prep, gol, seg], par("olho", sz=0.14, sx=1.15)

@fera(n=10, cadencia=1.5, laco=1.1, boia=0.12, dens=1.1, guia="corpo", mole=True)
def a_orvalha():
    def anda(f):      # pulsa: fecha o sino e sobe, abre e desce devagar, com os tentáculos atrasados
        k = 0.5 - 0.5 * C(f)      # 0 aberto, 1 fechado
        p = {"corpo": q(sx=1.1 - 0.2 * k, sy=1.1 - 0.2 * k, sz=0.88 + 0.26 * k), "olhos": q(z=0.02 * k)}
        for i in range(7): p["tent%d" % i] = q(dobra=onda(0.2, f - 0.3, i * 0.9, 0.85, junta=0.55 * (0.5 - 0.5 * C(f - 0.2)) - 0.15), sz=0.96 + 0.08 * k)
        for i in range(5): p["gota%d" % i] = q(z=0.1 * S(f + i * 0.21), x=0.03 * C(f + i * 0.21))
        return p
    prep = {"corpo": q(z=0.05, rx=v(-9, 0), sx=1.2, sy=1.2, sz=0.76), "olhos": q(sz=0.6)}
    for i in range(7): prep["tent%d" % i] = q(sz=0.62, dobra=onda(0.24, 0.1, i * 0.9, 0.85, junta=-0.55))
    for i in range(5): prep["gota%d" % i] = q(z=-0.16, x=(0.24, 0.12, 0, -0.12, -0.24)[i], s=1.3)
    gol = {"corpo": q(z=0.12, rx=v(14, 6), y=-0.1, sx=0.83, sy=0.83, sz=1.24), "olhos": q(s=1.15), "x_luz": q(s=0.95, z=-0.02)}
    for i in range(7): ang = i / 7 * math.tau; gol["tent%d" % i] = q(rx=-38 * math.sin(ang), ry=-46 * math.cos(ang), sz=1.1, dobra=onda(0.1, 0.3, i * 0.9, 0.85))
    for i in range(5): gol["gota%d" % i] = q(z=0.24, x=(-0.2, -0.1, 0, 0.1, 0.2)[i], s=1.7)
    seg = {"corpo": q(z=0.04, rx=4, sx=1.05, sy=1.05, sz=0.93)}
    for i in range(7): ang = i / 7 * math.tau; seg["tent%d" % i] = q(rx=-14 * math.sin(ang), ry=-18 * math.cos(ang), dobra=onda(0.22, 0.55, i * 0.9, 0.85))
    for i in range(5): seg["gota%d" % i] = q(z=0.1, x=(-0.08, -0.04, 0, 0.04, 0.08)[i], s=1.2)
    return anda, [prep, gol, seg]

def gosmento(coroa):
    def anda(f):
        h, e = pulo(f, 1.35)
        p = {"corpo": q(rx=9 * S(f), **massa(e)), "olhos": q(z=0.04 * h - 0.02), "poca": q(s=1.3 if h == 0 else 0), "boca": q(z=0.02 * h)}
        if coroa: p["coroa"] = q(z=0.05 * (0.5 - h) * (1 if f > 0.5 else -0.4), rx=-12 * S(f))
        return p
    prep = {"corpo": q(rx=v(-13, -4), y=0.08, **massa(0.68)), "olhos": q(sz=0.62, z=0.03, s=v(1, 0)), "boca": q(sx=0.7), "poca": q(s=1.5)}
    gol = {"corpo": q(rx=v(36, 22), y=v(-0.2, -0.3), z=v(0.12, 0.2), **massa(1.32)), "olhos": q(z=0.07, s=1.12), "boca": q(s=0), "x_boca": q(s=1.6, sz=1.2), "poca": q(s=0)}
    seg = {"corpo": q(rx=9, y=-0.14, **massa(0.62)), "olhos": q(z=0.05, sz=1.1, s=v(1, 0)), "boca": q(s=0), "x_boca": q(sx=1.1, sz=0.6), "poca": q(s=1.9)}
    if coroa: prep["coroa"] = q(z=-0.05, rx=16); gol["coroa"] = q(z=-0.02, rx=v(-34, -14), sz=1.25); seg["coroa"] = q(z=0.05, rx=10)
    return anda, [prep, gol, seg]
@fera(n=10, cadencia=1.7, salto=0.34, guia="corpo", mole=True)
def a_bolhuda(): return gosmento(True)
@fera(n=10, cadencia=2.3, salto=0.34, dens=1.1, guia="corpo", mole=True)
def a_bolhinha(): return gosmento(False)

@fera(n=10, cadencia=2.0, dens=1.1, guia="chapeu")
def a_cogumago():
    def anda(f):
        return {"corpo": ginga(f, 11, 0.06, z=0.05, rx=5, rz=-10 * C(f)), "chapeu": q(ry=10 * S(f - 0.12), rx=v(-4, 2) + 5 * C(2 * f + 0.2), z=0.03 * C(2 * f + 0.25)), "ponta": q(ry=18 * S(f - 0.22), rx=-10),
                "cajado": q(rx=-22 * C(f), z=0.14 * max(0.0, S(f)), y=0.04 * C(f), x=0.06), "mao_e": q(rx=34 * C(f), z=0.04), "barba": q(rx=-7 * C(2 * f)), "olhos": q(s=v(1, 0))}
    prep = {"corpo": q(rx=v(-13, -6), y=0.06, z=0.02), "chapeu": q(rx=v(-5, 0), z=-0.01), "ponta": q(rx=-24, ry=-10), "cajado": q(rx=-10, ry=16, x=0.2, z=0.62), "esporo": q(s=0), "x_magia": q(s=1.1), "mao_e": q(rx=-60, z=0.12, x=-0.08), "barba": q(rx=14), "olhos": q(s=v(1.1, 0))}
    for i in range(4): prep["x_esporo%d" % i] = q(s=0.8)
    gol = {"corpo": q(rx=v(-4, 14), y=v(-0.2, -0.12), sz=v(1.1, 1.04)), "chapeu": q(rx=v(-22, 6), z=v(0.05, -0.06)), "ponta": q(rx=v(-30, 10), ry=14), "cajado": v(q(rx=46, ry=8, y=-0.3, x=0.2, z=0.3), q(rx=6, ry=22, y=-0.3, x=0.42, z=0.62)), "esporo": q(s=0), "x_magia": q(s=1.9), "mao_e": v(q(rx=-70, z=0.22, x=-0.14), q(rx=30, y=0.1, x=-0.1, z=0.1)), "barba": q(rx=v(-34, -26)), "olhos": q(s=v(1.45, 0))}
    for i in range(4): gol["x_esporo%d" % i] = q(s=1.5, x=0.12 * math.cos(i / 4 * math.tau + 0.5), z=0.12 * math.sin(i / 4 * math.tau + 0.5))
    seg = {"corpo": q(rx=v(2, 9), y=-0.05, sz=0.96), "chapeu": q(rx=v(-9, 8), z=v(-0.02, -0.05)), "ponta": q(rx=20, ry=26), "cajado": v(q(rx=24, ry=-14, y=-0.12, z=0.05), q(rx=4, ry=12, x=0.2, z=0.22)), "esporo": q(s=0), "x_magia": q(s=0.9), "mao_e": q(rx=10, x=-0.05), "barba": q(rx=-8), "olhos": q(s=v(1, 0))}
    return anda, [prep, gol, seg]

@fera(n=8, cadencia=3.2, dens=1.15, guia="chapeu")
def a_cogulinhos():
    def anda(f):
        return {"corpo": ginga(f, 12, 0.05, z=0.05, rx=9, rz=-8 * C(f)), "chapeu": q(ry=10 * S(f - 0.1), rx=v(-6, 0) + 4 * C(2 * f), z=0.05 * C(2 * f + 0.2)), "perna_e": pata(f, 0.24, 0.18, 40), "perna_d": pata(f + 0.5, 0.24, 0.18, 40), "braco_e": q(rx=62 * C(f) - 20, ry=22), "braco_d": q(rx=-62 * C(f) - 20, ry=-22)}
    prep = {"corpo": q(rx=v(-19, -8), y=0.08, **massa(0.9)), "chapeu": q(rx=v(-10, -4), z=0.02), **par("braco", rx=66, abre=v(30, 60)), "perna_e": q(y=-0.14), "perna_d": q(y=0.1)}
    gol = {"corpo": q(rx=v(22, 26), y=-0.34, z=0.14, sz=1.08), "chapeu": q(rx=v(3, 10), z=v(0.07, -0.02), s=1.14), "x_boca": q(s=1.5), **par("braco", rx=60, abre=74, s=1.2), "perna_e": q(rx=56, y=-0.16, z=0.16), "perna_d": q(rx=70, y=-0.08, z=0.22)}
    seg = {"corpo": q(rx=14, y=-0.12, **massa(0.84)), "chapeu": q(rx=v(-14, -4), z=0.1), "x_boca": q(sx=1.0, sz=0.5), **par("braco", rx=-20, abre=54), "perna_e": q(y=-0.18), "perna_d": q(y=-0.02)}
    return anda, [prep, gol, seg]

@fera(n=8, laco=3.2, boia=0.08, dens=1.1, guia="cabeca", solta=True)
def a_zunivolt():
    def anda(f):
        return {"corpo": q(rx=7 + 4 * S(f)), "cabeca": q(rx=v(-5, 0) - 3 * S(f), z=0.02 * C(f)), **par("asa", s=1.1, x=0.05, **asada(f, 40, -54, 0.22)), **par("raio", rx=20 * S(f), sz=1 + 0.2 * C(2 * f)), **par("pe", rx=-20 - 12 * S(f)), **par("tufo", abre=6 * C(f))}
    prep = {"corpo": q(rx=v(-15, -6), z=0.05, **massa(0.9)), "cabeca": q(rx=8, z=-0.07), **par("asa", abre=56, vira=-12, s=1.14, x=0.06), **par("tufo", abre=-22, sz=0.75), **par("pe", rx=24), **par("raio", s=0.6)}
    gol = {"corpo": q(rx=15, z=0.06, y=-0.14, sz=1.07), "cabeca": q(rx=v(-9, -4), z=0.04, s=1.1), "bico": q(s=1.7, z=-0.02), **par("asa", rx=v(-14, 0), abre=6, vira=v(20, 8), s=1.28, x=0.05), **par("tufo", abre=14, sz=1.7, sx=1.6, sy=1.6), **par("raio", s=1.6), **par("pe", rx=-56, s=1.2)}
    seg = {"corpo": q(rx=5, z=-0.05, y=-0.04), "cabeca": q(rx=-2, s=1.03), "bico": q(s=1.2), **par("asa", abre=-48, vira=8, s=1.12, x=0.04), **par("tufo", sz=1.25, sx=1.2), **par("raio", s=1.2), **par("pe", rx=-26)}
    return anda, [prep, gol, seg]

@fera(n=4, laco=7.0, boia=0.03, dens=1.25, guia="corpo", solta=True)
def a_zangao():
    def anda(f):
        return {"corpo": q(rx=5 + 3 * S(f)), **par("asa", abre=26 + 40 * C(f), vira=-10 * S(f), sx=1.12, sz=1.1), "antena_e": q(rx=8 * S(f)), "antena_d": q(rx=-8 * S(f)), "ferrao": q(rx=6 * S(f))}
    prep = {"corpo": q(rx=v(-24, -10), z=0.08, y=0.12, sy=0.92), "cabeca": q(rx=14), **par("asa", abre=56, s=1.15), **par("antena", rx=-34), "ferrao": q(s=0.8)}
    gol = {"corpo": q(rx=v(-96, -70), z=0.14, y=v(-0.2, -0.3), sy=1.12), "cabeca": q(rx=v(58, 48), z=0.06), **par("asa", rx=v(84, 62), abre=34, s=1.25), **par("antena", rx=30), "ferrao": q(s=2.3, y=0.06)}
    seg = {"corpo": q(rx=v(-52, -34), z=0.06, y=-0.08), "cabeca": q(rx=34), **par("asa", rx=44, abre=10, s=1.1), **par("antena", rx=14), "ferrao": q(s=1.5)}
    return anda, [prep, gol, seg], None

@fera(n=8, laco=1.1, guia="anel3")
def a_colmeia():
    def anda(f):      # os favos respiram um depois do outro e a bobina estala
        i = int(round(f * 4)) % 4
        p = {"corpo": q(ry=1.5 * S(f)), "bobina": q(ry=5 * S(f), sz=1 + 0.05 * C(f)), "raios": q(rz=(0, 40, 10, -35)[i], s=(1.0, 1.25, 0.8, 1.15)[i])}
        for j in range(5): t = 1 + 0.045 * S(f - j * 0.16); p["anel%d" % j] = q(sx=t, sy=t)
        return p
    prep = {"corpo": q(**massa(0.86)), "porta": q(s=0.72, y=-0.06), "olhos": q(sz=0.4, y=-0.07), "bobina": q(z=-0.08), "raios": q(s=0.55)}
    for j in range(5): t = (1.04, 1.12, 1.16, 1.1, 1.0)[j]; prep["anel%d" % j] = q(sx=t, sy=t)
    gol = {"corpo": q(rx=5, **massa(1.13)), "porta": q(s=1.65, y=-0.02), "olhos": q(s=1.2, z=0.05), "bobina": q(z=0.04, sz=1.15), "raios": q(s=2.0)}
    for j in range(5): t = (1.12, 0.98, 0.94, 0.96, 0.98)[j]; gol["anel%d" % j] = q(sx=t, sy=t)
    seg = {"corpo": q(**massa(0.95)), "porta": q(s=1.25), "olhos": q(s=1.05), "raios": q(s=1.35, rz=30)}
    return anda, [prep, gol, seg]

@fera(n=10, cadencia=2.1, guia="casco")
def a_cascudo():
    def anda(f):
        # de costas o casco tapava quase tudo: ali o pescoço vai esticado para cima, o casco ginga e as patas de trás levantam mais
        return {"corpo": ginga(f, 7, 0.04, z=0.03, rx=1 + 2 * C(2 * f), rz=-6 * C(f)), "cabeca": q(y=v(-0.07, -0.22) + 0.08 * C(2 * f), z=v(0, 0.3) + 0.03 * S(2 * f), rz=8 * C(f), rx=4 * S(2 * f)), "x_pescoco": q(rx=v(0, -28), sy=v(1, 1.15)), "casco": q(ry=v(3, 7) * S(f - 0.12)),
                "pata_ef": pata(f, 0.22, 0.2, 20), "pata_dt": pata(f + 0.06, 0.22, v(0.18, 0.3), 20), "pata_df": pata(f + 0.5, 0.22, 0.2, 20), "pata_et": pata(f + 0.56, 0.22, v(0.18, 0.3), 20)}
    prep = {"corpo": q(rx=v(-13, -8), y=0.12, z=-0.02), "cabeca": q(y=0.3, rx=6, s=0.9), "casco": q(rx=-3, z=0.02), "pata_ef": q(y=-0.08), "pata_df": q(y=-0.08), "pata_et": q(y=0.04), "pata_dt": q(y=0.04)}
    gol = {"corpo": q(rx=v(11, 12), y=-0.2, z=0.05), "x_pescoco": q(rx=v(0, -40), sy=v(1.35, 1.9), y=0.02), "cabeca": q(y=v(-0.52, -0.62), z=v(0.08, 0.72), rx=v(-14, 10), s=v(1.22, 1.35)), "boca": q(s=0), "x_boca": q(s=1.15), "casco": q(rx=4), "pata_ef": q(y=-0.28, z=0.1, rx=-20), "pata_df": q(y=-0.24, z=0.05, rx=-20), "pata_et": q(y=-0.08, z=0.02), "pata_dt": q(y=-0.08, z=0.02)}
    seg = {"corpo": q(rx=4, y=-0.08, z=-0.03, sz=0.95), "x_pescoco": q(rx=v(0, -30), sy=v(1, 1.2)), "cabeca": q(y=v(-0.2, -0.3), z=v(-0.04, 0.34), rx=9, s=1.08), "boca": q(s=0), "x_boca": q(sx=0.9, sz=0.45), "pata_ef": q(y=-0.14), "pata_df": q(y=-0.12), "pata_et": q(y=-0.02), "pata_dt": q(y=-0.02)}
    return anda, [prep, gol, seg]

@fera(n=12, cadencia=1.0, guia="corpo", solta=True)
def a_rolapedra():
    def anda(f):
        p = {"corpo": q(rx=360 * f)}
        for i in range(2): t = (f * 2 + i * 0.5) % 1; p["po%d" % i] = q(s=0.6 + 1.0 * t, y=0.05 + 0.3 * t, z=0.14 * t, x=0.05 * i)
        for i in (0, 1, 2): t = (f * 2 + i * 0.37) % 1; p["x_po%d" % i] = q(s=0.5 + 0.6 * t, y=0.25 * t, z=0.14 * t)
        return p
    prep = {"corpo": q(rx=-24, z=0.5, s=0.98), "po0": q(s=0.7), "po1": q(s=0.7)}
    gol = {"corpo": q(rx=16, z=-0.07, y=-0.06, sx=1.14, sy=1.12, sz=0.84), **{"x_po%d" % i: q(s=1.2) for i in range(8)}, "po0": q(s=1.2), "po1": q(s=1.2)}
    seg = {"corpo": q(rx=6, z=0.12, y=-0.03, sz=1.05, sx=0.97), **{"x_po%d" % i: q(s=0.85, x=0.26 * math.cos(i / 8 * math.tau + 0.35), y=0.22 * math.sin(i / 8 * math.tau + 0.35), z=0.1) for i in range(8)}}
    return anda, [prep, gol, seg]

LAMINA = (-0.247, 0.0, 0.969)      # para onde a espada do Dentuço aponta em repouso
@fera(n=10, cadencia=2.9, dens=1.1, guia="cabeca")
def a_dentuco():
    def anda(f):
        return {"corpo": ginga(f, 7, 0.05, z=0.03, rx=13, rz=-12 * C(f)), "cabeca": q(rx=-9 + 4 * C(2 * f), ry=5 * S(f), rz=9 * C(f)), "elmo": q(z=0.035 * C(2 * f + 0.25), rx=-3 * C(2 * f)), "perna_e": perna(f, 0.35, 0.28, 0.2), "perna_d": perna(f + 0.5, 0.35, 0.28, 0.2),
                "braco_e": q(rx=34 * C(f) - 14, ry=16), "braco_d": q(rx=-30 * C(f) - 10, ry=-30), "espada": q(mira=(LAMINA, (0.42 + 0.1 * S(f), 0.12 * C(f) - v(0.1, -0.1), 0.9)), s=1.1)}
    prep = {"corpo": q(rx=v(-10, -4), rz=22, y=0.05, z=0.02), "cabeca": q(rx=3, rz=-20), "braco_d": q(ry=-126), "espada": q(mira=(LAMINA, (0.3, 0.15, 0.94)), s=1.3), "braco_e": q(rx=-46, ry=10), "perna_e": q(rx=-24), "perna_d": q(rx=20)}
    gol = {"corpo": q(rx=v(22, 16), rz=-38, y=v(-0.24, -0.12)), "cabeca": q(rx=v(-14, -6), rz=28, s=1.05), "x_boca": q(), "braco_d": q(rx=-58, rz=-52, s=1.15), "espada": q(mira=(LAMINA, v((-0.92, -0.3, -0.24), (-0.95, -0.2, 0.2))), s=1.4), "x_rastro": q(), "braco_e": q(rx=44, ry=34), "perna_e": q(rx=30), "perna_d": q(rx=-36)}
    seg = {"corpo": q(rx=16, rz=-30, y=v(-0.16, -0.08)), "cabeca": q(rx=-8, rz=22), "braco_d": q(rx=-40, rz=-60, s=1.1), "espada": q(mira=(LAMINA, v((-0.78, -0.25, -0.57), (-0.9, -0.2, -0.35))), s=1.25), "braco_e": q(rx=22, ry=24), "perna_e": q(rx=20), "perna_d": q(rx=-24)}
    return anda, [prep, gol, seg], None

# ---------------------------------------------------------------- montagem e pose
class Boneco:
    """liga cada peça ao vazio da sua parte, para girar, mover e esticar em volta do pivô"""
    def __init__(self):
        self.v = {}; self.o = {}; self.base = {}; self.dobrados = set(); self.meio = {}
        col = bpy.context.scene.collection
        for nome in PARTES: self.v[nome] = bpy.data.objects.new("P_" + nome, None); col.objects.link(self.v[nome]); self.o[nome] = []
        self.mae = {nome: (m if m in self.v else "tudo") for nome, (_, m) in PARTES.items()}
        for nome in PARTES:
            if nome != "tudo": self.v[nome].parent = self.v[self.mae[nome]]
        for o in list(bpy.context.scene.objects):
            if o.type not in ('MESH', 'CURVE') or o.get("pele"): continue
            nome = o["parte"]; cantos = [o.matrix_world @ Vector(c) for c in o.bound_box]; self.meio.setdefault(nome, []).extend(cantos)
            o.parent = self.v[nome]; o.matrix_parent_inverse = Matrix.Translation(-PARTES[nome][0]); self.o[nome].append(o)
            pts = [w.co.copy() for w in o.data.vertices] if o.type == 'MESH' else [b.co.copy() for sp in o.data.splines for b in sp.bezier_points]
            self.base[o.name] = (o.matrix_basis.copy(), pts)
    def entorta(self, o, f, piv):
        m, pts = self.base[o.name]; mi = m.inverted(); novos = [mi @ (f((m @ c) - piv) + piv) for c in pts] if f else pts
        for w, c in zip(o.data.vertices if o.type == 'MESH' else [b for sp in o.data.splines for b in sp.bezier_points], novos): w.co = c
        o.data.update_tag()
    def posa(self, pose):
        for nome in pose: assert nome in self.v, "parte que não existe: " + nome
        nada = q(); giros = {}
        def dela(nome): return pose.get(nome) or (q(s=0) if nome.startswith("x_") else nada)
        def giro(nome):      # giro final da parte, já com o das mães
            if nome not in giros:
                p = dela(nome); mae = giro(self.mae[nome]) if nome != "tudo" else Matrix.Identity(3)
                if p["a"]: loc = mae.inverted() @ Vector(p["a"][0]).rotation_difference(Vector(p["a"][1])).to_matrix()
                else: loc = Euler([math.radians(a) for a in p["r"]]).to_matrix()
                giros[nome] = mae @ loc; self.v[nome].rotation_euler = loc.to_euler()
            return giros[nome]
        for nome, (piv, _) in PARTES.items():
            p = dela(nome); e = self.v[nome]; giro(nome)
            e.location = piv - (PARTES[self.mae[nome]][0] if nome != "tudo" else Vector((0, 0, 0))) + Vector(p["m"]); e.scale = [max(0.001, abs(a)) for a in p["e"]]
            for o in self.o[nome]:
                o.hide_render = max(p["e"]) < 0.02
                if p["d"] or o.name in self.dobrados: self.entorta(o, p["d"], piv); (self.dobrados.add if p["d"] else self.dobrados.discard)(o.name)
        bpy.context.view_layer.update()
        if getattr(self, "pele", None): self.pele.aplica(self)
    def onde(self, nome):
        """onde o meio da parte foi parar na pose de agora"""
        cs = self.meio[nome]; meio = Vector([(min(c[i] for c in cs) + max(c[i] for c in cs)) / 2 for i in range(3)])
        return self.v[nome].matrix_world @ (meio - PARTES[nome][0])

# ---------------------------------------------------------------- pele: modelo 3D gerado da pintura
# Se existir ferramentas/peles/<chave>.glb (feito pelo TripoSR a partir da pintura da carta), ele é a fera que aparece: o boneco de peças
# continua sendo montado, mas só serve de esqueleto. Cada ponto da pele segue as peças mais próximas dele (peso por distância), então
# todas as poses escritas acima valem sem mudar nada.
PELES = os.path.join(os.path.dirname(os.path.abspath(ARGS[0])), "peles")
class Pele:
    FACES = 26000
    def __init__(self, arq, b, sc):
        from mathutils import kdtree
        dg = bpy.context.evaluated_depsgraph_get(); pts = []; rot = []
        prim = [o for o in sc.objects if o.type in ('MESH', 'CURVE')]
        for o in prim:
            if o["parte"].startswith("x_"): continue
            e = o.evaluated_get(dg); me = e.to_mesh(); mw = o.matrix_world
            for vv in me.vertices: pts.append(mw @ vv.co); rot.append(o["parte"])
            for p in me.polygons: pts.append(mw @ p.center); rot.append(o["parte"])
            e.to_mesh_clear()
        a = np.array(pts); mn, mx = a.min(0), a.max(0)
        col = bpy.data.collections.new("esqueleto"); sc.collection.children.link(col); col.hide_render = True      # as peças não aparecem mais
        for o in prim: col.objects.link(o); sc.collection.objects.unlink(o)
        antes = set(sc.objects); bpy.ops.import_scene.gltf(filepath=arq)
        ob = next(o for o in sc.objects if o not in antes and o.type == 'MESH'); ob["pele"] = 1
        for o in [o for o in sc.objects if o not in antes and o is not ob]: bpy.data.objects.remove(o)
        bpy.context.view_layer.objects.active = ob
        if len(ob.data.polygons) > self.FACES:
            m = ob.modifiers.new("d", 'DECIMATE'); m.ratio = self.FACES / len(ob.data.polygons); bpy.ops.object.modifier_apply(modifier="d")
        me = ob.data; n = len(me.vertices); co = np.empty(n * 3, dtype=np.float32); me.vertices.foreach_get("co", co); co = co.reshape(n, 3).astype(np.float64)
        mw = np.array(ob.matrix_world); co = co @ mw[:3, :3].T + mw[:3, 3]
        co = np.stack([co[:, 2], -co[:, 0], -co[:, 1]], axis=1)      # o TripoSR entrega deitado: põe em pé (cima = +z) e de frente para -y
        co = co[:, [0, 1, 2]]; pmn, pmx = co.min(0), co.max(0); s = (mx[2] - mn[2]) / (pmx[2] - pmn[2])
        co = (co - (pmn + pmx) / 2) * s + (mn + mx) / 2; co[:, 2] += mn[2] - co[:, 2].min()
        ob.matrix_world = Matrix.Identity(4); ob.parent = None
        nomes = sorted(set(rot)); idx = {k: i for i, k in enumerate(nomes)}; arv = kdtree.KDTree(len(pts))
        for i, p in enumerate(pts): arv.insert(p, i)
        arv.balance(); W = np.zeros((n, len(nomes))); sig = 0.045 * (mx[2] - mn[2])
        for i in range(n):
            perto = {}
            for _, j, d in arv.find_n(co[i].tolist(), 24): perto[rot[j]] = min(d, perto.get(rot[j], 1e9))
            d0 = min(perto.values())
            for k, d in perto.items(): W[i, idx[k]] = math.exp(-(d - d0) / sig)
        ar = np.empty(len(me.edges) * 2, dtype=np.int32); me.edges.foreach_get("vertices", ar); ar = ar.reshape(-1, 2)
        for _ in range(4):      # alisa os pesos pela malha, para a dobra não fazer degrau
            soma = W.copy(); cont = np.ones((n, 1))
            np.add.at(soma, ar[:, 0], W[ar[:, 1]]); np.add.at(soma, ar[:, 1], W[ar[:, 0]]); np.add.at(cont, ar[:, 0], 1); np.add.at(cont, ar[:, 1], 1)
            W = soma / cont
        # membros: corte limpo pelas juntas marcadas na pintura (peles/<chave>.json, em fração da figura vista de frente), para o braço
        # não arrastar a barriga nem a coxa. O que sobra de cada ponto fica com as outras peças, pela distância.
        self.freio = {}; marc = os.path.splitext(arq)[0] + '.json'
        if os.path.exists(marc):
            import json
            larg, alt = pmx[0] - pmn[0], pmx[2] - pmn[2]; cmn = co.min(0); cmx = co.max(0); asp = (cmx[0] - cmn[0]) / (cmx[2] - cmn[2])
            pu = np.stack([(co[:, 0] - cmn[0]) / (cmx[0] - cmn[0]) * asp, (cmx[2] - co[:, 2]) / (cmx[2] - cmn[2])], axis=1)
            def degrau(a0, a1, x): t = np.clip((x - a0) / (a1 - a0), 0, 1); return t * t * (3 - 2 * t)
            membros = np.zeros((n, len(nomes))); dono = set(); viz = [[] for _ in range(n)]
            for a0, a1 in ar.tolist(): viz[a0].append(a1); viz[a1].append(a0)
            for pref, ossos in json.load(open(marc)).items():
                for o in ossos:
                    lado = [k for k in nomes if k.startswith(pref) and k[len(pref):] in ('_e', '_d') and (PARTES[k][0].x < 0) == (o[0] < 0.5)]
                    if not lado: continue
                    a = np.array([o[0] * asp, o[1]]); bb = np.array([o[2] * asp, o[3]]); t = ((pu - a) @ (bb - a)) / ((bb - a) @ (bb - a))
                    perto = a + np.clip(t, 0, 1.3)[:, None] * (bb - a); d = np.linalg.norm(pu - perto, axis=1)
                    base = (1 - degrau(o[4] * 0.95, o[4] * 1.2, d)) * degrau(-0.08, 0.22, t)      # quase tudo ou nada: ponto com meio peso fica para trás e o membro afina
                    if pref == 'perna': base *= degrau(0.045, 0.09, np.abs(pu[:, 0] / asp - 0.5))      # o meio (tanga, virilha) fica com o corpo
                    dentro = (pu[:, 0] - (a + np.clip(t, 0, 1)[:, None] * (bb - a))[:, 0]) * (1 if o[0] < 0.5 else -1); corte = 1 - degrau(o[4] * 0.45, o[4] * 0.62, dentro)
                    def ligado(w, marca):
                        """só o pedaço ligado de verdade: a mão não leva junto a coxa que está atrás dela na vista de frente"""
                        rot_c = np.full(n, -1); maior = (0, -1); nc = 0
                        for i0 in np.nonzero(marca)[0]:
                            if rot_c[i0] >= 0: continue
                            pilha = [int(i0)]; rot_c[i0] = nc; tam = 0
                            while pilha:
                                i = pilha.pop(); tam += 1
                                for j in viz[i]:
                                    if marca[j] and rot_c[j] < 0: rot_c[j] = nc; pilha.append(j)
                            if tam > maior[0]: maior = (tam, nc)
                            nc += 1
                        w = np.where((rot_c == maior[1]) | ~marca, w, 0.0); fora = (rot_c != maior[1]) & marca
                        for _ in range(3):      # e os pontos fracos em volta dos pedaços descartados saem junto
                            fora[ar[fora[ar[:, 0]] & ~marca[ar[:, 1]], 1]] = True; fora[ar[fora[ar[:, 1]] & ~marca[ar[:, 0]], 0]] = True
                        w[fora] = 0.0; return w
                    if pref == 'braco':
                        # braço solto do tronco na malha: do ombro para baixo quem separa é a ligação, e o braço vai inteiro. Braço colado
                        # (o gerador fundiu com a barriga): a ligação vaza para o tronco, então vale o corte reto pelo lado de dentro
                        if len(o) > 5 and o[5]: w = base * corte; w = ligado(w, w > 0.3)      # sexto número 1 em peles/<chave>.json: braço colado
                        else: w = base * (1 - (1 - corte) * (1 - degrau(0.2, 0.34, t))); w = ligado(w, (w > 0.3) & (t > 0.27))
                    else: w = ligado(base, base > 0.3)
                    membros[:, idx[lado[0]]] = w; dono.add(lado[0]); self.freio[lado[0]] = 1
            def de_membro(k):
                while k in b.mae and k != 'tudo':
                    if k in dono or any(k.startswith(p + '_') for p in ('braco', 'perna', 'punho')): return True
                    k = b.mae[k]
                return False
            for i, k in enumerate(nomes):
                if de_membro(k): W[:, i] = 0
            W = W / np.maximum(W.sum(1, keepdims=True), 1e-9); tot = np.minimum(membros.sum(1, keepdims=True), 1.0)
            membros = membros / np.maximum(membros.sum(1, keepdims=True), 1e-9) * tot; W = W * (1 - tot) + membros
        self.W = W / W.sum(1, keepdims=True); self.nomes = nomes; self.co = np.concatenate([co, np.ones((n, 1))], axis=1); self.ob = ob
        mat = bpy.data.materials.new("pele"); mat.use_nodes = True; nt = mat.node_tree; bs = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED')
        ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = me.color_attributes[0].name; g = nt.nodes.new("ShaderNodeGamma"); g.inputs[1].default_value = 1.75
        hs = nt.nodes.new("ShaderNodeHueSaturation"); hs.inputs["Saturation"].default_value = 1.35; hs.inputs["Value"].default_value = 1.5
        nt.links.new(ca.outputs["Color"], g.inputs[0]); nt.links.new(g.outputs[0], hs.inputs["Color"]); nt.links.new(hs.outputs[0], bs.inputs["Base Color"]); nt.links.new(hs.outputs[0], bs.inputs["Emission Color"])
        bs.inputs["Emission Strength"].default_value = 0.9; bs.inputs["Roughness"].default_value = 0.85
        me.materials.clear(); me.materials.append(mat)
        if os.environ.get("PELE_COR"):      # conferência: pinta cada ponto com o peso dos membros (braços vermelho e azul, pernas verde e amarelo)
            cor = np.full((n, 4), 0.55); cor[:, 3] = 1; tinta = {"braco_e": (1, 0, 0), "braco_d": (0, 0.2, 1), "perna_e": (0, 0.9, 0), "perna_d": (1, 0.9, 0)}
            for k, t in tinta.items():
                if k in idx: w = self.W[:, idx[k]:idx[k] + 1]; cor[:, :3] = cor[:, :3] * (1 - w) + np.array(t) * w
            at = me.color_attributes[0]; porc = np.empty(len(me.loops), dtype=np.int32); me.loops.foreach_get("vertex_index", porc)
            at.data.foreach_set("color", (cor if at.domain == 'POINT' else cor[porc]).astype(np.float32).reshape(-1)); g.inputs[1].default_value = 1.0
        for p in me.polygons: p.use_smooth = True
        b.pele = None; b.posa({}); self.inv0 = {k: np.array(e.matrix_world.inverted()) for k, e in b.v.items()}; self.aplica(b)
    TETO = {"braco": (0.5, 32), "perna": (0.8, 60), "corpo": (0.65, 24)}      # quanto do giro da peça a pele acompanha, e o máximo em graus
    def aplica(self, b):
        # A pele é uma malha só, fundida: se o braço der a volta inteira ou o tronco dobrar 40 graus, ela estica como borracha. Por isso
        # tronco e membros giram menos que as peças, e o freio vale em cadeia (o braço parte do tronco já freado).
        fim = np.zeros((len(self.co), 3)); pronto = {}
        def bruto(k): return np.array(b.v[k].matrix_world) @ self.inv0[k]
        def freada(k):
            if k not in pronto:
                if k == "tudo": pronto[k] = bruto(k)
                else:
                    mae = b.mae[k]; d = np.linalg.inv(bruto(mae)) @ bruto(k); regra = self.TETO.get(k.split("_")[0]) if self.freio else None
                    if regra and (k in self.freio or k == "corpo"):
                        dm = Matrix(d.tolist()); piv = PARTES[k][0]; qd = dm.to_quaternion(); ang = qd.angle if qd.angle <= math.pi else math.tau - qd.angle
                        f = regra[0] * min(1.0, math.radians(regra[1]) / max(ang * regra[0], 1e-6))
                        d = np.array(Matrix.Translation(piv + (dm @ piv - piv) * regra[0]) @ Quaternion().slerp(qd, f).to_matrix().to_4x4() @ Matrix.Translation(-piv))
                    pronto[k] = freada(mae) @ d
            return pronto[k]
        for i, k in enumerate(self.nomes): fim += (self.co @ freada(k).T)[:, :3] * self.W[:, i:i + 1]
        self.ob.data.vertices.foreach_set("co", fim.astype(np.float32).reshape(-1)); self.ob.data.update()

# ---------------------------------------------------------------- imagem
def le_png(caminho):
    im = bpy.data.images.load(caminho, check_existing=False); w, h = im.size
    a = np.empty(w * h * 4, dtype=np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[::-1].copy()
def grava_png(caminho, a):
    b = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8); h, w = b.shape[:2]; linhas = []; ant = np.zeros(w * 4, dtype=np.uint8)
    for y in range(h):      # cada linha com o filtro que comprime melhor (nenhum, menos o vizinho ou menos a de cima)
        r = b[y].reshape(-1); sub = r.copy(); sub[4:] = r[4:] - r[:-4]
        t, m = min([(0, r), (1, sub), (2, r - ant)], key=lambda o: int(np.abs(o[1].astype(np.int8).astype(np.int32)).sum())); linhas.append(bytes([t]) + m.tobytes()); ant = r
    def bloco(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    with open(caminho, "wb") as arq: arq.write(b"\x89PNG\r\n\x1a\n" + bloco(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + bloco(b"IDAT", zlib.compress(b"".join(linhas), 9)) + bloco(b"IEND", b""))
def usado(alfa, minimo=0.0):
    ys, xs = np.where(alfa > minimo); return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
def engorda(al, r):
    """alfa crescido em r pontos para todos os lados (disco)"""
    out = al.copy(); h, w = al.shape
    for raio, n in ((r, 28), (r * 0.6, 14), (r * 0.25, 6)):
        for k in range(n):
            dx, dy = int(round(math.cos(k / n * math.tau) * raio)), int(round(math.sin(k / n * math.tau) * raio))
            y0, y1, x0, x1 = max(0, dy), min(h, h + dy), max(0, dx), min(w, w + dx)
            np.maximum(out[y0:y1, x0:x1], al[y0 - dy:y1 - dy, x0 - dx:x1 - dx], out=out[y0:y1, x0:x1])
    return out
def acaba(a, r):
    """contorno escuro por fora, como o das imagens paradas, e redução pela média; devolve cor sem pré-multiplicar"""
    al = a[..., 3]; f = engorda(al, r); cor = np.array((0.07, 0.05, 0.08), dtype=np.float32)
    p = np.concatenate([a[..., :3] * al[..., None] + cor * (f * (1 - al))[..., None], (al + f * (1 - al))[..., None]], axis=2)
    h, w = p.shape[0] // SS, p.shape[1] // SS; p = p[:h * SS, :w * SS].reshape(h, SS, w, SS, 4).mean(axis=(1, 3))
    p[..., :3] = np.where(p[..., 3:] > 0, p[..., :3] / np.maximum(p[..., 3:], 1e-6), 0); return p
def empilha(tams, borda=3):
    """arruma os recortes em prateleiras; tenta várias larguras e fica com a folha menor"""
    melhor = None; ordem = sorted(range(len(tams)), key=lambda i: -tams[i][1])
    for larg in range(max(t[0] for t in tams) + 2 * borda, 2049, 8):
        x = y = alt = 0; pos = {}; mx = 0
        for i in ordem:
            w, h = tams[i][0] + 2 * borda, tams[i][1] + 2 * borda
            if x + w > larg: x = 0; y += alt; alt = 0
            pos[i] = (x + borda, y + borda); x += w; mx = max(mx, x); alt = max(alt, h)
        W, H = (mx + 3) // 4 * 4, (y + alt + 3) // 4 * 4
        if max(W, H) <= 1400 and (melhor is None or W * H < melhor[0]): melhor = (W * H, W, H, pos)
    return melhor[1:]

# ---------------------------------------------------------------- laço
def nova_cena(f, pisca):
    global PISCA
    PISCA = pisca; bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; motor(sc)
    sc.render.film_transparent = True; sc.view_settings.view_transform = 'Standard'
    monta(f); ctr, size, *_ = caixa(sc); b = Boneco()
    arq = os.path.join(PELES, next(k for k, g in CRIATURAS.items() if g is f) + ".glb")
    if os.environ.get("PELES") and os.path.exists(arq): b.pele = Pele(arq, b, sc)      # reprovada em 25/12: só com PELES=1
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'
    cam.location = ctr + DIR["costas" if COSTAS else "frente"] * size * 5; cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    luzes(sc, COSTAS); return sc, cam, b, size, ctr
def desenha(sc, cam, lado, largura):
    sc.render.resolution_x = sc.render.resolution_y = lado; cam.data.ortho_scale = largura; sc.render.filepath = TMP
    bpy.ops.render.render(write_still=True); return le_png(TMP)

DADOS = open(os.path.join(GODOT, "regras", "dados.gd"), encoding="utf-8").read()
def carta(k):
    t = re.search(r'"%s": \{"nome"(.*?)\},?\n' % k, DADOS, re.S).group(1)
    n = lambda c: float((re.search(r'"%s": ([\d.]+)' % c, t) or [0, 0])[1]); return n("r"), n("vel"), '"predio": true' in t

def faz(k):
    """as duas folhas de uma fera; devolve as linhas dela em quadros.gd"""
    global COSTAS
    fn, info = A[k]; n = info["n"]; r, vel, predio = carta(k); solto = "laco" in info; linhas = []
    for COSTAS in (False, True):
        MEDE["amp"] = 0.0; an = fn(); parado = an[0](0.0) if solto else {}
        poses = ([] if solto else [{}]) + [an[0](i / n) for i in range(n)] + an[1] + extras(parado, *an[1][:3])
        sc, cam, b, size, ctr = nova_cena(CRIATURAS[k], False)
        # onde a imagem parada de 256 fica em relação ao render de 512: a mesma conta vale para todos os quadros
        b.posa({}); ux0, uy0, ux1, uy1 = usado(desenha(sc, cam, 512, size * 1.12)[..., 3])
        jx0, jy0, jx1, jy1 = usado(le_png(os.path.join(GODOT, "arte", "feras", k + ("_costas" if COSTAS else "") + ".png"))[..., 3])
        if not COSTAS: alto_f, larg_f = jy1 - jy0, jx1 - jx0
        s = (jx1 - jx0 - 4) / (ux1 - ux0); cx = jx0 + 2 + (256 - ux0) * s; cy = jy0 + 2 + (256 - uy0) * s      # centro da câmera na imagem de 256
        por_casa = max(alto_f, larg_f * 0.8) / (r * (3.7 if predio else 4.4) * (r / 0.5) ** 0.3)      # pontos da imagem de 256 por casa (escala_fera)
        unid = 512 / (size * 1.12) * s                       # pontos da imagem de 256 por unidade do Blender
        dens = CASA / por_casa * info.get("dens", 0.92); esc = unid * dens; L = int(math.ceil(float(os.environ.get("FOLGA", "1.9")) * 512 * s * dens / 2)) * 2      # L: lado do quadro inteiro, com folga para os golpes
        eixos = cam.matrix_world.to_3x3().transposed(); cabecas = []
        def tira(p):
            b.posa(p); c = eixos @ (b.onde(info["guia"]) - ctr); cabecas.append((cx - 128 + c.x * unid, cy - 160 - c.y * unid))
            return acaba(desenha(sc, cam, L * SS, L / esc), CONTORNO * dens * SS)
        quadros = [tira(p) for p in poses]
        if not COSTAS and (len(an) < 3 or an[2]):            # olhos fechados: na pose parada, ou no quadro 0 de quem não para
            if len(an) < 3: sc, cam, b, size, ctr = nova_cena(CRIATURAS[k], True); quadros.append(tira(parado))
            else: quadros.append(tira({**parado, **an[2]}))
        caixas = [usado(a[..., 3], 0.004) for a in quadros]
        for i, c in enumerate(caixas): assert c[0] > 0 and c[1] > 0 and c[2] < L and c[3] < L, "%s: o quadro %d não coube" % (k, i)
        W, H, pos = empilha([(c[2] - c[0], c[3] - c[1]) for c in caixas]); folha = np.zeros((H, W, 4), dtype=np.float32); rec = []
        for a, c, (x, y), cab in zip(quadros, caixas, [pos[i] for i in range(len(caixas))], cabecas):
            w, h = c[2] - c[0], c[3] - c[1]; folha[y:y + h, x:x + w] = a[c[1]:c[3], c[0]:c[2]]
            rec.append("%d,%d,%d,%d,%.2f,%.2f,%.2f,%.2f,%.1f,%.1f" % (x - 1, y - 1, w + 2, h + 2, cx - 128 + (c[0] - 1 - L / 2) / dens, cy - 160 + (c[1] - 1 - L / 2) / dens, (w + 2) / dens, (h + 2) / dens, *cab))
        nome = k + ("_costas" if COSTAS else ""); grava_png(os.path.join(GODOT, "arte", "feras", "anim", nome + ".png"), folha)
        if not COSTAS:
            # passo: o pé plantado corre 2 x amp para trás em meio ciclo; medido na tela, é o que a fera tem de andar para ele não escorregar.
            # A cadência é o teto: pé miúdo de fera veloz viraria um borrão
            y_tela = eixos @ Vector((0, 1, 0))
            pe = 4 * MEDE["amp"] * math.hypot(y_tela.x, y_tela.y) * unid / por_casa; passo = max(pe, vel / info["cadencia"]) if "cadencia" in info else 0.0
            linhas.append('\t"%s": {"n": %d, "passo": %.3f, "laco": %.2f, "salto": %.3f, "boia": %.3f, "mole": %s, "solta": %s, "pisca": %s, "q": "%s"},' % (k, n, passo, info.get("laco", 0.0), info.get("salto", 0.0) * unid / por_casa,
                info.get("boia", 0.0) * unid / por_casa, str("mole" in info).lower(), str("solta" in info).lower(), str(len(an) < 3 or bool(an[2])).lower(), ";".join(rec)))
            ritmo = vel / passo if passo else info.get("laco", 0); print("PASSO %s casas=%.2f pe=%.2f ciclos/s=%.2f quadros/s=%.1f" % (k, passo, pe, ritmo, ritmo * n))
        else: linhas.append('\t"%s": {"q": "%s"},' % (nome, ";".join(rec)))
        print("FOLHA %s %dx%d quadros=%d dens=%.2f mem=%.2f MB" % (nome, W, H, len(quadros), dens, W * H * 4 * 4 / 3 / 1048576))
        if PREVIA: previa(nome, quadros, caixas, L / 2 + (jy1 - 2 - cy) * dens)
    return linhas

def previa(nome, quadros, caixas, pey):
    """todos os quadros num fundo de grama, com a linha do chão, para conferir as poses"""
    x0, y0, x1, y1 = min(c[0] for c in caixas), min(c[1] for c in caixas), max(c[2] for c in caixas), max(c[3] for c in caixas)
    w, h = x1 - x0 + 6, y1 - y0 + 6; zoom = max(1, int(round(260 / h))); col = max(4, min(7, 1700 // (w * zoom))); lin = (len(quadros) + col - 1) // col
    tela = np.zeros((h * lin, w * col, 4), dtype=np.float32); tela[...] = (0.40, 0.54, 0.34, 1.0); yc = int(round(pey - y0 + 3))
    for i, a in enumerate(quadros):
        X, Y = i % col * w, i // col * h
        if 0 <= yc < h: tela[Y + yc, X:X + w, :3] = (0.30, 0.42, 0.26)
        c = a[y0:y1, x0:x1]; d = tela[Y + 3:Y + 3 + y1 - y0, X + 3:X + 3 + x1 - x0]; d[..., :3] = c[..., :3] * c[..., 3:] + d[..., :3] * (1 - c[..., 3:])
        tela[Y:Y + h, X, :3] = (0.33, 0.46, 0.28); tela[Y, X:X + w, :3] = (0.33, 0.46, 0.28)
    grava_png(os.path.join(PREVIA, nome + ".png"), tela.repeat(zoom, axis=0).repeat(zoom, axis=1))

ARQ = os.path.join(GODOT, "jogo", "quadros.gd")
CAB = """## Quadros de animação das feras (arte/feras/anim), gravados por ferramentas/animacoes.py: não mexer à mão.
extends RefCounted
## n: quadros do ciclo (andar, bater asa, pulsar, rolar, tremular); passo: casas andadas por ciclo; laco: ciclos por segundo de quem se mexe parado
## (0: tem quadro parado); salto e boia: altura do pulo e do vaivém de quem flutua, em casas; pisca: o último quadro é de olhos fechados.
## q: os quadros, separados por ";": recorte na folha (x, y, largura, altura), lugar na imagem de 256 com o centro da fera em (0, 0) e onde está a cabeça,
## na ordem parado (se laco for 0), o ciclo, prepara, golpeia, termina, seis poses a mais (meio do armar, meio do golpe, meio do assentar, volta, respira, susto) e pisca. A tela leva a cabeça lisa de um quadro ao outro, girando e esticando o
## corpo em volta do pé; mole: engorda quando encolhe; solta: flutua ou rola, então só muda de lugar.
## Os quadros vão em texto porque o Godot demora 4 vezes mais para ler Rect2 escritos um a um.
const FERAS := {
"""
FIM = """
## Fera sem folha de animação (carta nova que ainda não passou por animacoes.py): fica na imagem parada, sem quebrar o jogo.
const PARADA := {"n": 1, "passo": 1.0, "laco": 0.0, "salto": 0.0, "boia": 0.0, "mole": false, "solta": false, "pisca": false}
static func ficha(chave: String) -> Dictionary:
	return FERAS.get(chave, PARADA)

## Caminho da imagem em arte/: a folha de animação ou, na falta dela, a imagem parada. nome: "pedregao" ou "pedregao_costas".
static func folha(nome: String) -> String:
	return ("feras/anim/" if FERAS.has(nome) else "feras/") + nome

static var _prontos := {}
## Quadros de uma folha: [[recorte na folha, lugar na imagem de 256, cabeça], ...]
static func quadros(nome: String) -> Array:
	if not _prontos.has(nome):
		var l := []
		if FERAS.has(nome):
			for t: String in FERAS[nome].q.split(";"):
				var v := t.split_floats(",")
				l.append([Rect2(v[0], v[1], v[2], v[3]), Rect2(v[4], v[5], v[6], v[7]), Vector2(v[8], v[9])])
		else:
			for i in 5: l.append([Rect2(0, 0, 256, 256), Rect2(-128, -160, 256, 256), Vector2(0, -60)])
		_prontos[nome] = l
	return _prontos[nome]
"""
novas = {}
for k in CRIATURAS:
    if SO and k not in SO: continue
    for l in faz(k): novas[re.match(r'\t"(\w+)"', l)[1]] = l
linhas = {}      # as feras que não foram refeitas agora continuam como estavam
if os.path.exists(ARQ):
    for l in open(ARQ, encoding="utf-8"):
        m = re.match(r'\t"(\w+)": \{', l)
        if m: linhas[m[1]] = l.rstrip("\n")
linhas.update(novas)
with open(ARQ, "w", encoding="utf-8", newline="\n") as h:
    h.write(CAB + "\n".join(linhas[c] for k in sorted(CRIATURAS) for c in (k, k + "_costas") if c in linhas) + "\n}\n" + FIM)
if os.path.exists(TMP): os.remove(TMP)
print("PRONTO")
