extends Node2D
## Base navegavel: gera o terreno 64x64 no TileMapLayer com a base 24x24 no meio,
## coloca castelo, torre de comando, arvores e pedras, guarda a grade de ocupacao e
## responde ao toque com o destaque da casa.

const TAMANHO_MUNDO := 64   ## casas de lado do terreno todo
const INICIO_BASE := 20     ## primeira casa (x e y) da base
const TAMANHO_BASE := 24    ## casas de lado da base
const CENTRO_BASE := INICIO_BASE + TAMANHO_BASE / 2  ## 32: o castelo ocupa 31..32
# ids das fontes no TileSet (base/chao.tres)
const GRAMA := 0
const TERRA := 1
const AGUA := 2
const ROCHA := 3
const PISO := 4

const QTD_ARVORES := 15          ## dentro da base
const QTD_PEDRAS := 6
const QTD_ARVORES_FORA := 140    ## fora da base
const QTD_PEDRAS_FORA := 45
const CENA_CONSTRUCAO := preload("res://construcoes/construcao.tscn")
const CENA_HEROI := preload("res://heroi/heroi.tscn")
## Casa da torre de comando: 1 casa afastada da face de baixo a direita do castelo
## (colada, ela se misturava com o desenho do castelo), ainda no piso de pedra.
const CASA_TORRE_COMANDO := Vector2i(CENTRO_BASE + 2, CENTRO_BASE)
## Distancia (em casas, do pe do heroi ao centro da torre) em que aparece "Subir na
## torre". Valor provisorio (o GDD nao define).
const DISTANCIA_SUBIR_TORRE := 1.5
const TEX_ARVORE := preload("res://assets/natureza/arvore/arvore.png")
const TEX_PEDRA := preload("res://assets/natureza/pedra_grande/pedra_grande.png")

@onready var chao: TileMapLayer = $Chao
@onready var objetos: Node2D = $Objetos
var castelo: Node2D  ## no do castelo, montado a partir de Jogo.construcoes
@onready var selecao: Sprite2D = $Selecao
@onready var selecao_frente: Sprite2D = $SelecaoFrente  ## contorno por cima do objeto (50%)
@onready var balao: Label = $Balao
@onready var camera: Camera2D = $Camera  ## camera livre do modo "torre"
@onready var hud: CanvasLayer = $HUD
@onready var joystick: Control = $HUD/Joystick
var heroi: Node2D  ## criado a partir de Jogo.heroi; tem a camera do modo "chao"

## Grade de ocupacao: Vector2i (casa) -> no que esta nela. O castelo ocupa 4 casas.
var ocupacao: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _perto_torre := false
var _tween_balao: Tween


func _ready() -> void:
	_rng.seed = 2026  # mesma base toda vez
	_gerar_chao()
	# ordem fixa para as arvores nascerem sempre nos mesmos lugares (semente fixa):
	# construcoes fixas (castelo, torre de comando) -> arvores e pedras -> as demais
	_montar_construcoes(true)
	_espalhar(TEX_ARVORE, Vector2(0, -24), "Árvore", QTD_ARVORES, true)
	_espalhar(TEX_PEDRA, Vector2(0, -18), "Pedra", QTD_PEDRAS, true)
	_espalhar(TEX_ARVORE, Vector2(0, -24), "Árvore", QTD_ARVORES_FORA, false)
	_espalhar(TEX_PEDRA, Vector2(0, -18), "Pedra", QTD_PEDRAS_FORA, false)
	_montar_construcoes(false)

	selecao.hide()
	selecao_frente.hide()
	balao.hide()
	camera.definir_area(_area_do_mundo())
	camera.position = castelo.position
	camera.toque_no_mundo.connect(_ao_tocar)

	heroi = CENA_HEROI.instantiate()
	objetos.add_child(heroi)
	heroi.configurar(self, joystick)
	heroi.definir_area(_area_do_mundo())
	joystick.toque_rapido.connect(func(pos_tela: Vector2): _ao_tocar(camera.tela_para_mundo(pos_tela)))
	Jogo.modo_camera_mudou.connect(_aplicar_modo)
	_aplicar_modo(Jogo.modo_camera)
	_perto_torre = perto_da_torre()
	hud.mostrar_subir(_perto_torre)

	if "--demo" in OS.get_cmdline_user_args():
		_demo()


func _process(_delta: float) -> void:
	var perto := perto_da_torre()
	if perto != _perto_torre:
		_perto_torre = perto
		hud.mostrar_subir(perto)


# ---------------------------------------------------------------- funcoes publicas

## true se o heroi esta a ate DISTANCIA_SUBIR_TORRE casas da torre de comando.
func perto_da_torre() -> bool:
	return heroi.pos_mapa.distance_to(Vector2(CASA_TORRE_COMANDO)) <= DISTANCIA_SUBIR_TORRE


func casa_da_posicao(pos_mundo: Vector2) -> Vector2i:
	return chao.local_to_map(chao.to_local(pos_mundo))


func centro_da_casa(casa: Vector2i) -> Vector2:
	return chao.to_global(chao.map_to_local(casa))


## true se a casa esta no terreno todo (64x64).
func dentro_do_mapa(casa: Vector2i) -> bool:
	return casa.x >= 0 and casa.y >= 0 and casa.x < TAMANHO_MUNDO and casa.y < TAMANHO_MUNDO


## true se a casa esta na base do jogador (24x24 no meio do terreno), onde se constroi.
func dentro_da_base(casa: Vector2i) -> bool:
	return casa.x >= INICIO_BASE and casa.y >= INICIO_BASE \
		and casa.x < INICIO_BASE + TAMANHO_BASE and casa.y < INICIO_BASE + TAMANHO_BASE


## true se a casa e da divisa: o anel de terra logo fora da base.
func na_divisa(casa: Vector2i) -> bool:
	var a := INICIO_BASE - 1
	var b := INICIO_BASE + TAMANHO_BASE
	return casa.x >= a and casa.x <= b and casa.y >= a and casa.y <= b \
		and (casa.x == a or casa.x == b or casa.y == a or casa.y == b)


## true se a casa e dos caminhos de terra em cruz que passam pelo meio da base.
func no_caminho(casa: Vector2i) -> bool:
	return casa.x == CENTRO_BASE - 1 or casa.x == CENTRO_BASE \
		or casa.y == CENTRO_BASE - 1 or casa.y == CENTRO_BASE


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


## true se o heroi pode pisar: dentro do mapa, sem objeto, sem agua e sem rocha.
func pode_andar(casa: Vector2i) -> bool:
	return esta_livre(casa) and chao.get_cell_source_id(casa) != ROCHA


## Livre = dentro do mapa, sem objeto e sem agua.
func esta_livre(casa: Vector2i) -> bool:
	return dentro_do_mapa(casa) and not ocupacao.has(casa) \
		and chao.get_cell_source_id(casa) != AGUA


# ---------------------------------------------------------------- geracao

func _gerar_chao() -> void:
	var c := CENTRO_BASE
	for y in TAMANHO_MUNDO:
		for x in TAMANHO_MUNDO:
			var casa := Vector2i(x, y)
			var bx := x - INICIO_BASE  # coordenadas dentro da base
			var by := y - INICIO_BASE
			var tipo := GRAMA
			# praca de piso de pedra em volta do castelo
			if x >= c - 3 and x <= c + 2 and y >= c - 3 and y <= c + 2:
				tipo = PISO
			# caminhos em cruz e o anel da divisa
			elif no_caminho(casa) or na_divisa(casa):
				tipo = TERRA
			# lagoa no canto de baixo/esquerda da base
			elif dentro_da_base(casa) and pow(bx - 5.0, 2) / 9.0 + pow(by - 18.5, 2) / 6.0 <= 1.0:
				tipo = AGUA
			# algumas rochas na borda do terreno
			elif (x == 0 or y == 0 or x == TAMANHO_MUNDO - 1 or y == TAMANHO_MUNDO - 1) and _rng.randf() < 0.22:
				tipo = ROCHA
			chao.set_cell(casa, tipo, Vector2i.ZERO)


## Cria os nos das construcoes de Jogo.construcoes. fixas = true: so as que nao se
## constroem (castelo, torre de comando); false: as demais.
func _montar_construcoes(fixas: bool) -> void:
	for c in Jogo.construcoes:
		var f: DadosConstrucao = Jogo.ficha(c.tipo)
		if f == null or f.construivel == fixas:
			continue
		var canto := Vector2i(c.casa[0], c.casa[1])
		var casas := []
		for dx in f.tamanho.x:
			for dy in f.tamanho.y:
				casas.append(canto + Vector2i(dx, dy))
		if casas.any(func(k): return ocupacao.has(k) or not dentro_do_mapa(k)):
			push_warning("Construcao %s em %s sobre casa ocupada ou fora do mapa" % [c.tipo, canto])
		var n: Node2D = CENA_CONSTRUCAO.instantiate()
		n.configurar(c, f, self)
		objetos.add_child(n)
		for k in casas:
			ocupacao[k] = n
		if c.tipo == "castelo":
			castelo = n


## Espalha objetos em grama livre. Na base: mais concentrados nas bordas dela.
## Fora da base: espalhados por igual no terreno.
func _espalhar(tex: Texture2D, offset: Vector2, nome: String, qtd: int, na_base: bool) -> void:
	var meio := Vector2(TAMANHO_BASE - 1, TAMANHO_BASE - 1) / 2.0
	var colocados := 0
	var tentativas := 0
	while colocados < qtd and tentativas < 20000:
		tentativas += 1
		var casa: Vector2i
		if na_base:
			casa = Vector2i(INICIO_BASE + _rng.randi_range(0, TAMANHO_BASE - 1),
				INICIO_BASE + _rng.randi_range(0, TAMANHO_BASE - 1))
		else:
			casa = Vector2i(_rng.randi_range(0, TAMANHO_MUNDO - 1), _rng.randi_range(0, TAMANHO_MUNDO - 1))
			if dentro_da_base(casa):
				continue
		if not esta_livre(casa) or chao.get_cell_source_id(casa) != GRAMA \
				or _tem_vizinho(casa):
			continue
		if na_base:
			# distancia ao centro da base (0 no meio, ~1 na borda): mais longe, mais chance
			var d := maxf(absf(casa.x - INICIO_BASE - meio.x), absf(casa.y - INICIO_BASE - meio.y)) / meio.x
			if d < 0.35 or _rng.randf() > d * d:
				continue
		var s := Sprite2D.new()
		s.name = "%s%s%d" % [nome.replace("Á", "A"), "" if na_base else "Fora", colocados + 1]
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


## Modo "chao": camera do heroi, joystick e WASD andam com ele; camera da torre presa
## (so toques). Modo "torre": heroi escondido e parado, joystick desligado, camera
## livre comecando no centro da base com o zoom inicial.
func _aplicar_modo(modo: String) -> void:
	var no_chao := modo == "chao"
	camera.definir_livre(not no_chao)
	heroi.definir_ativo(no_chao)
	heroi.visible = no_chao
	joystick.definir_ativo(no_chao)
	if no_chao:
		heroi.camera.make_current()
		heroi.camera.reset_smoothing()
	else:
		camera.recomecar(castelo.position)
		camera.make_current()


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
