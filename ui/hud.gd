extends CanvasLayer
## HUD da base. Muda com o modo da camera (sinal Jogo.modo_camera_mudou):
## - chao: retrato e vida do heroi, botoes Tropas e Atacar, e "Subir na torre"
##   quando o mapa avisa que o heroi esta perto da torre (mostrar_subir).
## - torre: selo "Torre de comando", botoes Construir (abre a loja) e Descer.
## - rua (configurar_cena("rua")): retrato e vida, selo do saque (ouro juntado na rua,
##   vira ouro ao voltar pela ponte), bolinha de ataque, sem torre e sem os botoes da base.
## Nivel do castelo no canto de cima (so na base), como o GDD pede; atualiza com o
## estado e a cada segundo (a melhoria termina pelo relogio).
## Recursos no topo (atualizam na hora, pelo sinal Jogo.recursos_mudaram) e aviso de
## ataque embaixo deles. Os paineis e botoes estao no grupo "hud_bloqueia": a camera e
## o joystick ignoram toques que comecam neles.

signal construcao_escolhida(tipo: String)  ## escolheu na loja: o mapa comeca a posicionar
signal guardada_escolhida(id: int)  ## escolheu uma guardada na loja: o mapa poe de volta (lote C1)

const TEMPO_EM_BREVE := 1.2  ## s que o aviso "Em breve" fica na tela
const Loja := preload("res://construir/loja.gd")
const PainelQuartel := preload("res://quartel/painel_quartel.gd")
const TEXTO_NIVEL_CASTELO := "Castelo nível %d"

@onready var _valores := {
	"ouro": $Raiz/Topo/Linha/Ouro/Valor,
	"madeira": $Raiz/Topo/Linha/Madeira/Valor,
	"pedra": $Raiz/Topo/Linha/Pedra/Valor,
	"comida": $Raiz/Topo/Linha/Comida/Valor,
}

@onready var _raiz: Control = $Raiz
@onready var heroi_info: Control = $Raiz/Topo/Linha/Heroi
@onready var selo: Label = $Raiz/Topo/Linha/Selo
@onready var saque: Label = $Raiz/Topo/Linha/Saque
@onready var vida: ProgressBar = $Raiz/Topo/Linha/Heroi/Vida
@onready var construir: Button = $Raiz/Botoes/Construir
@onready var tropas: Button = $Raiz/Botoes/Tropas
@onready var atacar: Button = $Raiz/Botoes/Atacar
@onready var subir: Button = $Raiz/Subir
@onready var descer: Button = $Raiz/Descer
@onready var aviso: Label = $Raiz/Aviso
@onready var em_breve: Label = $Raiz/EmBreve
@onready var bolinha_ataque: Control = $Raiz/BolinhaAtaque  ## ui/bolinha_ataque.gd (rua)

var loja: PanelContainer  ## construir/loja.gd (criada aqui, dentro da Raiz)
var nivel_castelo: Label  ## selo "Castelo nível N" no topo (criado aqui)
var nome_heroi: Label  ## nome do heroi ao lado do retrato (criado aqui; some sem nome)
var painel_quartel: PanelContainer  ## quartel/painel_quartel.gd (botao Tropas e toque no quartel)
var _perto_torre := false
var _cena := "base"
var _tween_em_breve: Tween


func _ready() -> void:
	Jogo.recursos_mudaram.connect(_atualizar)
	Jogo.estado_mudou.connect(_atualizar_aviso)
	Jogo.estado_mudou.connect(_atualizar_heroi)
	Jogo.modo_camera_mudou.connect(_aplicar_modo)
	subir.pressed.connect(_ao_subir)
	descer.pressed.connect(_ao_descer)
	nivel_castelo = Label.new()
	nivel_castelo.name = "NivelCastelo"
	nivel_castelo.add_theme_stylebox_override("normal", selo.get_theme_stylebox("normal"))
	nivel_castelo.add_theme_color_override("font_color", selo.get_theme_color("font_color"))
	nivel_castelo.add_theme_constant_override("outline_size", 0)
	nivel_castelo.add_theme_font_size_override("font_size", selo.get_theme_font_size("font_size"))
	nivel_castelo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	saque.add_sibling(nivel_castelo)
	nome_heroi = Label.new()
	nome_heroi.name = "NomeHeroi"
	nome_heroi.add_theme_font_size_override("font_size", 18)
	nome_heroi.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heroi_info.add_child(nome_heroi)
	heroi_info.move_child(nome_heroi, 1)  # entre o retrato e a vida
	Jogo.estado_mudou.connect(_atualizar_nivel)
	Jogo.segundo_passou.connect(_atualizar_nivel)
	_atualizar_nivel()
	loja = Loja.new()
	loja.name = "Loja"
	_raiz.add_child(loja)
	construir.pressed.connect(loja.abrir)
	painel_quartel = PainelQuartel.new()
	painel_quartel.name = "PainelQuartel"
	_raiz.add_child(painel_quartel)
	tropas.pressed.connect(painel_quartel.abrir)
	loja.escolheu.connect(func(tipo: String): construcao_escolhida.emit(tipo))
	loja.escolheu_guardada.connect(func(id: int): guardada_escolhida.emit(id))
	_atualizar()
	_atualizar_aviso()
	_atualizar_heroi()
	_aplicar_modo(Jogo.modo_camera)
	get_viewport().size_changed.connect(_ajustar_area_segura)
	_ajustar_area_segura()


## O mapa diz em que cena o HUD esta ("base" ou "rua") e o HUD se arruma.
func configurar_cena(nome: String) -> void:
	_cena = nome
	_aplicar_modo(Jogo.modo_camera)


## true se a loja ou o painel do quartel esta aberto: enquanto isso o mapa nao reage a
## toque nem a segurar (nada de mover construcao por baixo do painel).
func painel_aberto() -> bool:
	return (loja != null and loja.visible) or (painel_quartel != null and painel_quartel.visible)


## O mapa chama quando o heroi chega perto da torre de comando ou se afasta.
func mostrar_subir(perto: bool) -> void:
	_perto_torre = perto
	subir.visible = perto and Jogo.modo_camera == "chao" and _cena == "base"


## Aviso rapido "Em breve" no meio da tela (funcoes que ainda nao existem).
func mostrar_em_breve() -> void:
	em_breve.modulate.a = 1.0
	em_breve.show()
	if _tween_em_breve:
		_tween_em_breve.kill()
	_tween_em_breve = create_tween()
	_tween_em_breve.tween_interval(TEMPO_EM_BREVE)
	_tween_em_breve.tween_property(em_breve, "modulate:a", 0.0, 0.3)
	_tween_em_breve.tween_callback(em_breve.hide)


func _aplicar_modo(modo: String) -> void:
	var na_base := _cena == "base"
	var no_chao := modo == "chao" or not na_base  # na rua nao ha torre
	heroi_info.visible = no_chao
	tropas.visible = no_chao and na_base
	atacar.visible = no_chao and na_base
	subir.visible = no_chao and na_base and _perto_torre
	selo.visible = not no_chao
	saque.visible = not na_base
	bolinha_ataque.visible = not na_base
	construir.visible = not no_chao
	if nivel_castelo:
		nivel_castelo.visible = na_base
	descer.visible = not no_chao
	em_breve.hide()
	if loja:
		loja.fechar()
	if painel_quartel:
		painel_quartel.fechar()


func _ao_subir() -> void:
	Jogo.mudar_modo_camera("torre")
	Save.salvar_agora()  # troca de modo e mudanca importante: grava na hora


func _ao_descer() -> void:
	Jogo.mudar_modo_camera("chao")
	Save.salvar_agora()


## A cada 2 batalhas a base e atacada: depois de 1 batalha, avisa que a proxima traz ataque.
func _atualizar_aviso() -> void:
	aviso.visible = Jogo.batalhas_desde_ataque >= 1


## Afasta a barra de cima e os botoes do recorte da camera / cantos arredondados
## do celular (DisplayServer.get_display_safe_area). Refeito ao girar a tela.
## No PC a "area segura" e a area sem a barra de tarefas, que nao tem a ver com a
## janela do jogo; por isso so vale no celular.
func _ajustar_area_segura() -> void:
	var m := Rect2()  # margens: position = esquerda/cima, size = direita/baixo
	if OS.has_feature("mobile"):
		var seguro := Rect2(DisplayServer.get_display_safe_area())
		var janela := Vector2(DisplayServer.window_get_size())
		var vista := get_viewport().get_visible_rect().size
		if seguro.size.x > 0 and janela.x > 0 and vista.x > 0:
			var escala := vista / janela  # pixels da tela -> coordenadas da HUD
			m.position = seguro.position * escala
			m.size = (janela - seguro.end) * escala
	_raiz.offset_left = maxf(m.position.x, 0.0)
	_raiz.offset_top = maxf(m.position.y, 0.0)
	_raiz.offset_right = -maxf(m.size.x, 0.0)
	_raiz.offset_bottom = -maxf(m.size.y, 0.0)


## Nome e vida do heroi ao lado do retrato e o saque no selo (rua).
func _atualizar_heroi() -> void:
	nome_heroi.text = Jogo.nome_heroi()
	nome_heroi.visible = nome_heroi.text != ""
	vida.max_value = Jogo.vida_maxima_heroi()
	vida.value = Jogo.heroi.get("vida", Jogo.vida_maxima_heroi())
	saque.text = "Saque: %d" % Jogo.saque_saida


func _atualizar_nivel() -> void:
	nivel_castelo.text = TEXTO_NIVEL_CASTELO % Jogo.nivel_castelo()


func _atualizar() -> void:
	for tipo in _valores:
		_valores[tipo].text = str(Jogo.recursos.get(tipo, 0))
