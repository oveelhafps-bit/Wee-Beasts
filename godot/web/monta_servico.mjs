// Prepara o service worker que o Godot gerou na exportação web (index.service.worker.js) para o Wee Beasts:
// põe godot/web/servico_extra.js em volta dele e grava a soma (SHA-256) de cada arquivo da versão, para ela só entrar inteira e conferida.
// Uso: node godot/web/monta_servico.mjs <pasta da exportação web>
//      node godot/web/monta_servico.mjs <pasta> --confere      (no fim da construção: os arquivos ainda batem com as somas?)
// Roda na construção automática DEPOIS de todos os arquivos da pasta estarem como vão ser publicados: as somas são deles.
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import { fileURLToPath } from 'url';

const MARCA = '// ==== daqui para baixo vai depois do service worker do Godot ====';

/** Devolve {arquivos, avisos}. Lança erro se o arquivo do Godot não tiver o formato esperado ou se faltar um arquivo da lista. */
export function monta(pasta, extra_arq = path.join(path.dirname(fileURLToPath(import.meta.url)), 'servico_extra.js')) {
	const arq = path.join(pasta, 'index.service.worker.js');
	let sw = fs.readFileSync(arq, 'utf8');
	const extra = fs.readFileSync(extra_arq, 'utf8');
	if (sw.includes(MARCA)) throw new Error('este service worker já foi montado');
	const corte = extra.indexOf(MARCA);
	if (corte < 0) throw new Error('servico_extra.js sem a linha que separa os dois pedaços');
	const lista = (texto, nome) => {
		const m = texto.match(new RegExp('const ' + nome + ' = (\\[[^\\]]*\\]);'));
		if (!m) throw new Error(`não achei a lista ${nome}: o service worker do Godot mudou, rever godot/web/servico_extra.js`);
		return JSON.parse(m[1]);
	};
	const arquivos = [...lista(sw, 'CACHED_FILES'), ...lista(sw, 'CACHE?ABLE_FILES'), ...lista(extra, 'A_MAIS')];
	const somas = {};
	for (const f of arquivos) {
		const onde = path.join(pasta, f);
		if (!fs.existsSync(onde)) throw new Error(`a lista do service worker pede ${f}, que não está em ${pasta}: a versão nunca terminaria de instalar`);
		somas[f] = 'sha256-' + crypto.createHash('sha256').update(fs.readFileSync(onde)).digest('base64');
	}
	const avisos = [];
	const troca = (de, para, porque) => {
		if (!sw.includes(de)) { avisos.push(`não achei «${de}» no service worker do Godot (${porque}): rever godot/web/servico_extra.js`); return; }
		sw = sw.replace(de, para);
	};
	troca('cache.addAll(CACHED_FILES)', 'completa()', 'a instalação guardaria arquivos sem conferir');
	troca('self.registration.navigationPreload.enable()', 'self.registration.navigationPreload.disable()', 'a página pediria à rede o que já tem guardado');
	for (const pedaco of ['const CACHE_NAME = ', 'const CACHE_PREFIX = ', 'const OFFLINE_URL = ', 'const FULL_CACHE = ', 'self.fetch(event.request)']) {
		if (!sw.includes(pedaco)) avisos.push(`o service worker do Godot não tem mais «${pedaco}»: rever godot/web/servico_extra.js`);
	}
	const resto = extra.slice(corte);
	if (!resto.includes('const SOMAS = {};')) throw new Error('servico_extra.js sem a linha «const SOMAS = {};»');
	fs.writeFileSync(arq, extra.slice(0, corte) + '\n' + sw + '\n' + resto.replace('const SOMAS = {};', 'const SOMAS = ' + JSON.stringify(somas) + ';'));
	return { arquivos, avisos };
}

/** Com a pasta pronta para publicar: devolve os arquivos que não batem mais com a soma gravada no service worker (ou que sumiram).
 *  [] se está tudo certo; null se o service worker é o do Godot puro, que não tem somas. */
export function confere_somas(pasta) {
	const m = fs.readFileSync(path.join(pasta, 'index.service.worker.js'), 'utf8').match(/const SOMAS = (\{[^\n;]*\});/);
	if (!m) return null;
	const somas = JSON.parse(m[1]);
	return Object.keys(somas).filter((f) => {
		const onde = path.join(pasta, f);
		return !fs.existsSync(onde) || 'sha256-' + crypto.createHash('sha256').update(fs.readFileSync(onde)).digest('base64') !== somas[f];
	});
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	try {
		if (process.argv[3] === '--confere') {
			const ruins = confere_somas(process.argv[2]);
			if (ruins === null) console.log('service worker do Godot puro: sem somas para conferir');
			else if (ruins.length > 0) throw new Error(`mexeram em ${ruins.join(', ')} depois de a soma ser gravada: no aparelho do jogador esta versão nunca terminaria de instalar. O monta_servico.mjs tem de rodar depois de o arquivo estar pronto`);
			else console.log('somas conferidas: os arquivos da pasta são os que o service worker espera');
			process.exit(0);
		}
		const r = monta(process.argv[2]);
		for (const a of r.avisos) console.log('::warning::' + a);
		console.log(`service worker montado: ${r.arquivos.length} arquivos com soma (${r.arquivos.join(', ')})`);
	} catch (e) {
		console.error('::error::' + e.message);
		process.exit(1);
	}
}
