extends RefCounted
## Testes da tela inicial: itens com e sem save, Continuar (save antigo passa pela tela de
## status uma vez e a base fica igual), Novo jogo (pergunta, Cancelar nao mexe, Apagar guarda
## save.anterior.json), save estragado, Opcoes, Sair e tela cheia so no PC, Voltar do
## Android, versao no canto e vida cheia ao terminar a criacao.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Deixa a partida como achou.

const CENA := preload("res://inicio/tela_inicial.tscn")
const Opcoes := preload("res://inicio/opcoes.gd")
const Status := preload("res://personagem/status.gd")
const CAMINHO_OPCOES := "user://opcoes_teste.cfg"

var r
var jogo: Node
var mapa: Node
var save: Node
var tela: Control
var camada: CanvasLayer
var saidas := 0
var idas := []


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	var guardado: Dictionary = jogo.exportar_estado()
	var opcoes_antes: String = Opcoes.caminho
	Opcoes.caminho = CAMINHO_OPCOES
	DirAccess.remove_absolute(CAMINHO_OPCOES)
	camada = CanvasLayer.new()
	camada.layer = 90
	r.root.add_child(camada)

	r.checar("a tela inicial abre o jogo (cena principal)", ProjectSettings.get_setting("application/run/main_scene")
		== "res://inicio/tela_inicial.tscn")
	r.checar("nome exibido Hollowstone; o nome do projeto (pasta do save) nao muda", Telas.NOME_EXIBIDO == "Hollowstone"
		and ProjectSettings.get_setting("application/config/name") == "Jogo Isometrico Medieval")
	await _sem_save()
	await _com_save_continuar()
	await _novo_jogo_com_save()
	await _save_estragado()
	await _opcoes_sair_voltar()

	if tela:
		tela.queue_free()
	camada.queue_free()
	await r.process_frame
	Opcoes.caminho = opcoes_antes
	DirAccess.remove_absolute(CAMINHO_OPCOES)
	DirAccess.remove_absolute(save.caminho_anterior())
	save.bloqueado = false
	jogo.aplicar_estado(guardado)
	save.salvar()
	save.estado_carga = "ok"
	for n in mapa.objetos.get_children():
		if n.has_meta("id_unico"):
			for k in jogo.construcoes:
				if k.id_unico == n.get_meta("id_unico"):
					n.dados = k
					n.barra.dados = k
	mapa._aplicar_modo(jogo.modo_camera)


# ---------------------------------------------------------------- ajudantes

## Monta a tela de novo (o menu depende do save carregado).
func _nova_tela(celular := false) -> void:
	if tela:
		tela.queue_free()
		await r.process_frame
	tela = CENA.instantiate()
	tela.navegar = false
	tela.eh_celular = celular
	tela.pedir_saida = func(): saidas += 1
	tela.foi_para.connect(func(c, d): idas.append([c, d]))
	camada.add_child(tela)
	await r.process_frame


func _escrever(texto: String) -> void:
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(texto)
	f.close()


## Grava uma partida com recursos marcados e status por escolher (save antigo).
func _partida_salva(ouro: int) -> String:
	jogo.novo_jogo()
	jogo.recursos.ouro = ouro
	save.bloqueado = false
	save.salvar()
	return FileAccess.get_file_as_string(save.caminho)


func _visiveis() -> Array:
	return ["continuar", "novo", "opcoes", "sair"].filter(func(k): return tela.itens[k].visible)


# ---------------------------------------------------------------- testes

func _sem_save() -> void:
	DirAccess.remove_absolute(save.caminho)
	save.carregar()
	await _nova_tela()
	r.checar("sem save: Novo jogo, Opcoes e Sair (no PC); sem Continuar; tocha no Novo jogo",
		_visiveis() == ["novo", "opcoes", "sair"] and tela.marcado == "novo")
	idas.clear()
	tela.itens.novo.pressed.emit()
	r.checar("sem save: Novo jogo vai direto para a criacao (status e depois a base), sem perguntar",
		idas == [["status", "base"]] and not tela.painel_confirmar.visible and jogo.construcoes.size() == 2)
	r.checar("versao do jogo no canto", tela.versao.text == "v" + str(ProjectSettings.get_setting("application/config/version")))


func _com_save_continuar() -> void:
	_partida_salva(777)
	save.carregar()
	await _nova_tela()
	r.checar("com save: Continuar aparece primeiro, com a tocha", _visiveis() == ["continuar", "novo", "opcoes", "sair"]
		and tela.marcado == "continuar" and tela.chama.get_parent() == tela.itens.continuar.get_child(0))
	var base_antes: Dictionary = jogo.exportar_estado()
	idas.clear()
	tela.itens.continuar.pressed.emit()
	r.checar("Continuar com save antigo (status por escolher): passa pela tela de status e volta para a cena salva",
		idas == [["status", "base"]])
	# a tela de status termina: status escolhidos, vida cheia com o Vigor, grava
	var st := Status.iniciais()
	st.vigor = 6
	st.forca = 6
	st.agilidade = 3
	jogo.definir_status(st)
	jogo.heroi.vida = 40
	var destino: String = Telas.fim_status()
	r.checar("fim da criacao enche a vida com o Vigor novo (Vigor 6 = 130) e grava", destino == "base"
		and jogo.heroi.vida == 130 and not save.tem_mudanca())
	var depois: Dictionary = jogo.exportar_estado()
	var iguais := true
	for k in ["recursos", "construcoes", "removidos", "fila", "exercito", "cena_atual", "proximo_id"]:
		if JSON.stringify(depois[k]) != JSON.stringify(base_antes[k]):
			iguais = false
	r.checar("a base fica igual depois da tela de status (recursos, construcoes, fila...)", iguais
		and jogo.recursos.ouro == 777)
	save.carregar()
	idas.clear()
	tela.continuar()
	r.checar("Continuar de novo: vai direto para a base (a tela de status so uma vez)", idas == [["base", ""]])
	jogo.cena_atual = "rua"
	idas.clear()
	tela.continuar()
	r.checar("partida salva na rua: Continuar vai para a rua", idas == [["rua", ""]])
	jogo.cena_atual = "base"


func _novo_jogo_com_save() -> void:
	var texto := _partida_salva(555)
	save.carregar()
	await _nova_tela()
	idas.clear()
	tela.itens.novo.pressed.emit()
	r.checar("com save: Novo jogo pergunta \"Começar de novo apaga o seu reino atual. Tem certeza?\"",
		tela.painel_confirmar.visible and idas.is_empty())
	tela.painel_confirmar.find_child("Cancelar", true, false).pressed.emit()
	r.checar("Cancelar: fecha a pergunta e nao mexe no save nem na partida", not tela.painel_confirmar.visible
		and FileAccess.get_file_as_string(save.caminho) == texto and jogo.recursos.ouro == 555 and idas.is_empty())
	tela.novo_jogo()
	var apagar: Button = tela.painel_confirmar.find_child("Apagar", true, false)
	apagar.pressed.emit()
	apagar.pressed.emit()  # toque duplo
	r.checar("Apagar: guarda save.anterior.json, apaga o save e comeca do zero (uma vez so)",
		FileAccess.get_file_as_string(save.caminho_anterior()) == texto and not FileAccess.file_exists(save.caminho)
		and jogo.recursos.ouro == jogo.RECURSOS_INICIAIS.ouro and idas == [["status", "base"]])


func _save_estragado() -> void:
	_escrever("{ isto nao e um save")
	save.carregar()
	await _nova_tela()
	r.checar("save estragado: o Continuar some", not tela.itens.continuar.visible and save.estado_carga == "recusado")
	idas.clear()
	tela.novo_jogo()
	r.checar("save estragado: Novo jogo pergunta antes de apagar (o arquivo continua no aparelho)",
		tela.painel_confirmar.visible and FileAccess.file_exists(save.caminho) and idas.is_empty())
	tela.confirmar_apagar()
	r.checar("depois do Apagar a gravacao volta a funcionar", not save.bloqueado and save.salvar())


func _opcoes_sair_voltar() -> void:
	await _nova_tela()
	tela.abrir_opcoes()
	tela.slider_musica.value = 30
	tela.slider_efeitos.value = 0
	tela.caixa_tela_cheia.button_pressed = true
	var d := Opcoes.carregar()
	var musica_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Opcoes.CANAL_MUSICA))
	r.checar("Opcoes: volumes e tela cheia ficam no arquivo de opcoes (fora do save)", is_equal_approx(d.musica, 0.3)
		and is_equal_approx(d.efeitos, 0.0) and d.tela_cheia and FileAccess.file_exists(CAMINHO_OPCOES))
	r.checar("Opcoes: o volume vale no canal Musica e efeitos em 0 ficam mudos",
		is_equal_approx(musica_db, linear_to_db(0.3))
		and AudioServer.is_bus_mute(AudioServer.get_bus_index(Opcoes.CANAL_EFEITOS)))
	tela.fechar_opcoes()
	tela.abrir_opcoes()
	r.checar("Opcoes: ao abrir de novo mostra o que foi salvo", is_equal_approx(tela.slider_musica.value, 30.0)
		and tela.caixa_tela_cheia.button_pressed)
	Opcoes.salvar(Opcoes.PADRAO)
	Opcoes.aplicar(Opcoes.PADRAO, true)

	# Voltar do Android: fecha o painel aberto; sem painel, fecha o jogo
	saidas = 0
	tela.voltar()
	r.checar("Voltar com Opcoes aberta: so fecha o painel", not tela.painel_opcoes.visible and saidas == 0)
	tela.novo_jogo()  # sem save agora? se houver, abre a pergunta
	if tela.painel_confirmar.visible:
		tela.voltar()
		r.checar("Voltar com a pergunta de apagar aberta: so fecha a pergunta", not tela.painel_confirmar.visible
			and saidas == 0)
	idas.clear()
	tela.voltar()
	r.checar("Voltar sem painel: fecha o jogo", saidas == 1)

	# Sair e tela cheia: so no PC
	saidas = 0
	tela.itens.sair.pressed.emit()
	r.checar("PC: Sair fecha o jogo e a opcao Tela cheia aparece", saidas == 1 and tela.caixa_tela_cheia.visible)
	await _nova_tela(true)
	saidas = 0
	tela.sair()
	r.checar("celular: sem Sair e sem Tela cheia (o Voltar fecha)", not tela.itens.sair.visible
		and not tela.caixa_tela_cheia.visible and saidas == 0)
