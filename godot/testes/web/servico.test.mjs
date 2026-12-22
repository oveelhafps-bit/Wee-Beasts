// O service worker do jogo (o do Godot + godot/web/servico_extra.js, montado por godot/web/monta_servico.mjs) rodando de verdade dentro
// do node, contra um servidor de arquivos local: instalação inteira e conferida, troca de versão, quedas no meio, mistura de versões,
// jogo sem internet. Uso:
//   node godot/testes/web/servico.test.mjs                 com uma exportação de mentira e a cópia de trabalho do arquivo do Godot
//   node godot/testes/web/servico.test.mjs build/web       com a exportação de verdade, ANTES de o monta_servico.mjs passar por ela
// Sai com 1 se algo falhar.
import fs from 'fs';
import os from 'os';
import path from 'path';
import http from 'http';
import vm from 'vm';
import crypto from 'crypto';
import { fileURLToPath } from 'url';
import { monta, confere_somas } from '../../web/monta_servico.mjs';

const AQUI = path.dirname(fileURLToPath(import.meta.url));
let certos = 0, errados = 0;
function confere(nome, ok, extra = '') {
	if (ok) certos += 1; else errados += 1;
	console.log(`${ok ? 'ok  ' : 'ERRO'}: ${nome}${ok || extra === '' ? '' : ' -> ' + extra}`);
}
const soma = (b) => 'sha256-' + crypto.createHash('sha256').update(b).digest('base64');

// ---------- as versões publicadas ----------
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'wee-sw-'));
const real = process.argv[2];
/** Cria a pasta de uma versão: a exportação (de verdade ou de mentira) com o pacote e a página dela, e o service worker montado. */
function versao(nome, muda = {}) {
	const pasta = path.join(TMP, nome);
	fs.mkdirSync(pasta);
	if (real) {
		for (const f of fs.readdirSync(real)) if (fs.statSync(path.join(real, f)).isFile()) fs.copyFileSync(path.join(real, f), path.join(pasta, f));
		const sw = path.join(pasta, 'index.service.worker.js');
		fs.writeFileSync(sw, fs.readFileSync(sw, 'utf8').replace(/const CACHE_VERSION = '[^']*';/, `const CACHE_VERSION = '${nome}';`));
		if (!fs.existsSync(path.join(pasta, 'abertura.webp'))) fs.writeFileSync(path.join(pasta, 'abertura.webp'), 'arte');
	} else {
		const pequenos = ['index.js', 'index.offline.html', 'index.icon.png', 'index.apple-touch-icon.png', 'index.audio.worklet.js', 'index.audio.position.worklet.js', 'abertura.webp'];
		for (const f of pequenos) fs.writeFileSync(path.join(pasta, f), `// ${f} do motor\n`);
		fs.writeFileSync(path.join(pasta, 'index.wasm'), Buffer.alloc(300000, 7));
		fs.writeFileSync(path.join(pasta, 'index.html'), `<html>página da ${nome}</html>`);
		fs.writeFileSync(path.join(pasta, 'index.pck'), Buffer.alloc(200000, nome.length));
		fs.writeFileSync(path.join(pasta, 'index.service.worker.js'), fs.readFileSync(path.join(AQUI, 'modelo_servico_godot.js'), 'utf8').replace('___VERSAO___', nome));
	}
	// o que muda de uma versão para a outra: o pacote e a página, sempre; o motor, só quando o Godot muda
	fs.appendFileSync(path.join(pasta, 'index.pck'), `pacote da ${nome}`);
	fs.appendFileSync(path.join(pasta, 'index.html'), `<!-- ${nome} -->`);
	for (const f in muda) fs.writeFileSync(path.join(pasta, f), muda[f]);
	const r = monta(pasta);
	return { nome, pasta, sw: fs.readFileSync(path.join(pasta, 'index.service.worker.js'), 'utf8'), arquivos: r.arquivos, avisos: r.avisos, le: (f) => fs.readFileSync(path.join(pasta, f)) };
}

// ---------- o servidor ----------
const srv = { pasta: '', pedidos: {}, falha: {}, fora: false, troca: {}, uma_vez: {} };
const servidor = http.createServer((q, r) => {
	const f = decodeURIComponent(new URL(q.url, 'http://x').pathname).replace(/^\/jogo\//, '') || 'index.html';
	srv.pedidos[f] = (srv.pedidos[f] || 0) + 1;
	if (srv.fora) { q.socket.destroy(); return; }
	const como = srv.falha[f];
	const arq = path.join(srv.troca[f] || srv.uma_vez[f] || srv.pasta, f);
	delete srv.uma_vez[f];
	if (como === 404 || !fs.existsSync(arq)) { r.writeHead(404); r.end('não achei'); return; }
	const corpo = fs.readFileSync(arq);
	if (como === 'corta') { r.writeHead(200, { 'Content-Length': corpo.length }); r.write(corpo.subarray(0, corpo.length >> 1)); setTimeout(() => q.socket.destroy(), 20); return; }
	r.writeHead(200, { 'Content-Type': f.endsWith('.wasm') ? 'application/wasm' : f.endsWith('.html') ? 'text/html' : 'application/octet-stream', 'Content-Length': corpo.length });
	r.end(corpo);
});
await new Promise((ok) => servidor.listen(0, '127.0.0.1', ok));
const ORIGEM = `http://127.0.0.1:${servidor.address().port}`;
const PASTA = ORIGEM + '/jogo/';
const zera = () => { srv.pedidos = {}; srv.falha = {}; srv.fora = false; srv.troca = {}; srv.uma_vez = {}; };

// ---------- o navegador de mentira ----------
/** Os grupos de arquivos guardados (CacheStorage), divididos por todas as versões do service worker, como no navegador. */
function novo_guardado() {
	const grupos = new Map();
	const chave = (p) => new URL(typeof p === 'string' ? p : p.url, PASTA + 'index.service.worker.js').href.split('#')[0];
	const grupo = (nome) => {
		if (!grupos.has(nome)) grupos.set(nome, new Map());
		const m = grupos.get(nome);
		return {
			match: async (p) => { const g = m.get(chave(p)); return g ? new Response(g.corpo, { status: g.status, headers: g.cab }) : undefined; },
			put: async (p, r) => { if (r.status === 206) throw new TypeError('206'); m.set(chave(p), { corpo: Buffer.from(await r.arrayBuffer()), status: r.status, cab: [...r.headers] }); },
			addAll: async (l) => { for (const p of l) { const r = await fetch(chave(p)); if (!r.ok) throw new TypeError('addAll ' + r.status); m.set(chave(p), { corpo: Buffer.from(await r.arrayBuffer()), status: r.status, cab: [...r.headers] }); } },
			keys: async () => [...m.keys()],
			delete: async (p) => m.delete(chave(p)),
		};
	};
	return {
		grupos,
		open: async (nome) => grupo(nome),
		keys: async () => [...grupos.keys()],
		delete: async (nome) => grupos.delete(nome),
		has: async (nome) => grupos.has(nome),
		match: async (p) => { for (const nome of grupos.keys()) { const r = await grupo(nome).match(p); if (r) return r; } return undefined; },
	};
}

/** Sobe um service worker: roda o arquivo dele e devolve como mandar os eventos do navegador. */
function sobe(texto, guardado) {
	const ouvintes = {};
	const estado = { pulou: 0, assumiu: 0, pre: '', navegou: [] };
	class Pedido extends Request {
		constructor(p, opcoes = {}) {
			if (typeof p === 'string') super(new URL(p, PASTA + 'index.service.worker.js').href, opcoes);
			else if (p instanceof Request) super(p, opcoes);
			else super(p.url, opcoes);      // pedido de mentira vindo de um evento (o node não sabe criar um de navegação)
		}
	}
	const busca = (p, opcoes) => fetch(typeof p === 'string' ? new URL(p, PASTA).href : (p instanceof Request ? p : p.url), opcoes);
	const self = {
		caches: guardado, fetch: busca, Request: Pedido, Response, Headers, URL, console: { log() {}, warn() {}, error() {} }, crypto: crypto.webcrypto, btoa, setTimeout, Promise, JSON,
		origin: ORIGEM,
		registration: { scope: PASTA, navigationPreload: { enable: async () => { estado.pre = 'ligada'; }, disable: async () => { estado.pre = 'desligada'; } } },
		clients: { claim: async () => { estado.assumiu += 1; }, get: async (id) => ({ id }), matchAll: async () => [{ url: PASTA, navigate: (u) => estado.navegou.push(u) }] },
		skipWaiting: async () => { estado.pulou += 1; },
		addEventListener: (tipo, f) => { (ouvintes[tipo] ||= []).push(f); },
	};
	self.self = self;
	vm.createContext(self);
	vm.runInContext(texto, self, { filename: 'index.service.worker.js' });
	/** Manda um evento a todos os ouvintes, na ordem; devolve o que foi prometido (waitUntil) e a resposta (respondWith). */
	const manda = async (tipo, dados = {}) => {
		const esperas = []; let resposta; let parou = false;
		const ev = { ...dados, waitUntil: (p) => esperas.push(p), respondWith: (p) => { if (resposta !== undefined) throw new Error('respondeu duas vezes'); resposta = p; }, stopImmediatePropagation: () => { parou = true; } };
		for (const f of ouvintes[tipo] || []) { f(ev); if (parou) break; }
		const veio = resposta === undefined ? undefined : await resposta;
		for (let vistas = -1; vistas < esperas.length;) { vistas = esperas.length; await Promise.all(esperas); }
		return veio;
	};
	return {
		estado,
		instala: () => manda('install').then(() => true, (e) => String(e && e.message || e)),
		ativa: () => manda('activate'),
		recado: (dado) => manda('message', { data: dado, origin: ORIGEM, source: { id: 'aba' } }),
		/** Um pedido da página. navega = o endereço da própria página; senão um arquivo pedido por ela. */
		pede: (url, navega = false) => manda('fetch', { request: { url: new URL(url, PASTA).href, mode: navega ? 'navigate' : 'cors', referrer: navega ? '' : PASTA, method: 'GET' }, preloadResponse: Promise.resolve(undefined) }),
	};
}
const texto = async (r) => (r ? Buffer.from(await r.arrayBuffer()) : null);
const igual = (a, b) => a !== null && Buffer.compare(a, b) === 0;
/** Todos os arquivos da versão, pedidos como a página pede, vieram iguais aos dela? */
async function serve_a_versao(sw, v) {
	for (const f of v.arquivos) if (!igual(await texto(await sw.pede(f)), v.le(f))) return 'veio outro ' + f;
	for (const u of ['', 'index.html', '?origem=atalho']) if (!igual(await texto(await sw.pede(u, true)), v.le('index.html'))) return 'veio outra página em «' + u + '»';
	return '';
}

// ---------- as cenas ----------
try {
	const v1 = versao('v1'), v2 = versao('v2'), v3 = versao('v3');
	console.log(`pasta do teste: ${TMP} (${real ? 'exportação de verdade: ' + real : 'exportação de mentira'}); arquivos da versão: ${v1.arquivos.join(', ')}`);
	confere('o monta_servico.mjs reconheceu o arquivo do Godot sem avisos', v1.avisos.length === 0, v1.avisos.join(' | '));
	confere('montar duas vezes o mesmo arquivo é recusado', (() => { try { monta(v1.pasta); return false; } catch (e) { return true; } })());
	const G = (g, v) => g.grupos.get([...g.grupos.keys()].find((k) => k.endsWith(v.nome)));
	const inteira = (g, v) => { const m = G(g, v); return !!m && m.has(PASTA + 'versao.json'); };

	// 1. primeira visita: instala inteira, assume e serve tudo sem rede
	let g = novo_guardado();
	zera(); srv.pasta = v1.pasta;
	let sw1 = sobe(v1.sw, g);
	confere('primeira instalação termina', await sw1.instala() === true);
	confere('a versão ficou inteira: todos os arquivos e a marca', inteira(g, v1) && v1.arquivos.every((f) => G(g, v1).has(PASTA + f)));
	confere('cada arquivo guardado bate com o publicado', v1.arquivos.every((f) => igual(G(g, v1).get(PASTA + f).corpo, v1.le(f))));
	await sw1.ativa();
	confere('ao assumir, passa a responder pelas abas abertas e desliga o pedido antecipado da página', sw1.estado.assumiu === 1 && sw1.estado.pre === 'desligada', JSON.stringify(sw1.estado));
	zera(); srv.fora = true;
	confere('sem internet: página (pela pasta, pelo arquivo e com parâmetros) e todos os arquivos saem do guardado', await serve_a_versao(sw1, v1) === '', await serve_a_versao(sw1, v1));
	confere('e nada disso bateu no servidor', Object.keys(srv.pedidos).length === 0, JSON.stringify(srv.pedidos));
	confere('outra página da mesma pasta (o protótipo) não é trocada pela do jogo', await sw1.pede('prototipo/index.html', true).then((r) => r === undefined || r.status !== 200, () => true));

	// 2. versão nova publicada: baixa só o que mudou, sem mexer na que está no ar
	zera(); srv.pasta = v2.pasta;
	let sw2 = sobe(v2.sw, g);
	confere('a versão nova instala', await sw2.instala() === true);
	confere('o motor e o que não mudou foram herdados, sem baixar de novo', !srv.pedidos['index.wasm'] && !srv.pedidos['index.js'] && srv.pedidos['index.pck'] === 1 && srv.pedidos['index.html'] === 1, JSON.stringify(srv.pedidos));
	confere('instalada e esperando: não pulou a fila sozinha', sw2.estado.pulou === 0);
	srv.fora = true;
	confere('enquanto a nova espera, a antiga segue servindo a versão dela inteira, sem internet', await serve_a_versao(sw1, v1) === '', await serve_a_versao(sw1, v1));
	await sw2.recado('troca');
	confere('a página manda «troca»: a nova pula a fila', sw2.estado.pulou === 1);
	await sw2.ativa();
	confere('assumiu: os arquivos da versão antiga saem do aparelho', [...g.grupos.keys()].length === 1 && inteira(g, v2));
	confere('e a nova serve a versão dela inteira, sem internet e sem mistura', await serve_a_versao(sw2, v2) === '', await serve_a_versao(sw2, v2));
	await sw2.recado('update');
	await new Promise((ok) => setTimeout(ok, 30));      // o tratador do Godot responde sem pedir para ser esperado
	confere('o recado antigo do Godot («update») continua valendo para página de versão anterior', sw2.estado.pulou === 2 && sw2.estado.navegou.length === 1);

	// 3. a publicação cai no meio do download: a que está no ar não é tocada, e a tentativa seguinte continua de onde parou
	let sw3;
	for (const [como, nome] of [[404, 'arquivo que some (página no meio de uma publicação)'], ['corta', 'arquivo que chega pela metade'], ['fora', 'internet que cai']]) {
		zera(); srv.pasta = v3.pasta;
		if (como === 'fora') { srv.fora = true; } else srv.falha['index.pck'] = como;
		sw3 = sobe(v3.sw, g);
		const r = await sw3.instala();
		confere(`${nome}: a instalação falha em vez de ficar pela metade, e não deixa outra cópia do motor no aparelho`, r !== true && !inteira(g, v3) && !(G(g, v3) && G(g, v3).has(PASTA + 'index.wasm')), String(r));
		srv.fora = true;
		confere(`${nome}: a versão no ar continua inteira e servindo sem internet`, inteira(g, v2) && await serve_a_versao(sw2, v2) === '');
		zera(); srv.pasta = v3.pasta; srv.fora = true;
		const sem_rede = await sobe(v3.sw, g).pede('', true).then((p) => texto(p), () => null);
		confere(`${nome}: a nova, que não terminou, nunca entrega a página dela`, !igual(sem_rede, v3.le('index.html')));
	}
	zera(); srv.pasta = v3.pasta;
	confere('a tentativa seguinte, no mesmo service worker, termina', await sw3.instala() === true && inteira(g, v3));
	confere('e só baixou o que faltava', srv.pedidos['index.pck'] === 1 && !srv.pedidos['index.html'] && !srv.pedidos['index.wasm'], JSON.stringify(srv.pedidos));
	g.grupos.delete([...g.grupos.keys()].find((k) => k.endsWith('v3')));

	// 4. mistura: o servidor entrega arquivo de outra versão (publicação pela metade, cópia velha no caminho)
	zera(); srv.pasta = v3.pasta; srv.troca['index.pck'] = v2.pasta;
	sw3 = sobe(v3.sw, g);
	let r = await sw3.instala();
	confere('pacote de outra versão é recusado pela soma: a instalação falha', r !== true && !inteira(g, v3) && !(G(g, v3) && G(g, v3).has(PASTA + 'index.pck')), String(r));
	confere('e foi tentado duas vezes (a segunda passando por cima da memória do navegador)', srv.pedidos['index.pck'] === 2, JSON.stringify(srv.pedidos));
	zera(); srv.pasta = v3.pasta; srv.troca['index.html'] = v2.pasta;
	g.grupos.delete([...g.grupos.keys()].find((k) => k.endsWith('v3')));
	r = await sobe(v3.sw, g).instala();
	confere('página de outra versão também é recusada', r !== true && !inteira(g, v3), String(r));
	g.grupos.delete([...g.grupos.keys()].find((k) => k.endsWith('v3')));

	g = novo_guardado(); zera(); srv.pasta = v3.pasta; srv.uma_vez['index.pck'] = v2.pasta;
	r = await sobe(v3.sw, g).instala();
	confere('a memória do navegador devolve o pacote da versão anterior: busca de novo por cima dela e instala o certo', r === true && srv.pedidos['index.pck'] === 2 && igual(G(g, v3).get(PASTA + 'index.pck').corpo, v3.le('index.pck')), String(r));

	// 5. quem vem do service worker de antes (sem marca nem somas): herda o motor conferindo os bytes, e a página antiga consegue trocar
	g = novo_guardado();
	const velho = await g.open('Wee Beasts-sw-cache-antiga');
	for (const f of ['index.html', 'index.js', 'index.wasm', 'index.pck']) await velho.put(f, new Response(f === 'index.wasm' || f === 'index.js' ? v3.le(f) : 'coisa velha'));
	zera(); srv.pasta = v3.pasta;
	sw3 = sobe(v3.sw, g);
	confere('por cima do service worker antigo: instala', await sw3.instala() === true && inteira(g, v3));
	confere('herdou o motor do grupo antigo (bytes conferidos) e baixou o que era velho', !srv.pedidos['index.wasm'] && !srv.pedidos['index.js'] && srv.pedidos['index.pck'] === 1 && srv.pedidos['index.html'] === 1, JSON.stringify(srv.pedidos));
	confere('nada de arquivo velho na versão nova', igual(G(g, v3).get(PASTA + 'index.pck').corpo, v3.le('index.pck')) && igual(G(g, v3).get(PASTA + 'index.html').corpo, v3.le('index.html')));
	g = novo_guardado();
	await (await g.open('Wee Beasts-sw-cache-antiga')).put('index.wasm', new Response(Buffer.alloc(300000, 9)));
	zera(); srv.pasta = v3.pasta;
	confere('motor antigo diferente (o Godot mudou): baixa o novo', await sobe(v3.sw, g).instala() === true && srv.pedidos['index.wasm'] === 1 && igual(G(g, v3).get(PASTA + 'index.wasm').corpo, v3.le('index.wasm')));

	// 6. o guardado sumiu (o navegador apagou por falta de espaço, ou o jogador pediu «Tentar de novo»)
	g = novo_guardado(); zera(); srv.pasta = v1.pasta;
	sw1 = sobe(v1.sw, g);
	await sw1.instala(); await sw1.ativa();
	g.grupos.clear();
	srv.fora = true;
	const aviso = await sw1.pede('', true);
	confere('sem nada guardado e sem internet: um aviso em português com botão, nunca a tela branca', aviso.status === 200 && /Sem internet[\s\S]*Tentar de novo/.test((await texto(aviso)).toString()));
	zera(); srv.pasta = v1.pasta;
	confere('com internet: a página vem da rede', igual(await texto(await sw1.pede('', true)), v1.le('index.html')) && srv.pedidos['index.html'] >= 1);
	confere('e a versão volta a ser guardada inteira, por trás', inteira(g, v1) && v1.arquivos.every((f) => igual(G(g, v1).get(PASTA + f).corpo, v1.le(f))));
	srv.fora = true;
	confere('de novo sem internet: tudo sai do guardado', await serve_a_versao(sw1, v1) === '', await serve_a_versao(sw1, v1));
	g.grupos.clear(); zera(); srv.pasta = v1.pasta;
	confere('arquivo pedido pela página sem estar guardado: vem da rede conferido', igual(await texto(await sw1.pede('index.pck')), v1.le('index.pck')));
	srv.troca['index.js'] = v2.pasta; fs.writeFileSync(path.join(v2.pasta, 'index.js'), '// motor de outra versão');
	confere('arquivo de outra versão pedido depois também é recusado', await sw1.pede('index.js').then(() => false, () => true));
	// instalada só com os arquivos pequenos e sem internet (situação do service worker de antes): mostra o aviso em português
	g = novo_guardado(); zera(); srv.pasta = v1.pasta;
	const meio = await g.open('Wee Beasts-sw-cache-v1');
	for (const f of ['index.html', 'index.offline.html', 'index.js']) await meio.put(f, new Response(v1.le(f)));
	srv.fora = true;
	const off = await sobe(v1.sw, g).pede('', true).then((p) => texto(p), () => null);
	confere('versão guardada pela metade e sem internet: a página de aviso, não o jogo quebrado', igual(off, v1.le('index.offline.html')));

	// 9. a conferência do fim da construção: arquivo mexido depois de a soma dele ser gravada
	confere('pasta pronta para publicar: os arquivos batem com as somas gravadas', JSON.stringify(confere_somas(v1.pasta)) === '[]', JSON.stringify(confere_somas(v1.pasta)));
	fs.appendFileSync(path.join(v3.pasta, 'index.html'), '<!-- mexido depois -->');
	fs.rmSync(path.join(v3.pasta, 'abertura.webp'));
	const acusados = confere_somas(v3.pasta);
	confere('arquivo mexido ou apagado depois de a soma ser gravada é acusado', JSON.stringify([...acusados].sort()) === JSON.stringify(['abertura.webp', 'index.html']), JSON.stringify(acusados));
	const puro = path.join(TMP, 'puro');
	fs.mkdirSync(puro);
	fs.writeFileSync(path.join(puro, 'index.service.worker.js'), "const CACHE_VERSION = 'x';\n");
	confere('service worker do Godot puro, sem somas: nada a conferir', confere_somas(puro) === null);
} catch (e) {
	confere('o teste rodou até o fim', false, e && e.stack || String(e));
}
servidor.close();
servidor.closeAllConnections();
fs.rmSync(TMP, { recursive: true, force: true });
console.log(`servico: ${certos} certos, ${errados} errados`);
process.exit(errados > 0 ? 1 : 0);
