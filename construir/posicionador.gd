extends Node2D
## Previa de uma construcao antes de construir (modo torre). Mostra a construcao meio
## transparente e um losango por casa da area: verde (pode) ou vermelho (nao pode).
## Tocar no chao leva a previa para la, centrada no dedo (o mapa chama mover_para_ponto). Os botoes Confirmar e
## Cancelar ficam embaixo, no meio da tela.
## Confirmar so vale no verde e emite "confirmou" uma vez: a previa some na hora, entao um
## segundo toque rapido no botao nao faz nada (nao cobra duas vezes).
## Guardada (lote C1, comecar_guardada): a mesma previa para por de volta uma construcao
## guardada, de graca: confere o patio do nivel dela (quartel nivel 3 = 4x4) e emite
## "devolveu" com o id_unico em vez de "confirmou".
## Em sequencia (ficha.em_sequencia, o muro do lote C4): depois de construir a previa
## continua, para por o proximo sem reabrir a loja; o botao da esquerda vira "Pronto". Ela
## para quando acaba o recurso. O segundo toque rapido no botao nao constroi outro na mesma
## casa: ela ja esta ocupada (vermelho). Quando o mapa diz que o muro fecharia a passagem, a
## casa fica vermelha e aparece um aviso curto em cima dos botoes.
## Lote D3: de noite no mundo grande os losangos desenham na camada de cima do escuro
## (desenho_acima); de dia, e na base e na rua, aqui como antes.

signal confirmou(tipo: String, canto: Vector2i)
signal devolveu(id: int, canto: Vector2i)
signal cancelou

const Estilo := preload("res://construir/estilo.gd")
const ALFA_PREVIA := 0.6
const COR_PODE := Color(0.25, 0.85, 0.3, 0.45)
const COR_NAO_PODE := Color(0.9, 0.2, 0.2, 0.45)
const COR_CONTORNO_PODE := Color(0.6, 1.0, 0.6, 0.9)
const COR_CONTORNO_NAO_PODE := Color(1.0, 0.55, 0.55, 0.9)
const CAMADA_BOTOES := 5      ## CanvasLayer dos botoes (acima do mapa, junto do HUD)
const MARGEM_BAIXO := 24.0    ## px entre os botoes e a borda de baixo
const TEXTO_CONFIRMAR := "Construir"
const TEXTO_COLOCAR := "Colocar"  ## por de volta uma guardada (de graca)
const TEXTO_CANCELAR := "Cancelar"
const TEXTO_PRONTO := "Pronto"  ## em sequencia: o que ja foi construido fica
const COR_AVISO := Color(1.0, 0.6, 0.5)
const GRUPO_HUD := "hud_bloqueia"

var ativo := false
var tipo := ""
var canto := Vector2i.ZERO
var mapa: Node2D
var ficha: DadosConstrucao
var nivel := 1          ## nivel da construcao (tamanho do patio do quartel)
var guardada_id := -1   ## id_unico da guardada sendo posta de volta (-1 = construcao nova)

var _previa: Sprite2D
var _camada: CanvasLayer
var _botoes: HBoxContainer
var confirmar: Button
var cancelar_botao: Button
var aviso: Label  ## motivo curto quando a casa parece livre mas nao pode (fecha a passagem)
var _motivo := ""  ## motivo_nao_cabe de onde a previa esta (conferido a cada mudanca)
var desenho_acima: Node2D = null  ## lote D3: onde os losangos desenham de noite (camada de cima do escuro)
var desenhou_em: CanvasItem      ## onde os losangos desenharam por ultimo (os testes olham)
var _de_noite := false


## Liga ao mapa da base (precisa de centro_da_casa, casas_da_area e motivo_nao_cabe).
func configurar(m: Node2D) -> void:
	mapa = m
	z_index = 10  # por cima das construcoes e arvores
	_previa = Sprite2D.new()
	_previa.centered = false
	_previa.modulate.a = ALFA_PREVIA
	add_child(_previa)
	_camada = CanvasLayer.new()
	_camada.layer = CAMADA_BOTOES
	add_child(_camada)
	_botoes = HBoxContainer.new()
	_botoes.add_to_group(GRUPO_HUD)
	_botoes.add_theme_constant_override("separation", 16)
	_botoes.theme = load("res://ui/tema.tres")
	_camada.add_child(_botoes)
	cancelar_botao = Button.new()
	cancelar_botao.text = TEXTO_CANCELAR
	cancelar_botao.custom_minimum_size = Vector2(140, 80)
	cancelar_botao.pressed.connect(cancelar)
	Estilo.aplicar_ouro(cancelar_botao)
	_botoes.add_child(cancelar_botao)
	confirmar = Button.new()
	confirmar.text = TEXTO_CONFIRMAR
	confirmar.custom_minimum_size = Vector2(140, 80)
	confirmar.pressed.connect(_ao_confirmar)
	Estilo.aplicar_ouro(confirmar)
	_botoes.add_child(confirmar)
	aviso = Label.new()
	aviso.name = "Aviso"
	aviso.add_to_group(GRUPO_HUD)
	aviso.theme = load("res://ui/tema.tres")
	aviso.add_theme_color_override("font_color", COR_AVISO)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso.hide()
	_camada.add_child(aviso)
	get_viewport().size_changed.connect(_posicionar_botoes)
	_parar()


## Comeca a posicionar uma construcao nova, com a previa no meio da tela.
func comecar(t: String) -> void:
	_comecar(t, -1, 1)


## Comeca a por de volta a guardada com esse id_unico (o patio e o do nivel dela).
func comecar_guardada(id: int) -> void:
	var c: Dictionary = Jogo.construcao_por_id(id)
	if c.is_empty() or not Jogo.esta_guardada(c):
		return
	_comecar(c.tipo, id, mapa.nivel_do_patio(c))


func _comecar(t: String, id: int, n: int) -> void:
	tipo = t
	guardada_id = id
	nivel = n
	confirmar.text = TEXTO_COLOCAR if id >= 0 else TEXTO_CONFIRMAR
	ficha = Jogo.ficha(t)
	cancelar_botao.text = TEXTO_PRONTO if _em_sequencia() else TEXTO_CANCELAR
	# o desenho pela mesma regra da construcao pronta (guardada: o estagio dela)
	_previa.texture = ficha.textura_do_estagio(Jogo.estagio_desenho(Jogo.construcao_por_id(id), t))
	_previa.offset = -ficha.ponto_apoio
	_previa.texture = ficha.primeiro_quadro(_previa.texture)
	ativo = true
	visible = true
	_camada.visible = true
	var meio: Vector2 = get_viewport().get_camera_2d().get_screen_center_position() \
		if get_viewport().get_camera_2d() else Vector2.ZERO
	mover_para_ponto(meio)
	_posicionar_botoes()


## Leva a previa para o ponto tocado (mundo), com o MEIO da area embaixo do dedo
## (no celular o dedo cobre a casa tocada; o canto ficaria escondido).
func mover_para_ponto(pos_mundo: Vector2) -> void:
	if not ativo:
		return
	var meio_area: Vector2 = mapa.centro_da_area(Vector2i.ZERO, ficha.tamanho) - mapa.centro_da_casa(Vector2i.ZERO)
	mover_para(mapa.casa_da_posicao(pos_mundo - meio_area))


## Leva a previa para que "casa" seja o canto (menor x e y) da area.
func mover_para(casa: Vector2i) -> void:
	if not ativo:
		return
	canto = casa
	_previa.position = mapa.pe_da_area(canto, ficha.tamanho)  # o mesmo ponto da construcao pronta
	_atualizar()


## true se a construcao cabe onde a previa esta (todas as casas verdes).
func pode() -> bool:
	return ativo and mapa.motivo_nao_cabe(tipo, canto, null, nivel) == ""


## Casa da area (e do patio, no quartel) -> true (verde) ou false (vermelho).
func cores() -> Dictionary:
	var d := {}
	for casa in mapa.casas_da_area(canto, ficha.tamanho):
		d[casa] = mapa.motivo_casa_nao_serve(casa) == ""
	for casa in mapa.casas_patio(tipo, canto, nivel):
		d[casa] = mapa.motivo_casa_patio(casa) == ""
	if _motivo == mapa.MOTIVO_FECHA_PASSAGEM:  # cada casa serve, mas o conjunto fecha a vila
		for casa in mapa.casas_da_area(canto, ficha.tamanho):
			d[casa] = false
	return d


## true se esta previa continua depois de construir (o muro), e nao e por de volta uma guardada.
func _em_sequencia() -> bool:
	return ficha != null and ficha.em_sequencia and guardada_id < 0


## Desiste sem construir (botao Cancelar, ou o heroi desceu da torre).
func cancelar() -> void:
	if not ativo:
		return
	_parar()
	cancelou.emit()


func _ao_confirmar() -> void:
	if not pode():
		return
	var t := tipo
	var c := canto
	var id := guardada_id
	if _em_sequencia():
		confirmou.emit(t, c)  # o mapa constroi na hora: a casa fica ocupada (vermelha)
		if Jogo.motivo_nao_compra(t) != "":
			_parar()  # acabou o recurso (ou outro motivo da loja): termina a sequencia
		else:
			_atualizar()
		return
	_parar()  # antes de emitir: um segundo toque ja nao encontra nada para confirmar
	if id >= 0:
		devolveu.emit(id, c)
	else:
		confirmou.emit(t, c)


func _parar() -> void:
	ativo = false
	visible = false
	_motivo = ""
	if aviso:
		aviso.hide()
	if _camada:
		_camada.visible = false
	if mapa != null and mapa.has_method("atualizar_na_frente"):
		mapa.atualizar_na_frente()  # quem cobria a previa volta ao normal na hora
	_redesenhar()


func _atualizar() -> void:
	_motivo = mapa.motivo_nao_cabe(tipo, canto, null, nivel) if ativo else ""
	confirmar.disabled = not ativo or _motivo != ""
	aviso.text = _motivo if _motivo == mapa.MOTIVO_FECHA_PASSAGEM else ""
	aviso.visible = aviso.text != ""
	_posicionar_botoes()
	_redesenhar()


## Os losangos verdes e vermelhos, desenhados em "no" (aqui ou na camada de cima do escuro).
func _desenhar_em(no: CanvasItem) -> void:
	if not ativo:
		return
	desenhou_em = no
	var cs := cores()
	var o: Vector2 = mapa.centro_da_casa(Vector2i.ZERO)
	var ex: Vector2 = (mapa.centro_da_casa(Vector2i(1, 0)) - o) / 2.0
	var ey: Vector2 = (mapa.centro_da_casa(Vector2i(0, 1)) - o) / 2.0
	for casa in cs:
		var c: Vector2 = no.to_local(mapa.centro_da_casa(casa))
		var pontos := PackedVector2Array([c - ex - ey, c + ex - ey, c + ex + ey, c - ex + ey])
		no.draw_colored_polygon(pontos, COR_PODE if cs[casa] else COR_NAO_PODE)
		pontos.append(pontos[0])
		no.draw_polyline(pontos, COR_CONTORNO_PODE if cs[casa] else COR_CONTORNO_NAO_PODE, 1.0)


func _posicionar_botoes() -> void:
	if _botoes == null:
		return
	var tela := get_viewport().get_visible_rect().size
	_botoes.reset_size()
	_botoes.position = Vector2((tela.x - _botoes.size.x) / 2.0, tela.y - _botoes.size.y - MARGEM_BAIXO)
	if aviso:
		aviso.reset_size()
		aviso.position = Vector2((tela.x - aviso.size.x) / 2.0, _botoes.position.y - aviso.size.y - 8.0)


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
		desenho_acima.name = "PosicionadorAcimaDoEscuro"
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


func _process(_delta: float) -> void:
	_conferir_noite()


func _exit_tree() -> void:
	if is_instance_valid(desenho_acima):
		desenho_acima.queue_free()  # o desenho de cima mora na camada do escuro
	desenho_acima = null
