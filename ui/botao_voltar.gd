extends RefCounted
## Botao "Voltar" igual em toda tela e painel (menos a tela inicial sem painel): sempre no
## canto de baixo a esquerda, grande para o polegar (180x80), dourado com margem interna.

const Estilo := preload("res://construir/estilo.gd")
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
const TEXTO := "Voltar"
const MARGEM := 24.0               ## px da borda da tela
const TAMANHO := Vector2(180, 80)  ## 80 px de altura: area de toque minima (polegar)


## Cria o botao dentro de "pai" (que ocupa a tela toda) e liga a acao.
static func criar(pai: Control, acao: Callable) -> Button:
	var b := Button.new()
	b.name = "Voltar"
	b.text = TEXTO
	b.focus_mode = Control.FOCUS_NONE
	Estilo.aplicar_ouro(b)
	b.add_theme_font_override("font", FONTE)
	b.add_theme_font_size_override("font_size", 24)
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = MARGEM
	b.offset_right = MARGEM + TAMANHO.x
	b.offset_top = -MARGEM - TAMANHO.y
	b.offset_bottom = -MARGEM
	b.pressed.connect(acao)
	pai.add_child(b)
	return b
