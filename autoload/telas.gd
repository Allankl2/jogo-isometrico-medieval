extends CanvasLayer
## Autoload "Telas": toda troca de cena passa por aqui. Avisa o Jogo, grava, mostra
## "Carregando...", carrega a cena nova em segundo plano e troca. Indo para a rua, tambem
## gera os dados do mundo (mundo/gerador_mundo.gd) numa thread, ao mesmo tempo: a tela
## continua desenhando o "Carregando..." e a rua abre so montando os pedacos (lote M2).
## Indo para o mundo grande (lote M5d, so com a chave ligada), o mesmo com o gerador do
## mundo grande (mundo/mundo_grande.gd).
## Tambem guarda o caminho da criacao do personagem (tela de status, abertura e nome)
## e o tocador da musica, que nao some ao trocar de cena.

signal cena_trocada(nome: String)

const CENAS := {"base": "res://base/base.tscn", "rua": "res://rua/rua.tscn",
	"inicio": "res://inicio/tela_inicial.tscn", "status": "res://personagem/tela_status.tscn",
	"abertura": "res://personagem/tela_abertura.tscn", "nome": "res://personagem/tela_nome.tscn"}
const Opcoes := preload("res://inicio/opcoes.gd")
const NOME_EXIBIDO := "Hollowstone"   ## titulo da janela (o nome do projeto nao muda: e a pasta do save)
## Medidor de lag (lote M0): so liga no APK de teste, cujo export ("Android medidor") tem
## esta marca e leva a pasta medidor/. O export normal nao tem a marca nem a pasta.
const MARCA_MEDIDOR := "medidor"
const CAMINHO_MEDIDOR := "res://medidor/medidor.gd"
const GeradorMundo := preload("res://mundo/gerador_mundo.gd")
## Mundo grande (lote M5d; a chave Jogo.mundo_grande ligada desde o M5h2): a cena so existe
## com a chave ligada; o mundo de 192x192 sai do gerador do M5b, numa thread, como o da rua.
const MundoGrande := preload("res://mundo/mundo_grande.gd")
const Fundacao := preload("res://mundo/fundacao.gd")
const CAMINHO_MUNDO := "res://mundo/mundo.tscn"
## Lote M5h1: a vila antiga indo para o mundo (carregada so na hora, quando a marca pede).
const CAMINHO_VILA_ANTIGA := "res://mundo/vila_antiga.gd"
const CHAVE_GRANDE := -1  ## no lugar do lado em pedacos, na chave do mundo grande

var trocando := false  ## true do pedido ate a cena nova entrar
## Cenas a mais, {nome: caminho}, que so o APK de teste registra (o medidor poe a cena de
## teste da visao de cima, lote T3). No jogo normal fica vazio.
var cenas_extras := {}

var _nome := ""
var _caminho := ""
var _abertura_feita := false  ## a primeira cena do jogo ja foi conferida
var _tela: Control
var _destino_criacao := "base"  ## para onde vai quando a criacao do personagem termina
## Novo jogo esperando o Comecar da tela de nome: so entao o save antigo e apagado
## (guardando save.anterior.json). Voltar e fechar o jogo antes disso deixam o save antigo intacto.
var novo_pendente := false
## true quando o ultimo Comecar de um Novo jogo parou porque a copia save.anterior.json nao saiu
## inteira (lote M5h1): o save antigo fica e a tela de nome avisa.
var sem_copia_anterior := false
## true do comeco da criacao (tela de status) ate o Comecar ou a desistencia.
var criando := false
## Status do Seguir da tela de status, guardados ate o Comecar (nada grava antes).
var status_escolhido := {}
## Save com os status ja escolhidos e sem nome (P3): so a tela de nome, sem status e sem abertura.
var so_nome := false
## Musica da tela inicial e da criacao (para na abertura). Sem arquivo ainda: fica em silencio.
var musica: AudioStreamPlayer
## Ultimo mundo gerado (fica na memoria: voltar para a rua nao gera de novo) e a tarefa da
## thread que gera, -1 quando nenhuma. So a thread escreve _gerado; so este no le, depois
## de esperar a tarefa.
var _mundo: RefCounted
var _mundo_chave := []        ## [semente, lado em pedacos] do _mundo
var _tarefa_mundo := -1
var _gerado: RefCounted
var _chave_gerando := []
var thread_do_ultimo_mundo := 0  ## em que thread o ultimo mundo foi gerado (os testes conferem)


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	ligar_medidor()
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


## Liga o medidor de lag se este e o APK de teste (marca "medidor" e a pasta presente).
## Devolve o no do medidor ou null (jogo normal, PC e testes: sempre null). Fica na raiz
## (pai = null) e passa por todas as cenas.
func ligar_medidor(pai: Node = null) -> Node:
	if not OS.has_feature(MARCA_MEDIDOR) or not ResourceLoader.exists(CAMINHO_MEDIDOR):
		return null
	var m: Node = load(CAMINHO_MEDIDOR).new()
	m.name = "Medidor"
	(pai if pai != null else get_tree().root).add_child.call_deferred(m)
	return m


## Vai para a cena "nome" ("base", "rua" ou, com a chave ligada, "mundo"). entrada =
## "ponte": atravessou a ponte (o Jogo poe o heroi na chegada e, na base, deposita o saque)
## e grava antes de sair. entrada = "desmaio": o heroi desmaiou na rua (perde o saque, vida
## cheia) e grava. entrada = "desmaio_mundo": desmaiou no mundo antes de fundar (acorda no
## mesmo lugar, vida cheia, com o saque) e grava. entrada = "desmaio_vila" (lote M5g):
## desmaiou no mundo com a vila (acorda ao lado da torre, vida cheia, sem o saque) e grava.
## entrada = "salvo": so abre a cena da
## partida salva. Devolve false se ja estiver trocando ou se a cena nao existir.
func ir_para(nome: String, entrada := "ponte") -> bool:
	if trocando or not existe(nome):
		return false
	trocando = true
	if entrada == "ponte":
		Jogo.entrar_pela_ponte(nome)
		Save.salvar_agora()
	elif entrada == "desmaio":
		Jogo.voltar_desmaiado()
		Save.salvar_agora()
	elif entrada == "desmaio_mundo":
		Jogo.acordar_no_mundo()
		Save.salvar_agora()
	elif entrada == "desmaio_vila":
		Jogo.acordar_na_vila()
		Save.salvar_agora()
	_nome = nome
	_caminho = caminho_da_cena(nome)
	_tela.show()
	if nome == "rua":
		preparar_mundo(Jogo.semente_rua, Jogo.MapaRua.lado_pedacos())
	elif nome == Jogo.CENA_MUNDO:
		preparar_mundo_grande(Jogo.semente_mundo)
	if ResourceLoader.load_threaded_request(_caminho) != OK:
		push_warning("Telas: nao consegui pedir %s" % _caminho)
	set_process(true)
	return true


## true se a cena existe: as de CENAS, as extras do APK de teste e, so com a chave do mundo
## grande ligada, o mundo (lote M5d).
func existe(nome: String) -> bool:
	return CENAS.has(nome) or cenas_extras.has(nome) or (nome == Jogo.CENA_MUNDO and Jogo.mundo_grande)


## Arquivo da cena ("" se ela nao existe).
func caminho_da_cena(nome: String) -> String:
	if not existe(nome):
		return ""
	return CAMINHO_MUNDO if nome == Jogo.CENA_MUNDO else CENAS.get(nome, cenas_extras.get(nome, ""))


## Para onde a criacao do personagem leva no fim: "destino" se a cena existe (senao a base);
## num Novo jogo com a chave do mundo grande ligada, o mundo (lote M5d: ainda sem vila).
func destino_da_criacao(destino: String, novo: bool) -> String:
	if novo and Jogo.mundo_grande:
		return Jogo.CENA_MUNDO
	return destino if existe(destino) else "base"


## Para onde o Continuar leva, com "destino" a cena da partida salva (lote M5h1): com a chave
## do mundo grande ligada, um save na base ou na rua abre o mundo (la a vila antiga muda de
## lugar, se a marca Jogo.mudar_para_mundo pede). Desligada, o proprio destino.
func destino_do_continuar(destino: String) -> String:
	if Jogo.mundo_grande and destino in Jogo.CENAS:
		return Jogo.CENA_MUNDO
	return destino


## Lote M5h1: com os dados do mundo prontos e antes de abrir a cena, leva a vila antiga para o
## mundo (mundo/vila_antiga.gd). true se gravou; false deixa tudo como era.
func levar_vila_antiga() -> bool:
	return load(CAMINHO_VILA_ANTIGA).levar(mundo_grande_de(Jogo.semente_mundo))


## A tela inicial abre o jogo: a partida salva so e aberta pelo Continuar (o mapa nao
## redireciona mais sozinho).
func marcar_abertura() -> void:
	_abertura_feita = true


## Comeca (ou retoma) a criacao do personagem: tela de status; ao terminar, vai para
## "destino". novo = true (Novo jogo): status -> abertura -> nome, e o save antigo so e
## apagado no Comecar da tela de nome. Save antigo (novo = false): status -> nome, sem abertura.
func comecar_criacao(destino: String, novo := false) -> bool:
	_destino_criacao = destino_da_criacao(destino, novo)
	novo_pendente = novo
	status_escolhido = {}
	criando = true
	so_nome = false
	return ir_para("status", "salvo")


## Save com os status ja escolhidos e sem nome (o do P3): so a tela de nome, uma vez. Os
## status ficam os que ele tinha; no Comecar so o nome e gravado (a base fica inteira).
func comecar_nome(destino: String) -> bool:
	_destino_criacao = destino_da_criacao(destino, false)
	novo_pendente = false
	status_escolhido = Jogo.personagem.get("status", {}).duplicate()
	criando = true
	so_nome = true
	return ir_para("nome", "salvo")


## Seguir da tela de status: so guarda os status escolhidos (nada muda no Jogo nem no save
## ate o Comecar). Devolve a proxima cena: "abertura" num Novo jogo, "nome" no save antigo.
func concluir_status(status: Dictionary) -> String:
	status_escolhido = status.duplicate()
	return "abertura" if novo_pendente else "nome"


## Chamado pela tela de status quando ela e a cena aberta: segue a criacao.
func terminou_status(status: Dictionary) -> void:
	ir_para(concluir_status(status), "salvo")


## A abertura terminou (ou o jogador tocou Pular): vai para a tela de nome. Uma vez so: um
## segundo pedido durante a troca nao faz nada (devolve false).
func terminou_abertura() -> bool:
	return ir_para("nome", "salvo")


## Comecar da tela de nome: agora sim, num Novo jogo, apaga o save antigo (guardando
## save.anterior.json) e comeca do zero; grava os status e o nome, marca o personagem como
## criado, enche a vida (com o Vigor novo) e grava. Devolve para onde ir ("" se o nome ou os
## status nao servem, e nada muda).
func concluir_nome(nome: String) -> String:
	if not Jogo.Nome.valido(nome) or not Jogo.Status.validos(status_escolhido):
		return ""
	sem_copia_anterior = novo_pendente and not Save.copiar_anterior()
	if sem_copia_anterior:
		return ""  # lote M5h1: a copia save.anterior.json nao saiu inteira: nada apaga nem grava
	if novo_pendente:
		Save.apagar_e_recomecar()
		novo_pendente = false
	Jogo.concluir_personagem(nome, status_escolhido)
	if not so_nome:
		Jogo.curar_heroi()  # status novos: vida cheia com o Vigor novo
	Save.salvar_agora()
	status_escolhido = {}
	criando = false
	so_nome = false
	return _destino_criacao


## Chamado pela tela de nome (Comecar): conclui e vai para o jogo.
func comecou(nome: String) -> bool:
	var destino := concluir_nome(nome)
	return destino != "" and ir_para(destino, "salvo")


## Status para a tela de status mostrar ao abrir: os ja escolhidos nesta criacao (voltou da
## tela de nome); senao, num save antigo, os que ele ja tinha; senao, tudo em 1.
func status_para_mostrar() -> Dictionary:
	if criando and Jogo.Status.validos(status_escolhido):
		return status_escolhido.duplicate()
	if criando and not novo_pendente and Jogo.Status.validos(Jogo.personagem.get("status", {})):
		return Jogo.personagem.status.duplicate()
	return Jogo.Status.iniciais()


## Desiste da criacao: o Novo jogo pendente e cancelado (o save antigo fica como estava).
func desistir_criacao() -> void:
	novo_pendente = false
	status_escolhido = {}
	criando = false
	so_nome = false


## Voltar da tela de status: desiste e volta ao inicio, sem mexer no save.
func voltar_da_criacao() -> void:
	desistir_criacao()
	ir_para("inicio", "salvo")


## Voltar da tela de nome: volta um passo (tela de status, com os status ja escolhidos); so
## com a tela de nome (save do P3), volta a tela inicial. Nada e apagado nem gravado.
func voltar_do_nome() -> bool:
	if so_nome:
		desistir_criacao()
		return ir_para("inicio", "salvo")
	return ir_para("status", "salvo")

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
	if Jogo.cena_atual == nome_do_mapa or not existe(Jogo.cena_atual):
		return false
	return ir_para(Jogo.cena_atual, "salvo")


# ---------------------------------------------------------------- mundo da rua

## Comeca a gerar o mundo numa thread (sem travar a tela). Ja pronto ou ja gerando o
## mesmo: nada. Devolve logo.
func preparar_mundo(semente: int, lado_pedacos: int) -> void:
	var chave := [semente, lado_pedacos]
	if _mundo_chave == chave or (_tarefa_mundo != -1 and _chave_gerando == chave):
		return
	_esperar_tarefa()  # outro mundo gerando: termina antes (nao acontece no jogo)
	_chave_gerando = chave
	_tarefa_mundo = WorkerThreadPool.add_task(_gerar_na_thread.bind(semente, lado_pedacos), false, "mundo")


## true se nao ha mundo sendo gerado.
func mundo_pronto() -> bool:
	return _tarefa_mundo == -1 or WorkerThreadPool.is_task_completed(_tarefa_mundo)


## Dados do mundo da rua dessa semente. Se o Telas ja gerou (ou esta gerando), usa; senao
## gera agora (so quando a rua abre sem passar pelo Telas, como nas previas).
func mundo_da_rua(semente: int, lado_pedacos: int) -> RefCounted:
	_esperar_tarefa()
	var chave := [semente, lado_pedacos]
	if _mundo_chave != chave:
		_mundo = _gerar(semente, lado_pedacos)
		_mundo_chave = chave
		thread_do_ultimo_mundo = OS.get_thread_caller_id()
	return _mundo


## Mundo da rua: a ponte na linha da rua normal (a rua maior do APK de teste tambem).
static func _gerar(semente: int, lado_pedacos: int) -> RefCounted:
	return GeradorMundo.gerar(semente, lado_pedacos, false, Rect2i(), Jogo.MapaRua.LINHA_PONTE)


func _gerar_na_thread(semente: int, lado_pedacos: int) -> void:
	_gerado = _gerar(semente, lado_pedacos)
	thread_do_ultimo_mundo = OS.get_thread_caller_id()


## Mundo grande (lote M5d): comeca a gerar numa thread, como o da rua (preparar_mundo). Ja
## pronto ou ja gerando o mesmo: nada. Devolve logo.
func preparar_mundo_grande(semente: int) -> void:
	var chave := [semente, CHAVE_GRANDE]
	if _mundo_chave == chave or (_tarefa_mundo != -1 and _chave_gerando == chave):
		return
	_esperar_tarefa()
	_chave_gerando = chave
	_tarefa_mundo = WorkerThreadPool.add_task(_gerar_grande_na_thread.bind(semente), false, "mundo grande")


## Dados do mundo grande dessa semente: o que o Telas ja gerou (ou esta gerando); senao gera
## agora (so quando a cena abre sem passar pelo Telas, como nos testes).
func mundo_grande_de(semente: int) -> RefCounted:
	_esperar_tarefa()
	var chave := [semente, CHAVE_GRANDE]
	if _mundo_chave != chave:
		_mundo = _gerar_grande(semente)
		_mundo_chave = chave
		thread_do_ultimo_mundo = OS.get_thread_caller_id()
	return _mundo


## Mundo grande com as tabelas da fundacao ja prontas (lote M5e: a previa de fundar nao pesa).
static func _gerar_grande(semente: int) -> RefCounted:
	var d: RefCounted = MundoGrande.gerar(semente)
	Fundacao.preparar_tabelas(d)
	return d


func _gerar_grande_na_thread(semente: int) -> void:
	_gerado = _gerar_grande(semente)
	thread_do_ultimo_mundo = OS.get_thread_caller_id()


## Espera a tarefa (se houver) e guarda o mundo que ela gerou.
func _esperar_tarefa() -> void:
	if _tarefa_mundo == -1:
		return
	WorkerThreadPool.wait_for_task_completion(_tarefa_mundo)
	_tarefa_mundo = -1
	_mundo = _gerado
	_mundo_chave = _chave_gerando
	_gerado = null


func _exit_tree() -> void:
	_esperar_tarefa()  # fechar o jogo no meio da geracao: a thread termina antes


func _process(_delta: float) -> void:
	var estado := ResourceLoader.load_threaded_get_status(_caminho)
	if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS or not mundo_pronto():
		return
	set_process(false)
	var cena: PackedScene
	if _nome == Jogo.CENA_MUNDO and Jogo.mudar_para_mundo and not levar_vila_antiga():
		# a vila antiga nao mudou (nada gravou): abre a base antiga como era; tenta de novo no
		# proximo Continuar
		if estado == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(_caminho)
		_nome = "base"
		_caminho = CENAS["base"]
		cena = load(_caminho)
	elif estado == ResourceLoader.THREAD_LOAD_LOADED:
		cena = ResourceLoader.load_threaded_get(_caminho)
	else:
		push_warning("Telas: carregamento de %s falhou; carregando direto" % _caminho)
		cena = load(_caminho)
	get_tree().change_scene_to_packed(cena)
	await get_tree().scene_changed
	_tela.hide()
	trocando = false
	cena_trocada.emit(_nome)
