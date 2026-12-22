extends Control
## Abertura provisoria (so no Novo jogo, depois da tela de status): 6 telas pretas de uns
## 6 s, cada uma com uma frase da historia (a ultima so escura: "ele abre os olhos"), com
## botao Pular. No fim (ou no Pular) vai para a tela de nome, uma vez so.
## Ainda sem arte (regra do projeto: sem imagem provisoria). Frases aprovadas pelo Allan.
## O tempo so corre com o jogo em primeiro plano: Alt+Tab ou o celular em segundo plano
## pausam a tela, e um quadro muito longo (janela presa) nao pula telas.
## O Voltar do Android nao faz nada aqui (nao fecha o jogo nem pula telas).

signal terminou   ## a abertura acabou (pelo tempo ou pelo Pular), uma vez so

const Estilo := preload("res://construir/estilo.gd")
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
## 5 frases e a tela preta do fim (ele abre os olhos). Aprovadas pelo Allan (22/12/2026).
const FRASES: Array[String] = [
	"Existem muitos reinos além do nosso. Você nasceu num reino distante, numa família pobre.",
	"Seu pai e sua mãe foram condenados. A punição era deles, mas levaram você junto.",
	"Largaram vocês numa floresta perigosa, sem arma e sem nada.",
	"Todo mundo sabe: quem é largado ali quase nunca volta. A floresta é cheia de bichos.",
	"Tudo ficou escuro…",
	"",
]
const TEMPO_TELA := 6.0        ## s de cada tela (provisorio)
const TEMPO_FADE := 0.8        ## s para a frase aparecer e sumir
const PASSO_MAXIMO := 0.1      ## s: quadro mais longo que isto conta so isto (nao pula telas)
const FOLGA := 0.001           ## s: erro de arredondamento da soma dos quadros
const TEXTO_PULAR := "Pular"
const TAMANHO_PULAR := Vector2(180, 80)
const MARGEM := 24.0
const LARGURA_TEXTO := 900.0
const COR_FUNDO := Color("050407")
const COR_TEXTO := Color("FFF7E0")
const COR_SOMBRA := Color("1F1611")

## false nos testes: no fim, so emite terminou (sem trocar de cena) e o tempo so anda por passar().
var navegar := true
var tela := 0                 ## 0 a 5
var tempo_na_tela := 0.0      ## s desde que a tela atual apareceu
var pausada := false          ## sem foco (Alt+Tab, segundo plano): o tempo para
var acabou := false
var frase: Label
var botao_pular: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_montar()
	if navegar:
		get_tree().quit_on_go_back = false  # o Voltar do Android nao fecha o jogo aqui
		Telas.parar_musica()
	else:
		set_process(false)
	_mostrar()


func _exit_tree() -> void:
	if navegar:
		get_tree().quit_on_go_back = true


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			pausada = true
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			pausada = false
		# NOTIFICATION_WM_GO_BACK_REQUEST: de proposito, nada


func _process(delta: float) -> void:
	passar(delta)


## Anda o tempo da abertura (parado sem foco; cada passo conta no maximo PASSO_MAXIMO).
## No fim da tela vai para a proxima; no fim da ultima, termina.
func passar(dt: float) -> void:
	if acabou or pausada:
		return
	tempo_na_tela += minf(dt, PASSO_MAXIMO)
	if tempo_na_tela >= TEMPO_TELA - FOLGA:
		if tela + 1 >= FRASES.size():
			_terminar()
			return
		tela += 1
		tempo_na_tela = maxf(tempo_na_tela - TEMPO_TELA, 0.0)  # a sobra conta na tela nova
	_mostrar()


## Pular: vai direto para a tela de nome (uma vez so; o segundo toque nao faz nada).
func pular() -> void:
	_terminar()


func _terminar() -> void:
	if acabou:
		return
	acabou = true
	botao_pular.disabled = true
	terminou.emit()
	if navegar:
		Telas.terminou_abertura()


## Frase da tela atual, aparecendo e sumindo devagar.
func _mostrar() -> void:
	frase.text = FRASES[tela]
	var a := clampf(tempo_na_tela / TEMPO_FADE, 0.0, 1.0)
	a = minf(a, clampf((TEMPO_TELA - tempo_na_tela) / TEMPO_FADE, 0.0, 1.0))
	frase.modulate.a = a


func _montar() -> void:
	var fundo := ColorRect.new()
	fundo.color = COR_FUNDO
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	frase = Label.new()
	frase.name = "Frase"
	frase.add_theme_font_override("font", FONTE)
	frase.add_theme_font_size_override("font_size", 36)
	frase.add_theme_color_override("font_color", COR_TEXTO)
	frase.add_theme_color_override("font_shadow_color", COR_SOMBRA)
	frase.add_theme_constant_override("shadow_offset_x", 3)
	frase.add_theme_constant_override("shadow_offset_y", 3)
	frase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frase.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frase.set_anchors_preset(Control.PRESET_CENTER)
	frase.offset_left = -LARGURA_TEXTO / 2.0
	frase.offset_right = LARGURA_TEXTO / 2.0
	frase.offset_top = -160.0
	frase.offset_bottom = 160.0
	add_child(frase)
	botao_pular = Button.new()
	botao_pular.name = "Pular"
	botao_pular.text = TEXTO_PULAR
	botao_pular.focus_mode = Control.FOCUS_NONE
	Estilo.aplicar_ouro(botao_pular)
	botao_pular.add_theme_font_override("font", FONTE)
	botao_pular.add_theme_font_size_override("font_size", 24)
	botao_pular.anchor_left = 1.0
	botao_pular.anchor_right = 1.0
	botao_pular.anchor_top = 1.0
	botao_pular.anchor_bottom = 1.0
	botao_pular.offset_left = -MARGEM - TAMANHO_PULAR.x
	botao_pular.offset_right = -MARGEM
	botao_pular.offset_top = -MARGEM - TAMANHO_PULAR.y
	botao_pular.offset_bottom = -MARGEM
	botao_pular.pressed.connect(pular)
	add_child(botao_pular)
