extends RefCounted
## Estilos da loja e dos botoes do construir, nas mesmas cores do HUD (ui/hud.tscn):
## fundo marrom escuro com borda, botao dourado com contorno escuro.

const COR_FUNDO := Color(0.13, 0.1, 0.1, 0.96)
const COR_BORDA := Color(0.36, 0.25, 0.18, 1)
const COR_CARTAO := Color(0.2, 0.15, 0.13, 1)
const COR_CARTAO_APERTADO := Color(0.28, 0.21, 0.17, 1)
const COR_OURO := Color(0.949, 0.757, 0.306, 1)
const COR_OURO_APERTADO := Color(0.82, 0.62, 0.22, 1)
const COR_CONTORNO := Color(0.118, 0.078, 0.059, 1)
const COR_TEXTO_ESCURO := Color(0.231, 0.165, 0.125, 1)
const COR_DESLIGADO := Color("2E2836")          ## fundo do botao desligado
const COR_TEXTO_DESLIGADO := Color("B3AABD")    ## texto do botao desligado (legivel)


static func _caixa(fundo: Color, borda: Color, largura: int, margem: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(largura)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(margem)
	return s


## Fundo da janela (loja).
static func painel() -> StyleBoxFlat:
	return _caixa(COR_FUNDO, COR_BORDA, 3, 16.0)


## Cartao da loja: escuro, borda marrom; mais claro quando apertado ou com o mouse em cima.
static func aplicar_cartao(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _caixa(COR_CARTAO, COR_BORDA, 2, 8.0))
	b.add_theme_stylebox_override("hover", _caixa(COR_CARTAO_APERTADO, COR_OURO, 2, 8.0))
	b.add_theme_stylebox_override("pressed", _caixa(COR_CARTAO_APERTADO, COR_OURO, 2, 8.0))
	b.add_theme_stylebox_override("disabled", _caixa(COR_CARTAO, COR_BORDA, 2, 8.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Conteudo montado dentro de um cartao (arte, nome, custo): a caixa fica dentro da margem
## interna do cartao e o cartao cresce com ela (nunca menos que largura_min), para nenhum
## texto sair do botao (ex.: "Torre de arqueiros" na loja).
static func encaixar_conteudo(b: Button, caixa: Control, largura_min: float) -> void:
	var s: StyleBox = b.get_theme_stylebox("normal")
	var esq := s.get_margin(SIDE_LEFT)
	var cima := s.get_margin(SIDE_TOP)
	var dir := s.get_margin(SIDE_RIGHT)
	var baixo := s.get_margin(SIDE_BOTTOM)
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.offset_left = esq
	caixa.offset_top = cima
	caixa.offset_right = -dir
	caixa.offset_bottom = -baixo
	var ajustar := func():
		var m := caixa.get_combined_minimum_size()
		b.custom_minimum_size = Vector2(maxf(largura_min, m.x + esq + dir), m.y + cima + baixo)
	caixa.minimum_size_changed.connect(ajustar)
	ajustar.call()


## Margem interna dos botoes: o texto nunca encosta na borda.
const MARGEM_BOTAO_LADO := 16.0
const MARGEM_BOTAO_ALTO := 6.0


static func _caixa_botao(fundo: Color, borda: Color) -> StyleBoxFlat:
	var s := _caixa(fundo, borda, 3, MARGEM_BOTAO_ALTO)
	s.content_margin_left = MARGEM_BOTAO_LADO
	s.content_margin_right = MARGEM_BOTAO_LADO
	return s


## Botao dourado com texto escuro (como Subir e Descer do HUD). Desligado: fundo escuro e
## texto claro apagado, bem diferente do ligado e ainda legivel.
static func aplicar_ouro(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _caixa_botao(COR_OURO, COR_CONTORNO))
	b.add_theme_stylebox_override("hover", _caixa_botao(COR_OURO, COR_CONTORNO))
	b.add_theme_stylebox_override("pressed", _caixa_botao(COR_OURO_APERTADO, COR_CONTORNO))
	b.add_theme_stylebox_override("disabled", _caixa_botao(COR_DESLIGADO, COR_CONTORNO))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, COR_TEXTO_ESCURO)
	b.add_theme_color_override("font_disabled_color", COR_TEXTO_DESLIGADO)
	b.add_theme_font_size_override("font_size", 18)
