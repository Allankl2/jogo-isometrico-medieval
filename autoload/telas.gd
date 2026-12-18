extends CanvasLayer
## Autoload "Telas": toda troca de cena passa por aqui. Avisa o Jogo, grava, mostra
## "Carregando...", carrega a cena nova em segundo plano e troca.
## Tambem abre a cena salva quando o jogo comeca numa partida que estava na rua.

signal cena_trocada(nome: String)

const CENAS := {"base": "res://base/base.tscn", "rua": "res://rua/rua.tscn"}

var trocando := false  ## true do pedido ate a cena nova entrar

var _nome := ""
var _caminho := ""
var _abertura_feita := false  ## a primeira cena do jogo ja foi conferida
var _tela: Control


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tela = ColorRect.new()
	_tela.color = Color(0.08, 0.06, 0.06, 1.0)
	_tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tela.mouse_filter = Control.MOUSE_FILTER_STOP  # nada de toque no jogo enquanto carrega
	var texto := Label.new()
	texto.text = "Carregando…"
	texto.theme = preload("res://ui/tema.tres")
	texto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tela.add_child(texto)
	add_child(_tela)
	_tela.hide()
	set_process(false)


## Vai para a cena "nome" ("base" ou "rua"). entrada = "ponte": atravessou a ponte (o
## Jogo poe o heroi na chegada e, na base, deposita o saque) e grava antes de sair.
## entrada = "desmaio": o heroi desmaiou na rua (perde o saque, vida cheia) e grava.
## entrada = "salvo": so abre a cena da partida salva. Devolve false se ja estiver
## trocando ou se a cena nao existir.
func ir_para(nome: String, entrada := "ponte") -> bool:
	if trocando or not CENAS.has(nome):
		return false
	trocando = true
	if entrada == "ponte":
		Jogo.entrar_pela_ponte(nome)
		Save.salvar_agora()
	elif entrada == "desmaio":
		Jogo.voltar_desmaiado()
		Save.salvar_agora()
	_nome = nome
	_caminho = CENAS[nome]
	_tela.show()
	if ResourceLoader.load_threaded_request(_caminho) != OK:
		push_warning("Telas: nao consegui pedir %s" % _caminho)
	set_process(true)
	return true


## Chamado pelo mapa ao abrir: se for a primeira cena do jogo e a partida salva estiver
## em outra, pede a troca e devolve true (o mapa nao precisa se montar).
func abrir_cena_salva(nome_do_mapa: String) -> bool:
	if _abertura_feita:
		return false
	_abertura_feita = true
	if Jogo.cena_atual == nome_do_mapa or not CENAS.has(Jogo.cena_atual):
		return false
	return ir_para(Jogo.cena_atual, "salvo")


func _process(_delta: float) -> void:
	var estado := ResourceLoader.load_threaded_get_status(_caminho)
	if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	set_process(false)
	var cena: PackedScene
	if estado == ResourceLoader.THREAD_LOAD_LOADED:
		cena = ResourceLoader.load_threaded_get(_caminho)
	else:
		push_warning("Telas: carregamento de %s falhou; carregando direto" % _caminho)
		cena = load(_caminho)
	get_tree().change_scene_to_packed(cena)
	await get_tree().scene_changed
	_tela.hide()
	trocando = false
	cena_trocada.emit(_nome)
