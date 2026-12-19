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


## Botao dourado com texto escuro (como Subir e Descer do HUD).
static func aplicar_ouro(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _caixa(COR_OURO, COR_CONTORNO, 3, 6.0))
	b.add_theme_stylebox_override("hover", _caixa(COR_OURO, COR_CONTORNO, 3, 6.0))
	b.add_theme_stylebox_override("pressed", _caixa(COR_OURO_APERTADO, COR_CONTORNO, 3, 6.0))
	b.add_theme_stylebox_override("disabled", _caixa(COR_OURO.darkened(0.45), COR_CONTORNO, 3, 6.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, COR_TEXTO_ESCURO)
	b.add_theme_color_override("font_disabled_color", COR_TEXTO_ESCURO.darkened(0.3))
	b.add_theme_font_size_override("font_size", 18)
