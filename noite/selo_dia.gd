extends Label
## Lote D4: selo "Dia N" no HUD do mundo grande (no chao e na torre), a esquerda, logo abaixo da
## barra de cima (o aviso de ataque fica na direita). Mesmo estilo do selo "Castelo nivel N"
## (o fundo dourado e a cor da letra vem do selo do topo), fonte 18. Antes do texto, um desenho
## feito por codigo (_draw, sem arquivo de arte): sol amarelo de dia, sol laranja no entardecer,
## lua de noite e no amanhecer. O texto e "Dia N" tambem de noite.
## Nao pega toque (mouse_filter ignore em tudo, fora do hud_bloqueia). So refaz o texto e o
## desenho quando muda o dia ou a fase (confere nos sinais do Jogo, nunca a cada quadro). Nao
## mexe no relogio, no save nem no escuro: so le Jogo.dia e Jogo.fase().

const TEXTO := "Dia %d"
const TAMANHO_FONTE := 18
const MARGEM_ESQUERDA := 16.0   ## px da borda esquerda da Raiz
const ABAIXO_DA_BARRA := 8.0    ## px abaixo da barra de cima
const LADO_DESENHO := 24.0      ## o desenho do sol ou da lua (quadrado)
const ESPACO_DESENHO := 6.0     ## entre o desenho e o texto
const SOL := "sol"
const SOL_ENTARDECER := "sol_entardecer"
const LUA := "lua"
const COR_SOL := Color(1.0, 0.86, 0.22)          ## amarelo
const COR_SOL_ENTARDECER := Color(0.95, 0.47, 0.13)  ## laranja
const COR_LUA := Color(0.88, 0.9, 1.0)           ## branco azulado
const RAIOS_SOL := 8

## O desenho (filho, na margem da esquerda do selo). So desenha o que o selo mandou.
class Desenho extends Control:
	var selo: Label

	func _draw() -> void:
		selo.desenhar(self)


var dia_mostrado := -1      ## o dia do texto e do desenho de agora
var fase_mostrada := ""     ## a fase do desenho de agora
var redesenhos := 0         ## quantas vezes o texto e o desenho foram refeitos
var desenho: Control
var _barra: Control


func _init() -> void:
	name = "SeloDia"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	custom_minimum_size.y = LADO_DESENHO + 8.0
	add_theme_font_size_override("font_size", TAMANHO_FONTE)
	add_theme_constant_override("outline_size", 0)
	var d := Desenho.new()
	d.name = "Desenho"
	d.selo = self
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.size = Vector2(LADO_DESENHO, LADO_DESENHO)
	add_child(d)
	desenho = d


func _ready() -> void:
	resized.connect(_ajustar_desenho)
	Jogo.relogio_marcou.connect(conferir)
	Jogo.estado_mudou.connect(conferir)
	Jogo.segundo_passou.connect(conferir)
	conferir()


## O HUD chama ao criar: "modelo" e o selo do topo (fundo e cor da letra), "barra" a barra de
## cima (o selo fica ABAIXO_DA_BARRA px abaixo dela, e acompanha quando ela muda de altura).
func configurar(modelo: Label, barra: Control) -> void:
	var estilo: StyleBox = modelo.get_theme_stylebox("normal").duplicate()
	desenho.position.x = estilo.content_margin_left
	estilo.content_margin_left += LADO_DESENHO + ESPACO_DESENHO
	add_theme_stylebox_override("normal", estilo)
	add_theme_color_override("font_color", modelo.get_theme_color("font_color"))
	_barra = barra
	barra.resized.connect(posicionar)
	posicionar()


## Esquerda, MARGEM_ESQUERDA px da borda e ABAIXO_DA_BARRA px abaixo da barra de cima.
func posicionar() -> void:
	if _barra == null:
		return
	position = Vector2(MARGEM_ESQUERDA, _barra.position.y + _barra.size.y + ABAIXO_DA_BARRA)


## O HUD diz em que cena esta: o selo so aparece no mundo grande (no chao e na torre).
func definir_cena(cena: String) -> void:
	visible = cena == Jogo.CENA_MUNDO


## Mudou o dia ou a fase: refaz o texto e o desenho. Senao nao faz nada.
func conferir() -> void:
	var d: int = Jogo.dia
	var f: String = Jogo.fase()
	if d == dia_mostrado and f == fase_mostrada:
		return
	dia_mostrado = d
	fase_mostrada = f
	text = TEXTO % d
	reset_size()
	redesenhos += 1
	desenho.queue_redraw()


## O desenho de cada fase: SOL, SOL_ENTARDECER ou LUA.
static func desenho_da_fase(f: String) -> String:
	match f:
		Jogo.FASE_DIA:
			return SOL
		Jogo.FASE_ENTARDECER:
			return SOL_ENTARDECER
	return LUA


## A cor do desenho de cada fase.
static func cor_da_fase(f: String) -> Color:
	match desenho_da_fase(f):
		SOL:
			return COR_SOL
		SOL_ENTARDECER:
			return COR_SOL_ENTARDECER
	return COR_LUA


## O desenho de agora (o da fase mostrada).
func desenho_atual() -> String:
	return desenho_da_fase(fase_mostrada)


func _ajustar_desenho() -> void:
	desenho.position.y = roundf((size.y - LADO_DESENHO) / 2.0)


## Desenha o sol (com raios) ou a lua (crescente) em "c", com o contorno da cor da letra.
func desenhar(c: Control) -> void:
	var meio := Vector2(LADO_DESENHO, LADO_DESENHO) / 2.0
	var contorno: Color = get_theme_color("font_color")
	var cor := cor_da_fase(fase_mostrada)
	if desenho_atual() == LUA:
		var raio := LADO_DESENHO * 0.42
		c.draw_circle(meio, raio + 1.5, contorno)
		c.draw_circle(meio, raio, cor)
		# a parte coberta da lua: a cor do fundo do selo, um pouco para a direita e para cima
		var fundo := Color.TRANSPARENT
		var estilo := get_theme_stylebox("normal")
		if estilo is StyleBoxFlat:
			fundo = (estilo as StyleBoxFlat).bg_color
		c.draw_circle(meio + Vector2(raio * 0.55, -raio * 0.35), raio * 0.85, fundo)
		return
	var nucleo := LADO_DESENHO * 0.24
	for i in RAIOS_SOL:
		var dir := Vector2.RIGHT.rotated(TAU * i / RAIOS_SOL)
		c.draw_line(meio + dir * (nucleo + 2.0), meio + dir * (LADO_DESENHO * 0.48), contorno, 3.0)
		c.draw_line(meio + dir * (nucleo + 2.0), meio + dir * (LADO_DESENHO * 0.46), cor, 1.5)
	c.draw_circle(meio, nucleo + 1.5, contorno)
	c.draw_circle(meio, nucleo, cor)
