extends RefCounted
## Resumo (impressao digital) do que a geracao do mapa produziu: o chao de cada casa e
## cada arvore/pedra (nome e casa). Mesma semente = mesmo resumo, no PC e no celular:
## o teste calcula no PC e o medidor grava no registro do celular; o relatorio compara.
## Goblins e moedas ficam de fora (sorteados de novo a cada visita).


## Resumo da rua de hoje (semente 2027), calculado no PC. O teste confere; o relatorio do
## celular (tools/relatorio_medidor.py) compara com o que o APK gravou.
const RESUMO_RUA_2027 := "1ecfd5458a4fe47a"
## Resumos do mundo gerado (lote M1, mundo/gerador_mundo.gd), semente 2027: a rua 3x3
## pedacos e o mundo 12x12 (192x192 casas) com mar. O medidor gera os dois no celular e
## grava o resumo e o tempo; o relatorio compara com estes.
const RESUMO_MUNDO_2027_3X3 := "473a94feb2d1c655"
const RESUMO_MUNDO_2027_12X12_MAR := "448bca79af74e89e"

## Texto curto (16 letras) que resume o mapa "m" (precisa de tamanho, chao e objetos).
static func resumo(m: Node) -> String:
	var partes := PackedStringArray()
	for y in m.tamanho:
		var linha := PackedStringArray()
		for x in m.tamanho:
			linha.append(str(m.chao.get_cell_source_id(Vector2i(x, y))))
		partes.append(",".join(linha))
	var objetos := PackedStringArray()
	for n in m.objetos.get_children():
		if n is Sprite2D and n.has_meta("casa") and n.has_meta("nome"):
			var c: Vector2i = n.get_meta("casa")
			objetos.append("%s@%d,%d" % [n.get_meta("nome"), c.x, c.y])
	objetos.sort()
	partes.append_array(objetos)
	return "|".join(partes).sha256_text().substr(0, 16)
