extends Node2D
## Base navegavel: gera o chao 24x24 no TileMapLayer, coloca castelo, arvores e
## pedras, guarda a grade de ocupacao e responde ao toque com o destaque da casa.

const LARGURA := 24
const ALTURA := 24
# ids das fontes no TileSet (tilesets/chao.tres)
const GRAMA := 0
const TERRA := 1
const AGUA := 2
const ROCHA := 3
const PISO := 4

const QTD_ARVORES := 15
const QTD_PEDRAS := 6
const TEX_ARVORE := preload("res://assets/natureza/arvore/arvore.png")
const TEX_PEDRA := preload("res://assets/natureza/pedra_grande/pedra_grande.png")

@onready var chao: TileMapLayer = $Chao
@onready var objetos: Node2D = $Objetos
@onready var castelo: Sprite2D = $Objetos/Castelo
@onready var selecao: Sprite2D = $Selecao
@onready var selecao_frente: Sprite2D = $SelecaoFrente  ## contorno por cima do objeto (50%)
@onready var balao: Label = $Balao
@onready var camera: Camera2D = $Camera

## Grade de ocupacao: Vector2i (casa) -> no que esta nela. O castelo ocupa 4 casas.
var ocupacao: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _tween_balao: Tween


func _ready() -> void:
	_rng.seed = 2026  # mesma base toda vez
	_gerar_chao()
	_colocar_castelo()
	_espalhar(TEX_ARVORE, Vector2(0, -24), "Árvore", QTD_ARVORES)
	_espalhar(TEX_PEDRA, Vector2(0, -18), "Pedra", QTD_PEDRAS)

	selecao.hide()
	selecao_frente.hide()
	balao.hide()
	camera.definir_area(_area_do_mundo())
	camera.position = castelo.position
	camera.toque_no_mundo.connect(_ao_tocar)

	if "--demo" in OS.get_cmdline_user_args():
		_demo()


# ---------------------------------------------------------------- funcoes publicas

func casa_da_posicao(pos_mundo: Vector2) -> Vector2i:
	return chao.local_to_map(chao.to_local(pos_mundo))


func centro_da_casa(casa: Vector2i) -> Vector2:
	return chao.to_global(chao.map_to_local(casa))


func dentro_do_mapa(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < LARGURA and casa.y < ALTURA


## Objeto (arvore, pedra, castelo) cujo desenho cobre esse ponto do mundo: retangulo do
## Sprite2D e pixel nao transparente, checando de frente para tras (ordem do y_sort).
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


## Casa que um toque nesse ponto seleciona: a do objeto desenhado ali, se houver;
## senao a casa do chao.
func casa_tocada(pos_mundo: Vector2) -> Vector2i:
	var chao_casa := casa_da_posicao(pos_mundo)
	var obj := objeto_na_posicao(pos_mundo)
	if obj == null:
		return chao_casa
	if ocupacao.get(chao_casa) == obj:
		return chao_casa  # ex.: castelo 2x2, tocou numa das casas dele
	return obj.get_meta("casa")


## Livre = dentro do mapa, sem objeto e sem agua.
func esta_livre(casa: Vector2i) -> bool:
	return dentro_do_mapa(casa) and not ocupacao.has(casa) \
		and chao.get_cell_source_id(casa) != AGUA


# ---------------------------------------------------------------- geracao

func _gerar_chao() -> void:
	var c := LARGURA / 2  # castelo nas casas 11..12 x 11..12
	for y in ALTURA:
		for x in LARGURA:
			var tipo := GRAMA
			# praca de piso de pedra em volta do castelo
			if x >= c - 3 and x <= c + 2 and y >= c - 3 and y <= c + 2:
				tipo = PISO
			# caminho de terra em cruz chegando ao centro
			elif x == c - 1 or x == c or y == c - 1 or y == c:
				tipo = TERRA
			# lagoa no canto de baixo/esquerda
			elif pow(x - 5.0, 2) / 9.0 + pow(y - 18.5, 2) / 6.0 <= 1.0:
				tipo = AGUA
			# algumas rochas na borda
			elif (x == 0 or y == 0 or x == LARGURA - 1 or y == ALTURA - 1) and _rng.randf() < 0.22:
				tipo = ROCHA
			chao.set_cell(Vector2i(x, y), tipo, Vector2i.ZERO)


func _colocar_castelo() -> void:
	var c := Vector2i(LARGURA / 2 - 1, ALTURA / 2 - 1)
	castelo.position = (centro_da_casa(c) + centro_da_casa(c + Vector2i.ONE)) / 2.0
	castelo.set_meta("nome", "Castelo")
	castelo.set_meta("casa", c + Vector2i.ONE)  # casa da frente
	for dx in 2:
		for dy in 2:
			ocupacao[c + Vector2i(dx, dy)] = castelo


## Espalha objetos em grama livre, mais concentrados nas bordas.
func _espalhar(tex: Texture2D, offset: Vector2, nome: String, qtd: int) -> void:
	var meio := Vector2(LARGURA - 1, ALTURA - 1) / 2.0
	var colocados := 0
	var tentativas := 0
	while colocados < qtd and tentativas < 5000:
		tentativas += 1
		var casa := Vector2i(_rng.randi_range(0, LARGURA - 1), _rng.randi_range(0, ALTURA - 1))
		if not esta_livre(casa) or chao.get_cell_source_id(casa) != GRAMA \
				or _tem_vizinho(casa):
			continue
		# distancia ao centro (0 no meio, ~1 na borda): quanto mais longe, mais chance
		var d := maxf(absf(casa.x - meio.x), absf(casa.y - meio.y)) / meio.x
		if d < 0.35 or _rng.randf() > d * d:
			continue
		var s := Sprite2D.new()
		s.name = "%s%d" % [nome.replace("Á", "A"), colocados + 1]
		s.texture = tex
		s.offset = offset
		s.position = centro_da_casa(casa)
		s.set_meta("nome", nome)
		s.set_meta("casa", casa)
		objetos.add_child(s)
		ocupacao[casa] = s
		colocados += 1


## true se alguma das 8 casas em volta ja tem objeto (deixa 1 casa livre entre eles).
func _tem_vizinho(casa: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if ocupacao.has(casa + Vector2i(dx, dy)):
				return true
	return false


## Retangulo do mundo coberto pelo mapa, com margem de 2 casas (para os limites da camera).
func _area_do_mundo() -> Rect2:
	var r := chao.get_used_rect().grow(2)
	var meio_tile := Vector2(chao.tile_set.tile_size) / 2.0
	var topo := chao.map_to_local(r.position)
	var direita := chao.map_to_local(Vector2i(r.end.x - 1, r.position.y))
	var esquerda := chao.map_to_local(Vector2i(r.position.x, r.end.y - 1))
	var baixo := chao.map_to_local(r.end - Vector2i.ONE)
	var a := Rect2(chao.to_global(Vector2(esquerda.x - meio_tile.x, topo.y - meio_tile.y)), Vector2.ZERO)
	return a.expand(chao.to_global(Vector2(direita.x + meio_tile.x, baixo.y + meio_tile.y)))


# ---------------------------------------------------------------- toque

func _ao_tocar(pos_mundo: Vector2) -> void:
	var casa := casa_tocada(pos_mundo)
	if not dentro_do_mapa(casa):
		selecao.hide()
		selecao_frente.hide()
		return
	selecao.position = centro_da_casa(casa)
	selecao.show()
	var obj: Node = ocupacao.get(casa)
	selecao_frente.position = selecao.position
	selecao_frente.visible = obj != null
	if obj and obj.get_meta("nome", "") in ["Árvore", "Pedra"]:
		_mostrar_balao(obj.get_meta("nome"), obj.position + Vector2(0, -44))


## Balaozinho temporario (so teste; a coleta vem na etapa 2).
func _mostrar_balao(texto: String, pos_mundo: Vector2) -> void:
	balao.text = texto
	balao.reset_size()
	balao.position = (pos_mundo - Vector2(balao.size.x * balao.scale.x / 2.0, balao.size.y * balao.scale.y)).round()
	balao.modulate.a = 1.0
	balao.show()
	if _tween_balao:
		_tween_balao.kill()
	_tween_balao = create_tween()
	_tween_balao.tween_interval(1.4)
	_tween_balao.tween_property(balao, "modulate:a", 0.0, 0.3)
	_tween_balao.tween_callback(balao.hide)


# ---------------------------------------------------------------- demo (gravacao)
# Rode com: godot --path . -- --demo   (simula mouse: rodinha, arrasto e cliques)

var _ponteiro: Line2D


func _demo() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 50
	add_child(camada)
	_ponteiro = Line2D.new()
	_ponteiro.width = 2.0
	_ponteiro.default_color = Color(1, 1, 1, 0.9)
	for i in 17:
		_ponteiro.add_point(Vector2.from_angle(TAU * i / 16.0) * 9.0)
	camada.add_child(_ponteiro)

	var tela := get_viewport_rect().size
	var centro := tela / 2.0
	_ponteiro.position = centro
	await _esperar(0.3)
	for i in 6:  # zoom com a rodinha
		_rodinha(true, centro + Vector2(80, 30))
		await _esperar(0.06)
	await _esperar(0.2)
	await _arrastar(centro, centro + Vector2(-300, -160), 0.8)
	await _esperar(0.2)
	await _clicar_em(_mais_perto_da_tela("Árvore"))
	await _esperar(1.0)
	for i in 8:
		_rodinha(false, centro)
		await _esperar(0.05)
	await _arrastar(centro + Vector2(-100, 0), centro + Vector2(250, 60), 0.7)
	await _esperar(0.2)
	await _clicar_em(_mais_perto_da_tela("Pedra"))


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _rodinha(aproximar: bool, pos: Vector2) -> void:
	_ponteiro.position = pos
	for apertado in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if aproximar else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = apertado
		e.position = pos
		e.global_position = pos
		Input.parse_input_event(e)


func _botao(pos: Vector2, apertado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = apertado
	e.position = pos
	e.global_position = pos
	Input.parse_input_event(e)


func _arrastar(de: Vector2, ate: Vector2, dur: float) -> void:
	_ponteiro.position = de
	_botao(de, true)
	var passos := int(dur * 30.0)
	var antes := de
	for i in passos:
		var p := de.lerp(ate, float(i + 1) / passos)
		var e := InputEventMouseMotion.new()
		e.position = p
		e.global_position = p
		e.relative = p - antes
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(e)
		_ponteiro.position = p
		antes = p
		await get_tree().process_frame
	_botao(ate, false)


func _clicar_em(pos_tela: Vector2) -> void:
	_ponteiro.position = pos_tela
	await _esperar(0.25)
	_botao(pos_tela, true)
	_ponteiro.scale = Vector2(0.6, 0.6)
	await _esperar(0.08)
	_botao(pos_tela, false)
	_ponteiro.scale = Vector2.ONE


## Posicao na tela do objeto com esse nome mais perto do centro da tela.
func _mais_perto_da_tela(nome: String) -> Vector2:
	var tela := get_viewport_rect().size
	var melhor := tela / 2.0
	var melhor_d := INF
	for casa in ocupacao:
		var obj: Node2D = ocupacao[casa]
		if obj.get_meta("nome", "") != nome:
			continue
		var p := get_viewport().get_canvas_transform() * centro_da_casa(casa)
		var d := p.distance_to(tela / 2.0)
		if d < melhor_d:
			melhor_d = d
			melhor = p
	return melhor
