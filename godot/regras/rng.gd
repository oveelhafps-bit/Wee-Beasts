## Sorteio com semente (mulberry32), igual ao do protótipo do navegador:
## a mesma semente dá a mesma sequência nos dois, para a partida a dois e os testes baterem.
extends RefCounted

const M := 0xFFFFFFFF
var a: int = 0

func _init(semente: int) -> void:
	a = semente & M

## Multiplicação de 32 bits como a Math.imul do JavaScript, sem estourar o inteiro de 64.
static func imul(x: int, y: int) -> int:
	x &= M; y &= M
	var xl := x & 0xFFFF
	var xh := x >> 16
	var yl := y & 0xFFFF
	var yh := y >> 16
	return ((((xh * yl + xl * yh) & 0xFFFF) << 16) + xl * yl) & M

func next() -> float:
	a = (a + 0x6D2B79F5) & M
	var t := imul(a ^ (a >> 15), 1 | a)
	t = ((t + imul(t ^ (t >> 7), 61 | t)) & M) ^ t
	return float((t ^ (t >> 14)) & M) / 4294967296.0
