extends Control
## Ataque da rua sem a bolinha (GDD, 23/12/2026). O jogador toca ou clica num ponto e
## pede o golpe para la; a rua vira o heroi para o lado mais perto e golpeia (regras em
## combate/mira.gd).
##   PC: clique esquerdo = estocada; segurar o esquerdo TEMPO_FORTE e soltar = forte;
##       clique direito = arco.
##   Celular: toque rapido = estocada; segurar parado TEMPO_FORTE e soltar = forte;
##       deslizar = arco, para o lado do ponto onde o dedo encostou (sai na hora).
## Convive com o joystick: sem ninguem andando, o primeiro dedo na metade esquerda e dele
## (o toque rapido ali vira estocada pelo sinal toque_rapido, ligado na rua); com o
## joystick em uso, outro dedo ataca em qualquer lugar da tela.
## Nao vira ataque: toque que comeca num botao do HUD (grupo hud_bloqueia), o mouse que a
## Godot cria a partir do toque, e toque cortado (canceled, perder o foco, desligar):
## esse solta sem golpe, e o toque seguinte funciona.

signal golpe_pedido(golpe: String, ponto_tela: Vector2)
signal carga_mudou(carregado: bool)  ## o golpe forte carregou (true) ou o toque acabou (false)

const Mira := preload("res://combate/mira.gd")
const GRUPO_HUD := "hud_bloqueia"
const DEDO_MOUSE := -100  ## "index" usado quando quem aperta e o mouse

var ativo := true
var joystick: Control = null  ## ui/joystick.gd: o primeiro dedo na metade esquerda e dele
var relogio_teste := -1       ## ms falsos para os testes (-1 = relogio do sistema)

var _dedo := -1               ## -1 = ninguem apertando
var _toque = null             ## Mira.Toque do dedo atual
var _ultima := Vector2.ZERO   ## ultima posicao do dedo atual (tela)
var _carregado := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # o toque e lido em _input
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Liga ou desliga. Desligar solta o toque atual sem golpe.
func definir_ativo(valor: bool) -> void:
	ativo = valor
	cancelar()


## Solta o toque atual sem golpe (dedo cancelado, foco perdido, desmaio).
func cancelar() -> void:
	_largar()


## true enquanto um dedo ou o botao do mouse esta apertado para atacar.
func em_uso() -> bool:
	return _dedo != -1


## ms do relogio usado para decidir o golpe.
func agora_ms() -> int:
	return relogio_teste if relogio_teste >= 0 else Time.get_ticks_msec()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_PAUSED]:
		cancelar()


func _process(_dt: float) -> void:
	if _dedo != -1:
		_decidir(_ultima)  # o forte carrega com o tempo, mesmo com o dedo parado


func _input(event: InputEvent) -> void:
	if not ativo or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_apertar(event.index, event.position, true)
		elif event.index == _dedo:
			_soltar(event.position, event.canceled)
	elif event is InputEventScreenDrag and event.index == _dedo:
		_ultima = event.position
		_decidir(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _dedo == -1 and pode_comecar(event.position, false):
				get_viewport().set_input_as_handled()
				golpe_pedido.emit(Mira.ARCO, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_apertar(DEDO_MOUSE, event.position, false)
			elif _dedo == DEDO_MOUSE:
				_soltar(event.position, false)
	elif event is InputEventMouseMotion and _dedo == DEDO_MOUSE \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_ultima = event.position


## true se um toque (toque = dedo; false = mouse) que comeca em pos pode atacar: fora dos
## botoes do HUD e, no dedo, fora do lugar do joystick (metade esquerda sem ninguem andando).
func pode_comecar(pos: Vector2, toque: bool) -> bool:
	if _sobre_hud(pos):
		return false
	if toque and joystick != null and joystick.ativo and not joystick.em_uso() \
			and pos.x < get_viewport_rect().size.x / 2.0:
		return false
	return true


func _apertar(dedo: int, pos: Vector2, toque: bool) -> void:
	if _dedo != -1 or not pode_comecar(pos, toque):
		return
	_dedo = dedo
	_ultima = pos
	_toque = Mira.Toque.new(pos, agora_ms(), toque)
	get_viewport().set_input_as_handled()


func _decidir(pos: Vector2) -> void:
	if _toque == null:
		return
	var antes: String = _toque.golpe
	var g: String = _toque.atualizar(pos, agora_ms())
	if g == antes:
		return
	if g == Mira.ARCO:
		var ponto: Vector2 = _toque.inicio
		_largar()
		golpe_pedido.emit(Mira.ARCO, ponto)  # o arco sai na hora, para o lado onde encostou
	elif g == Mira.FORTE:
		_carregado = true
		carga_mudou.emit(true)


func _soltar(pos: Vector2, cancelado: bool) -> void:
	var t = _toque
	_largar()
	get_viewport().set_input_as_handled()
	if cancelado or t == null:
		return
	golpe_pedido.emit(t.soltar(pos, agora_ms()), t.inicio)


func _largar() -> void:
	_dedo = -1
	_toque = null
	if _carregado:
		_carregado = false
		carga_mudou.emit(false)


func _sobre_hud(pos_tela: Vector2) -> bool:
	for c in get_tree().get_nodes_in_group(GRUPO_HUD):
		if c is Control and c.is_visible_in_tree() and c.get_global_rect().has_point(pos_tela):
			return true
	return false
