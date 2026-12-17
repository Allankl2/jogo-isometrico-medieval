extends Camera2D
## Camera da base: arrastar (dedo ou mouse), zoom (pinca, rodinha, teclado) e toque.
## Emite toque_no_mundo so quando o dedo/mouse andou menos de LIMIAR_TOQUE px
## entre apertar e soltar; senao foi arrasto.

signal toque_no_mundo(pos_mundo: Vector2)

const ZOOM_MIN := 1.5
const ZOOM_MAX := 4.0
const ZOOM_INICIAL := 2.5
const LIMIAR_TOQUE := 10.0      ## px de tela
const PASSO_RODA := 1.1         ## zoom por clique da rodinha
const VEL_TECLADO := 320.0      ## px de tela por segundo (WASD / setas)
const GRUPO_HUD := "hud_bloqueia"  ## controles do HUD que bloqueiam o toque no mapa

var _area := Rect2()            ## area do mundo que pode aparecer (ja com margem)

# toque (dedos): index -> posicao atual na tela
var _dedos := {}
var _dedo_inicio := Vector2.ZERO
var _dedo_andou := 0.0
var _dedo_vale_toque := false
var _pinca_dist := 0.0
var _ultimo_magnify := -10.0    ## segundos; se o SO manda pinca, ignora a pinca manual

# mouse
var _mouse_apertado := false
var _mouse_inicio := Vector2.ZERO
var _mouse_andou := 0.0


func _ready() -> void:
	zoom = Vector2.ONE * ZOOM_INICIAL
	get_viewport().size_changed.connect(_aplicar_limites)


## Chamado pelo mapa com o retangulo do mundo (em coordenadas globais).
func definir_area(area_mundo: Rect2) -> void:
	_area = area_mundo
	_aplicar_limites()


## Converte uma posicao de tela (coordenadas do viewport) para o mundo,
## com qualquer zoom e posicao da camera.
func tela_para_mundo(pos_tela: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * pos_tela


func _tamanho_tela() -> Vector2:
	return get_viewport_rect().size


## Escala entre pixels reais da tela e coordenadas do viewport (stretch canvas_items).
func _escala_tela() -> float:
	var s := get_viewport().get_final_transform().get_scale().x
	return s if s > 0.0 else 1.0


func _aplicar_limites() -> void:
	if _area.size == Vector2.ZERO:
		return
	# se a tela no zoom minimo for maior que o mapa, aumenta a area por igual dos dois lados
	var r := _area
	var visivel := _tamanho_tela() / ZOOM_MIN
	if r.size.x < visivel.x:
		r = r.grow_individual((visivel.x - r.size.x) / 2.0, 0, (visivel.x - r.size.x) / 2.0, 0)
	if r.size.y < visivel.y:
		r = r.grow_individual(0, (visivel.y - r.size.y) / 2.0, 0, (visivel.y - r.size.y) / 2.0)
	limit_left = floori(r.position.x)
	limit_top = floori(r.position.y)
	limit_right = ceili(r.end.x)
	limit_bottom = ceili(r.end.y)
	_prender()


## Mantem o centro da camera dentro dos limites (a Camera2D limita a imagem,
## mas sem isto a posicao "fugiria" e o arrasto pareceria travado).
func _prender() -> void:
	var meia := _tamanho_tela() / 2.0 / zoom.x
	var p := position
	var minx := limit_left + meia.x
	var maxx := limit_right - meia.x
	var miny := limit_top + meia.y
	var maxy := limit_bottom - meia.y
	p.x = clampf(p.x, minx, maxx) if minx <= maxx else (limit_left + limit_right) / 2.0
	p.y = clampf(p.y, miny, maxy) if miny <= maxy else (limit_top + limit_bottom) / 2.0
	position = p


## Zoom mantendo parado o ponto do mundo que esta embaixo de pos_tela.
func _zoom_em(fator: float, pos_tela: Vector2) -> void:
	var antes := position + (pos_tela - _tamanho_tela() / 2.0) / zoom.x
	var z := clampf(zoom.x * fator, ZOOM_MIN, ZOOM_MAX)
	zoom = Vector2(z, z)
	position = antes - (pos_tela - _tamanho_tela() / 2.0) / z
	_prender()


func _sobre_hud(pos_tela: Vector2) -> bool:
	for c in get_tree().get_nodes_in_group(GRUPO_HUD):
		if c is Control and c.is_visible_in_tree() and c.get_global_rect().has_point(pos_tela):
			return true
	return false


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	if dir != Vector2.ZERO:
		position += dir.normalized() * VEL_TECLADO * delta / zoom.x
		_prender()


# _unhandled_input: o que o HUD (botoes, barra) consumir nao chega aqui.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_toque(event)
	elif event is InputEventScreenDrag:
		_arrasto_dedo(event)
	elif event is InputEventMagnifyGesture:
		_ultimo_magnify = Time.get_ticks_msec() / 1000.0
		_zoom_em(event.factor, event.position)
	elif event is InputEventMouseButton:
		# mouse "emulado" a partir do toque vem com device -1: o toque ja foi tratado acima
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_botao_mouse(event)
	elif event is InputEventMouseMotion:
		if event.device != InputEvent.DEVICE_ID_EMULATION and _mouse_apertado:
			_mouse_andou = maxf(_mouse_andou, event.position.distance_to(_mouse_inicio))
			position -= event.relative / zoom.x
			_prender()
	elif event is InputEventKey and event.pressed:
		var centro := _tamanho_tela() / 2.0
		match event.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_E:
				_zoom_em(PASSO_RODA, centro)
			KEY_MINUS, KEY_KP_SUBTRACT, KEY_Q:
				_zoom_em(1.0 / PASSO_RODA, centro)


func _botao_mouse(e: InputEventMouseButton) -> void:
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if e.pressed: _zoom_em(PASSO_RODA, e.position)
		MOUSE_BUTTON_WHEEL_DOWN:
			if e.pressed: _zoom_em(1.0 / PASSO_RODA, e.position)
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				if _sobre_hud(e.position):
					return
				_mouse_apertado = true
				_mouse_inicio = e.position
				_mouse_andou = 0.0
			elif _mouse_apertado:
				_mouse_apertado = false
				_mouse_andou = maxf(_mouse_andou, e.position.distance_to(_mouse_inicio))
				if _mouse_andou < LIMIAR_TOQUE:
					toque_no_mundo.emit(tela_para_mundo(e.position))


func _toque(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if _sobre_hud(e.position):
			return  # dedo que comecou no HUD nunca mexe no mapa
		_dedos[e.index] = e.position
		if _dedos.size() == 1:
			_dedo_inicio = e.position
			_dedo_andou = 0.0
			_dedo_vale_toque = true
		else:
			_dedo_vale_toque = false  # dois dedos = pinca, nunca toque
			_pinca_dist = _distancia_pinca()
	elif _dedos.has(e.index):
		_dedos.erase(e.index)
		_dedo_andou = maxf(_dedo_andou, e.position.distance_to(_dedo_inicio))
		if _dedos.is_empty() and _dedo_vale_toque and not e.canceled and _dedo_andou < LIMIAR_TOQUE:
			toque_no_mundo.emit(tela_para_mundo(e.position))
		_pinca_dist = _distancia_pinca()


func _arrasto_dedo(e: InputEventScreenDrag) -> void:
	if not _dedos.has(e.index):
		return
	var antes: Vector2 = _dedos[e.index]
	_dedos[e.index] = e.position
	if _dedos.size() == 1:
		_dedo_andou = maxf(_dedo_andou, e.position.distance_to(_dedo_inicio))
		# screen_relative vem em pixels reais da tela: passa para o viewport e divide pelo zoom
		position -= e.screen_relative / _escala_tela() / zoom.x
		_prender()
	else:
		# pinca manual (reserva para quando o SO nao manda InputEventMagnifyGesture)
		var nova := _distancia_pinca()
		var meio := _meio_pinca()
		var usa_manual := Time.get_ticks_msec() / 1000.0 - _ultimo_magnify > 0.3
		if usa_manual and _pinca_dist > 0.0 and nova > 0.0:
			_zoom_em(nova / _pinca_dist, meio)
		# os dois dedos andando juntos tambem arrastam o mapa
		position -= (e.position - antes) / 2.0 / zoom.x
		_prender()
		_pinca_dist = nova


func _distancia_pinca() -> float:
	if _dedos.size() < 2:
		return 0.0
	var p: Array = _dedos.values()
	return (p[0] as Vector2).distance_to(p[1])


func _meio_pinca() -> Vector2:
	var p: Array = _dedos.values()
	return ((p[0] as Vector2) + (p[1] as Vector2)) / 2.0
