extends RefCounted
## Reorganizar a base (lote C1): a base confere a regra toda vez que abre (sem marca no
## save) e, se duas construcoes se sobrepoem, muda de lugar a que vem depois. Assim um
## save antigo (ou as areas maiores do C2) abre sem nada em cima de nada, sem perder
## construcao, nivel, obra, producao, recursos nem a fila de treino.
## Regras (plano C1 revisado pelo qa, 23/12/2026; motivo e encaixe do lote C2):
## - Fica onde esta quem serve pela regra de construir (como "serve": dentro da area, sem
##   agua, fora do caminho, sem outra construcao nem patio por baixo,
##   e o quartel com o patio do nivel dele). Quem nao serve muda de lugar. (No C1 so a
##   sobreposicao movia; com as areas novas do C2 a construcao que cresceu pode cair no
##   caminho, na agua ou fora da area, e o quartel ficar sem patio.)
## - Ordem: castelo e torre de comando primeiro, e nunca saem do lugar; depois o quartel
##   (com o patio); depois as outras por id_unico. Quem chega primeiro fica.
## - Lugar novo: primeiro os encaixes que ainda cobrem a area 2x2 de antes (o canto que
##   tinha e os que crescem para a esquerda e para cima: 4 no 3x3), depois aneis cada vez
##   maiores em volta do canto, ate a area inteira, pela regra de construir (dentro da area, sem agua ou rocha, fora do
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
	var chao := mapa_do_chao(mapa)  # o chao da area, conferido uma vez so
	# para o lugar novo: o patio nao vai para cima de arvore ou pedra (o corpo vai e tira a
	# natureza; o patio nao tira, e o quartel ficaria sem patio)
	var chao_novo := chao.duplicate()
	for k in mapa.ocupacao:
		if chao_novo.get(k, NADA) == CONSTROI and mapa.ocupacao[k].get_meta("nome", "") in mapa.NATUREZA:
			chao_novo[k] = SO_CORPO
	# para ficar onde esta, a casa de nascer do heroi conta como boa (save de antes do P4:
	# o heroi nasce na casa livre mais perto); o lugar novo continua evitando ela
	var chao_fica := chao.duplicate()
	var casa_heroi: Vector2i = mapa.casa_inicial_heroi()
	if chao_fica.get(casa_heroi, NADA) == SO_PATIO and not mapa.no_caminho(casa_heroi):
		chao_fica[casa_heroi] = CONSTROI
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
	# tipo e nivel que ja nao acharam lugar: a base so enche, entao o proximo igual tambem nao acha
	var sem_lugar := {}
	for c in outras:
		var f: DadosConstrucao = Jogo.ficha(c.tipo)
		var nivel: int = int(c.get("nivel", 1))
		var canto := _canto(c)
		if not serve(mapa, c.tipo, f.tamanho, nivel, canto, ocupadas, patios, chao_fica):
			var chave := "%s/%d" % [c.tipo, nivel]
			var novo = null if sem_lugar.has(chave) else _procurar(mapa, c.tipo, f.tamanho, nivel, canto, ocupadas, patios, chao_novo)
			if novo == null:
				sem_lugar[chave] = true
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
		ocupadas: Dictionary, patios: Dictionary, chao: Dictionary):
	var a: Vector2i = mapa.canto_area()  # lote M5a: pelo centro da vila (x e y podem diferir)
	var b: Vector2i = mapa.ultima_da_area()
	for canto in encaixes(de, tam):
		if serve(mapa, tipo, tam, nivel, canto, ocupadas, patios, chao):
			return canto
	var maior := maxi(maxi(absi(de.x - a.x), absi(de.x - b.x)), maxi(absi(de.y - a.y), absi(de.y - b.y))) + 1
	for anel in range(0, maior + 1):
		for dy in range(-anel, anel + 1):
			for dx in range(-anel, anel + 1):
				if maxi(absi(dx), absi(dy)) != anel:
					continue
				var canto := de + Vector2i(dx, dy)
				if canto.x < a.x or canto.y < a.y or canto.x + tam.x - 1 > b.x or canto.y + tam.y - 1 > b.y:
					continue
				if serve(mapa, tipo, tam, nivel, canto, ocupadas, patios, chao):
					return canto
	return null


## Cantos de uma area "tam" que ainda cobrem a area 2x2 de antes com canto em "de" (ou a
## propria casa, nas menores): o canto de antes primeiro, depois crescendo para a esquerda,
## para cima e para os dois lados. 3x3: 4 encaixes; 1x1: 1.
static func encaixes(de: Vector2i, tam: Vector2i) -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for dy in maxi(1, tam.y - 1):
		for dx in maxi(1, tam.x - 1):
			lista.append(de - Vector2i(dx, dy))
	return lista


## true se a construcao cabe com o canto em "canto" na reorganizacao: como a regra de
## construir (mapa.motivo_nao_cabe), mas arvore e pedra contam como livres e a ocupacao e
## a do plano (as construcoes ja decididas).
## chao: o de mapa_do_chao (vazio = confere no mapa casa por casa).
static func serve(mapa: Node2D, tipo: String, tam: Vector2i, nivel: int, canto: Vector2i,
		ocupadas: Dictionary, patios: Dictionary, chao: Dictionary = {}) -> bool:
	for k in mapa.casas_da_area(canto, tam):
		var ch := _chao(mapa, chao, k)
		if (ch != CONSTROI and ch != SO_CORPO) or ocupadas.has(k) or patios.has(k):
			return false
	for k in mapa.casas_patio(tipo, canto, nivel):
		var ch := _chao(mapa, chao, k)
		if ch == NADA or ch == SO_CORPO or ocupadas.has(k) or patios.has(k):
			return false
	return true


const NADA := 0       ## fora da area ou agua: nem construcao nem patio
const SO_PATIO := 1   ## caminho ou o lugar de nascer do heroi: so patio
const CONSTROI := 2   ## serve para construir
const SO_CORPO := 3   ## arvore ou pedra: o corpo pode (tira a natureza), o patio nao (so no lugar novo)


## O que cada casa da area aceita (NADA, SO_PATIO ou CONSTROI), sem contar construcoes,
## patios e natureza. Casa fora do dicionario = NADA.
static func mapa_do_chao(mapa: Node2D) -> Dictionary:
	var d := {}
	var a: Vector2i = mapa.canto_area()
	var b: Vector2i = mapa.ultima_da_area()
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var k := Vector2i(x, y)
			d[k] = _chao(mapa, {}, k)
	return d


static func _chao(mapa: Node2D, chao: Dictionary, k: Vector2i) -> int:
	if not chao.is_empty():
		return chao.get(k, NADA)
	if not mapa.dentro_da_area(k) or mapa.chao_bloqueia(k):
		return NADA
	if mapa.no_caminho(k) or k == mapa.casa_inicial_heroi():
		return SO_PATIO
	return CONSTROI
