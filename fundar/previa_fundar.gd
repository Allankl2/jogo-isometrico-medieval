extends Node2D
## Previa de fundar a vila no mundo grande (lote M5e, atras da chave Jogo.mundo_grande). Abre
## pelo botao "Fundar vila" do HUD e segue o heroi: o centro da vila e a casa onde ele esta.
## - quadrado cheio de 14x14 (a vila nivel 1): verde se da para fundar ali, vermelho se nao;
## - contorno fino do 24x24 (ate onde a vila cresce);
## - texto em cima: o motivo de mundo/fundacao.gd quando nao da, ou o convite quando da;
## - botoes Confirmar e Cancelar embaixo a direita, com o Cancelar no lugar do "Fundar vila"
##   (o Voltar do Android tambem cancela). Toque cortado pelo aparelho nao confirma.
## Com a previa aberta o heroi anda (joystick), mas o toque nao ataca: o mapa desliga a entrada
## de ataque e o toque rapido do joystick. A conta do lugar usa as tabelas de somas do mundo
## (Fundacao.motivo_pela_tabela), prontas desde que o mundo abriu: so muda quando o heroi
## muda de casa.

signal confirmou  ## tocou em Confirmar (o mapa confere de novo e funda)
signal cancelou   ## Cancelar ou Voltar do Android (o mapa fecha a previa)

const Fundacao := preload("res://mundo/fundacao.gd")

const COR_PODE := Color(0.3, 0.85, 0.35, 0.35)
const COR_NAO_PODE := Color(0.9, 0.2, 0.2, 0.35)
const COR_CONTORNO := Color(1.0, 1.0, 1.0, 0.7)
const LARGURA_CONTORNO := 2.0       ## px do contorno fino do 24x24
const TEXTO_PODE := "Fundar a vila aqui?"
const COR_TEXTO_PODE := Color(0.75, 1.0, 0.75)
const COR_TEXTO_NAO := Color(1.0, 0.6, 0.5)
const Y_TEXTO := 68.0               ## embaixo da barra de cima (60 px)
const MARGEM_TEXTO := 16.0          ## das bordas da tela ate o texto
const ALTURA_TEXTO := 32.0
const TEXTO_CONFIRMAR := "Confirmar"
const TEXTO_CANCELAR := "Cancelar"
const ENTRE_BOTOES := 12.0

var mapa: Node2D        ## mundo/mapa_mundo.gd
var centro := Vector2i(-1, -1)  ## casa do heroi agora (o centro da vila se confirmar)
var motivo := ""        ## por que nao da para fundar ali ("" = da)
var texto: Label
var confirmar: Button
var cancelar: Button
var _voltar_fechava := true  ## quit_on_go_back de antes (volta ao fechar)


## Liga ao mapa do mundo: cria o texto e os botoes no HUD e ja confere a casa do heroi.
func configurar(m: Node2D) -> void:
	mapa = m
	var raiz: Control = mapa.hud.get_node("Raiz")
	texto = Label.new()
	texto.name = "TextoFundar"
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto.add_theme_font_size_override("font_size", 20)
	texto.add_theme_constant_override("outline_size", 6)
	texto.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(texto)
	texto.set_anchors_preset(Control.PRESET_TOP_WIDE)
	texto.offset_top = Y_TEXTO
	texto.offset_bottom = Y_TEXTO + ALTURA_TEXTO
	texto.offset_left = MARGEM_TEXTO
	texto.offset_right = -MARGEM_TEXTO
	# Cancelar no lugar do "Fundar vila": dois toques seguidos no mesmo lugar nao fundam sem ver a previa
	cancelar = mapa.hud.criar_botao("CancelarFundar", TEXTO_CANCELAR, 0.0)
	confirmar = mapa.hud.criar_botao("ConfirmarFundar", TEXTO_CONFIRMAR, mapa.hud.TAMANHO_BOTAO.x + ENTRE_BOTOES)
	confirmar.pressed.connect(func(): confirmou.emit())
	cancelar.pressed.connect(func(): cancelou.emit())
	if is_inside_tree():
		_voltar_fechava = get_tree().quit_on_go_back
		get_tree().quit_on_go_back = false  # o Voltar do Android cancela em vez de fechar o jogo
	atualizar(true)


## Confere de novo a casa do heroi (forcar: mesmo sem ter mudado de casa).
func atualizar(forcar := false) -> void:
	if mapa == null or mapa.heroi == null:
		return
	var casa: Vector2i = mapa.heroi.casa_de(mapa.heroi.pos_mapa)
	if casa == centro and not forcar:
		return
	centro = casa
	motivo = Fundacao.motivo_pela_tabela(mapa.mundo, centro)
	texto.text = TEXTO_PODE if motivo == "" else motivo
	texto.add_theme_color_override("font_color", COR_TEXTO_PODE if motivo == "" else COR_TEXTO_NAO)
	confirmar.disabled = motivo != ""
	queue_redraw()


## true se da para fundar na casa do heroi agora.
func pode() -> bool:
	return motivo == ""


## Casas do quadrado cheio (14x14) e do contorno (24x24) agora.
func area_cheia() -> Rect2i:
	return Fundacao.area_limpa(centro)


func area_contorno() -> Rect2i:
	return Fundacao.area_base(centro)


## Cor do quadrado cheio agora (verde ou vermelho).
func cor() -> Color:
	return COR_PODE if pode() else COR_NAO_PODE


func _process(_delta: float) -> void:
	atualizar()


func _draw() -> void:
	if mapa == null or centro.x < 0:
		return
	draw_rect(_retangulo(area_cheia()), cor())
	draw_rect(_retangulo(area_contorno()), COR_CONTORNO, false, LARGURA_CONTORNO)


## Retangulo em pixels do mundo das casas "r" (casas quadradas da visao de cima).
func _retangulo(r: Rect2i) -> Rect2:
	var meio := Vector2(mapa.chao.tile_set.tile_size) / 2.0
	var a: Vector2 = mapa.centro_da_casa(r.position) - meio
	var b: Vector2 = mapa.centro_da_casa(r.end - Vector2i.ONE) + meio
	return Rect2(a, b - a)


## Toque cortado pelo aparelho (gesto do sistema, chamada...) nao pode valer como Confirmar:
## desliga o botao antes de ele ver o soltar e confere de novo no quadro seguinte.
func _input(event: InputEvent) -> void:
	if confirmar == null:
		return
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_canceled():
		confirmar.disabled = true
		atualizar.call_deferred(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		cancelou.emit.call_deferred()  # fora do aviso que passa por todos os nos


## Tira o texto e os botoes do HUD e devolve o Voltar do Android como estava.
func _exit_tree() -> void:
	for n in [texto, confirmar, cancelar]:
		if is_instance_valid(n):
			n.hide()
			n.queue_free()
	get_tree().quit_on_go_back = _voltar_fechava
