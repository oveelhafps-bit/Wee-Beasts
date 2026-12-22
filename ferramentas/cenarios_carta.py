# Cenários das cartas: um por elemento, montados em volta do assunto (que fica na origem, com uns 2 de altura) e da câmera.
# Carregado por retrato_cena.py, que já trouxe criaturas.py e os nós (pintado, brilha, rampa, ruido...). Não roda sozinho.
# Peças: céu pintado no fundo do quadro, chão, rochas, espigões, plantas do pacote de natureza (CC0), cristais, raios,
# faíscas no ar, névoa de verdade e as luzes. As peças de primeiro plano e as faíscas são postas pelo quadro da câmera (na_tela).

# ---------------------------------------------------------------- luz, céu e névoa
def mira(o, pos, alvo): o.location = pos; o.rotation_euler = (Vector(alvo) - Vector(pos)).to_track_quat('-Z', 'Y').to_euler(); return o
def luz_area(sc, pos, alvo, cor, watts, tam=2.5, vol=0.25):
    l = bpy.data.lights.new("area", 'AREA'); l.shape = 'DISK'; l.size = tam; l.color = lin(cor)[:3]; l.energy = watts; l.volume_factor = vol
    o = bpy.data.objects.new("area", l); sc.collection.objects.link(o); return mira(o, pos, alvo)
def luz_foco(sc, pos, alvo, cor, watts, graus=45.0, mescla=0.6, vol=1.0, raio=0.3, riscos=0.0):
    """riscos > 0: a luz sai em faixas (é o que desenha os feixes na névoa)"""
    l = bpy.data.lights.new("foco", 'SPOT'); l.spot_size = math.radians(graus); l.spot_blend = mescla; l.shadow_soft_size = raio
    l.color = lin(cor)[:3]; l.energy = watts; l.volume_factor = vol
    if riscos:
        l.use_nodes = True; nt = l.node_tree; em = next(n for n in nt.nodes if n.type == 'EMISSION'); tc = nt.nodes.new("ShaderNodeTexCoord")
        nt.links.new(rampa(nt, ruido(nt, tc.outputs["Normal"], riscos, 2.0, 0.5), [(0.4, 0.05), (0.62, 1.6)]), em.inputs["Strength"])
    o = bpy.data.objects.new("foco", l); sc.collection.objects.link(o); return mira(o, pos, alvo)
def luz_ponto(sc, pos, cor, watts, raio=0.15, vol=1.0):
    l = bpy.data.lights.new("ponto", 'POINT'); l.shadow_soft_size = raio; l.color = lin(cor)[:3]; l.energy = watts; l.volume_factor = vol
    o = bpy.data.objects.new("ponto", l); sc.collection.objects.link(o); o.location = pos; return o

def ceu(sc, baixo, meio, alto, amb, amb_forca=0.4, brilhos=(), nuvens=None, meio_em=0.45, forca=1.0):
    """fundo pintado na tela (degradê, nuvens e clarões no lugar do quadro que se pedir); o resto da cena recebe só a cor 'amb'"""
    w = bpy.data.worlds.new("ceu"); sc.world = w; w.use_nodes = True; nt = w.node_tree; N = nt.nodes.new; L = nt.links.new
    bg = next(n for n in nt.nodes if n.type == 'BACKGROUND'); out = next(n for n in nt.nodes if n.type == 'OUTPUT_WORLD')
    tc = N("ShaderNodeTexCoord"); sep = N("ShaderNodeSeparateXYZ"); L(tc.outputs["Window"], sep.inputs[0])
    cor = rampa(nt, sep.outputs["Y"], [(0.0, baixo), (meio_em, meio), (1.0, alto)], 'EASE')
    if nuvens:
        cn, escala, quanto, sem = nuvens
        r = ruido(nt, mapa(nt, tc.outputs["Window"], (escala, escala * 2.3, 1.0), (sem * 1.7, sem * 0.9, 0.0)), 1.0, 5.0, 0.62, 0.9)
        cor = mistura(nt, 'MIX', cor, cn, rampa(nt, r, [(0.4, 0.0), (0.66, quanto)]))
    for (x, y, raio, cb, f) in brilhos:
        d = vetor(nt, 'DISTANCE', tc.outputs["Window"], (x, y, 0.0))
        g = conta(nt, 'POWER', conta(nt, 'SUBTRACT', 1.0, conta(nt, 'DIVIDE', d, raio), trava=True), 2.0)
        cor = mistura(nt, 'ADD', cor, vezes(cb, f), g)
    pint = N("ShaderNodeBackground"); L(cor, pint.inputs[0]); pint.inputs[1].default_value = forca
    bg.inputs[0].default_value = lin(amb); bg.inputs[1].default_value = amb_forca
    lp = N("ShaderNodeLightPath"); mx = N("ShaderNodeMixShader"); L(lp.outputs["Is Camera Ray"], mx.inputs[0]); L(bg.outputs[0], mx.inputs[1]); L(pint.outputs[0], mx.inputs[2])
    L(mx.outputs[0], out.inputs["Surface"])

def nevoa(sc, cor, dens, anis=0.6, caixa=((-45, 45), (-16, 70), (-6, 34))):
    (x0, x1), (y0, y1), (z0, z1) = caixa
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)); o = bpy.context.object; o.scale = (x1 - x0, y1 - y0, z1 - z0)
    m = bpy.data.materials.new("nevoa"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); out = nt.nodes.new("ShaderNodeOutputMaterial"); vs = nt.nodes.new("ShaderNodeVolumeScatter")
    vs.inputs["Color"].default_value = lin(cor); vs.inputs["Density"].default_value = dens; vs.inputs["Anisotropy"].default_value = anis
    nt.links.new(vs.outputs[0], out.inputs["Volume"]); o.data.materials.append(m); return o

def na_tela(cam, x, y, dist):
    """ponto do mundo que aparece em (x, y) do quadro (0 a 1, y para cima) a 'dist' da câmera"""
    t = math.tan(cam.data.angle / 2)
    return cam.matrix_world @ Vector(((x - 0.5) * 2 * t * dist, (y - 0.5) * 2 * t * dist, -dist))

# ---------------------------------------------------------------- peças
def malha(nome, bm, mat, liso=False):
    me = bpy.data.meshes.new(nome); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = liso
    o = bpy.data.objects.new(nome, me); bpy.context.scene.collection.objects.link(o); me.materials.append(mat); return o

def terreno(mat, sem=0, lado=80.0, n=120, forca=0.6, grao=0.22, plano=2.0, y0=-14.0, z0=0.0, sobe=0.0, vale=0.0):
    """chão ondulado; perto da origem fica no z0 certo, sobe para o fundo (sobe) e para os lados (vale)"""
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=n, y_segments=n, size=lado / 2); off = Vector((sem * 5.3, sem * 2.9, 0))
    for v in bm.verts:
        v.co.y += lado / 2 + y0; p = v.co; d = math.hypot(p.x, p.y)
        k = min(1.0, max(0.0, (d - plano) / (plano * 2.5))); k = k * k * (3 - 2 * k)
        h = noise.noise(Vector((p.x * grao, p.y * grao, 0)) + off) + 0.45 * noise.noise(Vector((p.x * grao * 2.7, p.y * grao * 2.7, 3)) + off)
        v.co.z = z0 + h * forca * k + sobe * max(0.0, p.y - 2.0) + vale * max(0.0, abs(p.x) - 3.0) ** 1.5
    return malha("chao", bm, mat, liso=True)

def rochedo(pos, esc, mat, sem=0, sub=4, forca=0.3, rot=(0, 0, 0), topo=None, liso=False):
    """rocha lascada: bola deformada e cortada por uns planos; topo = altura (antes da escala) onde ela fica chata"""
    rnd = random.Random(sem * 7 + 1); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    off = Vector((sem * 3.1, sem * 1.7, sem * 2.3)); cortes = [(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.3, 1))).normalized(), rnd.uniform(0.62, 0.9)) for _ in range(5)]
    for v in bm.verts:
        p = v.co.normalized(); v.co = p * (1 + noise.noise(p * 1.2 + off) * forca + noise.noise(p * 3.1 + off) * forca * 0.4)
        for nn, d0 in cortes:
            h = v.co.dot(nn)
            if h > d0: v.co -= nn * (h - d0) * 0.9
        if topo is not None and v.co.z > topo: v.co.z = topo + (v.co.z - topo) * 0.08
    o = malha("rocha", bm, mat, True); o.location = pos; o.scale = esc; o.rotation_euler = rot
    if not liso: o.data.set_sharp_from_angle(angle=0.5)      # redonda onde é redonda, com quina viva nos cortes
    return o

def espigao(pos, alt, larg, mat, sem=0, seg=10, aneis=16, tomba=(0.0, 0.0), ponta=0.12):
    """penhasco em agulha: anéis que afinam para cima, com degraus e lascas"""
    bm = bmesh.new(); cams = []
    for j in range(aneis + 1):
        t = j / aneis; r = larg * ((1 - t) ** 0.75 * (1 - ponta) + ponta) * (1 + 0.2 * math.sin(t * 9 + sem * 1.3) * (1 - t))
        cx = tomba[0] * t * alt + 0.25 * larg * noise.noise(Vector((t * 2.2, sem * 3.7, 0))); cy = tomba[1] * t * alt + 0.25 * larg * noise.noise(Vector((t * 2.2, sem * 1.9, 5)))
        cams.append([bm.verts.new((cx + math.cos(i / seg * math.tau) * r * (1 + 0.3 * noise.noise(Vector((math.cos(i / seg * math.tau) * 1.4, math.sin(i / seg * math.tau) * 1.4, t * 4.5 + sem * 7.3)))),
                                   cy + math.sin(i / seg * math.tau) * r * (1 + 0.3 * noise.noise(Vector((math.cos(i / seg * math.tau) * 1.4 + 9, math.sin(i / seg * math.tau) * 1.4, t * 4.5 + sem * 7.3)))), t * alt)) for i in range(seg)])
    for j in range(aneis):
        for i in range(seg): bm.faces.new((cams[j][i], cams[j][(i + 1) % seg], cams[j + 1][(i + 1) % seg], cams[j + 1][i]))
    bm.faces.new(cams[-1])
    o = malha("espigao", bm, mat); o.location = pos; return o

GLB = {}
def traz(nome, pos, alt=None, larg=None, giro=0.0, mats=None, tomba=(0.0, 0.0), chave=None):
    """peça do pacote de natureza, com os materiais trocados pelos da cena (mats: começo do nome do material -> material)"""
    ch = chave or nome
    if ch not in GLB:
        antes = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(NAT, nome + ".glb")); novos = [o for o in bpy.data.objects if o not in antes]
        bpy.context.view_layer.update(); bm = bmesh.new(); usados = []
        for o in novos:
            if o.type != 'MESH': continue
            me = o.data.copy(); me.transform(o.matrix_world); base = len(usados)
            for s in o.material_slots:
                nm = s.material.name if s.material else ""; troca = None
                for pre, mt in (mats or {}).items():
                    if nm.startswith(pre) and (troca is None or len(pre) > troca[0]): troca = (len(pre), mt)
                usados.append(troca[1] if troca else s.material)
            for p in me.polygons: p.material_index += base
            bm.from_mesh(me); bpy.data.meshes.remove(me)
        me = bpy.data.meshes.new(ch); bm.to_mesh(me); bm.free()
        for mt in usados: me.materials.append(mt)
        for o in novos: bpy.data.objects.remove(o)
        cs = [v.co for v in me.vertices]; GLB[ch] = (me, Vector([min(c[i] for c in cs) for i in range(3)]), Vector([max(c[i] for c in cs) for i in range(3)]))
    me, mn, mx = GLB[ch]; s = alt / (mx.z - mn.z) if alt else larg / max(mx.x - mn.x, mx.y - mn.y)
    o = bpy.data.objects.new(ch, me); bpy.context.scene.collection.objects.link(o); o.scale = (s, s, s); o.rotation_euler = (tomba[0], tomba[1], giro)
    o.location = Vector(pos) - o.rotation_euler.to_matrix() @ Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z)) * s
    return o

def particulas(cam, n, mat, perto=3.0, longe=16.0, tam=(0.012, 0.03), sem=1, estica=None, faixa=((0.0, 1.0), (0.0, 1.0)), nao=None, sub=1):
    """bolinhas de luz espalhadas dentro do quadro (as de perto viram discos desfocados); estica = (direção, quanto) faz riscos"""
    rnd = random.Random(sem); bm = bmesh.new()
    for i in range(n):
        d = perto + (longe - perto) * rnd.random() ** 1.6
        p = na_tela(cam, rnd.uniform(*faixa[0]), rnd.uniform(*faixa[1]), d); r = rnd.uniform(*tam) * (0.6 + 1.2 * rnd.random() ** 2) * (0.5 + d / 9.0)
        if nao and (p - Vector(nao[0])).length < nao[1]: continue
        m = Matrix.Translation(p)
        if estica:
            dr = (Vector(estica[0]) + Vector((rnd.uniform(-0.35, 0.35), rnd.uniform(-0.35, 0.35), rnd.uniform(-0.35, 0.35)))).normalized()
            m = m @ dr.to_track_quat('Z', 'Y').to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, estica[1] * rnd.uniform(0.5, 1.5), 1))
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r, matrix=m)
    return malha("particulas", bm, mat, liso=True)

def relampago(p0, p1, mat, esp=0.06, sem=0, ramos=4, tremor=0.16, n=11, _nivel=0):
    """raio em zigue-zague de p0 a p1, com ramos que saem para baixo e para fora"""
    rnd = random.Random(sem * 13 + _nivel); p0 = Vector(p0); p1 = Vector(p1); eixo = p1 - p0; comp = eixo.length
    lado = eixo.cross(Vector((0, 1, 0))).normalized(); fundo = eixo.cross(lado).normalized(); pts = []
    for i in range(n + 1):
        t = i / n; k = math.sin(t * math.pi) ** 0.5 if 0 < i < n else 0.0
        pts.append(p0 + eixo * t + (lado * rnd.uniform(-1, 1) + fundo * rnd.uniform(-0.3, 0.3)) * tremor * comp * k * (1.0 if i % 2 else 0.55))
    cu = bpy.data.curves.new("raio", 'CURVE'); cu.dimensions = '3D'; sp = cu.splines.new('POLY'); sp.points.add(n)
    for i, (pt, c) in enumerate(zip(sp.points, pts)): pt.co = (c.x, c.y, c.z, 1.0); pt.radius = 1.0 - 0.6 * i / n
    cu.bevel_depth = esp; cu.bevel_resolution = 2; cu.use_fill_caps = True
    o = bpy.data.objects.new("raio", cu); bpy.context.scene.collection.objects.link(o); cu.materials.append(mat); objs = [o]
    for r in range(ramos):
        i = rnd.randint(min(2, n - 1), max(2, n - 3)); a = pts[i]; dr = (eixo.normalized() * rnd.uniform(0.5, 1.0) + lado * rnd.choice((-1, 1)) * rnd.uniform(0.5, 1.1)).normalized()
        objs += relampago(a, a + dr * comp * rnd.uniform(0.18, 0.4), mat, esp * 0.5, sem + r + 1, ramos // 3, tremor * 1.2, max(4, n // 2), _nivel + 1)
    return objs

def cristais(pos, alt, mat, n=5, sem=0, abre=0.55, seg=6):
    """moita de cristais em ponta, de pé e abertos em leque"""
    rnd = random.Random(sem * 5 + 3); bm = bmesh.new()
    for i in range(n):
        h = alt * (1.0 if i == 0 else rnd.uniform(0.35, 0.8)); r = h * rnd.uniform(0.11, 0.17)
        ang = rnd.uniform(0, math.tau); tomb = 0.0 if i == 0 else rnd.uniform(0.25, abre)
        m = Matrix.Translation(Vector(pos) + Vector((math.cos(ang), math.sin(ang), 0)) * (0.0 if i == 0 else alt * 0.16)) @ Matrix.Rotation(tomb, 4, Vector((-math.sin(ang), math.cos(ang), 0))) @ Matrix.Rotation(rnd.uniform(0, 1), 4, 'Z')
        g = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r * 0.72, depth=h * 0.8, matrix=m @ Matrix.Translation((0, 0, h * 0.4)))
        bmesh.ops.create_cone(bm, cap_ends=False, segments=seg, radius1=r * 0.72, radius2=0.0, depth=h * 0.2, matrix=m @ Matrix.Translation((0, 0, h * 0.9)))
    return malha("cristais", bm, mat)

def fofo(pos, esc, mat, sem=0):
    """bolha de fumaça ou névoa: a borda some (o material vem de brilha(..., some_borda=True))"""
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0); off = Vector((sem * 2.1, sem * 4.3, sem))
    for v in bm.verts: v.co *= 1 + 0.18 * noise.noise(v.co * 1.6 + off)
    o = malha("fofo", bm, mat, liso=True); o.location = pos; o.scale = esc; return o

def cogumelo(pos, alt, chapeu, caule, sem=0):
    """cogumelo de chapéu redondo (o chapéu costuma ser de luz)"""
    rnd = random.Random(sem * 3 + 1); p = Vector(pos); tb = Vector((rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25), 1.0)).normalized(); r = alt * rnd.uniform(0.42, 0.6)
    tubo([p - tb * alt * 0.1, p + tb * alt * 0.45, p + tb * alt * 0.8], alt * 0.11, caule, [1.2, 0.85, 0.75])
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=10, radius=1.0)
    for v in bm.verts: v.co.z = max(v.co.z, -0.12) * 0.7
    o = malha("chapeu", bm, chapeu, liso=True); o.scale = (r, r, r); o.location = p + tb * alt * 0.82; o.rotation_euler = tb.to_track_quat('Z', 'Y').to_euler(); return o

def curva(nome, mat, grossa=1.0, fita=0.0):
    cu = bpy.data.curves.new(nome, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = grossa; cu.bevel_resolution = 2; cu.use_fill_caps = True; cu.extrude = fita
    o = bpy.data.objects.new(nome, cu); bpy.context.scene.collection.objects.link(o); cu.materials.append(mat); return o, cu
def fio(cu, pts, raios, tilt=None):
    sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
    for i, (pt, c) in enumerate(zip(sp.points, pts)):
        pt.co = (c[0], c[1], c[2], 1.0); pt.radius = raios[i] if isinstance(raios, (list, tuple)) else raios
        if tilt: pt.tilt = tilt[i]
    return sp

def coral(pos, alt, mat, sem=0, niveis=3, abre=0.55, raio=None):
    """coral de galhos: cada galho se divide em dois ou três, afinando"""
    rnd = random.Random(sem * 11 + 5); o, cu = curva("coral", mat)
    def galho(p, d, comp, r, nivel):
        pts = [p + d * comp * i / 3 + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0)) * comp * 0.05 * i for i in range(4)]
        fio(cu, pts, [r * (1 - 0.3 * i / 3) for i in range(4)])
        if nivel > 0:
            for k in range(rnd.choice((2, 2, 3))):
                galho(pts[-1], (d + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.1, 0.5))) * abre).normalized(), comp * rnd.uniform(0.6, 0.8), r * 0.68, nivel - 1)
    galho(Vector(pos), Vector((rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15), 1)).normalized(), alt * 0.42, raio or alt * 0.075, niveis); return o

def alga(pos, alt, mat, sem=0, larg=0.1, ondas=2.2, amp=0.22):
    """fitas de alga que sobem ondulando"""
    rnd = random.Random(sem * 17 + 2); o, cu = curva("alga", mat, 0.006, larg); n = 12
    for k in range(rnd.randint(2, 4)):
        fase = rnd.uniform(0, 6); h = alt * rnd.uniform(0.6, 1.0); bx = rnd.uniform(-1, 1) * alt * 0.07; by = rnd.uniform(-1, 1) * alt * 0.07
        fio(cu, [(pos[0] + bx + math.sin(i / n * ondas * math.pi + fase) * amp * alt * 0.3 * i / n, pos[1] + by + math.cos(i / n * ondas * 2.1 + fase) * amp * alt * 0.12 * i / n, pos[2] + i / n * h) for i in range(n + 1)],
            [1.0 - 0.75 * i / n for i in range(n + 1)], [i / n * 2.0 + fase for i in range(n + 1)])
    return o

def anemona(pos, raio, mat, sem=0, n=16, alt=None):
    """tufo de tentáculos que abrem para fora"""
    rnd = random.Random(sem * 23 + 7); o, cu = curva("anemona", mat); alt = alt or raio * 1.3
    for k in range(n):
        ang = k / n * math.tau + rnd.uniform(-0.2, 0.2); rr = raio * rnd.uniform(0.15, 0.7); fora = Vector((math.cos(ang), math.sin(ang), 0)); hh = alt * rnd.uniform(0.75, 1.1)
        fio(cu, [Vector(pos) + fora * (rr + raio * 0.5 * (i / 4) ** 2) + Vector((0, 0, hh * (i / 4) ** 0.8)) for i in range(5)], [raio * 0.09 * (1 - 0.5 * i / 4) for i in range(5)])
    return o

def coluna(pos, alt, raio, mat, sem=0, inteira=False, tomba=(0.0, 0.0)):
    """coluna de ruína em tambores empilhados; a de cima quebrada em bisel"""
    rnd = random.Random(sem * 29 + 3); bm = bmesh.new(); z = raio * 0.5
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, raio * 0.25)) @ Matrix.Diagonal((raio * 2.9, raio * 2.9, raio * 0.5, 1)))
    while z < alt - 0.01:
        hh = min(raio * 1.5 * rnd.uniform(0.8, 1.2), alt - z); r = raio * rnd.uniform(0.92, 1.0)
        bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=r, radius2=r, depth=hh * 0.96, matrix=Matrix.Translation((rnd.uniform(-1, 1) * raio * 0.05, rnd.uniform(-1, 1) * raio * 0.05, z + hh / 2)) @ Matrix.Rotation(rnd.uniform(0, 1), 4, 'Z'))
        z += hh
    if inteira: bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, z + raio * 0.25)) @ Matrix.Diagonal((raio * 2.8, raio * 2.8, raio * 0.5, 1)))
    else:
        nn = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 1.3)).normalized(); d0 = nn.z * (alt - raio * 0.9)
        for v in bm.verts:
            h = v.co.dot(nn) - d0
            if h > 0: v.co -= nn * h
    o = malha("coluna", bm, mat, True); o.data.set_sharp_from_angle(angle=0.6); o.location = pos; o.rotation_euler = (tomba[0], tomba[1], rnd.uniform(0, 3)); return o

def bloco(pos, esc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=pos); o = bpy.context.object; o.scale = esc; o.rotation_euler = rot; o.data.materials.append(mat)
    bv = o.modifiers.new("chanfro", "BEVEL"); bv.width = 0.06 * min(esc); bv.segments = 2; return o

def poca(pos, raio, mat, sem=0, n=36):
    """lâmina de água de borda irregular"""
    bm = bmesh.new(); c = bm.verts.new(pos); anel = []
    for i in range(n):
        a = i / n * math.tau; r = raio * (1 + 0.22 * noise.noise(Vector((math.cos(a) * 1.3 + sem * 3.1, math.sin(a) * 1.3, sem))))
        anel.append(bm.verts.new((pos[0] + math.cos(a) * r, pos[1] + math.sin(a) * r, pos[2])))
    for i in range(n): bm.faces.new((c, anel[i], anel[(i + 1) % n]))
    return malha("poca", bm, mat, liso=True)

# ---------------------------------------------------------------- comum aos cenários
def espalha(cam, lista, X, faz):
    """peças do fundo postas pelo quadro: (x na tela, altura da ponta na tela, distância, ...); devolve onde ficou a ponta de cada uma"""
    pontas = []
    for i, it in enumerate(lista):
        p = na_tela(cam, X(it[0]), it[1], it[2]); pontas.append(p); faz(i, p, *it[3:])
    return pontas
def luzes_do_assunto(sc, alvo, esp, chave, contorno, contorno2, baixo, f=1.0, vol=1.0):
    """as quatro luzes de todo retrato: principal de frente e do alto, dois contornos por trás e a rebatida de baixo. Cada uma = (cor, watts)"""
    luz_area(sc, (-3.4 * esp, -4.2, alvo[2] + 3.5), alvo, chave[0], chave[1] * f, 3.0, vol=0.0)
    luz_foco(sc, (4.6 * esp, 3.6, alvo[2] + 3.3), alvo, contorno[0], contorno[1] * f, 50, vol=0.4 * vol)
    luz_foco(sc, (-4.4 * esp, 3.2, alvo[2] + 1.5), alvo, contorno2[0], contorno2[1] * f, 55, vol=0.3 * vol)
    luz_area(sc, (1.8 * esp, -3.0, alvo[2] - 1.7), alvo, baixo[0], baixo[1] * f, 3.0, vol=0.0)
def frente(cam, mat, sem, onde=((0.04, 0.02, 0.55), (0.97, 0.0, 0.62), (0.3, -0.06, 0.4))):
    """pedras escuras nos cantos de baixo, perto da câmera e fora de foco: dão a moldura e a profundidade"""
    for (x, y, e) in onde: rochedo(na_tela(cam, x, y, 2.6), (e, e, e * 1.2), mat, sem + int(x * 50))

# ---------------------------------------------------------------- elétrico: penhascos na tempestade
def cena_eletrico(sc, C, objs, cam):
    sem = C.get("sem", 1); rnd = random.Random(sem); esp = -1 if C.get("espelha") else 1; voa = C.get("voa", 0.0)
    def X(x): return 0.5 + (x - 0.5) * esp
    ceu(sc, "4a2068", "b85cc0", "04020c", amb="5a4aa8", amb_forca=0.1, nuvens=("080418", 2.0, 0.95, sem), meio_em=0.4,
        brilhos=[(X(0.5), 0.44, 0.4, "ffb8e0", 1.1), (X(0.82), 0.5, 0.3, "ffd0a0", 0.5)])
    ar = ("5a3490", 9.0, 44.0, 0.9)
    rocha = pintado("rocha_c", "4a4270", cor2="5a4a80", rough=0.88, relevo=1.0, grao=1.5, varia=0.5, detalhe="rachado", det_grao=0.8, det_forca=0.5, mundo=True, grad=False, borda=0.7, sss=0.0)
    longe = pintado("rocha_l", "241e48", rough=1.0, relevo=0.4, grao=0.6, varia=0.4, mundo=True, grad=False, borda=0.0, sss=0.0, oclusao=False, ar=ar)
    casca = pintado("casca_c", "2a2238", rough=0.9, relevo=0.8, grao=3.0, varia=0.4, detalhe="veios", mundo=True, grad=False, borda=1.2, sss=0.0)
    raio = brilha("raio_c", "fff0a0", 16.0); faisca = brilha("faisca", "ffe060", 14.0); chuva = brilha("chuva", "c8c0ff", 1.6)
    cristal = pintado("cristal_c", "ffd84a", emis=7.0, rough=0.15, coat=1.0, varia=0.25, relevo=0.0, grad=False, oclusao=False, borda=0.0)
    terreno(longe, sem, forca=1.3, grao=0.16, plano=3.0, z0=-2.4, sobe=0.02, vale=0.2)
    rochedo((0.1, 0.35, -1.75), (2.1, 1.9, 2.2), rocha, sem + 1, topo=0.78)                      # a pedra onde a fera pisa (ou paira)
    rochedo((-2.0 * esp, 1.2, -2.0), (1.5, 1.3, 1.9), rocha, sem + 2); rochedo((2.4 * esp, 2.0, -2.2), (1.9, 1.6, 2.4), rocha, sem + 3)
    # espigões pelo quadro: (x na tela, altura da ponta na tela, distância, largura); o de índice 3 leva o raio
    pontas = []
    for i, (sx, ty, d, l) in enumerate([(0.03, 0.97, 10.0, 1.8), (0.98, 0.84, 11.0, 2.0), (0.23, 0.6, 19.0, 2.0), (0.79, 0.57, 13.5, 1.5), (0.4, 0.5, 34.0, 3.0), (0.61, 0.46, 30.0, 2.6), (0.92, 0.64, 36.0, 4.0), (0.08, 0.7, 38.0, 4.5)]):
        p = na_tela(cam, X(sx), ty, d); pontas.append(p); espigao((p.x, p.y, -2.8), p.z + 2.8, l, longe, sem * 3 + i, tomba=(0.05 * (1 if sx < 0.5 else -1) * esp, 0.0))
    traz("Dead Tree", (-3.3 * esp, 2.4, -0.9), alt=4.6, giro=rnd.uniform(0, 6), mats={"Bark": casca}); traz("Dead Tree-CD4edbPSGm", (3.9 * esp, 4.6, -1.2), alt=6.0, giro=rnd.uniform(0, 6), mats={"Bark": casca})
    p1 = pontas[3]; p0 = na_tela(cam, X(0.9), 1.1, 12.8)
    if not C.get("sem_raio"): relampago(p0, p1, raio, 0.06, sem, ramos=4)
    luz_ponto(sc, p1 + Vector((0.2, -1.0, 1.0)), "fff0b0", 2600, 0.4, vol=0.05); luz_ponto(sc, (p0 + p1) / 2 + Vector((0, -1.2, 0)), "e8d0ff", 1500, 0.5, vol=0.04)
    cristais((-1.55 * esp, -0.35, -0.75), 0.75, cristal, 5, sem); luz_ponto(sc, (-1.5 * esp, -0.5, -0.2), "ffd84a", 60, 0.1)
    cristais((1.9 * esp, 0.9, -0.5), 0.9, cristal, 4, sem + 1); luz_ponto(sc, (1.8 * esp, 0.6, 0.1), "ffd84a", 80, 0.1)
    # primeiro plano: pedras escuras nos cantos de baixo, fora de foco
    for (x, y, e) in [(0.04, 0.02, 0.55), (0.97, 0.0, 0.62), (0.3, -0.06, 0.4)]:
        rochedo(na_tela(cam, x, y, 2.6), (e, e, e * 1.2), rocha, sem + int(x * 50))
    particulas(cam, 70, faisca, 2.5, 14.0, (0.008, 0.02), sem, nao=((0, 0, 1.1 + voa), 0.2))
    particulas(cam, 26, faisca, 3.0, 10.0, (0.004, 0.008), sem + 5, estica=((0.5 * esp, 0.2, 1.0), 9.0))
    particulas(cam, 70, chuva, 3.5, 16.0, (0.002, 0.0035), sem + 8, estica=((0.22 * esp, 0.0, -1.0), 40.0))
    nevoa(sc, "a090e0", 0.006 * C.get("nevoa", 1.0), 0.55)
    alvo = (0, 0, 1.1 + voa)
    luz_area(sc, (-3.4 * esp, -4.2, 4.6 + voa), alvo, "f0e8ff", 1300, 3.0, vol=0.0)           # luz principal, fria
    luz_foco(sc, (4.6 * esp, 3.6, 4.4 + voa), alvo, "ffdc5a", 7000, 50, vol=0.5)                 # contorno quente, do lado do raio
    luz_foco(sc, (-4.4 * esp, 3.2, 2.6 + voa), alvo, "c868ff", 5200, 55, vol=0.35)               # contorno roxo do outro lado
    luz_area(sc, (1.8 * esp, -3.0, -0.6), alvo, "5a48c0", 260, 3.0, vol=0.0)                     # rebatida de baixo

# ---------------------------------------------------------------- planta: mata de musgo com cogumelos de luz
def cena_planta(sc, C, objs, cam):
    sem = C.get("sem", 1); rnd = random.Random(sem); esp = -1 if C.get("espelha") else 1; voa = C.get("voa", 0.0)
    def X(x): return 0.5 + (x - 0.5) * esp
    ceu(sc, "0a2422", "35a892", "06140f", amb="3a8a78", amb_forca=0.12, nuvens=("04100c", 2.6, 0.9, sem), meio_em=0.55,
        brilhos=[(X(0.52), 0.66, 0.5, "d8fff0", 1.8 * C.get("clarao", 1.0)), (X(0.4), 0.45, 0.3, "8affd0", 0.4)])
    ar = ("2f9484", 7.0, 38.0, 0.9)
    musgo = pintado("musgo_c", "3f7a30", cor2="4f8a34", rough=1.0, sheen=0.8, relevo=1.0, grao=2.4, varia=0.5, mundo=True, grad=False, borda=0.8, sss=0.1)
    terra = pintado("terra_c", "2a3a24", cor2="34462a", rough=1.0, relevo=0.8, grao=1.0, varia=0.45, mundo=True, grad=False, borda=0.0, ar=ar, oclusao=False)
    casca = pintado("casca_p", "2a2620", cor2="33301f", rough=0.95, relevo=1.0, grao=2.2, varia=0.45, detalhe="veios", det_grao=1.2, mundo=True, grad=False, borda=0.9, sss=0.0, ar=ar)
    folha = pintado("folha_p", "1f5a3c", cor2="2a6a40", rough=0.6, sss=0.3, relevo=0.3, grao=2.0, varia=0.5, mundo=True, grad=False, borda=0.8, ar=ar, oclusao=False)
    capim = pintado("capim", "3a8a34", cor2="4a9a38", rough=0.6, sss=0.4, relevo=0.2, grao=3.0, varia=0.5, mundo=True, grad=False, borda=1.0, oclusao=False)
    flor = pintado("flor", "ffd0f0", emis=0.6, rough=0.5, sss=0.5, varia=0.2, mundo=True, grad=False, oclusao=False, borda=0.5)
    chapeu = pintado("chapeu_luz", "ff8a2a", emis=4.5, rough=0.4, sss=0.4, varia=0.4, detalhe="pintas", det_grao=6.0, det_forca=0.5, grad=False, oclusao=False, borda=0.0)
    caule = pintado("caule_luz", "ffe2b0", emis=0.8, rough=0.6, sss=0.5, varia=0.2, grad=False, oclusao=False, borda=0.0)
    esporo = brilha("esporo", "e8ff9a", 10.0); esporo2 = brilha("esporo2", "ffb04a", 10.0)
    M = {"Bark": casca, "Leaves": folha, "Grass": capim, "Flowers": flor, "Rocks": musgo, "Mushrooms": chapeu}
    terreno(terra, sem, forca=0.9, grao=0.2, plano=2.6, z0=-1.5, sobe=0.03)
    rochedo((0.1, 0.3, -1.25), (2.3, 2.0, 1.6), musgo, sem + 1, topo=0.78, liso=True)      # o morrinho de musgo
    # troncos: (x na tela, -, distância, altura, modelo)
    espalha(cam, [(-0.05, 0.5, 6.5, 16.0, "Twisted Tree"), (1.05, 0.5, 7.5, 18.0, "Twisted Tree-7PDBpElkQr"), (0.2, 0.5, 15.0, 14.0, "Tree"), (0.83, 0.5, 13.5, 17.0, "Twisted Tree-8oraKn9m0x"),
                  (0.4, 0.5, 27.0, 15.0, "Tree-QVOop92WmG"), (0.62, 0.5, 23.0, 14.0, "Pine"), (0.08, 0.5, 30.0, 19.0, "Tree"), (0.92, 0.5, 32.0, 20.0, "Twisted Tree")], X,
            lambda i, p, h, nome: traz(nome, (p.x, p.y, -1.8), alt=h, giro=rnd.uniform(0, 6), mats=M))
    for i, (x, y, l, nome) in enumerate([(-2.0, 0.9, 2.6, "Fern"), (2.3, 1.4, 3.0, "Fern"), (-1.2, 2.2, 1.6, "Bush"), (1.5, 2.6, 1.8, "Bush with Flowers"), (-2.6, -0.4, 1.0, "Grass Wispy"), (2.0, -0.2, 0.9, "Tall Grass"),
                                         (0.9, -1.2, 0.5, "Clover"), (-0.9, -1.25, 0.5, "Clover"), (3.2, 0.2, 1.3, "Plant"), (-3.3, 1.2, 1.4, "Plant")]):
        traz(nome, (x * esp, y, -1.25 if abs(x) > 1.8 else -0.55), larg=l, giro=rnd.uniform(0, 6), mats=M)
    for i, (x, y, z, h) in enumerate([(-1.55, -0.45, -0.5, 0.62), (-1.9, -0.1, -0.7, 0.42), (-1.3, -0.75, -0.62, 0.3), (1.85, 0.5, -0.5, 0.75), (2.2, 0.2, -0.75, 0.45), (1.55, 0.95, -0.4, 0.34), (-3.0, 3.5, -1.3, 0.9), (3.6, 4.5, -1.3, 1.1)]):
        cogumelo((x * esp, y, z), h, chapeu, caule, sem + i)
    luz_ponto(sc, (-1.6 * esp, -0.6, 0.0), "ff9a3a", 45, 0.1); luz_ponto(sc, (1.9 * esp, 0.3, 0.1), "ff9a3a", 60, 0.1); luz_ponto(sc, (-3.0 * esp, 3.0, -0.3), "ff9a3a", 90, 0.2)
    traz("Fern", na_tela(cam, 0.02, -0.04, 2.5), larg=2.0, giro=1.0, mats=M); traz("Plant", na_tela(cam, 0.97, -0.06, 2.4), larg=1.2, giro=2.0, mats=M); traz("Tall Grass", na_tela(cam, 0.22, -0.16, 2.2), larg=0.5, mats=M)
    particulas(cam, 60, esporo, 2.5, 13.0, (0.008, 0.02), sem, nao=((0, 0, 1.1 + voa), 0.2)); particulas(cam, 22, esporo2, 2.5, 11.0, (0.008, 0.018), sem + 3)
    nevoa(sc, "b0e8d8", 0.011, 0.6)
    luz_foco(sc, (-2.0 * esp, 8.0, 15.0), (0.4 * esp, 0.0, 0.3), "e8fff0", 60000, 34, mescla=0.5, vol=1.0, raio=0.6, riscos=7.0)      # feixes descendo pela copa
    luzes_do_assunto(sc, (0, 0, 1.1 + voa), esp, ("fff4dc", 1150), ("d8ff8a", 6000), ("5affd8", 4200), ("2a6a5a", 240), C.get("luz", 1.0))

# ---------------------------------------------------------------- pedra: desfiladeiro com ruínas e cristais de âmbar
def cena_pedra(sc, C, objs, cam):
    sem = C.get("sem", 1); rnd = random.Random(sem); esp = -1 if C.get("espelha") else 1; voa = C.get("voa", 0.0)
    def X(x): return 0.5 + (x - 0.5) * esp
    ceu(sc, "1c2c40", "78b0dc", "e4f2ff", amb="6a90b8", amb_forca=0.14, meio_em=0.5, nuvens=("5a84b0", 1.6, 0.3, sem),
        brilhos=[(X(0.5), 0.72, 0.5, "ffffff", 0.9), (X(0.5), 0.5, 0.3, "ffe8c8", 0.35)])
    ar = ("a0cdf0", 7.0, 40.0, 0.92)
    rocha = pintado("rocha_p", "5a5a6a", cor2="6a6470", rough=0.9, relevo=1.0, grao=1.4, varia=0.5, detalhe="rachado", det_grao=0.7, det_forca=0.5, mundo=True, grad=False, borda=0.7, sss=0.0)
    parede = pintado("parede", "1e3446", cor2="2c4a5c", rough=1.0, relevo=0.6, grao=0.5, varia=0.45, mundo=True, grad=False, borda=0.0, sss=0.0, oclusao=False, ar=ar)
    ruina = pintado("ruina", "8a8478", cor2="9a9484", rough=0.9, relevo=0.8, grao=2.0, varia=0.4, detalhe="rachado", det_grao=1.5, det_forca=0.35, mundo=True, grad=False, borda=0.6, sss=0.0, ar=ar)
    chao = pintado("chao_p", "4a443e", cor2="56504a", rough=1.0, relevo=0.8, grao=1.2, varia=0.4, mundo=True, grad=False, borda=0.0, sss=0.0, oclusao=False, ar=ar)
    cristal = pintado("cristal_p", "ff9a2a", emis=6.0, rough=0.15, coat=1.0, varia=0.3, relevo=0.0, grad=False, oclusao=False, borda=0.0)
    po = brilha("po", "ffd8a0", 5.0)
    terreno(chao, sem, forca=0.8, grao=0.25, plano=2.6, z0=-1.3, sobe=0.015, vale=0.3)
    rochedo((0.1, 0.3, -1.3), (2.4, 2.1, 1.65), rocha, sem + 1, topo=0.78)
    rochedo((-2.3 * esp, 1.0, -1.5), (1.3, 1.1, 1.4), rocha, sem + 2); rochedo((2.6 * esp, 1.8, -1.6), (1.6, 1.4, 1.7), rocha, sem + 3)
    # paredões fechando os lados, com a fresta clara no meio: (x na tela, ponta na tela, distância, largura)
    espalha(cam, [(-0.03, 1.3, 7.5, 2.2), (1.04, 1.25, 8.0, 2.4), (0.11, 1.12, 13.0, 3.0), (0.9, 1.15, 12.0, 2.8), (0.26, 0.92, 22.0, 3.6), (0.76, 0.95, 20.0, 3.4), (0.4, 0.72, 36.0, 5.0), (0.61, 0.68, 34.0, 5.0)], X,
            lambda i, p, l: espigao((p.x, p.y, -1.8), p.z + 1.8, l, parede, sem * 3 + i, ponta=0.5, tomba=(0.03 * (1 if i % 2 else -1) * esp, 0.0)))
    p = na_tela(cam, X(0.25), 0.5, 8.5); coluna((p.x, p.y, -1.4), 4.4, 0.4, ruina, sem); p = na_tela(cam, X(0.78), 0.5, 9.5); coluna((p.x, p.y, -1.4), 2.7, 0.44, ruina, sem + 1, tomba=(0.08, 0.05))
    p = na_tela(cam, X(0.36), 0.5, 17.0); coluna((p.x - 1.1, p.y, -1.5), 4.2, 0.5, ruina, sem + 2, inteira=True); coluna((p.x + 1.3, p.y, -1.5), 4.2, 0.5, ruina, sem + 3, inteira=True)
    bloco((p.x + 0.1, p.y, 3.3), (2.2, 0.6, 0.42), ruina, (0.0, 0.04, 0.0))
    bloco((2.9 * esp, 0.4, -1.0), (0.5, 0.42, 0.3), ruina, (0.2, 0.5, 0.7)); bloco((-2.8 * esp, -0.3, -1.05), (0.42, 0.36, 0.28), ruina, (0.3, 0.2, 1.9))
    for i, (x, y, z, h, w) in enumerate([(-1.75, -0.25, -0.8, 0.8, 110), (2.05, 0.8, -0.65, 1.0, 160), (-3.4, 3.0, -1.2, 1.3, 260), (4.4, 5.0, -1.2, 1.6, 360)]):
        cristais((x * esp, y, z), h, cristal, 5, sem + i); luz_ponto(sc, (x * esp, y - 0.25, z + h * 0.7), "ff9a3a", w, 0.12)
    for i, (x, d, h, w) in enumerate([(0.12, 6.3, 2.0, 420), (0.89, 6.8, 2.4, 520)]):      # moitas grandes de âmbar dos dois lados, atrás da fera
        p = na_tela(cam, X(x), 0.5, d); cristais((p.x, p.y, -1.35), h, cristal, 6, sem + 9 + i); luz_ponto(sc, (p.x, p.y - 0.5, -1.35 + h * 0.7), "ff9a3a", w, 0.15)
    frente(cam, rocha, sem)
    particulas(cam, 60, po, 2.5, 13.0, (0.006, 0.014), sem, nao=((0, 0, 1.1 + voa), 0.2))
    nevoa(sc, "b8d4f0", 0.012, 0.6)
    luz_foco(sc, (1.0 * esp, 9.0, 16.0), (0.0, 0.0, 0.4), "f0f6ff", 50000, 30, mescla=0.5, vol=1.0, raio=0.6, riscos=6.0)             # luz da fresta do desfiladeiro
    luzes_do_assunto(sc, (0, 0, 1.1 + voa), esp, ("f4f6ff", 1200), ("ffa040", 9000), ("8ac8ff", 5200), ("5a4a40", 240), C.get("luz", 1.0))

# ---------------------------------------------------------------- água: recife no fundo do mar
def cena_agua(sc, C, objs, cam):
    sem = C.get("sem", 1); rnd = random.Random(sem); esp = -1 if C.get("espelha") else 1; voa = C.get("voa", 0.0)
    def X(x): return 0.5 + (x - 0.5) * esp
    ceu(sc, "06183e", "1670b0", "7fe4ff", amb="2a8ac8", amb_forca=0.18, meio_em=0.55, nuvens=("082e66", 1.6, 0.5, sem),
        brilhos=[(X(0.5), 1.0, 0.5, "ffffff", 0.8), (X(0.45), 0.62, 0.4, "6ae8ff", 0.45)])
    ar = ("166ca8", 5.0, 28.0, 0.94)
    areia = pintado("areia", "b8a890", cor2="c8b89a", rough=1.0, relevo=0.6, grao=3.0, varia=0.3, mundo=True, grad=False, borda=0.0, ar=ar, oclusao=False)
    recife = pintado("recife", "4a4478", cor2="5e4c86", rough=0.9, relevo=1.0, grao=1.6, varia=0.55, mundo=True, grad=False, borda=0.9, sss=0.1, ar=ar)
    def cor_coral(nome, hx, hx2): return pintado(nome, hx, cor2=hx2, rough=0.6, sss=0.5, relevo=0.5, grao=6.0, varia=0.35, mundo=True, grad=False, borda=1.2, emis=0.35, ar=ar)
    rosa = cor_coral("coral_rosa", "ff5a8a", "ff7aa0"); laranja = cor_coral("coral_lar", "ff8a4a", "ffa25a"); roxo = cor_coral("coral_roxo", "c070f0", "d088f4"); verde = cor_coral("alga_c", "1f9a6a", "2aa878")
    bolha = brilha("bolha", "d8fbff", 3.0, alfa=0.95, anel=True); plancton = brilha("plancton", "d8fbff", 5.0)
    terreno(areia, sem, forca=0.5, grao=0.3, plano=2.6, z0=-1.4, sobe=0.02)
    rochedo((0.1, 0.3, -1.25), (2.3, 2.0, 1.6), recife, sem + 1, topo=0.78, liso=True)
    # pedras do recife ao fundo e dos lados: (x na tela, -, distância, largura, altura)
    pedras = [(0.0, 0.5, 8.5, 1.5, 3.6), (1.0, 0.5, 9.0, 1.6, 3.0), (0.14, 0.5, 13.0, 1.8, 2.8), (0.88, 0.5, 12.0, 1.7, 3.8), (0.3, 0.5, 22.0, 2.6, 3.4), (0.7, 0.5, 20.0, 2.4, 4.6)]
    topos = espalha(cam, pedras, X, lambda i, p, l, h: rochedo((p.x, p.y, -1.6), (l, l, h), recife, sem * 3 + i, liso=True, forca=0.4))
    cores = [rosa, laranja, roxo]
    for i, (p, (_, _, _, l, h)) in enumerate(zip(topos, pedras)):      # corais em cima e ao pé de cada pedra
        coral((p.x - l * 0.4, p.y - l * 0.5, -1.6 + h * 0.75), h * 0.5, cores[i % 3], sem + 40 + i); coral((p.x + l * 0.5, p.y - l * 0.8, -1.5), h * 0.45, cores[(i + 1) % 3], sem + 50 + i)
        alga((p.x + l * 0.2, p.y - l * 0.9, -1.5), h * 0.8, verde, sem + 60 + i, larg=0.12)
    for i, (x, y, z, h, tipo) in enumerate([(-1.7, 0.2, -0.75, 1.5, 0), (2.0, 0.7, -0.7, 1.9, 0), (-2.6, 1.6, -1.3, 2.4, 0), (3.0, 2.4, -1.3, 2.8, 0), (-1.25, -0.8, -0.6, 0.5, 1), (1.5, -0.55, -0.6, 0.6, 1), (2.7, -0.2, -1.2, 0.8, 1),
                                            (-2.9, 0.2, -1.3, 2.2, 2), (3.6, 1.0, -1.3, 2.8, 2), (-0.2, 2.4, -1.2, 2.0, 2), (-4.4, 4.0, -1.4, 3.2, 0), (5.0, 5.5, -1.4, 3.6, 0), (1.0, 4.0, -1.4, 2.6, 2)]):
        if tipo == 0: coral((x * esp, y, z), h, cores[i % 3], sem + i)
        elif tipo == 1: anemona((x * esp, y, z), h, cores[(i + 1) % 3], sem + i)
        else: alga((x * esp, y, z), h, verde, sem + i, larg=0.09)
    coral(na_tela(cam, 0.04, -0.12, 2.6), 1.3, rosa, sem + 30); alga(na_tela(cam, 0.95, -0.2, 2.5), 1.5, verde, sem + 31, larg=0.06); anemona(na_tela(cam, 0.26, -0.08, 2.4), 0.32, laranja, sem + 32)
    particulas(cam, 34, bolha, 2.4, 12.0, (0.02, 0.055), sem, nao=((0, 0, 1.1 + voa), 0.6), sub=2); particulas(cam, 60, plancton, 2.5, 12.0, (0.004, 0.009), sem + 4)
    nevoa(sc, "3a9ad0", 0.011, 0.7)
    luz_foco(sc, (-1.5 * esp, 5.0, 16.0), (0.3 * esp, 0.0, 0.0), "d8ffff", 60000, 36, mescla=0.5, vol=1.0, raio=0.6, riscos=6.0)        # sol entrando pela água
    luzes_do_assunto(sc, (0, 0, 1.1 + voa), esp, ("e8ffff", 1300), ("ff7ab8", 5600), ("7af0ff", 5600), ("1a4a9a", 300), C.get("luz", 1.0), vol=0.4)

# ---------------------------------------------------------------- gelo: geleira ao pôr do sol
def cena_gelo(sc, C, objs, cam):
    sem = C.get("sem", 1); rnd = random.Random(sem); esp = -1 if C.get("espelha") else 1; voa = C.get("voa", 0.0)
    def X(x): return 0.5 + (x - 0.5) * esp
    ceu(sc, "ffc8a0", "9a7ac8", "0c1c50", amb="6a90d0", amb_forca=0.2, meio_em=0.58, nuvens=("1a2a60", 1.8, 0.5, sem),
        brilhos=[(X(0.5), 0.46, 0.45, "ffe0b0", 1.4), (X(0.3), 0.88, 0.4, "6affd8", 0.3)])
    ar = ("b094d0", 8.0, 42.0, 0.9)
    neve = pintado("neve", "c8dcf0", cor2="dceaf8", rough=0.7, sss=0.6, relevo=0.5, grao=1.4, varia=0.25, mundo=True, grad=False, borda=0.6, ar=ar, oclusao=False)
    gelo = pintado("gelo_c", "6ab8e8", cor2="8ad0f4", rough=0.12, trans=0.25, sss=0.5, coat=0.8, relevo=0.6, grao=1.2, varia=0.4, detalhe="rachado", det_grao=0.6, det_forca=0.25, mundo=True, grad=False, borda=1.4, emis=0.12, ar=ar)
    gelo_l = pintado("gelo_l", "4a70b8", rough=0.5, relevo=0.4, grao=0.5, varia=0.4, mundo=True, grad=False, borda=0.0, sss=0.0, oclusao=False, ar=ar)
    cristal = pintado("cristal_g", "9aeaff", emis=3.0, rough=0.08, coat=1.0, varia=0.2, relevo=0.0, grad=False, oclusao=False, borda=0.0)
    floco = brilha("floco", "ffffff", 4.0)
    terreno(neve, sem, forca=0.9, grao=0.2, plano=2.8, z0=-1.3, sobe=0.02, vale=0.2)
    rochedo((0.1, 0.3, -1.3), (2.6, 2.2, 1.65), neve, sem + 1, topo=0.78, liso=True)
    rochedo((-2.4 * esp, 0.9, -1.5), (1.2, 1.0, 1.5), gelo, sem + 2); rochedo((2.7 * esp, 1.7, -1.6), (1.5, 1.3, 1.8), gelo, sem + 3)
    espalha(cam, [(0.0, 1.0, 8.5, 1.6), (1.0, 0.86, 9.5, 1.8), (0.16, 0.66, 17.0, 2.0), (0.86, 0.62, 15.0, 1.9), (0.33, 0.5, 30.0, 3.2), (0.68, 0.47, 27.0, 3.0), (0.5, 0.4, 44.0, 6.0)], X,
            lambda i, p, l: espigao((p.x, p.y, -1.8), p.z + 1.8, l, gelo if i < 4 else gelo_l, sem * 3 + i, ponta=0.04, tomba=(0.05 * (1 if i % 2 else -1) * esp, 0.0)))
    for i, (x, y, z, h, w) in enumerate([(-1.9, -0.2, -0.8, 0.9, 60), (2.2, 0.7, -0.7, 1.1, 80), (-3.3, 2.8, -1.2, 1.5, 160)]):
        cristais((x * esp, y, z), h, cristal, 5, sem + i, abre=0.4); luz_ponto(sc, (x * esp, y - 0.25, z + h * 0.7), "8ae8ff", w, 0.12)
    frente(cam, gelo, sem)
    particulas(cam, 110, floco, 2.5, 15.0, (0.006, 0.015), sem, nao=((0, 0, 1.1 + voa), 0.3)); particulas(cam, 30, floco, 3.0, 12.0, (0.003, 0.006), sem + 5, estica=((1.0 * esp, 0.0, -0.35), 12.0))
    nevoa(sc, "c8d0f4", 0.004, 0.6)
    luzes_do_assunto(sc, (0, 0, 1.1 + voa), esp, ("eaf6ff", 1200), ("ffb070", 8000), ("7ae8ff", 5000), ("3a5aa8", 260), C.get("luz", 1.0), vol=0.4)

CENARIOS = {
    "eletrico": dict(monta=cena_eletrico, borda="ffe890", pintura=dict(sombra=(0.95, 0.96, 1.08), luzes=(1.05, 1.0, 0.94))),
    "planta": dict(monta=cena_planta, borda="e0ff9a", pintura=dict(sombra=(0.95, 1.0, 1.04), luzes=(1.05, 1.02, 0.94))),
    "pedra": dict(monta=cena_pedra, borda="ffd0a0", pintura=dict(sombra=(0.95, 0.98, 1.07), luzes=(1.06, 1.0, 0.93))),
    "agua": dict(monta=cena_agua, borda="b0f8ff", pintura=dict(sombra=(0.94, 0.99, 1.07), luzes=(1.03, 1.01, 0.98))),
    "gelo": dict(monta=cena_gelo, borda="ffe0c0", pintura=dict(sombra=(0.95, 0.98, 1.08), luzes=(1.06, 1.0, 0.94))),
}
