extends Control
## Bolinha de ataque (canto de baixo a direita, so na rua). O golpe e decidido ao
## soltar o dedo (regra em combate/golpes.gd, classificar_gesto):
## toque curto = estocada; arrasto de lado = horizontal (o golpe sai para o lado do dedo);
## para baixo = vertical; para cima = vertical_subindo. Para isso le a direcao do "heroi".
## Segue so o dedo que comecou nela (index), para funcionar junto com o joystick.
## Mouse tambem funciona (PC); o mouse que a Godot cria a partir do toque e ignorado.

signal golpe_pedido(golpe: String)

const Golpes := preload("res://combate/golpes.gd")
const RAIO := 60.0  ## px (bolinha de 120 px)
const COR_FUNDO := Color(0.13, 0.1, 0.1, 0.55)
const COR_BORDA := Color("f2c14e")
const COR_CONTORNO := Color(0.118, 0.078, 0.059, 0.9)
const COR_LAMINA := Color(0.92, 0.92, 0.96)
const COR_CABO := Color("8a5a35")
const DEDO_MOUSE := -100   ## "index" usado quando quem aperta e o mouse

var ativo := true
var heroi: Node2D = null   ## quem vai golpear (a rua liga); sem heroi vale "sudeste"
var _dedo := -1            ## -1 = ninguem apertando
var _inicio := Vector2.ZERO
var _ponta := Vector2.ZERO
var _inicio_ms := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # o toque e lido em _input


## Liga ou desliga (desligar solta o dedo).
func definir_ativo(valor: bool) -> void:
	ativo = valor
	_dedo = -1
	queue_redraw()


## Centro da bolinha na tela.
func centro() -> Vector2:
	return get_global_rect().get_center()


func _input(event: InputEvent) -> void:
	if not ativo or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_tocar(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag and event.index == _dedo:
		_ponta = event.position
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_tocar(DEDO_MOUSE, event.position, event.pressed, false)
	elif event is InputEventMouseMotion and _dedo == DEDO_MOUSE \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_ponta = event.position
		queue_redraw()


func _tocar(dedo: int, pos: Vector2, apertado: bool, cancelado: bool) -> void:
	if apertado:
		if _dedo == -1 and pos.distance_to(centro()) <= RAIO:
			_dedo = dedo
			_inicio = pos
			_ponta = pos
			_inicio_ms = Time.get_ticks_msec()
			queue_redraw()
			get_viewport().set_input_as_handled()
	elif dedo == _dedo:
		_dedo = -1
		queue_redraw()
		get_viewport().set_input_as_handled()
		if not cancelado:
			var direcao: String = heroi.direcao if heroi != null else "sudeste"
			golpe_pedido.emit(Golpes.classificar_gesto(pos - _inicio,
				Time.get_ticks_msec() - _inicio_ms, direcao))


func _draw() -> void:
	var c := size / 2.0
	var apertada := _dedo != -1
	draw_circle(c, RAIO, COR_FUNDO.lightened(0.15) if apertada else COR_FUNDO)
	draw_circle(c, RAIO, COR_CONTORNO, false, 5.0)
	draw_circle(c, RAIO - 2.0, COR_BORDA, false, 2.0)
	# espada simples desenhada em codigo (sem arte ainda), inclinada
	var d := Vector2(1, -1).normalized()
	var o := d.orthogonal()
	var ponta := c + d * 30.0
	var guarda := c - d * 10.0
	draw_line(guarda, ponta, COR_CONTORNO, 9.0)
	draw_line(guarda, ponta, COR_LAMINA, 5.0)
	draw_line(guarda + o * 12.0, guarda - o * 12.0, COR_CONTORNO, 7.0)
	draw_line(guarda + o * 11.0, guarda - o * 11.0, COR_BORDA, 4.0)
	draw_line(guarda, c - d * 24.0, COR_CABO, 5.0)
	if apertada:
		draw_line(_inicio - global_position, _ponta - global_position, Color(1, 1, 1, 0.5), 3.0)
