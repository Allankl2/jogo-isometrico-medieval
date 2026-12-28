extends RefCounted
## Testes da tela inicial: itens com e sem save, Continuar (save antigo passa pelas telas de
## status e de nome uma vez e a base fica igual), Novo jogo (pergunta, Cancelar nao mexe, Apagar guarda
## save.anterior.json), save estragado, Opcoes, Sair e tela cheia so no PC, Voltar do
## Android, versao no canto e vida cheia ao terminar a criacao. Desenho do castelo (lote
## inicio/castelo): fundo animado, degrades, titulo, fila do menu, lanterna, frase e versao, nas
## medidas pedidas, e tudo cabendo em 1280 e 1600, com e sem save, no PC e no celular.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Deixa a partida como achou.

const CENA := preload("res://inicio/tela_inicial.tscn")
const Opcoes := preload("res://inicio/opcoes.gd")
const Status := preload("res://personagem/status.gd")
const UiCabe := preload("res://testes/ui_cabe.gd")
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
	await _paineis_voltar_e_cabe()
	await _desenho_castelo()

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


func _status_validos() -> Dictionary:
	var st := Status.iniciais()
	st.vigor = 6
	st.forca = 6
	st.agilidade = 3
	return st


func _visiveis() -> Array:
	return ["continuar", "novo", "opcoes", "sair"].filter(func(k): return tela.itens[k].visible)


# ---------------------------------------------------------------- testes

func _sem_save() -> void:
	DirAccess.remove_absolute(save.caminho)
	save.carregar()
	await _nova_tela()
	r.checar("sem save: Novo jogo, Opcoes e Sair (no PC); sem Continuar; lanterna no Novo jogo",
		_visiveis() == ["novo", "opcoes", "sair"] and tela.marcado == "novo"
		and tela.lanterna.position.x == tela.itens.novo.position.x)
	idas.clear()
	tela.itens.novo.pressed.emit()
	r.checar("sem save: Novo jogo vai direto para a criacao (status e depois a base), sem perguntar",
		idas == [["status", "base"]] and not tela.painel_confirmar.visible and jogo.construcoes.size() == 2)
	r.checar("versao do jogo no canto", tela.versao.text == "v" + str(ProjectSettings.get_setting("application/config/version")))


func _com_save_continuar() -> void:
	_partida_salva(777)
	save.carregar()
	await _nova_tela()
	r.checar("com save: Continuar aparece primeiro, com a lanterna", _visiveis() == ["continuar", "novo", "opcoes", "sair"]
		and tela.marcado == "continuar" and tela.lanterna.visible
		and tela.lanterna.position.x == tela.itens.continuar.position.x)
	var base_antes: Dictionary = jogo.exportar_estado()
	idas.clear()
	tela.itens.continuar.pressed.emit()
	r.checar("Continuar com save antigo (sem criacao): passa pela tela de status e volta para a cena salva",
		idas == [["status", "base"]])
	# save antigo: Seguir na status -> tela de nome (sem abertura) -> Comecar
	var st := _status_validos()
	jogo.heroi.vida = 40
	Telas.novo_pendente = false
	Telas.criando = true
	var proxima: String = Telas.concluir_status(st)
	r.checar("save antigo: o Seguir da status vai para a tela de nome (sem abertura) e ainda nao grava",
		proxima == "nome" and jogo.status("vigor") == 1 and jogo.personagem.criado == false)
	var destino: String = Telas.concluir_nome("Ana")
	r.checar("fim da criacao (Comecar) enche a vida com o Vigor novo (Vigor 6 = 130), guarda o nome e grava",
		destino == "base" and jogo.heroi.vida == 130 and not save.tem_mudanca() and jogo.nome_heroi() == "Ana"
		and jogo.personagem.criado == true and not Telas.criando)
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
	r.checar("Continuar de novo: vai direto para a base (status e nome so uma vez)", idas == [["base", ""]])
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
	DirAccess.remove_absolute(save.caminho_anterior())
	apagar.pressed.emit()
	apagar.pressed.emit()  # toque duplo
	r.checar("Apagar so leva para a tela de status (uma vez); o save antigo continua intacto ate o Comecar",
		idas == [["status", "base"]] and tela.pediu_novo and FileAccess.get_file_as_string(save.caminho) == texto
		and not FileAccess.file_exists(save.caminho_anterior()) and jogo.recursos.ouro == 555)
	# Voltar da tela de status: desiste e nada muda
	Telas.novo_pendente = true
	Telas.criando = true
	Telas.desistir_criacao()
	r.checar("Voltar da tela de status: o save antigo fica intacto e a partida tambem", not Telas.novo_pendente
		and FileAccess.get_file_as_string(save.caminho) == texto and jogo.recursos.ouro == 555
		and not FileAccess.file_exists(save.caminho_anterior()))
	# Seguir na status: so guarda os status e vai para a abertura (nada apagado ainda)
	Telas.novo_pendente = true
	Telas.criando = true
	var proxima: String = Telas.concluir_status(_status_validos())
	r.checar("Seguir no Novo jogo: vai para a abertura e o save antigo continua intacto (nada apagado)",
		proxima == "abertura" and FileAccess.get_file_as_string(save.caminho) == texto
		and not FileAccess.file_exists(save.caminho_anterior()) and jogo.recursos.ouro == 555)
	r.checar("Comecar com nome que nao serve: nada apaga nem grava", Telas.concluir_nome(" ") == ""
		and FileAccess.get_file_as_string(save.caminho) == texto and Telas.novo_pendente)
	# Comecar na tela de nome: agora sim apaga (guardando save.anterior.json) e comeca do zero
	var destino: String = Telas.concluir_nome("Joana")
	var novo = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	r.checar("Comecar no Novo jogo: guarda save.anterior.json, comeca do zero com os status e o nome e grava",
		destino == "base" and FileAccess.get_file_as_string(save.caminho_anterior()) == texto
		and jogo.recursos.ouro == jogo.RECURSOS_INICIAIS.ouro and jogo.status("vigor") == 6 and jogo.heroi.vida == 130
		and novo is Dictionary and int(novo.recursos.ouro) == jogo.RECURSOS_INICIAIS.ouro and not Telas.novo_pendente
		and novo.personagem.nome == "Joana" and novo.personagem.criado == true)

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
	r.checar("save estragado + Apagar: ainda nao grava nada (so no Comecar da tela de nome)", save.bloqueado
		and FileAccess.get_file_as_string(save.caminho) == "{ isto nao e um save")
	Telas.novo_pendente = true
	Telas.criando = true
	Telas.concluir_status(_status_validos())
	r.checar("Seguir da status com save estragado: ainda nao grava", save.bloqueado
		and FileAccess.get_file_as_string(save.caminho) == "{ isto nao e um save")
	Telas.concluir_nome("Rui")
	r.checar("depois do Comecar a gravacao volta a funcionar (e o arquivo estragado fica no save.anterior.json)",
		not save.bloqueado and save.salvar() and FileAccess.get_file_as_string(save.caminho_anterior())
		== "{ isto nao e um save")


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
	r.checar("Opcoes: ao abrir de novo mostra o que foi salvo (\"Tela cheia: ligada\")",
		is_equal_approx(tela.slider_musica.value, 30.0) and tela.caixa_tela_cheia.button_pressed
		and tela.caixa_tela_cheia.text == "Tela cheia: ligada")
	idas.clear()
	tela.itens.novo.pressed.emit()
	r.checar("com um painel aberto, o menu atras dele nao responde", idas.is_empty()
		and not tela.painel_confirmar.visible)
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



## Botao Voltar nos paineis e tudo cabendo, nos dois tamanhos; Voltar que fecha o jogo grava
## antes (e nao grava nada se o save foi recusado).
func _paineis_voltar_e_cabe() -> void:
	await _nova_tela()
	tela.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for lado in [Vector2(1280, 720), Vector2(1600, 720)]:
		for caso in ["menu", "opcoes", "pergunta"]:
			tela.fechar_opcoes()
			tela.cancelar_apagar()
			tela.position = Vector2.ZERO
			tela.size = lado
			if caso == "opcoes":
				tela.abrir_opcoes()
			elif caso == "pergunta":
				tela._abrir(tela.painel_confirmar)
			await r.process_frame
			await r.process_frame
			tela._centralizar(tela.painel_opcoes if caso == "opcoes" else tela.painel_confirmar)
			await r.process_frame
			var p: Array = UiCabe.problemas(tela, Rect2(tela.global_position, lado))
			r.checar("tela inicial %dx%d (%s): tudo cabe e nenhum texto encosta na borda do botao" % [lado.x, lado.y, caso],
				p.is_empty(), str(p))
			r.checar("tela inicial %dx%d (%s): todo botao com area de toque de 80 px ou mais" % [lado.x, lado.y, caso],
				UiCabe.botoes_pequenos(tela).is_empty(), str(UiCabe.botoes_pequenos(tela)))
			var b: Button = tela.botao_voltar
			if caso == "menu":
				r.checar("tela inicial %dx%d sem painel: sem botao Voltar" % [lado.x, lado.y], not b.visible)
			else:
				var g: Rect2 = b.get_global_rect()
				r.checar("tela inicial %dx%d (%s): botao Voltar no canto de baixo a esquerda" % [lado.x, lado.y, caso],
					b.is_visible_in_tree() and is_equal_approx(g.position.x - tela.global_position.x, 24.0)
					and is_equal_approx(tela.global_position.y + lado.y - g.end.y, 24.0), str(g))
	# Voltar dos paineis: fecha o painel, nao mexe no save nem fecha o jogo
	var texto := _partida_salva(321)
	save.carregar()
	saidas = 0
	tela.cancelar_apagar()
	tela.fechar_opcoes()
	tela.abrir_opcoes()
	tela.botao_voltar.pressed.emit()
	r.checar("Voltar das Opcoes: fecha o painel e some", not tela.painel_opcoes.visible and not tela.botao_voltar.visible
		and saidas == 0 and FileAccess.get_file_as_string(save.caminho) == texto)
	tela.novo_jogo()
	tela.botao_voltar.pressed.emit()
	r.checar("Voltar da pergunta de apagar: fecha a pergunta e o save fica intacto", not tela.painel_confirmar.visible
		and saidas == 0 and FileAccess.get_file_as_string(save.caminho) == texto and jogo.recursos.ouro == 321)
	# Voltar do Android que fecha o jogo: grava antes
	jogo.recursos.ouro = 999
	jogo.marcar_mudanca()
	var gravacoes: int = save.gravacoes
	tela.voltar()
	var lido = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	r.checar("Voltar do Android fecha o jogo gravando antes (ouro 999 no arquivo)", saidas == 1
		and save.gravacoes == gravacoes + 1 and int(lido.recursos.ouro) == 999)
	# com save recusado: fecha sem gravar nada
	_escrever("{ estragado")
	save.carregar()
	saidas = 0
	jogo.marcar_mudanca()
	tela.voltar()
	r.checar("Voltar do Android com save recusado: fecha sem gravar nada por cima", saidas == 1
		and FileAccess.get_file_as_string(save.caminho) == "{ estragado")
	save.bloqueado = false
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Desenho do castelo: as medidas pedidas (720 de altura; L = largura).
func _desenho_castelo() -> void:
	r.checar("castelo: a arte antiga da tela inicial continua no projeto (inicial_fogueira e chama_menu)",
		FileAccess.file_exists("res://assets/ui/inicial/inicial_fogueira.png")
		and FileAccess.file_exists("res://assets/ui/inicial/chama_menu.png"))
	save.estado_carga = "ok"
	await _nova_tela()
	tela.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var arte := {tela.fundo: "fundo_castelo_anim.png", tela.degrade_cima: "degrade_cima.png",
		tela.degrade_baixo: "degrade_baixo.png", tela.titulo: "titulo_hollowstone.png", tela.lanterna: "marca_lanterna.png"}
	var arte_ok := true
	for n in arte:
		var tex = n.texture
		var arquivo: String = (tex.atlas if tex is AtlasTexture else tex).resource_path
		if arquivo != "res://assets/ui/inicial/" + arte[n] or n.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST \
				or n.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			arte_ok = false
	r.checar("castelo: fundo, degrades, titulo e lanterna sao os PNGs de assets/ui/inicial/, com filtro Nearest e sem pegar toque",
		arte_ok)
	# animacao: 12 quadros de 800x360 (4 x 3) e 6 de 24x36, 110 ms cada, em ciclo
	var regioes := []
	for q in [0, 1, 3, 4, 11, 12]:
		tela.animar(q * 110)
		regioes.append(tela.fundo.texture.region)
	r.checar("castelo: o fundo tem 12 quadros de 800x360 (4 colunas x 3 linhas), 110 ms cada, em ciclo",
		regioes == [Rect2(0, 0, 800, 360), Rect2(800, 0, 800, 360), Rect2(2400, 0, 800, 360), Rect2(0, 360, 800, 360),
		Rect2(2400, 720, 800, 360), Rect2(0, 0, 800, 360)], str(regioes))
	tela.animar(109)
	var ainda_0: bool = tela.quadros() == Vector2i(0, 0)
	tela.animar(5 * 110)
	var lanterna_5: Rect2 = tela.lanterna.texture.region
	tela.animar(6 * 110)
	r.checar("castelo: a lanterna tem 6 quadros de 24x36, 110 ms cada, em ciclo", ainda_0
		and lanterna_5 == Rect2(120, 0, 24, 36) and tela.lanterna.texture.region == Rect2(0, 0, 24, 36)
		and tela.quadros() == Vector2i(6, 0))

	for lado in [Vector2(1280, 720), Vector2(1600, 720), Vector2(1920, 720)]:
		tela.position = Vector2.ZERO
		tela.size = lado
		await r.process_frame
		var L: float = lado.x
		var nome := "castelo %dx%d" % [L, lado.y]
		var f := Rect2(tela.fundo.position, tela.fundo.size)
		if L <= 1600:
			r.checar(nome + ": o fundo em dobro (1600x720), centralizado", f == Rect2((L - 1600) / 2.0, 0, 1600, 720), str(f))
		else:
			r.checar(nome + ": tela mais larga que 1600, o fundo cobre a tela toda (centralizado)",
				f.encloses(Rect2(Vector2.ZERO, lado)) and is_equal_approx(f.size.x / f.size.y, 800.0 / 360.0)
				and absf(f.get_center().x - L / 2.0) <= 1.0, str(f))
		r.checar(nome + ": degrade de cima (150) e de baixo (170), esticados so na largura",
			Rect2(tela.degrade_cima.position, tela.degrade_cima.size) == Rect2(0, 0, L, 150)
			and Rect2(tela.degrade_baixo.position, tela.degrade_baixo.size) == Rect2(0, 550, L, 170)
			and tela.degrade_cima.stretch_mode == TextureRect.STRETCH_SCALE)
		r.checar(nome + ": titulo em x (L - 480) / 2, y 18", tela.titulo.position == Vector2((L - 480) / 2.0, 18)
			and tela.titulo.size == tela.TITULO.get_size(), str(tela.titulo.position))
		r.checar(nome + ": sem a faixa escura e os tracos (so TextureRect, textos, menu, paineis e o Voltar)",
			tela.get_children().all(func(c): return not (c is ColorRect)))
		var fila := _fila()
		r.checar(nome + ": fila do menu no centro, y 584 a 664, largura = texto + 92 (68 antes, 24 depois), vao 24, letra 44",
			fila.is_empty(), str(fila))
		var lt: Rect2 = Rect2(tela.lanterna.position, tela.lanterna.size)
		var item: Button = tela.itens[tela.marcado]
		r.checar(nome + ": lanterna em dobro (48x72), y 588, no canto esquerdo do item marcado",
			lt == Rect2(item.position.x, 588, 48, 72) and tela.lanterna.get_parent() == tela.menu, str(lt))
		tela.marcar("opcoes")
		r.checar(nome + ": marcar outro item leva a lanterna para ele e pinta o texto de dourado",
			tela.lanterna.position.x == tela.itens.opcoes.position.x
			and tela.rotulo("opcoes").get_theme_color("font_color") == tela.COR_ITEM_MARCADO
			and tela.rotulo("novo").get_theme_color("font_color") == tela.COR_ITEM)
		tela.atualizar_menu()
		var fr: Label = tela.frase
		r.checar(nome + ": frase \"Siga as luzes até o castelo.\" no centro, y 666, letra 22",
			fr.text == "Siga as luzes até o castelo." and fr.position.y == 666.0
			and absf(fr.position.x + fr.size.x / 2.0 - L / 2.0) <= 1.0 and fr.get_theme_font_size("font_size") == 22)
		var v: Label = tela.versao
		r.checar(nome + ": versao a 32 da direita, y 672, letra 20", is_equal_approx(L - v.position.x - v.size.x, 32.0)
			and v.position.y == 672.0 and v.get_theme_font_size("font_size") == 20)
		var cinza := true
		for l in [fr, v]:
			if l.get_theme_color("font_color") != Color("A79DB8") or l.get_theme_constant("shadow_offset_x") != 2 \
					or l.get_theme_constant("shadow_offset_y") != 2:
				cinza = false
		r.checar(nome + ": frase e versao em A79DB8 com sombra de 2 px; itens com sombra de 3 px", cinza
			and tela.rotulo("novo").get_theme_constant("shadow_offset_x") == 3
			and tela.rotulo("novo").get_theme_constant("shadow_offset_y") == 3
			and tela.COR_ITEM == Color("CFC4B8") and tela.COR_ITEM_MARCADO == Color("E8B04A"))

	tela.size = Vector2(1280, 800)
	await r.process_frame
	r.checar("castelo 1280x800 (16:10): menu, frase e versao descem com a borda de baixo",
		[tela.menu.position.y, tela.frase.position.y, tela.versao.position.y] == [80.0, 746.0, 752.0])
	tela._quadro_fundo = -1
	await r.process_frame
	tela.itens.opcoes.mouse_entered.emit()
	r.checar("castelo: anima sozinho, o mouse leva a lanterna, degrade por cima do fundo", tela._quadro_fundo >= 0
		and tela.marcado == "opcoes" and tela.fundo.get_index() < tela.degrade_baixo.get_index())
	# a fila recentraliza quando um item some
	tela.size = Vector2(1280, 720)
	await r.process_frame
	var com_continuar: float = tela.itens.novo.position.x
	save.estado_carga = "sem_save"
	tela.atualizar_menu()
	var sem := _fila()
	r.checar("castelo: sem Continuar a fila recentraliza (Novo jogo anda para a esquerda e a lanterna vai com ele)",
		sem.is_empty() and tela.itens.novo.position.x < com_continuar and tela.marcado == "novo"
		and tela.lanterna.position.x == tela.itens.novo.position.x, str(sem))
	save.estado_carga = "ok"
	tela.atualizar_menu()

	# com Opcoes ou a pergunta de apagar: menu, lanterna e frase somem; o Voltar fica no canto deles
	for caso in ["opcoes", "pergunta"]:
		if caso == "opcoes":
			tela.abrir_opcoes()
		else:
			tela._abrir(tela.painel_confirmar)
		r.checar("castelo (%s): menu, lanterna e frase somem; o Voltar aparece" % caso, not tela.menu.visible
			and not tela.lanterna.is_visible_in_tree() and not tela.frase.visible and tela.botao_voltar.visible
			and tela.versao.visible)
		tela.fechar_opcoes()
		tela.cancelar_apagar()
		r.checar("castelo (%s fechado): menu, lanterna e frase voltam" % caso, tela.menu.visible
			and tela.lanterna.is_visible_in_tree() and tela.frase.visible and not tela.botao_voltar.visible)

	# nada cortado nem encostando: 1280 e 1600, com e sem save, PC e celular
	for celular in [false, true]:
		for estado in ["ok", "sem_save"]:
			save.estado_carga = estado
			await _nova_tela(celular)
			tela.set_anchors_preset(Control.PRESET_TOP_LEFT)
			for lado in [Vector2(1280, 720), Vector2(1600, 720)]:
				tela.position = Vector2.ZERO
				tela.size = lado
				await r.process_frame
				var nome := "castelo %dx%d %s %s" % [lado.x, lado.y, "celular" if celular else "PC",
					"com save" if estado == "ok" else "sem save"]
				var area := Rect2(tela.global_position, lado)
				var p: Array = UiCabe.problemas(tela, area)
				p.append_array(UiCabe.sobrepostos(tela))
				for n in [tela.titulo, tela.lanterna]:
					if not area.encloses(n.get_global_rect()):
						p.append("%s fora da tela: %s" % [n.name, n.get_global_rect()])
				var menu_fim := 0.0
				for k in tela.itens:
					if tela.itens[k].visible:
						menu_fim = maxf(menu_fim, tela.itens[k].get_global_rect().end.y)
						if tela.itens[k].get_global_rect().intersects(tela.versao.get_global_rect()):
							p.append("%s encosta na versao" % k)
				if tela.frase.get_global_rect().intersects(tela.versao.get_global_rect()):
					p.append("frase encosta na versao")
				if tela.titulo.get_global_rect().end.y >= tela.itens.novo.get_global_rect().position.y:
					p.append("titulo encosta no menu")
				r.checar(nome + ": nada cortado nem encostando", p.is_empty(), str(p))
				r.checar(nome + ": todo botao com area de toque de 80 px ou mais", UiCabe.botoes_pequenos(tela).is_empty(),
					str(UiCabe.botoes_pequenos(tela)))
	save.estado_carga = "ok"
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Problemas da fila do menu (vazio = certo): so os itens visiveis, na ordem, no centro.
func _fila() -> Array:
	var p := []
	var visiveis := _visiveis()
	var fonte: Font = tela.FONTE
	var inicio: float = tela.itens[visiveis[0]].position.x
	var x := inicio
	for k in visiveis:
		var b: Button = tela.itens[k]
		var texto: Label = tela.rotulo(k)
		var largura := ceilf(fonte.get_string_size(texto.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x)
		if b.position != Vector2(x, 584) or b.size != Vector2(largura + 92, 80):
			p.append("%s em %s" % [k, Rect2(b.position, b.size)])
		if texto.position.x != 68.0 or not is_equal_approx(b.size.x - texto.position.x - texto.size.x, 24.0) \
				or texto.get_theme_font_size("font_size") != 44:
			p.append("%s texto em %s" % [k, Rect2(texto.position, texto.size)])
		x += b.size.x + 24
	var fim := x - 24
	if absf((inicio + fim) / 2.0 - tela.size.x / 2.0) > 1.0:
		p.append("fila fora do centro: %s a %s" % [inicio, fim])
	return p
