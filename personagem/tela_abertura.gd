extends Control
## Abertura (so no Novo jogo, depois da tela de status): o video da historia (recebido
## pronto, assets/video/abertura.ogv, 78 s), com botao Pular. No fim do video (ou no
## Pular) vai para a tela de nome, uma vez so.
## Se o arquivo do video faltar ou estiver estragado, mostra no lugar as 6 telas de texto
## (5 frases de uns 6 s e a tela preta do fim), sem travar.
## O video fica inteiro na tela, sem esticar nem cortar: em 1280x720 enche a tela; numa
## tela mais larga (1600x720) ficam faixas pretas nos lados. O som sai no canal "Master":
## so o volume do aparelho vale (decisao do Allan, 22/12/2026; as Opcoes nao mexem nele).
## Durante o video o Pular fica no canto de cima a direita, longe da legenda (gravada
## embaixo, no meio); nas telas de texto, no canto de baixo.
## Alt+Tab ou o celular em segundo plano pausam o video e o som (e o tempo das telas de
## texto); ao voltar, continua de onde parou. O Voltar do Android durante o video faz o mesmo
## que o Pular (abre o nome uma vez so); nas telas de texto nao faz nada.

signal terminou   ## a abertura acabou (fim do video, fim das telas ou Pular), uma vez so

const Estilo := preload("res://construir/estilo.gd")
const FONTE := preload("res://assets/ui/fontes/PixelifySans.ttf")
const VIDEO := "res://assets/video/abertura.ogv"
const PROPORCAO_VIDEO := 16.0 / 9.0
const CANAL_VIDEO := "Master"  ## volume do aparelho, sem as Opcoes
## Telas de texto (reserva, sem o video): 5 frases e a tela preta do fim (ele abre os olhos).
## Aprovadas pelo Allan (22/12/2026).
const FRASES: Array[String] = [
	"Existem muitos reinos além do nosso. Você nasceu num reino distante, numa família pobre.",
	"Seu pai e sua mãe foram condenados. A punição era deles, mas levaram você junto.",
	"Largaram vocês numa floresta perigosa, sem arma e sem nada.",
	"Todo mundo sabe: quem é largado ali quase nunca volta. A floresta é cheia de bichos.",
	"Tudo ficou escuro…",
	"",
]
const TEMPO_TELA := 6.0        ## s de cada tela de texto (provisorio)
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

## false nos testes: no fim, so emite terminou (sem trocar de cena) e o tempo das telas de
## texto so anda por passar(). O video toca sozinho do mesmo jeito.
var navegar := true
var caminho_video := VIDEO    ## os testes trocam (arquivo faltando ou estragado)
var modo := ""                ## "video" ou "texto" (reserva, sem o video)
var tela := 0                 ## telas de texto: 0 a 5
var tempo_na_tela := 0.0      ## telas de texto: s desde que a tela atual apareceu
var pausada := false          ## sem foco (Alt+Tab, segundo plano): video e tempo parados
var acabou := false
var frase: Label
var botao_pular: Button
var quadro: AspectRatioContainer  ## guarda a proporcao do video (faixas nos lados)
var video: VideoStreamPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_montar()
	if navegar:
		get_tree().quit_on_go_back = false  # o Voltar do Android nao fecha o jogo aqui
		Telas.parar_musica()
	else:
		set_process(false)
	_iniciar()


func _exit_tree() -> void:
	if navegar:
		get_tree().quit_on_go_back = true


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_pausar(true)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_pausar(false)
		NOTIFICATION_WM_GO_BACK_REQUEST:
			voltar()


## Voltar do Android: no video, o mesmo que o Pular (uma vez so, junto com ele tambem); nas
## telas de texto, nada (nao fecha o jogo nem pula telas).
func voltar() -> void:
	if modo == "video":
		pular()


func _process(delta: float) -> void:
	passar(delta)


## Toca o video; se o arquivo faltar ou nao for um video Theora que abre, usa as telas de texto.
func _iniciar() -> void:
	if arquivo_de_video_serve(caminho_video):
		var s := VideoStreamTheora.new()
		s.file = caminho_video
		video.stream = s
		video.play()
		if video.is_playing() and video.get_stream_length() > 0.0:
			modo = "video"
			quadro.show()
			frase.hide()
			_posicionar_pular(true)
			return
		video.stop()
		video.stream = null
	modo = "texto"
	quadro.hide()
	frase.show()
	_posicionar_pular(false)
	_mostrar()


## true se o arquivo existe e comeca como um video Ogg Theora (o resto a Godot confere ao abrir).
static func arquivo_de_video_serve(caminho: String) -> bool:
	if not FileAccess.file_exists(caminho):
		return false
	var f := FileAccess.open(caminho, FileAccess.READ)
	if f == null or f.get_length() < 64:
		return false
	var cabeca := f.get_buffer(64)
	return cabeca.slice(0, 4).get_string_from_ascii() == "OggS" and cabeca[28] == 0x80 \
		and cabeca.slice(29, 35).get_string_from_ascii() == "theora"


## Sem foco: para o video e o som (ou o tempo das telas de texto); com foco, continua.
func _pausar(p: bool) -> void:
	pausada = p
	if modo == "video" and not acabou:
		video.paused = p


## Telas de texto: anda o tempo (parado sem foco; cada passo conta no maximo PASSO_MAXIMO).
## No fim da tela vai para a proxima; no fim da ultima, termina. No modo video nao faz nada.
func passar(dt: float) -> void:
	if acabou or pausada or modo != "texto":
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
	if video.is_playing():
		video.stop()  # o som para junto
	terminou.emit()
	if navegar:
		Telas.terminou_abertura()


## Frase da tela de texto atual, aparecendo e sumindo devagar.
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
	quadro = AspectRatioContainer.new()
	quadro.name = "Quadro"
	quadro.ratio = PROPORCAO_VIDEO
	quadro.stretch_mode = AspectRatioContainer.STRETCH_FIT
	quadro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	quadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(quadro)
	video = VideoStreamPlayer.new()
	video.name = "Video"
	video.expand = true
	video.bus = CANAL_VIDEO
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.finished.connect(_terminar)
	quadro.add_child(video)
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
	botao_pular.offset_left = -MARGEM - TAMANHO_PULAR.x
	botao_pular.offset_right = -MARGEM
	_posicionar_pular(false)
	botao_pular.pressed.connect(pular)
	add_child(botao_pular)


## Pular no canto da direita: em cima (video, longe da legenda) ou embaixo (telas de texto).
func _posicionar_pular(em_cima: bool) -> void:
	botao_pular.anchor_top = 0.0 if em_cima else 1.0
	botao_pular.anchor_bottom = botao_pular.anchor_top
	botao_pular.offset_top = MARGEM if em_cima else -MARGEM - TAMANHO_PULAR.y
	botao_pular.offset_bottom = botao_pular.offset_top + TAMANHO_PULAR.y
