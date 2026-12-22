// A página do jogo (godot/web/casca.html) rodando dentro do node, com um navegador de mentira e um relógio de mentira: barra de
// carregamento, botão de instalar, avisos de erro e, principalmente, a hora em que uma versão nova entra (nunca no meio da partida).
// Uso:
//   node godot/testes/web/casca.test.mjs                        com godot/web/casca.html
//   node godot/testes/web/casca.test.mjs build/web/index.html   com a página que a exportação gerou
// Sai com 1 se algo falhar.
import fs from 'fs';
import path from 'path';
import vm from 'vm';
import { fileURLToPath } from 'url';

const AQUI = path.dirname(fileURLToPath(import.meta.url));
const arquivo = process.argv[2] || path.join(AQUI, '..', '..', 'web', 'casca.html');
const html = fs.readFileSync(arquivo, 'utf8')
	.replaceAll('$GODOT_CONFIG', '{"executable":"index","args":[]}').replaceAll('$GODOT_THREADS_ENABLED', 'false')
	.replaceAll('$GODOT_PROJECT_NAME', 'Wee Beasts').replaceAll('$GODOT_URL', 'index.js');
const partes = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);

let certos = 0, errados = 0;
function confere(nome, ok, extra = '') {
	if (ok) certos += 1; else errados += 1;
	console.log(`${ok ? 'ok  ' : 'ERRO'}: ${nome}${ok || extra === '' ? '' : ' -> ' + extra}`);
}
const folga = () => new Promise((ok) => setImmediate(ok));      // deixa as promessas pendentes andarem

function alvo() {      // qualquer coisa que recebe eventos
	const ouv = {};
	return {
		addEventListener(tipo, f, op) { (ouv[tipo] ||= []).push({ f, uma: !!(op && op.once) }); },
		dispara(tipo, ev = {}) {
			ev.type = tipo; ev.preventDefault ||= () => {}; ev.stopImmediatePropagation ||= () => {};
			for (const o of [...(ouv[tipo] || [])]) { if (o.uma) ouv[tipo].splice(ouv[tipo].indexOf(o), 1); o.f(ev); }
		},
	};
}
function elemento(id) {
	const classes = new Set();
	const e = Object.assign(alvo(), {
		id, style: {}, textContent: '', filhos: [], tirado: false, eventos: [],
		classList: { add: (c) => classes.add(c), remove: (c) => classes.delete(c), contains: (c) => classes.has(c) },
		appendChild(f) { e.filhos.push(f); return f; },
		remove() { e.tirado = true; },
		focus() {},
		dispatchEvent(ev) { e.eventos.push(ev.type); return true; },
	});
	return e;
}

/** Abre a página num navegador de mentira. o: {controla, espera, sem_sw, sem_motor, falta, quedas, guardados, audio} */
async function abre(o = {}) {
	const t = { agora: 1000000, fila: [], seq: 0 };
	const el = {};
	const n = { recargas: 0, recados: [], perguntas: 0, desregistrou: 0, apagados: [], persistiu: 0, pediu_instalar: 0 };
	const operario = (estado) => Object.assign(alvo(), { state: estado, postMessage: (m) => n.recados.push(m) });
	const reg = Object.assign(alvo(), {
		waiting: o.espera ? operario('installed') : null, installing: null, active: operario('activated'),
		update: () => { n.perguntas += 1; return Promise.resolve(); },
		unregister: async () => { n.desregistrou += 1; return true; },
	});
	let pronto_ok;
	const sw = Object.assign(alvo(), {
		controller: o.controla ? reg.active : null,
		ready: new Promise((ok) => { pronto_ok = ok; }),
		getRegistration: async () => (o.controla ? reg : undefined),
	});
	if (o.controla) pronto_ok(reg);
	const motor = { progresso: null, comecou: 0 };
	class Engine {
		static getMissingFeatures() { return o.falta || []; }
		startGame(op) { motor.comecou += 1; motor.progresso = op.onProgress; return new Promise((ok, erro) => { motor.abre = ok; motor.falha = erro; }); }
	}
	const guardados = new Set(o.guardados || ['Wee Beasts-sw-cache-1', 'Wee Beasts-sw-cache-2', 'outra coisa']);
	const memoria = new Map(o.quedas ? [['quedas', String(o.quedas)]] : []);
	const audios = [];
	class Audio {
		constructor() { this.destination = { nome: 'saida' }; this.parou = 0; this.voltou = 0; audios.push(this); }
		createDynamicsCompressor() { const p = () => ({ value: 0 }); return { limitador: true, threshold: p(), knee: p(), ratio: p(), attack: p(), release: p(), connect: (d) => { this.ligado_em = d; } }; }
		suspend() { this.parou += 1; return Promise.resolve(); }
		resume() { this.voltou += 1; return Promise.resolve(); }
	}
	const g = Object.assign(alvo(), {
		document: Object.assign(alvo(), { hidden: false, getElementById: (id) => (el[id] ||= elemento(id)), createElement: (tag) => elemento(tag) }),
		navigator: Object.assign({ onLine: true, userAgent: 'Chrome', storage: { persist: () => { n.persistiu += 1; return Promise.resolve(true); } } }, o.sem_sw ? {} : { serviceWorker: sw }),
		location: { reload: () => { n.recargas += 1; } },
		sessionStorage: { getItem: (k) => (memoria.has(k) ? memoria.get(k) : null), setItem: (k, v) => memoria.set(k, String(v)), removeItem: (k) => memoria.delete(k) },
		caches: { keys: async () => [...guardados], delete: async (k) => { n.apagados.push(k); return guardados.delete(k); } },
		console: { log() {}, warn() {}, error() {} },
		Date: { now: () => t.agora },
		Event: class { constructor(tipo) { this.type = tipo; } },
		setTimeout: (f, ms = 0, ...a) => { t.fila.push({ id: ++t.seq, em: t.agora + ms, f, a }); return t.seq; },
		setInterval: (f, ms, ...a) => { t.fila.push({ id: ++t.seq, em: t.agora + ms, f, a, cada: ms }); return t.seq; },
		clearTimeout: (id) => { t.fila = t.fila.filter((x) => x.id !== id); },
		clearInterval: (id) => { t.fila = t.fila.filter((x) => x.id !== id); },
		Promise, Error, Number, String, Math, JSON, Object,
	});
	if (o.audio) g.AudioContext = Audio;
	if (!o.sem_motor) g.Engine = Engine;
	g.window = g;
	vm.createContext(g);
	for (const [i, p] of partes.entries()) vm.runInContext(p, g, { filename: `casca.html (script ${i + 1})` });
	await folga();
	const pg = {
		g, el, n, reg, sw, motor, memoria, guardados, audios, operario,
		ve: (expr) => vm.runInContext(expr, g),
		/** O relógio anda; os temporizadores vencidos rodam na ordem. */
		async passa(ms) {
			const fim = t.agora + ms;
			for (;;) {
				const prox = t.fila.filter((x) => x.em <= fim).sort((a, b) => a.em - b.em || a.id - b.id)[0];
				if (!prox) break;
				t.agora = Math.max(t.agora, prox.em);
				if (prox.cada) prox.em += prox.cada; else t.fila = t.fila.filter((x) => x !== prox);
				prox.f(...prox.a);
				await folga();
			}
			t.agora = fim;
			await folga();
		},
		toca() { g.dispara('pointerdown'); },
		async some(sim) { g.document.hidden = sim; g.document.dispara('visibilitychange'); await folga(); },
		/** O motor termina de abrir e o jogo avisa que o lobby está desenhado. */
		async joga() { motor.abre(); await folga(); g.vale_pronto(); await folga(); },
		/** Uma versão nova termina de baixar e fica esperando. */
		async chega() {
			const w = operario('installing');
			reg.installing = w; reg.dispara('updatefound');
			w.state = 'installed'; reg.installing = null; reg.waiting = w; w.dispara('statechange');
			await folga();
			return w;
		},
		/** A versão que esperava assume. */
		async assume() { reg.active = reg.waiting || reg.active; reg.waiting = null; sw.controller = reg.active; sw.dispara('controllerchange'); await folga(); },
		/** O service worker acaba de ser instalado numa primeira visita. */
		async registra() { sw.controller = reg.active; pronto_ok(reg); await folga(); sw.dispara('controllerchange'); await folga(); },
	};
	return pg;
}

try {
	confere('a página tem os dois scripts dela', partes.length === 2, String(partes.length));

	// ---- primeira visita: barra, arte da abertura, botão de instalar ----
	let p = await abre();
	confere('primeira visita: o motor começa a carregar na hora', p.motor.comecou === 1 && p.n.recados.length === 0);
	p.motor.progresso(0, 0);
	confere('sem tamanho conhecido: barra correndo e «Carregando»', p.el.barra.classList.contains('sem_total') && p.el.conta.textContent === 'Carregando');
	p.motor.progresso(5000, 10000);
	confere('no meio: barra em 50% e o número na tela', p.el.barra.style.width === '50%' && p.el.conta.textContent === 'Carregando 50%' && !p.el.barra.classList.contains('sem_total'));
	p.motor.progresso(10000, 10000);
	confere('no fim do download: «Abrindo o vale»', p.el.barra.style.width === '100%' && p.el.conta.textContent === 'Abrindo o vale' && p.el.barra.classList.contains('abrindo'));
	p.g.dispara('beforeinstallprompt', { prompt: () => { p.n.pediu_instalar += 1; } });
	confere('o navegador oferece instalar: o botão aparece na tela de carregamento', p.el.instala.style.display === 'block');
	p.el.instala.dispara('click');
	confere('tocar nele abre a pergunta do navegador e o botão some', p.n.pediu_instalar === 1 && p.el.instala.style.display === 'none');
	p.el.instala.dispara('click');
	confere('um segundo toque não pergunta de novo', p.n.pediu_instalar === 1);
	await p.joga();
	confere('lobby desenhado: a arte da abertura sai e o progresso é pedido para ficar guardado', p.el.status.classList.contains('some') && p.n.persistiu === 1);
	await p.passa(600);
	confere('e some de vez meio segundo depois', p.el.status.tirado);
	p.g.dispara('beforeinstallprompt', { prompt() {} });
	confere('com o jogo aberto o botão de instalar não aparece por cima', p.el.instala.style.display === 'none');
	await p.registra();
	confere('o service worker instalado na primeira visita não recarrega a página', p.n.recargas === 0 && p.ve('registro') === p.reg);
	await p.chega();
	confere('versão nova baixada antes do primeiro toque: pede a troca', p.n.recados.join() === 'troca', p.n.recados.join());
	await p.assume();
	confere('e recarrega quando ela assume', p.n.recargas === 1);

	// ---- a arte sai mesmo se o jogo não avisar, mas só à vista ----
	p = await abre();
	p.motor.abre(); await folga();
	await p.some(true);
	await p.passa(20000);
	confere('página escondida: a arte da abertura espera o jogador voltar', !p.el.status.classList.contains('some'));
	await p.some(false);
	await p.passa(7000);
	const antes = p.el.status.classList.contains('some');
	await p.passa(1500);
	confere('à vista e sem aviso do jogo: a arte sai sozinha depois de 8 segundos', !antes && p.el.status.classList.contains('some'));

	// ---- uma versão inteira já esperava ao abrir ----
	p = await abre({ controla: true, espera: true });
	confere('versão esperando ao abrir: pede a troca antes de o jogo abrir, e avisa', p.n.recados.join() === 'troca' && p.motor.comecou === 0 && p.el.conta.textContent === 'Atualizando o jogo', p.n.recados.join());
	await p.assume();
	confere('ela assume: a página recarrega sem ter aberto a versão antiga', p.n.recargas === 1 && p.motor.comecou === 0);

	p = await abre({ controla: true, espera: true });
	await p.passa(4900);
	confere('a versão que esperava não assume: insiste quatro vezes e depois fala a língua do service worker antigo', p.n.recados.join() === 'troca,troca,troca,troca,update,update,update,update' && p.motor.comecou === 0, p.n.recados.join());
	await p.passa(200);
	confere('e em 5 segundos abre a versão que está aqui, em vez de ficar parada', p.motor.comecou === 1 && p.n.recargas === 0);

	// ---- versão nova no meio do jogo ----
	p = await abre({ controla: true });
	confere('página já instalada: carrega na hora e pergunta se há versão nova', p.motor.comecou === 1 && p.n.perguntas === 1);
	await p.joga();
	p.toca(); p.g.vale_tela('ocupado');
	await p.chega();
	await p.passa(600000);
	confere('no meio da partida a versão nova espera, por mais que demore', p.n.recados.length === 0 && p.n.recargas === 0, p.n.recados.join());
	await p.some(true); await p.passa(300000); await p.some(false);
	confere('nem com a página escondida no meio da partida', p.n.recados.length === 0 && p.n.recargas === 0);
	p.toca(); p.g.vale_tela('menu');
	await p.passa(55000);
	confere('de volta ao lobby: ainda não, o jogador acabou de tocar', p.n.recados.length === 0);
	await p.passa(10000);
	confere('um minuto parado no lobby: pede a troca', p.n.recados[0] === 'troca', p.n.recados.join());
	await p.assume();
	confere('e recarrega', p.n.recargas === 1);

	// ---- lobby e página escondida ----
	p = await abre({ controla: true });
	await p.joga(); p.toca(); p.g.vale_tela('menu');
	await p.chega();
	await p.passa(5000);
	await p.some(true);
	await p.passa(9000);
	confere('página escondida há pouco: ainda não', p.n.recados.length === 0);
	await p.passa(6000);
	confere('escondida há mais de 10 segundos, no lobby: pede a troca', p.n.recados[0] === 'troca', p.n.recados.join());
	await p.assume();
	confere('e recarrega escondida: o jogador volta e já é a versão nova', p.n.recargas === 1);

	p = await abre({ controla: true });
	await p.joga(); p.g.vale_tela('menu');
	await p.chega(); p.n.recados.length = 0; p.reg.waiting = null;      // (a versão chega depois, mais abaixo)
	await p.passa(3000);
	p.toca();
	await p.passa(500);
	await p.some(true);
	const w = p.operario('installed'); p.reg.waiting = w;
	await p.passa(120000);
	confere('tocou e escondeu em seguida: não troca escondida (o jogo pode não ter gravado o toque)', p.n.recados.length === 0 && p.n.recargas === 0, p.n.recados.join());
	await p.some(false);
	await p.passa(30000);
	confere('voltou: nada de recarregar debaixo do dedo', p.n.recados.length === 0 && p.n.recargas === 0);
	await p.passa(40000);
	confere('só depois de um minuto parado', p.n.recados[0] === 'troca', p.n.recados.join());

	p = await abre({ controla: true });
	await p.joga(); p.toca(); p.g.vale_tela('menu');
	await p.passa(5000);
	await p.some(true);
	p.reg.waiting = p.operario('installed');      // chegou com a página congelada: nenhum relógio roda até o jogador voltar
	p.ve('sumiu -= 60000; quieto -= 60000');
	await p.some(false);
	confere('página que ficou congelada no fundo: troca na volta', p.n.recados[0] === 'troca', p.n.recados.join());

	// ---- outra aba pediu a troca ----
	p = await abre({ controla: true });
	await p.joga(); p.toca(); p.g.vale_tela('ocupado');
	await p.chega();
	await p.assume();
	await p.passa(120000);
	confere('outra aba trocou a versão: esta, no meio da partida, não recarrega', p.n.recargas === 0 && p.n.recados.length === 0);
	p.g.vale_tela('menu');
	await p.passa(30000);
	p.toca();
	await p.passa(50000);
	confere('nem enquanto o jogador mexe no lobby', p.n.recargas === 0);
	await p.passa(15000);
	confere('recarrega sozinha quando o lobby fica parado', p.n.recargas >= 1);

	// ---- de quanto em quanto tempo pergunta por versão nova ----
	p = await abre({ controla: true });
	await p.joga(); p.toca(); p.g.vale_tela('ocupado');
	await p.passa(29 * 60000);
	confere('jogo aberto há menos de meia hora: só a pergunta da abertura', p.n.perguntas === 1, String(p.n.perguntas));
	await p.passa(2 * 60000);
	confere('meia hora aberto: pergunta de novo', p.n.perguntas === 2, String(p.n.perguntas));
	await p.some(true); await p.passa(60000); await p.some(false);
	confere('saiu e voltou em um minuto: não pergunta', p.n.perguntas === 2, String(p.n.perguntas));
	await p.some(true); await p.passa(11 * 60000); await p.some(false);
	confere('voltou depois de dez minutos: pergunta', p.n.perguntas === 3, String(p.n.perguntas));
	p.g.navigator.onLine = false;
	await p.passa(40 * 60000);
	confere('sem internet não pergunta', p.n.perguntas === 3, String(p.n.perguntas));
	await p.some(true);
	await p.passa(40 * 60000);
	p.g.navigator.onLine = true;
	await p.passa(40 * 60000);
	confere('escondida não pergunta', p.n.perguntas === 3, String(p.n.perguntas));

	// ---- quando dá errado ----
	p = await abre({ controla: true });
	p.motor.falha(new Error('Failed loading file index.pck')); await folga();
	p.g.dispara('unhandledrejection', { reason: new Error('repetido') });
	confere('a internet cai no carregamento: avisa e tenta de novo sozinho', p.el.conta.textContent === 'A internet oscilou, tentando de novo' && p.memoria.get('quedas') === '1');
	await p.passa(1600);
	confere('recarregando uma vez só', p.n.recargas === 1, String(p.n.recargas));

	p = await abre({ controla: true, quedas: 3 });
	p.motor.falha(new Error('Failed loading file index.pck')); await folga();
	let aviso = p.el['status-notice'];
	confere('depois de três quedas: aviso em português com o botão', aviso.style.display === 'block' && aviso.textContent.startsWith('A internet caiu') && p.el.carga.style.display === 'none' && aviso.filhos.some((f) => f.textContent === 'Tentar de novo'));
	aviso.filhos.find((f) => f.textContent === 'Tentar de novo').dispara('click');
	await folga();
	confere('«Tentar de novo» joga fora os arquivos guardados do jogo (e só eles), desliga o service worker e recarrega', p.n.apagados.join() === 'Wee Beasts-sw-cache-1,Wee Beasts-sw-cache-2' && p.n.desregistrou === 1 && p.n.recargas === 1, `${p.n.apagados.join()} | ${p.n.desregistrou} | ${p.n.recargas}`);

	p = await abre({ controla: true, quedas: 3 });
	p.motor.falha(new Error('Failed loading file index.pck')); await folga();
	p.g.navigator.onLine = false;
	p.el['status-notice'].filhos.find((f) => f.textContent === 'Tentar de novo').dispara('click');
	await folga();
	confere('sem internet, «Tentar de novo» só recarrega: o que está guardado é o único jogo do aparelho', p.n.apagados.length === 0 && p.n.desregistrou === 0 && p.n.recargas === 1);

	p = await abre({ controla: true });
	p.motor.falha(new Error('WebGL2 not available')); await folga();
	aviso = p.el['status-notice'];
	confere('erro que não é de internet: aviso com o detalhe e o botão', aviso.textContent.startsWith('O jogo não abriu') && aviso.filhos.some((f) => f.textContent === 'WebGL2 not available') && aviso.filhos.some((f) => f.textContent === 'Tentar de novo') && p.n.recargas === 0);

	p = await abre({ falta: ['WebGL2'] });
	confere('navegador sem o que o jogo precisa: diz qual navegador usar', p.el['status-notice'].textContent.startsWith('Este navegador não consegue abrir o jogo') && p.motor.comecou === 0);

	p = await abre({ sem_motor: true });
	confere('o motor não chegou (index.js): avisa em vez de parar', p.el['status-notice'].textContent.startsWith('O jogo não carregou'));

	p = await abre();
	p.motor.progresso(100, 10000);
	await p.passa(29000);
	const cedo = p.el.conta.textContent;
	await p.passa(2500);
	confere('carregamento parado por 30 segundos: trata como queda de internet', cedo === 'Carregando 1%' && p.el.conta.textContent === 'A internet oscilou, tentando de novo', `${cedo} | ${p.el.conta.textContent}`);

	p = await abre();
	p.motor.progresso(100, 10000);
	await p.some(true);
	await p.passa(120000);
	confere('escondida não conta como parado', p.el.conta.textContent === 'Carregando 1%');

	p = await abre({ sem_sw: true });
	p.motor.progresso(10000, 10000);
	await p.joga();
	confere('navegador sem service worker: o jogo abre do mesmo jeito', p.motor.comecou === 1 && p.el.status.classList.contains('some'));

	// ---- som e página escondida ----
	p = await abre({ audio: true });
	const som = new p.g.AudioContext();
	confere('o som do jogo passa pelo limitador da página', som.destination.limitador === true && som.ligado_em.nome === 'saida');
	await p.some(true);
	confere('página escondida antes de o jogo abrir: o som para, o motor não é avisado', som.parou === 1 && p.el.canvas.eventos.length === 0);
	await p.some(false);
	await p.joga();
	await p.some(true); await p.some(false);
	confere('com o jogo aberto: o som para e volta, e o motor fica sabendo (pausa a partida)', som.parou === 2 && som.voltou === 2 && p.el.canvas.eventos.join() === 'blur,focus', p.el.canvas.eventos.join());

	// ---- o celular tomou a placa de vídeo de volta ----
	p = await abre({ controla: true });
	await p.joga();
	p.el.canvas.dispara('webglcontextlost');
	await p.passa(400);
	confere('a placa de vídeo foi tomada com o jogo à vista: abre de novo', p.n.recargas === 1);
} catch (e) {
	confere('o teste rodou até o fim', false, e && e.stack || String(e));
}
console.log(`casca: ${certos} certos, ${errados} errados`);
process.exit(errados > 0 ? 1 : 0);
