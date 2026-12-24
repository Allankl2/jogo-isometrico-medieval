extends Node2D
## Parte comum dos mapas (base e rua; casas quadradas de 32x32 desde o lote 3 da etapa 2,
## o nome do arquivo ficou do tempo do isometrico): conversao casa <-> mundo, grade de
## ocupacao, quem pode andar onde, ponte sobre a agua, objetos (arvore, pedra), o heroi
## e a saida pela ponte. Cada mapa herda daqui e define so o que e dele (o chao, o que
## bloqueia, onde o heroi nasce, para onde a ponte leva).
##
## Cena esperada: Chao (TileMapLayer), Ponte (mundo/ponte.gd), Objetos (y_sort) e HUD
## (ui/hud.tscn, com o Joystick).

const CENA_HEROI := preload("res://heroi/heroi.tscn")
## Arvore, pedra ou construcao desenhada na frente do heroi e cobrindo ele fica meio
## transparente (so na tela: nada muda no mapa, no Jogo nem no save). Valor provisorio.
const ALFA_NA_FRENTE := 0.5
## Pontos do corpo do heroi conferidos (grade N x N dentro do desenho dele).
const PONTOS_CORPO := 3

@onready var chao: TileMapLayer = $Chao
@onready var ponte: Node2D = $Ponte
@onready var objetos: Node2D = $Objetos
@onready var hud: CanvasLayer = $HUD
@onready var joystick: Control = $HUD/Joystick
var heroi: Node2D  ## criado a partir da posicao salva em Jogo.heroi (por cena)

## Grade de ocupacao: Vector2i (casa) -> no que esta nela. O castelo ocupa 4 casas.
var ocupacao: Dictionary = {}
## Casas da ponte: andaveis mesmo sendo agua.
var casas_ponte: Array[Vector2i] = []
## Pisar numa destas casas (o fim da ponte) leva para destino_saida, pelo autoload Telas.
var casas_saida: Array[Vector2i] = []
var destino_saida := ""

var _rng := RandomNumberGenerator.new()
var _saindo := false
var _na_frente: Array = []  ## objetos deixados transparentes (cobrem algo ou estao levantados)
## So os que clarearam por cobrir algo (sem a construcao levantada): estes so voltam ao
## normal quando o corpo coberto sai do retangulo do desenho, para a copa nao piscar.
var _clareados := {}
var _variacoes := {}        ## fonte do TileSet -> quantos tiles (variacoes) ela tem
var _corpos := {}           ## textura de um desenho -> pontos dele que caem em pixel pintado


## Pinta a casa com o chao da fonte (o tipo), numa variacao escolhida pela casa (sempre a
## mesma para a mesma casa, sem sorteio).
func pintar_chao(casa: Vector2i, fonte: int) -> void:
	if not _variacoes.has(fonte):
		var src := chao.tile_set.get_source(fonte) as TileSetAtlasSource
		_variacoes[fonte] = src.get_tiles_count() if src else 1
	chao.set_cell(casa, fonte, Vector2i(variacao(casa, _variacoes[fonte]), 0))


## Variacao (0 a n - 1) da casa: espalhada, sem padrao de linha.
static func variacao(casa: Vector2i, n: int) -> int:
	return posmod(casa.x * 7 + casa.y * 13 + (casa.x * casa.y) % 5, maxi(n, 1))


# ---------------------------------------------------------------- cada mapa define

## Nome da cena ("base" ou "rua"): e a chave da posicao do heroi em Jogo.heroi.posicoes.
func nome_cena() -> String:
	return ""


## true se a casa faz parte deste mapa.
func dentro_do_mapa(_casa: Vector2i) -> bool:
	return false


## Chao onde nada se constroi nem se coloca (ex.: agua). source_id do TileSet.
func _chao_bloqueia_objeto(_fonte: int) -> bool:
	return false


## Chao onde o heroi nao pisa. Por padrao, o mesmo que bloqueia objetos.
func _chao_bloqueia_passo(fonte: int) -> bool:
	return _chao_bloqueia_objeto(fonte)


## Onde o heroi nasce quando nao ha posicao salva nesta cena, e para onde olha.
func casa_inicial_heroi() -> Vector2i:
	return Vector2i.ZERO


func direcao_inicial_heroi() -> String:
	return "direita"


# ---------------------------------------------------------------- casas

func casa_da_posicao(pos_mundo: Vector2) -> Vector2i:
	return chao.local_to_map(chao.to_local(pos_mundo))


func centro_da_casa(casa: Vector2i) -> Vector2:
	return chao.to_global(chao.map_to_local(casa))


## Livre = dentro do mapa, sem objeto e sem chao que bloqueia (agua, rocha).
func esta_livre(casa: Vector2i) -> bool:
	return dentro_do_mapa(casa) and not ocupacao.has(casa) \
		and not _chao_bloqueia_objeto(chao.get_cell_source_id(casa))


## true se o heroi (ou um inimigo) pode pisar: casa livre e chao que deixa passar,
## ou uma casa da ponte.
func pode_andar(casa: Vector2i) -> bool:
	if casa in casas_ponte:
		return true
	if not dentro_do_mapa(casa):
		return false
	var fonte := chao.get_cell_source_id(casa)
	if _chao_bloqueia_objeto(fonte) or _chao_bloqueia_passo(fonte):
		return false
	return not ocupacao.has(casa) or bloqueia_passo(ocupacao[casa], casa) == false


## true se o objeto dono da casa barra o passo nela (cada mapa pode liberar parte de uma
## construcao, como o telhado do castelo). Por padrao, todo objeto barra.
func bloqueia_passo(_dono: Node, _casa: Vector2i) -> bool:
	return true


## true se um corpo de meia largura "raio" (casas) cabe em p: os 4 cantos em casas
## onde se pode andar. sem_ponte: a ponte nao conta (os monstros nao atravessam).
func cabe(p: Vector2, raio: float, sem_ponte := false) -> bool:
	for canto in [Vector2(-raio, -raio), Vector2(raio, -raio), Vector2(-raio, raio), Vector2(raio, raio)]:
		var c := Vector2i(roundi(p.x + canto.x), roundi(p.y + canto.y))
		if not pode_andar(c) or (sem_ponte and c in casas_ponte):
			return false
	return true


## Anda de p por m (casas) com colisao: se bater, escorrega so por um eixo do mapa
## de cada vez (x, depois y). Devolve a posicao nova (p, se nao der para andar).
func deslizar(p: Vector2, m: Vector2, raio: float, sem_ponte := false) -> Vector2:
	for tentativa in [m, Vector2(m.x, 0.0), Vector2(0.0, m.y)]:
		if tentativa != Vector2.ZERO and cabe(p + tentativa, raio, sem_ponte):
			return p + tentativa
	return p


## Posicao no mundo (pixels) de uma posicao em casas (fracionada).
func mundo_de(p: Vector2) -> Vector2:
	var o := centro_da_casa(Vector2i.ZERO)
	return o + (centro_da_casa(Vector2i(1, 0)) - o) * p.x + (centro_da_casa(Vector2i(0, 1)) - o) * p.y


## Objeto (arvore, pedra, construcao) cujo desenho cobre esse ponto do mundo: retangulo
## do Sprite2D e pixel nao transparente, checando de frente para tras (ordem do y_sort).
func objeto_na_posicao(pos_mundo: Vector2) -> Sprite2D:
	var lista: Array = objetos.get_children().filter(
		func(n): return n is Sprite2D and n.visible and n.has_meta("casa"))
	# o y_sort desenha por y crescente (empate: ordem na arvore); de frente para tras = inverso
	var ordem := {}
	for i in lista.size():
		ordem[lista[i]] = i
	lista.sort_custom(func(a, b):
		if not is_equal_approx(a.global_position.y, b.global_position.y):
			return a.global_position.y > b.global_position.y
		return ordem[a] > ordem[b])
	for s: Sprite2D in lista:
		var local := s.to_local(pos_mundo)
		if s.get_rect().has_point(local) and s.is_pixel_opaque(local):
			return s
	return null


## Casa que um toque nesse ponto seleciona. Vale a dona da casa tocada (construcao,
## arvore ou pedra que ocupa a casa), mesmo com outro desenho por cima (ex.: a torre
## cobrindo a casa de tras). Numa casa sem dona vale o objeto desenhado ali (a sobra do
## desenho, para cima e para os lados); senao a casa do chao. Ajuste do QA, etapa 2.
func casa_tocada(pos_mundo: Vector2) -> Vector2i:
	var chao_casa := casa_da_posicao(pos_mundo)
	var dono: Node = ocupacao.get(chao_casa)
	return casa_do_toque(chao_casa, dono, null if dono else objeto_na_posicao(pos_mundo))


## Regra do toque, sem cena: com dona, a casa do chao; sem dona, a do objeto desenhado
## ali (desenhado: null se nao houver); sem os dois, a casa do chao.
static func casa_do_toque(chao_casa: Vector2i, dono: Node, desenhado: Node) -> Vector2i:
	if dono != null:
		return chao_casa
	if desenhado == null:
		return chao_casa
	return desenhado.get_meta("casa")


# ---------------------------------------------------------------- montagem

## Marca as casas da ponte (andaveis) e desenha as tabuas sobre a agua.
func _montar_ponte(casas: Array[Vector2i], saidas: Array[Vector2i], destino: String) -> void:
	casas_ponte = casas
	casas_saida = saidas
	destino_saida = destino
	ponte.desenhar(casas.map(func(c): return centro_da_casa(c)),
		centro_da_casa(Vector2i(1, 0)) - centro_da_casa(Vector2i.ZERO),
		centro_da_casa(Vector2i(0, 1)) - centro_da_casa(Vector2i.ZERO))


## Pe (ponto de apoio) da arte nova de cima (assets/natureza/topdown, arte recebida pronta):
## arvores 128x128, pedra e cristal 64x64. O pe fica no meio da casa (y_sort).
const PE_ARVORE := Vector2(64, 120)
const PE_PEDRA := Vector2(32, 56)


## Qual variacao do desenho (0 a qtd - 1) vai na casa: sai da semente e da casa, sem gastar
## sorteio (as arvores e pedras continuam nascendo nos mesmos lugares).
static func variacao_objeto(semente: int, casa: Vector2i, qtd: int) -> int:
	return posmod(hash([semente, casa.x, casa.y]), qtd)


## Poe um objeto fixo (arvore, pedra) na casa e registra na ocupacao. offset: menos o pe.
func _criar_objeto(tex: Texture2D, offset: Vector2, nome: String, casa: Vector2i, nome_no: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = nome_no
	s.texture = tex
	s.centered = false
	s.offset = offset
	s.position = centro_da_casa(casa)
	s.set_meta("nome", nome)
	s.set_meta("casa", casa)
	objetos.add_child(s)
	ocupacao[casa] = s
	return s


## true se alguma das 8 casas em volta ja tem objeto (deixa 1 casa livre entre eles).
func _tem_vizinho(casa: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if ocupacao.has(casa + Vector2i(dx, dy)):
				return true
	return false


## Cria o heroi na posicao salva desta cena (ou na inicial) e liga a camera dele.
func _criar_heroi() -> void:
	heroi = CENA_HEROI.instantiate()
	objetos.add_child(heroi)
	heroi.configurar(self, joystick)
	heroi.definir_area(_area_do_mundo())


## Casas do mapa inteiro (por padrao, as pintadas no chao; a rua usa o mundo todo, mesmo
## com pedacos desmontados).
func _casas_do_mundo() -> Rect2i:
	return chao.get_used_rect()


## Retangulo do mundo coberto pelo mapa, com margem de 2 casas (para os limites da camera).
func _area_do_mundo() -> Rect2:
	var r := _casas_do_mundo().grow(2)
	var meio_tile := Vector2(chao.tile_set.tile_size) / 2.0
	var a := Rect2(chao.to_global(chao.map_to_local(r.position) - meio_tile), Vector2.ZERO)
	return a.expand(chao.to_global(chao.map_to_local(r.end - Vector2i.ONE) + meio_tile))


# ---------------------------------------------------------------- saida pela ponte

func _process(_delta: float) -> void:
	_verificar_saida()
	atualizar_na_frente()


# ---------------------------------------------------------------- objeto na frente do heroi

## Deixa meio transparente (modulate.a = ALFA_NA_FRENTE) cada objeto do mapa (arvore, pedra,
## construcao) desenhado na frente de algo que precisa ser visto (o heroi; na base tambem as
## tropas, a previa e a construcao levantada: desenhos_cobertos) e cobrindo um pixel pintado
## dele; os outros voltam ao normal. O mapa pode juntar outros (alfas_extras: a construcao
## levantada), e o modulate.a de todos so e mexido aqui. Chamado a cada quadro e por quem
## muda o que e visto (soltar, cancelar); so mexe na cor, nunca no estado.
func atualizar_na_frente() -> void:
	var alfas := {}
	var cobrindo := objetos_na_frente()
	_clareados.clear()
	for n in cobrindo:
		alfas[n] = ALFA_NA_FRENTE
		_clareados[n] = true
	alfas_extras(alfas)
	for n in _na_frente:
		if is_instance_valid(n) and not alfas.has(n):
			n.modulate.a = 1.0
	for n in alfas:
		n.modulate.a = alfas[n]
	_na_frente = alfas.keys()


## Os desenhos que nao podem sumir atras de um objeto (aqui so o heroi, quando visivel).
func desenhos_cobertos() -> Array:
	return [heroi.sprite] if heroi != null and heroi.is_visible_in_tree() else []


## Alfas a mais (objeto -> alfa), por cima dos da transparencia: o menor vale. Aqui nenhum.
func alfas_extras(_alfas: Dictionary) -> void:
	pass


## Objetos (Sprite2D com meta "casa") na frente do heroi que cobrem algum ponto do corpo dele.
func objetos_na_frente_do_heroi() -> Array:
	if heroi == null or not heroi.is_visible_in_tree():
		return []
	return objetos_cobrindo([heroi.sprite])


## Objetos que cobrem algum dos desenhos_cobertos().
func objetos_na_frente() -> Array:
	return objetos_cobrindo(desenhos_cobertos())


## Objetos (Sprite2D com meta "casa") desenhados na frente (y maior no y_sort) de algum dos
## desenhos dados e cobrindo um ponto pintado dele com um pixel pintado deles. Quem ja
## clareou por cobrir algo (_clareados) continua enquanto um ponto estiver no retangulo
## do desenho, pintado ou nao: entre os galhos a copa nao pisca.
func objetos_cobrindo(desenhos: Array) -> Array:
	var lista := []
	if desenhos.is_empty():
		return lista
	var alvos := []  # [desenho, y do pe, pontos, retangulo dos pontos]
	var todos := Rect2()  # retangulo de todos os pontos: objeto fora dele nao cobre nada
	for d in desenhos:
		var pontos := pontos_do_desenho(d, _corpos)
		var ret := Rect2(pontos[0], Vector2.ZERO)
		for p in pontos:
			ret = ret.expand(p)
		ret = ret.grow(0.5)
		todos = ret if alvos.is_empty() else todos.merge(ret)
		alvos.append([d, d.global_position.y, pontos, ret])
	for n in objetos.get_children():
		if not (n is Sprite2D and n.has_meta("casa") and n.visible):
			continue
		var s: Sprite2D = n
		var rs := s.get_rect()
		var ret_s := Rect2(s.global_position + rs.position, rs.size)
		if not ret_s.intersects(todos):
			continue
		for a in alvos:
			if a[0] == s or s.global_position.y <= a[1] or not ret_s.intersects(a[3]):
				continue  # ele mesmo, atras (o y_sort ja desenha o outro por cima) ou longe
			var cobre := false
			var ja_clareado := _clareados.has(s)
			for p in a[2]:
				var local := s.to_local(p)
				if s.get_rect().has_point(local) and (ja_clareado or s.is_pixel_opaque(local)):
					cobre = true
					break
			if cobre:
				lista.append(s)
				break
	return lista


## Pontos (mundo) espalhados no corpo do heroi.
func _pontos_do_corpo() -> Array:
	return pontos_do_corpo(heroi.sprite, _corpos)


## Pontos (mundo) do corpo do sprite do heroi (o mesmo que pontos_do_desenho).
static func pontos_do_corpo(spr: AnimatedSprite2D, cache: Dictionary) -> Array:
	return pontos_do_desenho(spr, cache)


## Pontos (mundo) espalhados no desenho (Sprite2D ou AnimatedSprite2D, no quadro atual): uma
## grade N x N dentro da parte pintada, e so os pontos que caem num pixel pintado (o quadro
## de 64x64 da visao de cima e quase todo vazio, e o desenho tem buracos; o vazio nao conta).
## cache guarda os pontos de cada textura, para a imagem so ser lida uma vez.
static func pontos_do_desenho(spr: Node2D, cache: Dictionary) -> Array:
	var tex: Texture2D = null
	if spr is AnimatedSprite2D:
		if spr.sprite_frames:
			tex = spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	elif spr is Sprite2D:
		tex = spr.texture
	if tex == null:
		return [spr.global_position]
	if not cache.has(tex):
		cache[tex] = pontos_pintados(tex)
	var canto: Vector2 = spr.offset - (tex.get_size() / 2.0 if spr.centered else Vector2.ZERO)
	var pontos := []
	for p in cache[tex]:
		pontos.append(spr.to_global(canto + p))
	return pontos


## Pontos (px da textura) da grade N x N dentro da parte pintada que caem num pixel pintado.
## Nenhum pintado: o meio da parte pintada.
static func pontos_pintados(tex: Texture2D) -> Array:
	var img := tex.get_image()
	var corpo := parte_pintada(tex)
	var lista := []
	for iy in PONTOS_CORPO:
		for ix in PONTOS_CORPO:
			var f := Vector2(ix + 1.0, iy + 1.0) / (PONTOS_CORPO + 1.0)
			var p := corpo.position + corpo.size * f
			if img == null or _pintado(img, p):
				lista.append(p)
	if lista.is_empty():
		lista.append(corpo.get_center())
	return lista


static func _pintado(img: Image, p: Vector2) -> bool:
	var k := Vector2i(clampi(int(p.x), 0, img.get_width() - 1), clampi(int(p.y), 0, img.get_height() - 1))
	return img.get_pixelv(k).a > 0.5


## Parte pintada (pixels nao transparentes) de um quadro, em px do quadro.
static func parte_pintada(tex: Texture2D) -> Rect2:
	var img := tex.get_image()
	var usado := img.get_used_rect() if img else Rect2i()
	return Rect2(usado) if usado.has_area() else Rect2(Vector2.ZERO, tex.get_size())


## O heroi pisou no fim da ponte: pede ao Telas a outra cena (uma vez so).
func _verificar_saida() -> void:
	if _saindo or destino_saida == "" or heroi == null or not heroi.ativo:
		return
	if heroi.casa_de(heroi.pos_mapa) in casas_saida:
		_saindo = Telas.ir_para(destino_saida)
