// ---- posto por godot/web/monta_servico.mjs (na construção automática) em volta do service worker que o Godot gera ----
// O que estes dois pedaços garantem:
//  - uma versão só fica pronta para entrar depois de TODOS os arquivos dela estarem guardados e conferidos pela soma (SHA-256) tirada na
//    construção. Enquanto ela baixa, e se algo falhar no caminho (internet que cai, página no meio de uma publicação), a versão que
//    está no ar continua inteira e servindo, com ou sem internet;
//  - nunca entra arquivo de outra versão: o que não bate com a soma é recusado, e a página sai do mesmo grupo de arquivos que o resto;
//  - o que não mudou de uma versão para a outra (o motor, quase metade do download) é herdado em vez de baixado;
//  - sem internet o jogo abre também pelo endereço da pasta, e quem ainda não tem o jogo inteiro vê a página de aviso, nunca a tela branca;
//  - quem escolhe a hora da troca é a página (atualiza() em casca.html): ela manda 'troca' quando o jogador não perde nada com isso.

// A página do jogo é respondida aqui, antes do tratador do Godot (por isso este pedaço vai na frente do arquivo dele).
self.addEventListener('fetch', (event) => {
	if (event.request.mode !== 'navigate' || !_e_o_jogo(event.request.url)) return;      // outra página da mesma pasta (o protótipo) segue o caminho normal
	event.respondWith(_pagina(event));
	event.stopImmediatePropagation();
});

// ==== daqui para baixo vai depois do service worker do Godot ====

const SOMAS = {};      // trocado na construção: nome do arquivo -> 'sha256-…' de cada arquivo desta versão
const A_MAIS = ["abertura.webp"];      // a arte da abertura também fica guardada: o jogo instalado abre com ela na hora, com ou sem internet
for (const f of A_MAIS) { CACHED_FILES.push(f); FULL_CACHE.push(f); }
const INTEIRA = 'versao.json';      // gravado por último no grupo de arquivos de uma versão: só existe se ela está inteira e conferida

const _baixa = self.fetch.bind(self);

/** Nome do arquivo dentro da pasta do jogo; '' para a própria pasta e para o que é de fora dela. */
function _nome(url) {
	const u = new URL(url), s = new URL(self.registration.scope);
	return u.origin === s.origin && u.pathname.startsWith(s.pathname) ? u.pathname.slice(s.pathname.length) : '';
}

/** A página do jogo: a pasta dele ou o arquivo da página, com ou sem ?parâmetros. */
function _e_o_jogo(url) {
	const u = new URL(url), s = new URL(self.registration.scope);
	return u.origin === s.origin && (u.pathname === s.pathname || u.pathname === s.pathname + CACHED_FILES[0]);
}

// A página: com a versão inteira guardada, é a dela, sem rede. Senão (o navegador apagou o que estava guardado) vem da rede, e a versão
// volta a ser guardada por trás; sem internet, o aviso em português, nunca a tela branca.
async function _pagina(event) {
	try {
		const c = await caches.open(CACHE_NAME);
		if (await c.match(INTEIRA)) {
			const r = await c.match(CACHED_FILES[0]);
			if (r) return r;
		}
	} catch (e) { console.warn(e); }
	try {
		const r = await _baixa(event.request);
		try { event.waitUntil(completa().catch((e) => console.warn(e))); } catch (e) { console.warn(e); }      // a página que chegou não depende disto
		return r;
	} catch (e) {
		return (await caches.match(OFFLINE_URL).catch(() => null)) || new Response(SEM_NADA, { headers: { 'Content-Type': 'text/html; charset=utf-8' } });
	}
}
const SEM_NADA = '<!doctype html><html lang="pt-BR"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Wee Beasts</title>'
	+ '<body style="margin:0;height:100vh;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:18px;background:#0e1714;color:#fbf1cf;font:18px sans-serif;text-align:center">'
	+ '<p style="margin:0 24px">Sem internet. Confira a conexão e tente de novo.</p>'
	+ '<button onclick="location.reload()" style="font:inherit;padding:12px 26px;border:2px solid #0b1210;border-radius:12px;background:#7a3fd0;color:#fff6d8;font-weight:700">Tentar de novo</button></body></html>';

// Arquivo que o tratador do Godot não achou guardado (o navegador apagou por falta de espaço, ou o jogador pediu para tentar de novo):
// vem da rede conferindo com a publicada (o GitHub deixa reaproveitar por 10 minutos o que já baixou), e só entra se for desta versão.
self.fetch = async (pedido) => {
	if (pedido.mode === 'navigate') return _baixa(pedido);
	const soma = SOMAS[_nome(pedido.url)];
	let conferido = null;
	if (soma) { try { conferido = new Request(pedido, { cache: 'no-cache', integrity: soma }); } catch (e) { console.warn(e); } }
	const r = await _baixa(conferido || new Request(pedido, { cache: 'no-cache' }));
	if (!r.ok) throw new Error(`${r.status} em ${pedido.url}`);
	return r;
};

async function _busca(f, modo) {
	const r = await _baixa(new Request(f, SOMAS[f] ? { cache: modo, integrity: SOMAS[f] } : { cache: modo }));
	if (!r.ok) throw new Error(`${r.status} em ${f}`);
	return r;
}

async function _soma_de(r) {
	const d = new Uint8Array(await crypto.subtle.digest('SHA-256', await r.arrayBuffer()));
	let s = '';
	for (const b of d) s += String.fromCharCode(b);
	return 'sha256-' + btoa(s);
}

// O mesmo arquivo, guardado por uma versão anterior. As versões que gravaram as próprias somas dizem na hora; as mais antigas são conferidas.
async function _herda(antigos, f) {
	if (!SOMAS[f]) return null;
	for (const c of antigos) {
		try {
			const r = await c.match(f);
			if (!r) continue;
			const v = await c.match(INTEIRA);
			const soma = v ? (await v.json())[f] : await _soma_de(r.clone());
			if (soma === SOMAS[f]) return r;
		} catch (e) { console.warn(e); }
	}
	return null;
}

// Guarda a versão inteira. Se qualquer arquivo falhar, a instalação falha, a versão anterior segue no ar e o navegador tenta de novo
// depois; o que já entrou conferido fica, para a tentativa seguinte continuar de onde esta parou.
let _guardando = null;
function completa() {
	if (!_guardando) _guardando = _guarda_tudo().finally(() => { _guardando = null; });
	return _guardando;
}
async function _guarda_tudo() {
	const novo = await caches.open(CACHE_NAME);
	if (await novo.match(INTEIRA)) return;
	const antigos = [];
	for (const k of await caches.keys()) if (k.startsWith(CACHE_PREFIX) && k !== CACHE_NAME) antigos.push(await caches.open(k));
	// na primeira visita a página acabou de baixar tudo: vem da memória do navegador, sem gastar internet de novo; numa atualização,
	// confere com a publicada. Nos dois casos a soma decide, e o que não bate é buscado de novo passando por cima de qualquer memória.
	const modo = antigos.length === 0 ? 'force-cache' : 'no-cache';
	const herdados = [];
	for (const f of FULL_CACHE) {
		if (await novo.match(f)) continue;
		const r = await _herda(antigos, f);
		if (r) herdados.push([f, r]);
		else await novo.put(f, await _busca(f, modo).catch(() => null) || await _busca(f, 'reload'));
	}
	// o que é herdado só é copiado depois de o resto chegar: uma tentativa que falha não deixa outra cópia do motor ocupando o aparelho
	for (const [f, r] of herdados) await novo.put(f, r);
	await novo.put(INTEIRA, new Response(JSON.stringify(SOMAS), { headers: { 'Content-Type': 'application/json' } }));
}
self.addEventListener('install', (event) => event.waitUntil(completa()));

// A troca: a página pede, este service worker assume e passa a responder por todas as abas abertas. Cada aba recarrega quando puder.
self.addEventListener('message', (event) => {
	if (event.data === 'troca') event.waitUntil(self.skipWaiting());
});
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));
