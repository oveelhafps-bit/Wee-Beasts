
// ---- acrescentado por .github/workflows/construir.yml (godot/web/servico_extra.js) ao service worker que o Godot gera ----

// O GitHub deixa o navegador reaproveitar por 10 minutos o que já baixou: numa versão nova, o pacote da antiga ficava guardado como se fosse
// o novo até a próxima. Aqui cada arquivo é conferido na rede, e resposta com erro (a página no meio de uma publicação) nunca é guardada.
const _baixa = self.fetch.bind(self);
self.fetch = async (pedido) => {
	if (pedido.mode === 'navigate') return _baixa(pedido);
	const r = await _baixa(new Request(pedido, { cache: 'no-cache' }));
	if (!r.ok) throw new Error(`${r.status} em ${pedido.url}`);
	return r;
};

// A arte da abertura também fica guardada: o jogo instalado abre com ela na hora, com ou sem internet.
CACHED_FILES.push('abertura.webp');
FULL_CACHE.push('abertura.webp');

// O motor (index.wasm, quase metade do download) é o mesmo enquanto a versão do Godot não muda: a versão nova herda o da antiga.
const MOTOR_BYTES = 0;      // trocado na construção pelo tamanho do index.wasm publicado
self.addEventListener('install', (event) => event.waitUntil((async () => {
	try {
		const novo = await caches.open(CACHE_NAME);
		if (await novo.match('index.wasm')) return;
		for (const k of await caches.keys()) {
			if (!k.startsWith(CACHE_PREFIX) || k === CACHE_NAME) continue;
			const r = await (await caches.open(k)).match('index.wasm');
			if (r && (await r.clone().blob()).size === MOTOR_BYTES) { await novo.put('index.wasm', r); return; }
		}
	} catch (e) { console.warn(e); }      // sem herança: baixa como na primeira vez
})()));
