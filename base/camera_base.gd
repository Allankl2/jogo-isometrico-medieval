extends Camera2D
## Camera da base: arrastar (dedo ou mouse), zoom (pinca, rodinha, teclado) e toque.
## Emite toque_no_mundo so quando o dedo/mouse andou menos de LIMIAR_TOQUE px
## entre apertar e soltar; senao foi arrasto.
## E a camera do modo "torre". No modo "chao" (camera do heroi) fica presa:
## livre = false ignora arrasto, zoom e teclado, mas os toques continuam valendo.
## Touchpad do PC: pinca (no Windows chega como rodinha com Ctrl) da zoom suave e encaixa
## no zoom inteiro no fim; arrastar com dois dedos (rodinha em passos pequenos, ou
## InputEventPanGesture) arrasta o mapa. A rodinha de um mouse comum continua igual.

signal toque_no_mundo(pos_mundo: Vector2)

const ZOOM_MIN := 1.0
const ZOOM_MAX := 2.0
const ZOOM_INICIAL := 1.0      ## ao subir na torre a camera volta para este zoom
const TEMPO_ENCAIXE := 0.15     ## s: tween ate o zoom inteiro ao fim do gesto
const PAUSA_GESTO := 0.15       ## s sem rodinha/pinca do sistema = gesto acabou
const LIMIAR_TOQUE := 10.0      ## px de tela
const VEL_TECLADO := 320.0      ## px de tela por segundo (WASD / setas)
const GRUPO_HUD := "hud_bloqueia"  ## controles do HUD que bloqueiam o toque no mapa
const PINCA_TOUCHPAD := 0.1     ## zoom por passo inteiro da pinca do touchpad (x1,1)
const ARRASTO_TOUCHPAD := 60.0  ## px de tela por passo inteiro de dois dedos no touchpad

var _area := Rect2()            ## area do mundo que pode aparecer (ja com margem)
var livre := true               ## false no modo "chao": so toques, sem mexer a camera

var gestos_tomados := false  ## ver tomar_gestos()
# toque (dedos): index -> posicao atual na tela
var _dedos := {}
var _dedo_inicio := Vector2.ZERO
var _dedo_andou := 0.0
var _dedo_vale_toque := false
var _pinca_dist := 0.0
## Quem controla o zoom nesta sequencia de 2 dedos: "" (ninguem ainda), "manual" ou
## "sistema" (InputEventMagnifyGesture). Nunca os dois na mesma sequencia.
var _modo_pinca := ""

# zoom inteiro ao fim do gesto
var _fim_gesto: Timer
var _foco_zoom := Vector2.ZERO  ## ponto da tela que fica parado no encaixe
var _tween_zoom: Tween
var _zoom_alvo := 1.0            ## zoom inteiro para onde o tween esta indo

# mouse
var _mouse_apertado := false
var _mouse_inicio := Vector2.ZERO
var _mouse_andou := 0.0


func _ready() -> void:
	zoom = Vector2.ONE * ZOOM_INICIAL
	_fim_gesto = Timer.new()
	_fim_gesto.one_shot = true
	_fim_gesto.wait_time = PAUSA_GESTO
	_fim_gesto.timeout.connect(_encaixar_zoom)
	add_child(_fim_gesto)
	get_viewport().size_changed.connect(_aplicar_limites)


## Chamado pelo mapa com o retangulo do mundo (em coordenadas globais).
func definir_area(area_mundo: Rect2) -> void:
	_area = area_mundo
	_aplicar_limites()


## Solta ou prende a camera (ver "livre"). Ao prender, cancela gestos pela metade.
func definir_livre(valor: bool) -> void:
	livre = valor
	if not livre:
		_mouse_apertado = false
		_dedos.clear()
		_modo_pinca = ""
		_pinca_dist = 0.0


## Esquece os dedos e o mouse apertados agora (quem pegou o gesto foi outro: ex. mover
## uma construcao). O resto do gesto nao arrasta o mapa e o soltar nao vira toque.
func soltar_gestos() -> void:
	_mouse_apertado = false
	_dedos.clear()
	_dedo_vale_toque = false
	_modo_pinca = ""
	_pinca_dist = 0.0


## Outro dono do gesto (mover uma construcao): enquanto "sim", a camera esquece os dedos e
## ignora dedo novo, arrasto, pinca e mouse (um segundo dedo nao arrasta o mapa por baixo
## da construcao levantada). Ao devolver, os dedos que continuam na tela seguem ignorados
## ate soltar.
func tomar_gestos(sim: bool) -> void:
	gestos_tomados = sim
	soltar_gestos()


## Volta para o ponto pedido com o zoom inicial (ao subir na torre).
func recomecar(pos_mundo: Vector2) -> void:
	if _tween_zoom:
		_tween_zoom.kill()
	zoom = Vector2.ONE * ZOOM_INICIAL
	position = pos_mundo
	_prender()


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


## Zoom de gesto (rodinha, pinca): multiplica, mantendo parado o ponto embaixo de
## pos_tela. Pode passar por valores quebrados; ao fim do gesto vai para o inteiro.
func _zoom_em(fator: float, pos_tela: Vector2) -> void:
	if _tween_zoom:
		_tween_zoom.kill()
	_definir_zoom(zoom.x * fator, pos_tela)
	_foco_zoom = pos_tela


func _definir_zoom(z: float, pos_tela: Vector2) -> void:
	var antes := position + (pos_tela - _tamanho_tela() / 2.0) / zoom.x
	z = clampf(z, ZOOM_MIN, ZOOM_MAX)
	zoom = Vector2(z, z)
	position = antes - (pos_tela - _tamanho_tela() / 2.0) / z
	_prender()


## Fim do gesto: vai suavemente para o inteiro mais proximo (1 ou 2).
func _encaixar_zoom() -> void:
	if _dedos.size() >= 2:
		return  # ainda pinçando; encaixa quando soltar
	_ir_para_zoom(roundf(zoom.x), _foco_zoom)


func _ir_para_zoom(alvo: float, pos_tela: Vector2) -> void:
	alvo = clampf(alvo, ZOOM_MIN, ZOOM_MAX)
	_zoom_alvo = alvo
	if _tween_zoom:
		_tween_zoom.kill()
	if is_equal_approx(zoom.x, alvo):
		_definir_zoom(alvo, pos_tela)
		return
	_tween_zoom = create_tween()
	_tween_zoom.tween_method(_definir_zoom.bind(pos_tela), zoom.x, alvo, TEMPO_ENCAIXE)


func _sobre_hud(pos_tela: Vector2) -> bool:
	for c in get_tree().get_nodes_in_group(GRUPO_HUD):
		if c is Control and c.is_visible_in_tree() and c.get_global_rect().has_point(pos_tela):
			return true
	return false


func _process(delta: float) -> void:
	if not livre:
		return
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
	if gestos_tomados and not event is InputEventKey:
		return
	if event is InputEventScreenTouch:
		_toque(event)
	elif event is InputEventScreenDrag:
		_arrasto_dedo(event)
	elif event is InputEventMagnifyGesture:
		if not livre or _modo_pinca == "manual":
			return  # esta sequencia ja esta usando a pinca manual
		if _dedos.size() >= 2:
			_modo_pinca = "sistema"
		_zoom_em(event.factor, event.position)
		_fim_gesto.start()
	elif event is InputEventPanGesture:
		if livre:  # dois dedos no touchpad (macOS e Linux mandam assim)
			_arrastar_tela(event.delta * ARRASTO_TOUCHPAD)
	elif event is InputEventMouseButton:
		# mouse "emulado" a partir do toque vem com device -1: o toque ja foi tratado acima
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_botao_mouse(event)
	elif event is InputEventMouseMotion:
		if event.device != InputEvent.DEVICE_ID_EMULATION and _mouse_apertado:
			_mouse_andou = maxf(_mouse_andou, event.position.distance_to(_mouse_inicio))
			if livre:
				position -= event.relative / zoom.x
				_prender()
	elif event is InputEventKey and event.pressed and livre:
		var centro := _tamanho_tela() / 2.0
		match event.keycode:
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_E:
				_ir_para_zoom(roundf(zoom.x) + 1.0, centro)
			KEY_MINUS, KEY_KP_SUBTRACT, KEY_Q:
				_ir_para_zoom(roundf(zoom.x) - 1.0, centro)


func _botao_mouse(e: InputEventMouseButton) -> void:
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN when e.pressed and livre and _do_touchpad(e):
			var passo := e.factor if e.factor > 0.0 else 1.0
			var para_cima := e.button_index == MOUSE_BUTTON_WHEEL_UP
			if e.ctrl_pressed:  # pinca do touchpad: zoom suave, encaixa no fim do gesto
				_zoom_em(1.0 + PINCA_TOUCHPAD * passo if para_cima else 1.0 / (1.0 + PINCA_TOUCHPAD * passo), e.position)
				_fim_gesto.start()
			else:  # dois dedos subindo/descendo: arrasta o mapa
				_arrastar_tela(Vector2(0.0, -passo if para_cima else passo) * ARRASTO_TOUCHPAD)
		MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT:
			if e.pressed and livre:
				var passo := e.factor if e.factor > 0.0 else 1.0
				_arrastar_tela(Vector2(-passo if e.button_index == MOUSE_BUTTON_WHEEL_LEFT else passo, 0.0)
					* ARRASTO_TOUCHPAD)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			# cada clique da rodinha vai para o proximo zoom inteiro, em volta do ponteiro.
			# (Antes cada clique multiplicava o zoom por 1,1 e o encaixe arredondava de volta:
			# 1 clique aproximava um pouco e a camera voltava sozinha para onde estava.)
			if e.pressed and livre:
				var passo := 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
				var base := _zoom_alvo if _tween_zoom and _tween_zoom.is_running() else roundf(zoom.x)
				_ir_para_zoom(base + passo, e.position)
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


## true se a rodinha veio do touchpad: pinca (Ctrl, como o Windows manda) ou passo
## quebrado (menor que um "clique" de rodinha de mouse).
func _do_touchpad(e: InputEventMouseButton) -> bool:
	return e.ctrl_pressed or (e.factor > 0.0 and e.factor < 1.0)


## Anda com o mapa "d" px de tela (para onde os dedos do touchpad apontam).
func _arrastar_tela(d: Vector2) -> void:
	position += d / zoom.x
	_prender()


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
			if _dedos.size() == 2:
				_modo_pinca = ""  # nova sequencia de pinca
			_pinca_dist = _distancia_pinca()
	elif _dedos.has(e.index):
		_dedos.erase(e.index)
		_dedo_andou = maxf(_dedo_andou, e.position.distance_to(_dedo_inicio))
		if _dedos.is_empty() and _dedo_vale_toque and not e.canceled and _dedo_andou < LIMIAR_TOQUE:
			toque_no_mundo.emit(tela_para_mundo(e.position))
		if _dedos.size() == 1 and livre:  # acabou a pinca
			_modo_pinca = ""
			_foco_zoom = _dedos.values()[0]
			_encaixar_zoom()
		_pinca_dist = _distancia_pinca()


func _arrasto_dedo(e: InputEventScreenDrag) -> void:
	if not _dedos.has(e.index):
		return
	var antes: Vector2 = _dedos[e.index]
	_dedos[e.index] = e.position
	if not livre:
		_dedo_andou = maxf(_dedo_andou, e.position.distance_to(_dedo_inicio))
		return  # presa: so mede o quanto o dedo andou (toque x arrasto)
	if _dedos.size() == 1:
		_dedo_andou = maxf(_dedo_andou, e.position.distance_to(_dedo_inicio))
		# screen_relative vem em pixels reais da tela: passa para o viewport e divide pelo zoom
		position -= e.screen_relative / _escala_tela() / zoom.x
		_prender()
	else:
		# pinca manual (reserva para quando o SO nao manda InputEventMagnifyGesture)
		var nova := _distancia_pinca()
		var meio := _meio_pinca()
		if _modo_pinca != "sistema" and _pinca_dist > 0.0 and nova > 0.0 \
				and not is_equal_approx(nova, _pinca_dist):
			_modo_pinca = "manual"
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		soltar_gestos()
