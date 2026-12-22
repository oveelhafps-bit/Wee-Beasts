# Ilustrações dos cinco feitiços: Gêiser, Enraizar, Trovoada, Seiva e Maremoto.
# Não roda sozinho: é lido pelo retrato_cena.py (ver lá como usar), que dá os materiais pintados, os cenários, a câmera e a pintura.
# Cada feitiço é o efeito acontecendo, não um objeto em cima da mesa:
#   FEITICOS[chave](sc, C) modela o efeito na origem e devolve as peças dele (ou (peças, peças que contam no enquadramento));
#   CARTAS_FEITICOS[chave] diz o cenário, a câmera e o que entra depois da câmera pronta (brilhos virados para ela).
# O Gêiser e o Maremoto têm cenário próprio (termas e mar), registrado aqui em CENARIOS.

if "pintado" not in globals(): raise SystemExit("render_feiticos.py não roda sozinho: use o retrato_cena.py (ver o começo dele)")

def torno(perfil, mat, seg=32, nome="torno"):
    """peça de torno: gira o perfil [(raio, altura), ...] em volta do eixo Z"""
    bm = bmesh.new(); an = []
    for (r, z) in perfil:
        an.append([bm.verts.new((0, 0, z))] if r <= 0 else [bm.verts.new((math.cos(i / seg * math.tau) * r, math.sin(i / seg * math.tau) * r, z)) for i in range(seg)])
    for a, b in zip(an, an[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            if len(a) == 1 and len(b) > 1: bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1 and len(a) > 1: bm.faces.new((a[i], a[j], b[0]))
            elif len(a) > 1: bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return malha(nome, bm, mat, liso=True)

def marca(objs):
    for o in objs: o.pass_index = 1
    return objs

def estrelas(cam, mat, lista):
    """brilhos de quatro pontas virados para a câmera: (x na tela, y na tela, distância, tamanho)"""
    bm = bmesh.new(); giro = cam.matrix_world.to_3x3().to_4x4()
    for (x, y, d, r) in lista:
        base = Matrix.Translation(na_tela(cam, x, y, d)) @ giro
        for esc in ((1.0, 0.09, 0.09), (0.09, 1.0, 0.09), (0.3, 0.3, 0.3)):
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=base @ Matrix.Diagonal((esc[0], esc[1], esc[2], 1)))
    return malha("estrelas", bm, mat, liso=True)

# ---------------------------------------------------------------- gêiser: o jato estourando da boca de pedra
def f_geiser(sc, C):
    sem = C.get("sem", 1); rnd = random.Random(sem); alt = 3.3; seg = 28; aneis = 46
    agua = pintado("agua_jato", "1a84dc", cor2="b8ecff", emis=0.4, rough=0.25, relevo=1.0, grao=2.2, varia=0.85, grad=False, oclusao=False, borda=1.3, sss=0.3, mundo=True)
    espuma = pintado("espuma", "f0fcff", cor2="a8e0f8", emis=0.45, rough=0.6, sss=0.6, relevo=0.7, grao=4.0, varia=0.35, grad=False, oclusao=True, borda=0.9, mundo=True)
    gota = brilha("gota", "e8fbff", 3.5); pedra = pintado("pedra_boca", "3a4458", cor2="6a5a48", rough=0.8, relevo=1.0, grao=2.0, varia=0.6, grad=False, mundo=True, borda=0.9, sss=0.0)
    bm = bmesh.new(); an = []
    for j in range(aneis + 1):
        t = j / aneis; z = t * alt; r = 0.26 + 0.3 * t ** 1.5; cx = 0.07 * math.sin(t * 5.0 + sem); cy = 0.05 * math.cos(t * 4.0 + sem * 2)
        an.append([bm.verts.new((cx + math.cos(a) * r * k, cy + math.sin(a) * r * k, z)) for a, k in
                   ((i / seg * math.tau, 1 + 0.4 * noise.noise(Vector((math.cos(i / seg * math.tau + t * 2.5) * 1.6, math.sin(i / seg * math.tau + t * 2.5) * 1.6, z * 1.7 + sem)))) for i in range(seg))])
    for a, b in zip(an, an[1:]):
        for i in range(seg): bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
    bm.faces.new(an[-1]); objs = [malha("jato", bm, agua, liso=True)]
    # a copa de espuma que abre no alto, a que já vem caindo e o respingo na boca
    for i in range(8): a = i / 8 * math.tau + rnd.uniform(-0.3, 0.3); e = rnd.uniform(0.36, 0.5); objs.append(fofo((math.cos(a) * 0.62, math.sin(a) * 0.62, alt * 0.97 + rnd.uniform(-0.15, 0.2)), (e, e, e * 0.85), espuma, sem + i))
    for i in range(4): e = rnd.uniform(0.42, 0.58); objs.append(fofo((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), alt + 0.2 + i * 0.13), (e, e, e), espuma, sem + 20 + i))
    for i in range(7): a = i / 7 * math.tau + rnd.uniform(-0.3, 0.3); e = rnd.uniform(0.22, 0.34); objs.append(fofo((math.cos(a) * 1.02, math.sin(a) * 1.02, alt * 0.8 + rnd.uniform(-0.25, 0.15)), (e, e, e * 1.6), espuma, sem + 30 + i))
    for i in range(8): a = i / 8 * math.tau + rnd.uniform(-0.3, 0.3); e = rnd.uniform(0.24, 0.36); objs.append(fofo((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.2 + rnd.uniform(0, 0.15)), (e, e, e * 0.8), espuma, sem + 40 + i))
    bm = bmesh.new()      # gotas em arco, esticadas no sentido em que voam
    for k in range(30):
        a = rnd.uniform(0, math.tau); vr = rnd.uniform(0.6, 1.6); vz = rnd.uniform(0.5, 2.3); t0 = rnd.uniform(0.12, 0.85)
        for s in range(rnd.randint(2, 5)):
            t = t0 + s * 0.085; p = Vector((math.cos(a) * (0.5 + vr * t), math.sin(a) * (0.5 + vr * t), alt * 0.93 + vz * t - 2.2 * t * t))
            vel = Vector((math.cos(a) * vr, math.sin(a) * vr, vz - 4.4 * t)).normalized(); r = rnd.uniform(0.025, 0.065) * (1 - 0.12 * s)
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=Matrix.Translation(p) @ vel.to_track_quat('Z', 'Y').to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, 2.4, 1)))
    objs.append(malha("gotas", bm, gota, liso=True))
    for i in range(8):      # a boca de pedra
        a = i / 8 * math.tau + rnd.uniform(-0.2, 0.2); e = rnd.uniform(0.26, 0.42); rochedo((math.cos(a) * 0.78, math.sin(a) * 0.78, 0.05), (e, e, e * rnd.uniform(0.7, 1.1)), pedra, sem + 60 + i)
    return marca(objs)

def cena_termas(sc, C, objs, cam):
    sem = C.get("sem", 1); rnd = random.Random(sem)
    ceu(sc, "ffb880", "1f7aa8", "06183a", amb="4a90c0", amb_forca=0.12, nuvens=("081630", 1.8, 0.8, sem), meio_em=0.4,
        brilhos=[(0.5, 0.5, 0.42, "8ae8f8", 0.6), (0.5, 0.16, 0.4, "ffc890", 0.7)])
    ar = ("58a8c8", 8.0, 40.0, 0.9)
    chao = pintado("chao_t", "8a6a4a", cor2="b89060", rough=0.9, relevo=0.9, grao=1.2, varia=0.5, mundo=True, grad=False, borda=0.0, sss=0.0, oclusao=False, ar=ar)
    pedra = pintado("pedra_t", "3a4458", cor2="4c5670", rough=0.85, relevo=1.0, grao=1.6, varia=0.5, detalhe="rachado", det_grao=0.8, det_forca=0.4, mundo=True, grad=False, borda=0.8, sss=0.0)
    longe = pintado("longe_t", "22344e", rough=1.0, relevo=0.4, grao=0.6, varia=0.4, mundo=True, grad=False, borda=0.0, sss=0.0, oclusao=False, ar=ar)
    lago = pintado("lago", "2ad8d0", cor2="7af4e0", emis=1.3, rough=0.08, relevo=0.2, grao=1.0, varia=0.5, mundo=True, grad=False, borda=0.0, sss=0.0, oclusao=False, coat=1.0)
    vapor = brilha("vapor", "e8fbff", 0.6, alfa=0.16, some_borda=True); gota = brilha("gota_ar", "e8fbff", 3.0)
    terreno(chao, sem, forca=0.6, grao=0.25, plano=3.2, z0=0.0, sobe=0.02)
    poca((0, 0.2, 0.03), 2.3, lago, sem); poca((-3.8, 4.0, 0.06), 1.8, lago, sem + 1); poca((4.5, 6.5, 0.06), 2.4, lago, sem + 2)
    for i, (x, y, e) in enumerate([(-2.3, 0.6, 0.6), (2.5, 1.2, 0.75), (-1.6, 2.2, 0.5), (3.4, -0.2, 0.45), (-3.3, -0.5, 0.5)]): rochedo((x, y, 0.0), (e, e, e * 1.1), pedra, sem + i)
    espalha(cam, [(0.02, 0.8, 11.0, 1.8), (0.98, 0.7, 12.0, 2.0), (0.2, 0.52, 20.0, 2.2), (0.82, 0.5, 17.0, 1.8), (0.38, 0.42, 34.0, 3.5), (0.66, 0.4, 30.0, 3.0)], lambda x: x,
            lambda i, p, l: espigao((p.x, p.y, -0.5), p.z + 0.5, l, longe, sem * 3 + i, ponta=0.3))
    for i, (x, d, h) in enumerate([(0.24, 14.0, 3.0), (0.8, 19.0, 4.0), (0.6, 28.0, 5.0)]):      # outros jatos ao longe, só o vapor
        p = na_tela(cam, x, 0.5, d)
        for j in range(4): e = 0.5 + 0.35 * j; fofo((p.x + 0.3 * j, p.y, 0.4 + h * j / 3), (e, e, e * 1.2), vapor, sem + i * 5 + j)
    for i, (x, y, z, e) in enumerate([(-1.1, -0.4, 0.35, 0.9), (1.2, -0.2, 0.3, 1.0), (0.2, 0.9, 0.5, 1.2), (-0.6, 0.6, 3.6, 1.3), (0.8, 0.5, 3.9, 1.5), (0.0, -0.9, 0.25, 0.7)]): fofo((x, y, z), (e, e * 0.9, e * 0.6), vapor, sem + 80 + i)
    frente(cam, pedra, sem)
    particulas(cam, 70, gota, 2.5, 12.0, (0.006, 0.016), sem, nao=((0, 0, 1.7), 0.5)); particulas(cam, 30, gota, 3.0, 10.0, (0.003, 0.006), sem + 3, estica=((0.1, 0.0, -1.0), 8.0))
    nevoa(sc, "a8e0f0", 0.004, 0.6)
    luz_foco(sc, (1.5, 6.0, 6.5), (0, 0, 1.9), "e8ffff", 16000, 45, vol=0.3)          # contraluz: acende a borda do jato e o vapor
    luz_area(sc, (-3.5, -4.5, 4.5), (0, 0, 1.7), "fff0d8", 1100, 3.0, vol=0.0)
    luz_foco(sc, (-4.5, 3.0, 2.5), (0, 0, 1.7), "6affea", 5000, 55, vol=0.3)
    luz_ponto(sc, (0, -0.7, 0.4), "4affe8", 260, 0.3)

# ---------------------------------------------------------------- enraizar: raízes rasgando o chão e fechando em garra
def f_enraizar(sc, C):
    sem = C.get("sem", 1); rnd = random.Random(sem)
    casca = pintado("raiz_f", "6a4526", cor2="86582e", rough=0.85, relevo=1.0, grao=3.0, varia=0.5, detalhe="veios", det_grao=2.2, det_forca=0.5, grad=False, borda=1.1, sss=0.05, mundo=True)
    folha = pintado("folha_luz", "8aff4a", cor2="d8ff6a", emis=2.4, rough=0.5, sss=0.5, grad=False, oclusao=False, borda=0.0, varia=0.4, mundo=True)
    luzv = brilha("magia_v", "c8ff7a", 8.0); aura = brilha("aura_v", "a8ff5a", 3.0, alfa=0.45, some_borda=True)
    terra = pintado("torrao", "3a2a1c", cor2="503a22", rough=1.0, relevo=1.0, grao=3.0, varia=0.5, grad=False, mundo=True, borda=0.7, sss=0.0)
    o, cu = curva("raizes", casca, 1.0); cu.bevel_resolution = 4; bm = bmesh.new()
    def raiz(a, h, gira, r0, abre, m=18):
        pts = []; rs = []
        for i in range(m + 1):
            t = i / m; ang = a + gira * t; rad = abre * (1 - 0.86 * t ** 1.6) + 0.36 * math.sin(t * math.pi); w = 0.06 * math.sin(t * 9 + a * 3)
            pts.append(Vector((math.cos(ang) * rad + w, math.sin(ang) * rad - w, -0.3 + (h + 0.3) * t ** 0.8))); rs.append(r0 * (1 - t) ** 0.7 + 0.012)
        fio(cu, pts, rs)
        for i in range(5, m + 1, 2):      # folhas de luz pelo caminho, mais para a ponta
            if rnd.random() < 0.7:
                d = (pts[i] - pts[i - 1]).normalized(); fora = Vector((pts[i].x, pts[i].y, 0.3)).normalized(); e = rnd.uniform(0.09, 0.17)
                bmesh.ops.create_icosphere(bm, subdivisions=2, radius=e, matrix=Matrix.Translation(pts[i] + fora * (rs[i] + e * 0.8)) @ (fora + d * 0.6).normalized().to_track_quat('Y', 'Z').to_matrix().to_4x4() @ Matrix.Diagonal((0.55, 1.5, 0.12, 1)))
    for k in range(7): raiz(k / 7 * math.tau + rnd.uniform(-0.2, 0.2), rnd.uniform(2.3, 3.1) if k % 2 == 0 else rnd.uniform(1.4, 2.0), rnd.uniform(0.6, 1.3) * rnd.choice((-1, 1)), rnd.uniform(0.17, 0.24), 0.9)
    for k in range(9): raiz(rnd.uniform(0, math.tau), rnd.uniform(0.7, 1.5), rnd.uniform(1.2, 2.4) * rnd.choice((-1, 1)), rnd.uniform(0.05, 0.08), rnd.uniform(1.0, 1.4), 12)
    objs = [o, malha("folhas", bm, folha, liso=True), fofo((0, 0, 1.1), (0.55, 0.55, 0.95), aura, sem)]
    o2, cu2 = curva("fendas", luzv, 0.02)      # fendas de luz no chão, saindo do meio
    for k in range(9):
        a = k / 9 * math.tau + rnd.uniform(-0.2, 0.2); n = 7; comp = rnd.uniform(1.3, 2.2)
        fio(cu2, [(math.cos(a + rnd.uniform(-0.12, 0.12)) * (0.5 + comp * i / n), math.sin(a + rnd.uniform(-0.12, 0.12)) * (0.5 + comp * i / n), 0.04) for i in range(n + 1)], [1.6 - 1.4 * i / n for i in range(n + 1)])
    objs.append(o2)
    for i in range(16):      # torrões arrancados: uns no chão, outros no ar
        a = rnd.uniform(0, math.tau); d = rnd.uniform(0.9, 1.7); e = rnd.uniform(0.08, 0.22); z = 0.05 if i < 7 else rnd.uniform(0.4, 2.2)
        objs.append(rochedo((math.cos(a) * d, math.sin(a) * d, z), (e, e, e * 0.8), terra, sem + i, sub=2, rot=(rnd.uniform(0, 3), rnd.uniform(0, 3), 0)))
    luz_ponto(sc, (0, 0, 1.0), "a8ff5a", 700, 0.3, vol=0.6)
    return marca(objs)

def d_enraizar(sc, C, objs, cam):
    estrelas(cam, brilha("estrela_v", "f0ffb0", 12.0), [(0.3, 0.62, 3.0, 0.1), (0.7, 0.72, 3.2, 0.08), (0.62, 0.36, 2.8, 0.06), (0.36, 0.84, 3.4, 0.07), (0.5, 0.9, 3.3, 0.05)])

# ---------------------------------------------------------------- trovoada: a nuvem carregada e o raio que cega
def f_trovoada(sc, C):
    sem = C.get("sem", 1); rnd = random.Random(sem)
    nuvem = pintado("nuvem_t", "241f48", cor2="3e3676", rough=1.0, sss=0.4, relevo=0.5, grao=1.4, varia=0.5, grad=False, mundo=True, borda=1.8, oclusao=True, emis=0.05)
    raio = brilha("raio_t", "ffe070", 30.0); clarao = brilha("clarao_t", "fff0b0", 8.0, alfa=0.85, some_borda=True); objs = []
    for i in range(24):
        e = rnd.uniform(0.5, 0.95); x = max(-2.0, min(2.0, rnd.gauss(0, 1.05))); objs.append(fofo((x, 0.3 + rnd.gauss(0, 0.45), 3.5 + abs(rnd.gauss(0, 0.3)) + 0.25 * (1 - abs(x) / 2.0)), (e, e * 0.9, e * 0.72), nuvem, sem + i))
    p0 = Vector((0.3, 0.3, 3.4)); p1 = Vector((-0.15, -0.1, 0.02))
    objs += relampago(p0, p1, raio, 0.17, sem, ramos=4, tremor=0.2, n=9)
    objs.append(fofo(p1 + Vector((0, 0, 0.2)), (0.55, 0.55, 0.34), clarao, sem))
    bm = bmesh.new()      # estilhaços de luz saindo de onde o raio bate
    for k in range(14):
        a = rnd.uniform(0, math.tau); el = rnd.uniform(0.15, 1.2); d = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el))); comp = rnd.uniform(0.5, 1.5)
        bmesh.ops.create_cone(bm, cap_ends=False, segments=5, radius1=0.035, radius2=0.0, depth=comp, matrix=Matrix.Translation(p1 + d * comp * 0.5) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4())
    objs.append(malha("estilhacos", bm, raio))
    luz_ponto(sc, p1 + Vector((0, -0.5, 0.6)), "fff0b0", 3200, 0.3, vol=0.06); luz_ponto(sc, (0.2, -0.3, 2.85), "e0d0ff", 900, 0.4, vol=0.1)
    return marca(objs)

# ---------------------------------------------------------------- seiva: o frasco de seiva viva entre as raízes
def f_seiva(sc, C):
    sem = C.get("sem", 1); rnd = random.Random(sem)
    vidro = pintado("vidro", "dcfff0", rough=0.03, trans=1.0, relevo=0.0, varia=0.0, grad=False, oclusao=False, borda=1.6, sss=0.0, coat=0.5)
    liquido = pintado("seiva_l", "2fd012", cor2="c8ff3a", emis=0.9, rough=0.3, relevo=0.0, grao=2.2, varia=0.7, grad=False, oclusao=False, borda=0.0, sss=0.0, mundo=True)
    rolha = pintado("rolha", "b88a5a", cor2="cc9c68", rough=0.9, relevo=0.8, grao=6.0, varia=0.4, grad=False, borda=0.8, mundo=True)
    casca = pintado("raiz_s", "5a3c22", cor2="76502c", rough=0.85, relevo=1.0, grao=3.0, varia=0.5, detalhe="veios", det_grao=2.2, det_forca=0.5, grad=False, borda=1.0, sss=0.05, mundo=True)
    folha = pintado("folha_s", "7af04a", cor2="c8ff6a", emis=1.6, rough=0.5, sss=0.5, grad=False, oclusao=False, borda=0.0, varia=0.4, mundo=True)
    gota = brilha("gota_s", "c8ff6a", 7.0)
    objs = [torno([(0, 0.02), (0.3, 0.02), (0.55, 0.14), (0.7, 0.4), (0.74, 0.66), (0.68, 0.92), (0.5, 1.14), (0.3, 1.28), (0.22, 1.36), (0.2, 1.5), (0.2, 1.72), (0.27, 1.76), (0.27, 1.84), (0.17, 1.84), (0, 1.84)], vidro, nome="frasco"),
            torno([(0, 0.08), (0.28, 0.08), (0.5, 0.18), (0.64, 0.4), (0.68, 0.66), (0.62, 0.9), (0.5, 1.04), (0, 1.04)], liquido, nome="seiva"),
            torno([(0, 1.7), (0.17, 1.7), (0.19, 1.86), (0.23, 2.02), (0.2, 2.06), (0, 2.06)], rolha, 20, nome="rolha")]
    o, cu = curva("raizes_s", casca, 1.0); cu.bevel_resolution = 3; bm = bmesh.new()
    for k in range(4):      # raízes abraçando o frasco
        a = k / 4 * math.tau + rnd.uniform(-0.3, 0.3); gira = rnd.choice((-1, 1)) * rnd.uniform(1.6, 2.6); h = rnd.uniform(0.6, 1.25); m = 16; pts = []; rs = []
        for i in range(m + 1):
            t = i / m; z = -0.2 + (h + 0.2) * t; rad = 1.35 - 0.6 * min(1.0, t * 2.2) + (0.0 if t < 0.45 else 0.0); rad = max(rad, 0.1 + 0.68 * math.sqrt(max(0.0, 1 - ((z - 0.62) / 0.75) ** 2)) if 0 < z < 1.3 else rad)
            pts.append(Vector((math.cos(a + gira * t) * rad, math.sin(a + gira * t) * rad, z))); rs.append(0.085 * (1 - t) ** 0.6 + 0.012)
        fio(cu, pts, rs)
        for i in (9, 12, 15):
            fora = Vector((pts[i].x, pts[i].y, 0.4)).normalized(); e = rnd.uniform(0.07, 0.12)
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=e, matrix=Matrix.Translation(pts[i] + fora * (rs[i] + e)) @ fora.to_track_quat('Y', 'Z').to_matrix().to_4x4() @ Matrix.Diagonal((0.55, 1.5, 0.12, 1)))
    objs += [o, malha("folhas_s", bm, folha, liso=True)]
    bm = bmesh.new()      # gotas de seiva: escorrendo pelo vidro, pingando e subindo como vaga-lumes
    for (x, y, z, r, sz) in [(0.2, -0.2, 1.62, 0.05, 1.5), (0.5, -0.5, 0.95, 0.045, 1.8), (-0.45, -0.52, 0.8, 0.04, 1.6), (0.25, -0.16, 1.42, 0.03, 2.2)] + [(rnd.uniform(-1.3, 1.3), rnd.uniform(-1.0, 0.4), rnd.uniform(0.3, 2.9), rnd.uniform(0.02, 0.05), 1.0) for _ in range(22)]:
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=Matrix.Translation((x, y, z)) @ Matrix.Diagonal((1, 1, sz, 1)))
    objs.append(malha("gotas_s", bm, gota, liso=True))
    luz_ponto(sc, (0, -1.0, 0.7), "9aff5a", 260, 0.3, vol=0.5); luz_ponto(sc, (0, 0.9, 1.0), "9aff5a", 320, 0.3, vol=0.5)
    return marca(objs), objs[:3]      # no enquadramento só conta o frasco

def d_seiva(sc, C, objs, cam):
    estrelas(cam, brilha("estrela_s", "f4ffb8", 14.0), [(0.3, 0.7, 3.0, 0.11), (0.71, 0.78, 3.1, 0.09), (0.66, 0.4, 2.8, 0.06), (0.33, 0.45, 3.0, 0.05), (0.56, 0.9, 3.3, 0.07), (0.24, 0.9, 3.4, 0.05)])

# ---------------------------------------------------------------- maremoto: a parede d'água dobrando por cima
def mat_onda(alt):
    """água da onda: do azul fundo no pé ao verde aceso na crista (a luz atravessa onde ela é fina), com veios de espuma no sentido em que a água sobe"""
    m = bpy.data.materials.new("onda"); m.use_nodes = True; nt = m.node_tree; N = nt.nodes.new; L = nt.links.new
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); geo = N("ShaderNodeNewGeometry"); sep = N("ShaderNodeSeparateXYZ"); L(geo.outputs["Position"], sep.inputs[0])
    uv = N("ShaderNodeUVMap"); suv = N("ShaderNodeSeparateXYZ"); L(uv.outputs["UV"], suv.inputs[0])
    h = conta(nt, 'DIVIDE', sep.outputs["Z"], alt, trava=True)
    mancha = ruido(nt, mapa(nt, geo.outputs["Position"], (0.4, 0.4, 0.55)), 1.0, 3.0, 0.6, 0.8)
    cor = rampa(nt, conta(nt, 'ADD', h, conta(nt, 'MULTIPLY', conta(nt, 'SUBTRACT', mancha, 0.5), 0.3), trava=True), [(0.0, "052238"), (0.28, "0a5878"), (0.58, "12a0a4"), (0.82, "58ecd0"), (1.0, "d8fff4")])
    risco = ruido(nt, mapa(nt, uv.outputs["UV"], (60.0, 3.0, 1.0)), 1.0, 4.0, 0.65, 1.4)
    quanto = conta(nt, 'MULTIPLY', rampa(nt, risco, [(0.5, 0.0), (0.62, 1.0)]), rampa(nt, suv.outputs["Y"], [(0.22, 0.12), (0.6, 0.5), (0.92, 1.0)]))
    cor = mistura(nt, 'MIX', cor, "f2fffb", quanto)
    L(cor, b.inputs["Base Color"]); L(cor, b.inputs["Emission Color"]); b.inputs["Roughness"].default_value = 0.2
    L(conta(nt, 'ADD', rampa(nt, h, [(0.3, 0.05), (0.8, 0.9), (1.0, 1.4)]), conta(nt, 'MULTIPLY', quanto, 0.5)), b.inputs["Emission Strength"])
    bp = N("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.7; L(conta(nt, 'ADD', conta(nt, 'MULTIPLY', risco, 0.6), mancha), bp.inputs["Height"]); L(bp.outputs[0], b.inputs["Normal"])
    return m

def f_maremoto(sc, C):
    sem = C.get("sem", 1); rnd = random.Random(sem); H = 4.2; nx = 120; nv = 64; LARG = 24.0
    espuma = pintado("espuma_m", "f2fdff", cor2="c0ecf4", emis=0.8, rough=0.6, sss=0.6, relevo=0.7, grao=3.0, varia=0.35, grad=False, oclusao=True, borda=0.9, mundo=True)
    borrifo = brilha("borrifo", "eafcff", 3.0)
    bm = bmesh.new(); camada = bm.loops.layers.uv.new("UVMap"); grade = []; onde = {}; pontas = []
    for i in range(nx + 1):
        u = i / nx; x = (u - 0.5) * LARG; h = H * (0.5 + 0.5 * math.exp(-((x - 0.5) / 5.0) ** 2)) * (1 + 0.08 * noise.noise(Vector((x * 0.5, sem, 0))))
        enr = 1.5 + 1.6 * (0.5 + 0.5 * math.tanh((x + 0.3) * 0.55)); R = h * 0.3; col = []
        for j in range(nv + 1):
            t = j / nv
            if t < 0.2: y = -13.0 + 9.0 * t / 0.2; z = 0.0
            elif t < 0.62: s = (t - 0.2) / 0.42; y = -4.0 + 5.2 * s; z = h * 0.9 * s ** 2.3
            else: ang = (t - 0.62) / 0.38 * enr; y = 1.2 - R + R * math.cos(ang); z = h * 0.9 + R * math.sin(ang)
            rip = 0.12 * noise.noise(Vector((x * 0.7, y * 0.7, sem))) + 0.05 * noise.noise(Vector((x * 2.1, y * 2.1, sem + 3)))
            v = bm.verts.new((x, y + 0.22 * x + rip * 0.5, z + rip * (1.0 if t < 0.3 else 0.35))); onde[v] = (u, t); col.append(v)
        grade.append(col); pontas.append((x, col[-1].co.copy(), enr, h))
    for i in range(nx):
        for j in range(nv):
            f = bm.faces.new((grade[i][j], grade[i + 1][j], grade[i + 1][j + 1], grade[i][j + 1]))
            for lp in f.loops: lp[camada].uv = onde[lp.vert]
    onda = malha("onda", bm, mat_onda(H * 1.2), liso=True); objs = [onda]; flocos = []
    gr = onda.modifiers.new("grossura", "SOLIDIFY"); gr.thickness = 0.14; gr.offset = -1.0
    for k, (x, p, enr, h) in enumerate(pontas):      # espuma miúda na beira da crista; onde ela já quebrou, a cortina branca até embaixo
        if abs(x) > 9.0: continue
        for _ in range(4): flocos.append((p + Vector((rnd.uniform(-0.1, 0.1), rnd.uniform(-0.18, 0.18), rnd.uniform(-0.18, 0.18))), rnd.uniform(0.06, 0.17) * (0.8 + 0.5 * enr / 3.1), 1.0))
        if enr > 2.45:
            for z in (0.92, 0.8, 0.68, 0.56, 0.44, 0.32, 0.2, 0.08, 0.03):
                for _ in range(2): flocos.append((Vector((x + rnd.uniform(-0.2, 0.2), p.y - 0.4 * (1 - z) + rnd.uniform(-0.32, 0.32), p.z * z + rnd.uniform(-0.1, 0.1))), rnd.uniform(0.1, 0.24) * (1.35 - 0.5 * z), 1.5 if z > 0.1 else 0.5))
    bm = bmesh.new()      # toda a espuma numa malha só: bolotas pequenas e amassadas, para ler como espuma e não como bolas
    for (c, e, sz) in flocos:
        g = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0); off = Vector((c.x * 3.1, c.y * 1.7, c.z))
        for v in g["verts"]: d = v.co * (1 + 0.3 * noise.noise(v.co * 1.7 + off)); v.co = c + Vector((d.x * e, d.y * e, d.z * e * sz))
    objs.append(malha("espuma", bm, espuma, liso=True))
    bm = bmesh.new()      # borrifo soprado para trás e para cima da crista
    for _ in range(420):
        x, p, enr, h = pontas[rnd.randint(int(nx * 0.2), int(nx * 0.85))]; r = rnd.uniform(0.012, 0.045)
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r, matrix=Matrix.Translation((x + rnd.uniform(-0.1, 0.1), 0.5 + 0.22 * x + rnd.uniform(-1.8, 1.4), h * 1.2 + abs(rnd.gauss(0, 0.45)) - 0.15)))
    objs.append(malha("borrifo", bm, borrifo, liso=True))
    bm = bmesh.new()      # o que conta no enquadramento: o pico da onda, o pé dela e um pouco para cada lado
    for c in ((0.5, 0.2, H * 1.2 + 0.35), (1.6, -3.4, 0.25), (-2.6, 0.2, 3.0), (4.2, 0.2, 2.8)): bm.verts.new(c)
    mede = bpy.data.objects.new("mede", bpy.data.meshes.new("mede")); bm.to_mesh(mede.data); bm.free()
    return marca(objs), [mede]

def cena_mar(sc, C, objs, cam):
    sem = C.get("sem", 1); rnd = random.Random(sem)
    ceu(sc, "0c3a4a", "4aa0a8", "07121c", amb="4a90a8", amb_forca=0.18, nuvens=("050c14", 1.7, 0.9, sem), meio_em=0.45,
        brilhos=[(0.32, 0.66, 0.5, "e8fff0", 1.2), (0.7, 0.4, 0.3, "ffe0b0", 0.35)])
    ar = ("4a98a8", 10.0, 50.0, 0.9)
    longe = pintado("rocha_m", "16242c", rough=1.0, relevo=0.5, grao=0.6, varia=0.4, mundo=True, grad=False, borda=0.0, sss=0.0, oclusao=False, ar=ar)
    vapor = brilha("vapor_m", "e8fbff", 0.9, alfa=0.3, some_borda=True); gota = brilha("gota_m", "eafcff", 3.0)
    espalha(cam, [(0.1, 0.5, 30.0, 1.6), (0.18, 0.44, 38.0, 2.2), (0.93, 0.4, 42.0, 2.6)], lambda x: x, lambda i, p, l: espigao((p.x, p.y, -0.5), p.z + 0.5, l, longe, sem * 3 + i, ponta=0.25))
    for i, (x, y, z, e) in enumerate([(3.5, -1.8, 0.4, 1.3), (5.5, -1.0, 0.5, 1.6), (1.0, 1.4, 5.3, 1.4), (3.0, 1.8, 5.0, 1.6)]): fofo((x, y, z), (e, e * 0.9, e * 0.6), vapor, sem + 80 + i)
    particulas(cam, 80, gota, 2.2, 11.0, (0.005, 0.014), sem); particulas(cam, 40, gota, 2.5, 9.0, (0.003, 0.006), sem + 3, estica=((0.5, 0.3, 0.6), 7.0))
    nevoa(sc, "9ad0d8", 0.01, 0.6)
    luz_foco(sc, (6.0, 9.0, 9.5), (0.5, 0, 3.0), "f0fff4", 30000, 50, vol=0.4)          # o sol rasgando por trás: acende a crista e a espuma
    luz_area(sc, (-6.0, -5.0, 5.0), (0.5, -1.0, 2.4), "e0f4ff", 2600, 4.0, vol=0.0)
    luz_area(sc, (-1.0, -6.0, 0.6), (1.0, -1.0, 1.8), "2a7a9a", 600, 4.0, vol=0.0)

CENARIOS["termas"] = dict(monta=cena_termas, borda="c8fbff", pintura=dict(sombra=(0.94, 0.99, 1.07), luzes=(1.05, 1.01, 0.95)))
CENARIOS["mar"] = dict(monta=cena_mar, borda="d8fff4", pintura=dict(sombra=(0.94, 0.99, 1.06), luzes=(1.03, 1.02, 0.97)))
FEITICOS = {"geiser": f_geiser, "enraizar": f_enraizar, "trovoada": f_trovoada, "seiva": f_seiva, "maremoto": f_maremoto}
CARTAS_FEITICOS = {
    "geiser": dict(cena="termas", sem=4, quadro=dict(alt=0.84, larg=1.2, de=(0.28, -1.0, 0.02), lente=38.0)),
    "enraizar": dict(cena="planta", sem=6, clarao=0.6, quadro=dict(alt=0.8, larg=1.0, de=(0.3, -1.0, 0.1)), depois=d_enraizar),
    "trovoada": dict(cena="eletrico", sem=7, sem_raio=True, nevoa=0.35, pintura=dict(brilho=0.32), quadro=dict(alt=0.9, larg=1.3, de=(0.2, -1.0, -0.03), lente=38.0)),
    "seiva": dict(cena="planta", sem=9, espelha=True, clarao=0.3, pintura=dict(brilho=0.3), quadro=dict(alt=0.6, larg=0.8, de=(-0.3, -1.0, 0.16)), depois=d_seiva),
    "maremoto": dict(cena="mar", sem=2, quadro=dict(alt=0.86, larg=1.05, de=(-1.0, -0.8, -0.22), lente=30.0, fstop=2.0)),
}
