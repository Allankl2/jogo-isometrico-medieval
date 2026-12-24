extends RefCounted
## Reorganizar a base (lote C1): a base confere a regra toda vez que abre (sem marca no
## save) e, se duas construcoes se sobrepoem, muda de lugar a que vem depois. Assim um
## save antigo (ou as areas maiores do C2) abre sem nada em cima de nada, sem perder
## construcao, nivel, obra, producao, recursos nem a fila de treino.
## Regras (plano C1 revisado pelo qa, 23/12/2026):
## - So a SOBREPOSICAO move (ou a construcao fora do mapa). Fora da area do castelo ou
##   quartel sem patio continuam como hoje: ficam onde estao (o jogo so avisa).
## - Ordem: castelo e torre de comando primeiro, e nunca saem do lugar; depois o quartel
##   (com o patio); depois as outras por id_unico. Quem chega primeiro fica.
## - Lugar novo: a casa que tinha e depois em aneis cada vez maiores em volta dela, ate a
##   area inteira, pela regra de construir (dentro da area, sem agua ou rocha, fora do
##   caminho, do lugar de nascer do heroi e dos patios). Arvore e pedra contam como livres
##   (a construcao ganha da natureza, como ao colocar).
## - Sem lugar: fica guardada (Jogo.guardar_construcao) e volta pela loja.
## - Sem sorteio: a mesma base da sempre o mesmo resultado.
## Os patios sao calculados uma vez e somados a cada construcao que entra (antes cada casa
## refazia mapa.patios(), o que levava ate 1,9 s numa base lotada do nivel 3).

## Plano: id_unico -> {"casa": [x, y]} (muda de lugar) ou {"guardada": true}. Vazio = nada
## muda (a base nao grava nem copia o save). construcoes: Jogo.construcoes (nao muda aqui).
static func planejar(mapa: Node2D, construcoes: Array) -> Dictionary:
	var ocupadas := {}  # casa -> true (so construcoes; natureza nao conta)
	var patios := {}    # casa -> true (patios dos quarteis ja colocados)
	var plano := {}
	var fixas := []
	var outras := []
	for c in construcoes:
		if bool(c.get("guardada", false)):
			continue
		var f: DadosConstrucao = Jogo.ficha(c.tipo)
		if f == null:
			continue
		(outras if f.construivel else fixas).append(c)
	outras.sort_custom(_antes)
	for c in fixas:  # nunca saem do lugar
		for k in mapa.casas_da_area(_canto(c), Jogo.ficha(c.tipo).tamanho):
			ocupadas[k] = true
	for c in outras:
		var f: DadosConstrucao = Jogo.ficha(c.tipo)
		var nivel: int = int(c.get("nivel", 1))
		var canto := _canto(c)
		var sobrepoe: bool = mapa.casas_da_area(canto, f.tamanho).any(
			func(k): return ocupadas.has(k) or not mapa.dentro_do_mapa(k))
		if sobrepoe:
			var novo = _procurar(mapa, c.tipo, f.tamanho, nivel, canto, ocupadas, patios)
			if novo == null:
				plano[int(c.id_unico)] = {"guardada": true}
				continue
			canto = novo
			plano[int(c.id_unico)] = {"casa": [canto.x, canto.y]}
		for k in mapa.casas_da_area(canto, f.tamanho):
			ocupadas[k] = true
		for k in mapa.casas_patio(c.tipo, canto, nivel):
			patios[k] = true
	return plano


## Aplica o plano nas entradas de Jogo.construcoes (casa nova ou guardada).
static func aplicar(plano: Dictionary) -> void:
	for id in plano:
		var c: Dictionary = Jogo.construcao_por_id(int(id))
		if c.is_empty():
			continue
		if plano[id].has("guardada"):
			Jogo.guardar_construcao(c)
		else:
			Jogo.mover_construcao(c, Vector2i(plano[id].casa[0], plano[id].casa[1]))


## Ordem de quem fica: o quartel primeiro (ele precisa do patio), depois por id_unico.
static func _antes(a: Dictionary, b: Dictionary) -> bool:
	var qa: bool = a.tipo == "quartel"
	var qb: bool = b.tipo == "quartel"
	if qa != qb:
		return qa
	return int(a.id_unico) < int(b.id_unico)


static func _canto(c: Dictionary) -> Vector2i:
	return Vector2i(int(c.casa[0]), int(c.casa[1]))


## Primeiro canto que serve, do mais perto de "de" para o mais longe (aneis quadrados; no
## mesmo anel, y menor e depois x menor). null se nenhum serve na area.
static func _procurar(mapa: Node2D, tipo: String, tam: Vector2i, nivel: int, de: Vector2i,
		ocupadas: Dictionary, patios: Dictionary):
	var a: int = mapa.inicio_area()
	var b: int = mapa.fim_area()
	var maior := maxi(maxi(absi(de.x - a), absi(de.x - b)), maxi(absi(de.y - a), absi(de.y - b))) + 1
	for anel in range(0, maior + 1):
		for dy in range(-anel, anel + 1):
			for dx in range(-anel, anel + 1):
				if maxi(absi(dx), absi(dy)) != anel:
					continue
				var canto := de + Vector2i(dx, dy)
				if canto.x < a or canto.y < a or canto.x + tam.x - 1 > b or canto.y + tam.y - 1 > b:
					continue
				if serve(mapa, tipo, tam, nivel, canto, ocupadas, patios):
					return canto
	return null


## true se a construcao cabe com o canto em "canto" na reorganizacao: como a regra de
## construir (mapa.motivo_nao_cabe), mas arvore e pedra contam como livres e a ocupacao e
## a do plano (as construcoes ja decididas).
static func serve(mapa: Node2D, tipo: String, tam: Vector2i, nivel: int, canto: Vector2i,
		ocupadas: Dictionary, patios: Dictionary) -> bool:
	for k in mapa.casas_da_area(canto, tam):
		if not mapa.dentro_da_area(k) or mapa.chao_bloqueia(k) or ocupadas.has(k) \
				or mapa.no_caminho(k) or k == mapa.casa_inicial_heroi() or patios.has(k):
			return false
	for k in mapa.casas_patio(tipo, canto, nivel):
		if not mapa.dentro_da_area(k) or mapa.chao_bloqueia(k) or ocupadas.has(k) or patios.has(k):
			return false
	return true
