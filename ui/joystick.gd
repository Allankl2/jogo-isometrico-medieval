extends Control
## Joystick flutuante do modo "chao": aparece onde o dedo encosta na metade esquerda
## da tela (fora dos paineis do HUD) e some ao soltar. "vetor" vai de 0 a 1 na direcao
## do arrasto, ja sem a zona morta. Toque rapido sem arrastar vira toque no mundo
## (sinal toque_rapido). Os toques que ele pega nao chegam na camera.
## Perder o foco (outra janela, puxar a notificacao, app pausado) solta o dedo, como na
## entrada de ataque: o sistema pode nunca mandar o "soltou", e o heroi andaria sozinho.

signal toque_rapido(pos_tela: Vector2)

const RAIO_BASE := 56.0          ## px: circulo de fora
const RAIO_BOLINHA := 22.0       ## px: bolinha que segue o dedo
const ZONA_MORTA := 0.15         ## fracao do raio que ainda conta como parado
const TEMPO_TOQUE_RAPIDO := 0.25 ## s: soltar antes disso sem arrastar = toque no mundo
const GRUPO_HUD := "hud_bloqueia"
const COR_BASE := Color(0.0, 0.0, 0.0, 0.25)
const COR_BORDA := Color(1.0, 1.0, 1.0, 0.35)
const COR_BOLINHA := Color(1.0, 1.0, 1.0, 0.6)
const COR_CONTORNO := Color(0.118, 0.078, 0.059, 0.8)  ## contorno escuro da bolinha

var ativo := true            ## false no modo "torre"
var vetor := Vector2.ZERO    ## direcao na tela, tamanho 0 a 1

var _dedo := -1              ## index do dedo que controla o joystick (-1 = nenhum)
var _centro := Vector2.ZERO
var _ponta := Vector2.ZERO
var _inicio_ms := 0
var _saiu_da_zona := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Liga ou desliga. Desligar solta o dedo atual e zera o vetor.
func definir_ativo(valor: bool) -> void:
	ativo = valor
	if not ativo:
		_soltar()


## true enquanto um dedo controla o joystick.
func em_uso() -> bool:
	return _dedo != -1


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_PAUSED]:
		_soltar()


func _input(event: InputEvent) -> void:
	if not ativo:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _dedo == -1 and event.position.x < get_viewport_rect().size.x / 2.0 \
					and not _sobre_hud(event.position):
				_dedo = event.index
				_centro = event.position
				_ponta = _centro
				_inicio_ms = Time.get_ticks_msec()
				_saiu_da_zona = false
				vetor = Vector2.ZERO
				queue_redraw()
				get_viewport().set_input_as_handled()
		elif event.index == _dedo:
			var rapido: bool = not event.canceled and not _saiu_da_zona \
				and Time.get_ticks_msec() - _inicio_ms < TEMPO_TOQUE_RAPIDO * 1000.0
			_soltar()
			get_viewport().set_input_as_handled()
			if rapido:
				toque_rapido.emit(event.position)
	elif event is InputEventScreenDrag and event.index == _dedo:
		_mover(event.position)
		get_viewport().set_input_as_handled()


func _mover(pos: Vector2) -> void:
	var d := (pos - _centro).limit_length(RAIO_BASE)
	_ponta = _centro + d
	var f := d.length() / RAIO_BASE
	if f > ZONA_MORTA:
		_saiu_da_zona = true
		vetor = d.normalized() * (f - ZONA_MORTA) / (1.0 - ZONA_MORTA)
	else:
		vetor = Vector2.ZERO
	queue_redraw()


func _soltar() -> void:
	_dedo = -1
	vetor = Vector2.ZERO
	queue_redraw()


func _sobre_hud(pos_tela: Vector2) -> bool:
	for c in get_tree().get_nodes_in_group(GRUPO_HUD):
		if c is Control and c.is_visible_in_tree() and c.get_global_rect().has_point(pos_tela):
			return true
	return false


func _draw() -> void:
	if _dedo == -1:
		return
	draw_circle(_centro, RAIO_BASE, COR_BASE)
	draw_circle(_centro, RAIO_BASE, COR_BORDA, false, 2.0)
	draw_circle(_ponta, RAIO_BOLINHA, COR_BOLINHA)
	draw_circle(_ponta, RAIO_BOLINHA, COR_CONTORNO, false, 2.0)
