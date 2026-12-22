extends RefCounted
## Resumo (impressao digital) do que a geracao do mapa produziu: o chao de cada casa e
## cada arvore/pedra (nome e casa). Mesma semente = mesmo resumo, no PC e no celular:
## o teste calcula no PC e o medidor grava no registro do celular; o relatorio compara.
## Goblins e moedas ficam de fora (sorteados de novo a cada visita).


## Resumo da rua de hoje (semente 2027), calculado no PC. O teste confere; o relatorio do
## celular (tools/relatorio_medidor.py) compara com o que o APK gravou.
const RESUMO_RUA_2027 := "b9cdcbc2548c6e12"

## Texto curto (16 letras) que resume o mapa "m" (precisa de TAMANHO, chao e objetos).
static func resumo(m: Node) -> String:
	var partes := PackedStringArray()
	for y in m.TAMANHO:
		var linha := PackedStringArray()
		for x in m.TAMANHO:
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
