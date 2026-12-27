extends RefCounted
## O que a vila faz igual na base e no mundo grande (lote M5f1): onde fica o pe e o meio de
## uma construcao, as casas dela, o castelo que so barra nas fileiras da frente, a peca dos
## muros pelos vizinhos, o "perto da torre", o toque numa construcao (quartel abre o painel,
## quem produz coleta) e o balaozinho com o nome. Funcoes sem estado: cada mapa passa o que
## e dele (o proprio mapa, os muros, o HUD).

## Distancia (em casas, do pe do heroi ao centro da torre) em que aparece "Subir na
## torre". Valor provisorio (o GDD nao define).
const DISTANCIA_SUBIR_TORRE := 1.5
const VIZINHOS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const TEMPO_BALAO := 1.4  ## s que o balao do nome fica inteiro antes de sumir


## Ponto (pixels do mundo) da area com o canto em "canto", "casas" casas para dentro.
static func ponto_da_area(mapa: Node, canto: Vector2i, casas: Vector2) -> Vector2:
	var o: Vector2 = mapa.centro_da_casa(canto)
	var ex: Vector2 = mapa.centro_da_casa(canto + Vector2i(1, 0)) - o
	var ey: Vector2 = mapa.centro_da_casa(canto + Vector2i(0, 1)) - o
	return o + ex * casas.x + ey * casas.y


## Pe de uma construcao (lote C2): o meio da borda de BAIXO da area, em pixels do mundo.
static func pe_da_area(mapa: Node, canto: Vector2i, tamanho: Vector2i) -> Vector2:
	return ponto_da_area(mapa, canto, Vector2((tamanho.x - 1) / 2.0, tamanho.y - 0.5))


## Meio da area, em pixels do mundo (a camera da torre olha para o meio do castelo).
static func centro_da_area(mapa: Node, canto: Vector2i, tamanho: Vector2i) -> Vector2:
	return ponto_da_area(mapa, canto, Vector2(tamanho - Vector2i.ONE) / 2.0)


## Casas que uma construcao de "tamanho" ocupa com o canto (menor x e y) em "canto".
static func casas_da_area(canto: Vector2i, tamanho: Vector2i) -> Array[Vector2i]:
	var casas: Array[Vector2i] = []
	for dx in tamanho.x:
		for dy in tamanho.y:
			casas.append(canto + Vector2i(dx, dy))
	return casas


## Construcao com fileiras_bloqueiam_passo na ficha (o castelo): so as fileiras da frente
## barram o passo; as de tras (telhado) deixam o heroi passar por tras do desenho.
static func bloqueia_passo(dono: Node, casa: Vector2i) -> bool:
	if not ("ficha" in dono) or dono.ficha == null or dono.ficha.fileiras_bloqueiam_passo <= 0:
		return true
	var canto := Vector2i(dono.dados.casa[0], dono.dados.casa[1])
	return casa.y >= canto.y + dono.ficha.tamanho.y - dono.ficha.fileiras_bloqueiam_passo


## Mostra a peca do muro da casa pelos muros vizinhos (muros: casa -> no do muro).
static func mostrar_muro_em(muros: Dictionary, casa: Vector2i) -> void:
	var n = muros.get(casa)
	if n == null or not is_instance_valid(n):
		return
	n.mostrar(muros.has(casa + Vector2i.UP), muros.has(casa + Vector2i.DOWN),
		muros.has(casa + Vector2i.LEFT), muros.has(casa + Vector2i.RIGHT), Jogo.estagio_desenho(n.dados))


## Mostra de novo a peca dos muros na casa e nas 4 do lado (um muro entrou ou saiu ali).
static func atualizar_muros_perto(muros: Dictionary, casa: Vector2i) -> void:
	mostrar_muro_em(muros, casa)
	for v in VIZINHOS:
		mostrar_muro_em(muros, casa + v)


## Tique de 1 s: se o estagio dos muros mudou (o castelo subiu de nivel, ate com o jogo fechado),
## todos trocam de peca. Devolve o estagio de agora (o mapa guarda para a proxima conferida).
static func conferir_estagio_muros(muros: Dictionary, antes: int) -> int:
	var e := Jogo.estagio_desenho({}, "muro")
	if e == antes:
		return antes
	mostrar_todos_os_muros(muros)
	return e


## Mostra de novo a peca de todos os muros (o estagio mudou).
static func mostrar_todos_os_muros(muros: Dictionary) -> void:
	for casa in muros:
		mostrar_muro_em(muros, casa)


## true se o pe do heroi esta a ate "distancia" casas da casa mais perto da area com o canto em
## "canto" (lote F2: o botao Construir a 1,5 casa da borda do 2x2 da fogueira, nao do meio).
static func perto_da_area(heroi: Node2D, canto: Vector2i, tamanho: Vector2i, distancia: float) -> bool:
	var fim := Vector2(canto + tamanho - Vector2i.ONE)
	var mais_perto: Vector2 = heroi.pos_mapa.clamp(Vector2(canto), fim)
	return heroi.pos_mapa.distance_to(mais_perto) <= distancia


## true se o pe do heroi esta a ate DISTANCIA_SUBIR_TORRE casas da torre de comando.
static func perto_da_torre(heroi: Node2D, casa_torre: Vector2i) -> bool:
	return heroi.pos_mapa.distance_to(Vector2(casa_torre)) <= DISTANCIA_SUBIR_TORRE


## Toque numa construcao: o quartel abre o painel do quartel; quem coleta, coleta (so_quem_produz:
## so conta quando coletou algo, como no mundo grande, onde o resto vira estocada). true se
## gastou o toque.
static func tocar_construcao(obj: Node, hud: CanvasLayer, so_quem_produz := false) -> bool:
	if obj == null:
		return false
	if "ficha" in obj and obj.ficha != null and obj.ficha.id == "quartel":
		hud.painel_quartel.abrir()  # treinar vale nas duas visoes, como coletar
		return true
	if obj.has_method("coletar"):
		# coletar vale nas duas visoes (chao e torre); no mundo grande, produtora vazia ou em
		# obra (ou quem nao produz) nao gasta o toque: vira estocada
		var coletou: int = obj.coletar()
		return coletou > 0 or not so_quem_produz
	return false


## Balaozinho com o nome em cima de "pos_mundo" (some sozinho). Devolve o tween novo (o mapa
## guarda para matar o antigo no proximo balao).
static func mostrar_balao(balao: Label, texto: String, pos_mundo: Vector2, antigo: Tween) -> Tween:
	balao.text = texto
	balao.reset_size()
	balao.position = (pos_mundo - Vector2(balao.size.x * balao.scale.x / 2.0, balao.size.y * balao.scale.y)).round()
	balao.modulate.a = 1.0
	balao.show()
	if antigo:
		antigo.kill()
	var t := balao.create_tween()
	t.tween_interval(TEMPO_BALAO)
	t.tween_property(balao, "modulate:a", 0.0, 0.3)
	t.tween_callback(balao.hide)
	return t
