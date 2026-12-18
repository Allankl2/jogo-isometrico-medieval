extends Control
## Seta na borda da tela apontando para um ponto do mundo que esta fora da tela
## (na rua: "Ponte para a base"). Some quando o ponto aparece na tela.
## Ocupa a tela toda e nao pega toque (mouse_filter = IGNORE).

const MARGEM := 28.0        ## distancia da seta ate a borda da tela
const MARGEM_TOPO := 72.0   ## abaixo da barra de cima do HUD
const TAMANHO := 22.0       ## comprimento da seta
const COR := Color("f2c14e")
const COR_CONTORNO := Color(0.118, 0.078, 0.059, 0.9)

var alvo_mundo := Vector2.ZERO
var apontando := false      ## true quando a seta esta na tela (alvo fora da tela)
var ponta := Vector2.ZERO   ## onde a seta esta, em coordenadas da tela
var _direcao := Vector2.RIGHT
var _texto: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto = Label.new()
	_texto.add_theme_font_size_override("font_size", 18)
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_texto)
	_texto.hide()


## Ponto do mundo para onde apontar e o texto ao lado da seta.
func configurar(alvo: Vector2, texto: String) -> void:
	alvo_mundo = alvo
	_texto.text = texto
	atualizar()


func _process(_delta: float) -> void:
	atualizar()


## Recalcula se o alvo esta fora da tela e onde a seta fica.
func atualizar() -> void:
	var p: Vector2 = get_viewport().get_canvas_transform() * alvo_mundo
	var area := Rect2(get_global_rect().position + Vector2(MARGEM, MARGEM_TOPO),
		size - Vector2(MARGEM * 2.0, MARGEM_TOPO + MARGEM))
	apontando = area.size.x > 0 and area.size.y > 0 and not area.has_point(p)
	_texto.visible = apontando
	if apontando:
		var centro := area.get_center()
		_direcao = (p - centro).normalized()
		# encosta na borda da area, na linha entre o centro e o alvo
		var meio := area.size / 2.0
		var escala := minf(meio.x / maxf(absf(_direcao.x), 0.001), meio.y / maxf(absf(_direcao.y), 0.001))
		ponta = centro + _direcao * escala
		var t := _texto.get_minimum_size()
		_texto.position = ponta - get_global_rect().position - _direcao * (TAMANHO + t.length() / 2.0 + 4.0) - t / 2.0
	queue_redraw()


func _draw() -> void:
	if not apontando:
		return
	var p := ponta - get_global_rect().position
	var lado := _direcao.orthogonal() * TAMANHO * 0.6
	var tri := PackedVector2Array([p, p - _direcao * TAMANHO + lado, p - _direcao * TAMANHO - lado])
	draw_colored_polygon(tri, COR)
	tri.append(tri[0])
	draw_polyline(tri, COR_CONTORNO, 2.0)
