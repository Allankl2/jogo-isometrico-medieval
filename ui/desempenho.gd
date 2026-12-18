extends Label
## Contador de desempenho, so na versao de teste (debug): FPS, tempo do quadro,
## tempo de CPU do jogo e numero de nos. Liga/desliga com F3 (PC) ou encostando
## 3 dedos na tela ao mesmo tempo (celular). Atualiza 1 vez por segundo
## (Jogo.segundo_passou); nao tem Timer proprio.

const DEDOS_PARA_ALTERNAR := 3

var _dedos := {}  ## index -> true, dedos encostados agora


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not OS.is_debug_build():
		set_process_input(false)
		return
	Jogo.segundo_passou.connect(_atualizar)


## Mostra ou esconde o contador (so na versao de teste).
func alternar() -> void:
	visible = not visible and OS.is_debug_build()
	_atualizar()


# _input e nao consome o evento: o joystick e a camera continuam recebendo os dedos.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		alternar()
	elif event is InputEventScreenTouch:
		if event.pressed:
			_dedos[event.index] = true
			if _dedos.size() == DEDOS_PARA_ALTERNAR:
				alternar()
		else:
			_dedos.erase(event.index)


func _atualizar() -> void:
	if not visible:
		return
	var fps := Engine.get_frames_per_second()
	text = "FPS %d | quadro %.1f ms | CPU %.1f ms | %d nos" % [
		fps, 1000.0 / maxf(fps, 1.0),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]
