extends PanelContainer
## Balao com uma acao, em cima de um objeto do mapa (modo torre): titulo, um botao e,
## quando o botao esta desligado, o motivo. Usado para "Limpar" (arvore e pedra) e
## "Melhorar" (castelo). Fica no HUD (tela) e segue o objeto quando a camera anda.
## Esta no grupo "hud_bloqueia": tocar nele nao seleciona o chao.

const Estilo := preload("res://construir/estilo.gd")
const ACIMA := 8.0                ## px de tela entre o ponto do objeto e o balao
const COR_MOTIVO := Color(1.0, 0.55, 0.45)
const GRUPO_HUD := "hud_bloqueia"

var titulo: Label
var botao: Button
var motivo: Label
var alvo_mundo := Vector2.ZERO    ## ponto do mundo em cima do objeto
var _acao: Callable


func _ready() -> void:
	add_to_group(GRUPO_HUD)
	theme = load("res://ui/tema.tres")
	add_theme_stylebox_override("panel", Estilo.painel())
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	add_child(coluna)
	titulo = Label.new()
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)
	botao = Button.new()
	botao.custom_minimum_size = Vector2(0, 44)
	Estilo.aplicar_ouro(botao)
	botao.pressed.connect(_apertou)
	coluna.add_child(botao)
	motivo = Label.new()
	motivo.add_theme_color_override("font_color", COR_MOTIVO)
	motivo.add_theme_font_size_override("font_size", 14)
	motivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(motivo)
	hide()


## Mostra o balao em cima de "ponto" (mundo). texto_motivo vazio = botao ligado.
func mostrar(texto_titulo: String, texto_botao: String, texto_motivo: String, ponto: Vector2,
		acao: Callable) -> void:
	titulo.text = texto_titulo
	botao.text = texto_botao
	botao.disabled = texto_motivo != ""
	motivo.text = texto_motivo
	motivo.visible = texto_motivo != ""
	alvo_mundo = ponto
	_acao = acao
	show()
	reset_size()
	_seguir()


func esconder() -> void:
	hide()
	_acao = Callable()


func _process(_delta: float) -> void:
	if visible:
		_seguir()


## Poe o balao em cima do ponto do mundo, dentro da tela.
func _seguir() -> void:
	var tela := get_viewport().get_visible_rect().size
	var p: Vector2 = get_viewport().get_canvas_transform() * alvo_mundo
	var pos := p - Vector2(size.x / 2.0, size.y + ACIMA)
	pos.x = clampf(pos.x, 0.0, maxf(0.0, tela.x - size.x))
	pos.y = clampf(pos.y, 0.0, maxf(0.0, tela.y - size.y))
	global_position = pos.round()


func _apertou() -> void:
	if botao.disabled or not _acao.is_valid():
		return
	var a := _acao
	esconder()  # antes da acao: um segundo toque rapido ja nao acha nada
	a.call()
