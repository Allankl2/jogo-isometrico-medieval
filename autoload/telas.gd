extends CanvasLayer
## Autoload "Telas": toda troca de cena passa por aqui. Avisa o Jogo, grava, mostra
## "Carregando...", carrega a cena nova em segundo plano e troca.
## Tambem guarda o caminho da criacao do personagem (tela de status e, no P4, abertura e nome)
## e o tocador da musica, que nao some ao trocar de cena.

signal cena_trocada(nome: String)

const CENAS := {"base": "res://base/base.tscn", "rua": "res://rua/rua.tscn",
	"inicio": "res://inicio/tela_inicial.tscn", "status": "res://personagem/tela_status.tscn"}
const Opcoes := preload("res://inicio/opcoes.gd")
const NOME_EXIBIDO := "Hollowstone"   ## titulo da janela (o nome do projeto nao muda: e a pasta do save)

var trocando := false  ## true do pedido ate a cena nova entrar

var _nome := ""
var _caminho := ""
var _abertura_feita := false  ## a primeira cena do jogo ja foi conferida
var _tela: Control
var _destino_criacao := "base"  ## para onde vai quando a criacao do personagem termina
## Novo jogo esperando o Seguir da tela de status: so entao o save antigo e apagado
## (guardando save.anterior.json). O Voltar desiste e o save antigo fica intacto.
var novo_pendente := false
## Musica da tela inicial e da criacao (para na abertura). Sem arquivo ainda: fica em silencio.
var musica: AudioStreamPlayer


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
	Opcoes.aplicar(Opcoes.carregar())
	musica = AudioStreamPlayer.new()
	musica.name = "Musica"
	musica.bus = Opcoes.CANAL_MUSICA
	add_child(musica)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title(NOME_EXIBIDO)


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


## A tela inicial abre o jogo: a partida salva so e aberta pelo Continuar (o mapa nao
## redireciona mais sozinho).
func marcar_abertura() -> void:
	_abertura_feita = true


## Comeca (ou retoma) a criacao do personagem: tela de status; ao terminar, vai para
## "destino". novo = true (Novo jogo): o save antigo so e apagado no Seguir.
func comecar_criacao(destino: String, novo := false) -> bool:
	_destino_criacao = destino if CENAS.has(destino) else "base"
	novo_pendente = novo
	return ir_para("status", "salvo")


## A tela de status terminou (Seguir): num Novo jogo, agora sim apaga o save antigo (com
## save.anterior.json) e comeca do zero; grava os status, enche a vida (com o Vigor novo)
## e grava. Devolve para onde ir.
func concluir_status(status: Dictionary) -> String:
	if novo_pendente:
		Save.apagar_e_recomecar()
		novo_pendente = false
	Jogo.definir_status(status)
	Jogo.curar_heroi()
	Save.salvar_agora()
	return _destino_criacao


## Chamado pela tela de status quando ela e a cena aberta: segue a criacao.
func terminou_status(status: Dictionary) -> void:
	ir_para(concluir_status(status), "salvo")


## Desiste da criacao: o Novo jogo pendente e cancelado (o save antigo fica como estava).
func desistir_criacao() -> void:
	novo_pendente = false


## Voltar da tela de status: desiste e volta ao inicio, sem mexer no save.
func voltar_da_criacao() -> void:
	desistir_criacao()
	ir_para("inicio", "salvo")


## Musica da tela inicial (sem arquivo ainda: nada toca).
func tocar_musica_inicio() -> void:
	if musica.stream != null and not musica.playing:
		musica.play()


func parar_musica() -> void:
	musica.stop()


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
