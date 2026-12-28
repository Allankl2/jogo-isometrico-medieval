extends Node2D
## Mover construcao (modo torre): segurar o dedo (ou o mouse) parado em cima de uma
## construcao por TEMPO_SEGURAR levanta ela; arrastar leva para outra casa, com losangos
## verdes (pode) ou vermelhos (nao pode); soltar no verde muda de lugar e grava, soltar no
## vermelho volta para onde estava. Enquanto arrasta, a camera nao se mexe.
## Toque rapido continua sendo toque (coletar, selecionar): so o segurar parado levanta.
## Castelo e torre de comando (movivel = false) nao se movem.
## Toque cortado pelo sistema (ex.: puxar a barra de notificacoes) ou o app perder o foco
## (Alt+Tab no PC) no meio do arrasto conta como cancelar: a construcao volta, nada grava.
## Lote D3: de noite no mundo grande os losangos desenham na camada de cima do escuro
## (desenho_acima); de dia, e na base e na rua, aqui como antes.

signal moveu(n: Node2D)

const TEMPO_SEGURAR := 0.4       ## s parado em cima para levantar (provisorio)
const LIMIAR_ANDOU := 10.0       ## px de tela: andou mais que isso antes do tempo = arrasto do mapa
const ALFA_LEVANTADA := 0.7
const COR_PODE := Color(0.25, 0.85, 0.3, 0.45)
const COR_NAO_PODE := Color(0.9, 0.2, 0.2, 0.45)
const COR_CONTORNO_PODE := Color(0.6, 1.0, 0.6, 0.9)
const COR_CONTORNO_NAO_PODE := Color(1.0, 0.55, 0.55, 0.9)
const GRUPO_HUD := "hud_bloqueia"
const DEDO_MOUSE := -100         ## "indice" usado quando quem aperta e o mouse

var mapa: Node2D
var movendo := false             ## true depois de levantar
var alvo: Node2D                 ## construcao embaixo do dedo (candidata ou levantada)
var canto := Vector2i.ZERO       ## onde ela vai cair se soltar agora

var _dedo := -1                  ## -1 = ninguem apertando
var _inicio_tela := Vector2.ZERO
var _inicio_ms := 0
var _pega := Vector2.ZERO        ## posicao da construcao - ponto do dedo (mundo), ao levantar
var desenho_acima: Node2D = null  ## lote D3: onde os losangos desenham de noite (camada de cima do escuro)
var desenhou_em: CanvasItem      ## onde os losangos desenharam por ultimo (os testes olham)
var _de_noite := false


## Liga ao mapa da base (precisa de casa_tocada, motivo_nao_cabe, mover_construcao).
func configurar(m: Node2D) -> void:
	mapa = m
	z_index = 10  # losangos por cima do chao e das construcoes


## Solta sem mover (desceu da torre, ou outra coisa tomou o toque).
func cancelar() -> void:
	if movendo and is_instance_valid(alvo):
		alvo.posicionar(mapa)
	if movendo:
		mapa.camera.tomar_gestos(false)
	movendo = false
	alvo = null
	_dedo = -1
	mapa.atualizar_na_frente()  # o alfa de levantada (e a transparencia por ela) volta na hora
	_redesenhar()


## true se a construcao levantada cabe onde esta agora.
func pode() -> bool:
	return movendo and mapa.motivo_nao_cabe(alvo.dados.tipo, canto, alvo, _nivel()) == ""


func _nivel() -> int:
	return int(alvo.dados.get("nivel", 1))


func _ativo() -> bool:
	return Jogo.modo_camera == "torre" and not mapa.posicionador.ativo and not mapa.hud.painel_aberto()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.canceled and not event.pressed:
			if event.index == _dedo:
				var estava_movendo := movendo
				cancelar()  # cortado pelo sistema: nao e soltar
				if estava_movendo:
					get_viewport().set_input_as_handled()
			return
		_apertar(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag and event.index == _dedo:
		_arrastar(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_apertar(DEDO_MOUSE, event.position, event.pressed)
	elif event is InputEventMouseMotion and _dedo == DEDO_MOUSE \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_arrastar(event.position)


func _notification(what: int) -> void:
	# perdeu o foco no meio (Alt+Tab, outro app por cima): o soltar pode nunca chegar
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PAUSED] and _dedo != -1:
		cancelar()


func _process(_delta: float) -> void:
	_conferir_noite()  # lote D3: de noite os losangos por cima do escuro
	# tempo de segurar: relogio do sistema em ms (gesto de interface, nada salvo)
	if _dedo != -1 and not movendo and alvo != null \
			and Time.get_ticks_msec() - _inicio_ms >= TEMPO_SEGURAR * 1000.0:
		_levantar()


func _apertar(dedo: int, pos: Vector2, apertado: bool) -> void:
	if apertado:
		if _dedo != -1 or not _ativo() or _sobre_hud(pos):
			return
		var n := _construcao_em(pos)
		if n == null:
			return
		_dedo = dedo
		alvo = n
		_inicio_tela = pos
		_inicio_ms = Time.get_ticks_msec()
	elif dedo == _dedo:
		if movendo:
			_soltar()
			get_viewport().set_input_as_handled()
		else:
			alvo = null
			_dedo = -1


func _arrastar(pos: Vector2) -> void:
	if not movendo:
		if pos.distance_to(_inicio_tela) > LIMIAR_ANDOU:
			alvo = null  # andou antes do tempo: e arrasto do mapa
			_dedo = -1
		return
	get_viewport().set_input_as_handled()
	_levar_para(_mundo(pos) + _pega)


func _levantar() -> void:
	if not is_instance_valid(alvo) or not _ativo():
		cancelar()
		return
	movendo = true
	mapa.camera.tomar_gestos(true)  # o resto do gesto (e outro dedo) e da construcao, nao do mapa
	_pega = alvo.position - _mundo(_inicio_tela)
	canto = Vector2i(alvo.dados.casa[0], alvo.dados.casa[1])
	mapa.atualizar_na_frente()  # alfa de levantada (o mapa e o unico que mexe no modulate.a)
	_redesenhar()


## Leva a construcao levantada para a casa mais perto do ponto (posicao do pe dela).
func _levar_para(pos_mundo: Vector2) -> void:
	var tam: Vector2i = alvo.ficha.tamanho
	canto = mapa.canto_pelo_pe(pos_mundo, tam)
	alvo.position = mapa.pe_da_area(canto, tam)
	_redesenhar()


func _soltar() -> void:
	var n := alvo
	var mudou: bool = pode() and mapa.mover_construcao(n, canto)
	if not mudou:
		n.posicionar(mapa)  # vermelho (ou mesmo lugar): volta
	mapa.camera.tomar_gestos(false)
	movendo = false
	alvo = null
	_dedo = -1
	mapa.atualizar_na_frente()
	_redesenhar()
	if mudou:
		moveu.emit(n)


## true se esse no e uma construcao que pode ser movida (castelo e torre de comando nao).
func pode_mover(n) -> bool:
	return n is Node2D and "dados" in n and n.ficha != null and n.ficha.movivel


## Construcao que pode ser movida embaixo desse ponto da tela (ou null).
func _construcao_em(pos_tela: Vector2) -> Node2D:
	var n = mapa.ocupacao.get(mapa.casa_tocada(_mundo(pos_tela)))
	return n if pode_mover(n) else null


func _mundo(pos_tela: Vector2) -> Vector2:
	return mapa.camera.tela_para_mundo(pos_tela)


func _sobre_hud(pos_tela: Vector2) -> bool:
	for c in get_tree().get_nodes_in_group(GRUPO_HUD):
		if c is Control and c.is_visible_in_tree() and c.get_global_rect().has_point(pos_tela):
			return true
	return false


## Casa da area (e do patio, no quartel) -> true (verde) ou false (vermelho), onde a levantada
## cairia agora. Se cada casa serve mas o conjunto fecha a passagem, a area toda fica vermelha.
func cores() -> Dictionary:
	var cs := {}
	if not movendo or not is_instance_valid(alvo):
		return cs
	for casa in mapa.casas_da_area(canto, alvo.ficha.tamanho):
		cs[casa] = mapa.motivo_casa_nao_serve(casa, alvo) == ""
	for casa in mapa.casas_patio(alvo.ficha.id, canto, _nivel()):
		cs[casa] = mapa.motivo_casa_patio(casa, alvo) == ""
	if mapa.motivo_nao_cabe(alvo.dados.tipo, canto, alvo, _nivel()) == mapa.MOTIVO_FECHA_PASSAGEM:
		for casa in mapa.casas_da_area(canto, alvo.ficha.tamanho):
			cs[casa] = false
	return cs


## Os losangos verdes e vermelhos, desenhados em "no" (aqui ou na camada de cima do escuro).
func _desenhar_em(no: CanvasItem) -> void:
	if not movendo:
		return
	desenhou_em = no
	var o: Vector2 = mapa.centro_da_casa(Vector2i.ZERO)
	var ex: Vector2 = (mapa.centro_da_casa(Vector2i(1, 0)) - o) / 2.0
	var ey: Vector2 = (mapa.centro_da_casa(Vector2i(0, 1)) - o) / 2.0
	var cs := cores()
	for casa in cs:
		var ok: bool = cs[casa]
		var c: Vector2 = no.to_local(mapa.centro_da_casa(casa))
		var pontos := PackedVector2Array([c - ex - ey, c + ex - ey, c + ex + ey, c - ex + ey])
		no.draw_colored_polygon(pontos, COR_PODE if ok else COR_NAO_PODE)
		pontos.append(pontos[0])
		no.draw_polyline(pontos, COR_CONTORNO_PODE if ok else COR_CONTORNO_NAO_PODE, 1.0)


# ---------------------------------------------------------------- de noite (lote D3)

## true de noite no mundo grande (o escuro do mapa ligado): os losangos saem por cima do escuro.
func de_noite() -> bool:
	var e = mapa.get("camada_escuro") if mapa != null else null
	return e != null and is_instance_valid(e) and e.ativo()


## Troca de dia para noite (ou volta): cria o desenho de cima na primeira noite e redesenha.
func _conferir_noite() -> void:
	var n := de_noite()
	if n == _de_noite:
		return
	_de_noite = n
	if n and desenho_acima == null:
		desenho_acima = Node2D.new()
		desenho_acima.name = "MovedorAcimaDoEscuro"
		desenho_acima.draw.connect(_desenhar_acima)
		mapa.camada_escuro.acima.add_child(desenho_acima)
	_redesenhar()


## Pede o desenho aqui e no desenho de cima (so um dos dois desenha, pelo dia ou noite).
func _redesenhar() -> void:
	queue_redraw()
	if desenho_acima != null:
		desenho_acima.queue_redraw()


func _draw() -> void:
	if not _de_noite:
		_desenhar_em(self)


func _desenhar_acima() -> void:
	if _de_noite:
		_desenhar_em(desenho_acima)


func _exit_tree() -> void:
	if is_instance_valid(desenho_acima):
		desenho_acima.queue_free()  # o desenho de cima mora na camada do escuro
	desenho_acima = null
