extends RefCounted
## Testes do lote P2: status do personagem no jogo (sem tela ainda). Limites de 1 a 6 e os
## 12 pontos; tudo em 1 = os numeros de antes; o valor maximo de cada efeito (Forca, Vigor,
## Agilidade); vida maxima com o Vigor ao salvar e abrir; save v5 -> v6.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Deixa a partida como achou.

const Status := preload("res://personagem/status.gd")
const Golpes := preload("res://combate/golpes.gd")

var r
var jogo: Node
var mapa: Node
var save: Node


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	var guardado := {"personagem": jogo.personagem.duplicate(true), "heroi": jogo.heroi.duplicate(true)}

	_novo_igual_a_antes()
	_limites()
	_efeitos_maximos()
	_andar_de_verdade()
	_vida_com_vigor_salvar_abrir()
	_save_v5_para_v6()
	_recusar_nao_apaga_o_arquivo()

	jogo.personagem = guardado.personagem
	jogo.heroi = guardado.heroi
	_religar_nos()
	jogo.marcar_mudanca()


## O carregar troca as entradas do Jogo: os nos do mapa passam a apontar para as novas.
func _religar_nos() -> void:
	for n in mapa.objetos.get_children():
		if not n.has_meta("id_unico"):
			continue
		for k in jogo.construcoes:
			if k.id_unico == n.get_meta("id_unico"):
				n.dados = k
				n.barra.dados = k


## Status com "extras" pontos em cada nome (0 a 5) e o resto em 1.
func _com(extras: Dictionary) -> Dictionary:
	var d := Status.iniciais()
	for n in extras:
		d[n] = 1 + int(extras[n])
	return d


func _novo_igual_a_antes() -> void:
	jogo.personagem = {"nome": "", "status": Status.iniciais(), "criado": false}
	var espada: Node = mapa.heroi.espada
	r.checar("personagem novo: os 6 status em 1, sem nome, criacao por fazer",
		jogo.personagem.status == {"forca": 1, "vigor": 1, "agilidade": 1, "inteligencia": 1, "percepcao": 1,
		"labia": 1} and jogo.personagem.nome == "" and not jogo.personagem.criado)
	r.checar("tudo em 1: o heroi fica como era (dano 6/5/12, vida 100, andar 1,7, recarga 0,35/0,70/0,8)",
		espada.dano_de("estocada") == 6 and espada.dano_de("horizontal") == 5 and espada.dano_de("vertical") == 12
		and jogo.vida_maxima_heroi() == 100 and is_equal_approx(mapa.heroi.velocidade_atual(), 1.7)
		and is_equal_approx(espada.recarga_de("estocada"), 0.35) and is_equal_approx(espada.recarga_de("horizontal"), 0.7)
		and is_equal_approx(espada.recarga_de("vertical"), 0.8))


func _limites() -> void:
	r.checar("12 pontos usados, cada status de 1 a 6: serve", Status.validos(_com({"forca": 5, "vigor": 5, "agilidade": 2})))
	r.checar("um status em 7 (6 pontos nele) nao serve", not Status.validos(_com({"forca": 6, "vigor": 6})))
	var zero := _com({"forca": 5, "vigor": 5, "agilidade": 2})
	zero["labia"] = 0
	r.checar("um status em 0 nao serve", not Status.validos(zero))
	r.checar("11 ou 13 pontos nao servem (a tela so segue com as 12 brasas)",
		not Status.validos(_com({"forca": 5, "vigor": 5, "agilidade": 1}))
		and not Status.validos(_com({"forca": 5, "vigor": 5, "agilidade": 3})))
	r.checar("faltando um status ou com nome a mais nao serve", not Status.validos({"forca": 6})
		and not Status.validos(_com({"forca": 5, "vigor": 5, "agilidade": 2}).merged({"sorte": 1})))
	var antes: Dictionary = jogo.personagem.status.duplicate()
	r.checar("definir status invalido nao muda nada", not jogo.definir_status(_com({"forca": 6, "vigor": 6}))
		and jogo.personagem.status == antes)
	r.checar("na tela (parcial), pontos sobrando servem, mas passar de 12 nao",
		Status.validos(_com({"forca": 3}), true) and not Status.validos(_com({"forca": 5, "vigor": 5, "agilidade": 3}), true))


func _efeitos_maximos() -> void:
	var espada: Node = mapa.heroi.espada
	r.checar("Forca 6 (5 brasas): dano da espada x1,30 (+30%) -> 8/7/16", jogo.definir_status(_com(
		{"forca": 5, "vigor": 5, "agilidade": 2})) and is_equal_approx(jogo.multiplicador_dano(), 1.30)
		and espada.dano_de("estocada") == 8 and espada.dano_de("horizontal") == 7 and espada.dano_de("vertical") == 16,
		"%s %d %d %d" % [jogo.multiplicador_dano(), espada.dano_de("estocada"), espada.dano_de("horizontal"),
		espada.dano_de("vertical")])
	r.checar("Vigor 6 (5 brasas): vida maxima 130", jogo.vida_maxima_heroi() == 130)
	jogo.definir_status(_com({"agilidade": 5, "forca": 5, "vigor": 2}))
	r.checar("Agilidade 6 (5 brasas): andar x1,20 (2,04 casas/s) e recarga x0,80 (0,28/0,56/0,64)",
		is_equal_approx(jogo.multiplicador_velocidade(), 1.20) and is_equal_approx(mapa.heroi.velocidade_atual(), 2.04)
		and is_equal_approx(jogo.multiplicador_recarga(), 0.80) and is_equal_approx(espada.recarga_de("estocada"), 0.28)
		and is_equal_approx(espada.recarga_de("horizontal"), 0.56) and is_equal_approx(espada.recarga_de("vertical"), 0.64))
	var erros := []
	for n in ["inteligencia", "percepcao", "labia"]:
		var st := _com({n: 5, "forca": 5, "vigor": 2})
		jogo.definir_status(st)
		if jogo.vida_maxima_heroi() != 112 or not is_equal_approx(jogo.multiplicador_velocidade(), 1.0) \
				or not is_equal_approx(jogo.multiplicador_recarga(), 1.0):
			erros.append(n)
	r.checar("Inteligencia, Percepcao e Labia ainda nao mexem em vida, andar nem recarga", erros.is_empty(), str(erros))
	r.checar("a tabela dos golpes nao muda (o efeito e calculado na hora)", Golpes.GOLPES.estocada.dano == 6
		and Golpes.GOLPES.vertical.dano == 12 and is_equal_approx(Golpes.GOLPES.horizontal.recarga, 0.7))


func _vida_com_vigor_salvar_abrir() -> void:
	jogo.definir_status(_com({"vigor": 5, "forca": 5, "agilidade": 2}))
	jogo.curar_heroi()
	jogo.marcar_mudanca()  # o HUD atualiza com o estado
	r.checar("Vigor 6: curar enche ate 130 e o HUD mostra 130 de maximo", jogo.heroi.vida == 130
		and is_equal_approx(mapa.hud.vida.max_value, 130.0), "%d %s" % [jogo.heroi.vida, mapa.hud.vida.max_value])
	save.salvar()
	var ok: bool = save.carregar()
	r.checar("QA: Vigor 6, vida 130, fechar e abrir: a vida continua 130 (nao e cortada em 100)", ok
		and jogo.heroi.vida == 130 and jogo.status("vigor") == 6, str(jogo.heroi.vida))
	var bruto: Dictionary = jogo.exportar_estado()
	bruto["versao"] = save.VERSAO
	bruto.heroi.vida = 500
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(bruto))
	f.close()
	ok = save.carregar()
	r.checar("vida acima do maximo no arquivo fica no maximo com o Vigor (130)", ok and jogo.heroi.vida == 130)
	jogo.definir_status(_com({"forca": 5, "agilidade": 5, "vigor": 2}))
	r.checar("Vigor menor: a vida desce para o novo maximo (112)", jogo.heroi.vida == 112
		and jogo.vida_maxima_heroi() == 112)


func _save_v5_para_v6() -> void:
	var v5: Dictionary = jogo.exportar_estado()
	v5.erase("personagem")
	v5["versao"] = 5
	v5.heroi.vida = 90
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(v5))
	f.close()
	var ok: bool = save.carregar()
	r.checar("save v5 vira v6: status em 1, criacao por fazer, vida e o resto mantidos", ok
		and jogo.personagem.status == Status.iniciais() and not jogo.personagem.criado and jogo.heroi.vida == 90)
	jogo.definir_status(_com({"forca": 4, "vigor": 4, "agilidade": 4}))
	jogo.personagem["nome"] = "Teo"
	jogo.personagem["criado"] = true
	save.salvar()
	var bruto = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	ok = save.carregar()
	r.checar("personagem volta do arquivo (versao atual)", ok and int(bruto.versao) == save.VERSAO and jogo.personagem.nome == "Teo"
		and jogo.personagem.criado and jogo.status("forca") == 5 and jogo.status("labia") == 1)
	var ruim: Dictionary = jogo.exportar_estado()
	ruim["versao"] = save.VERSAO
	ruim.personagem.status.forca = 7
	# o validador direto (carregar um save estragado comecaria um jogo novo no meio dos testes)
	var json_ruim = JSON.parse_string(JSON.stringify(ruim))
	r.checar("status fora de 1 a 6 no arquivo: o save e recusado (vira corrompido)", save._validar(json_ruim) == null)
	var criado_errado = JSON.parse_string(JSON.stringify(jogo.exportar_estado()))
	criado_errado["versao"] = save.VERSAO
	criado_errado.personagem.status = Status.iniciais()
	criado_errado.personagem.criado = true
	r.checar("criacao feita sem usar os 12 pontos: o save e recusado", save._validar(criado_errado) == null)



## QA: um save com status fora de 1 a 6 (ou criacao sem os 12 pontos) e recusado, e
## recusar nao apaga nem regrava o arquivo: o arquivo e a base dentro dele continuam la
## (e a copia .corrompido-<data e hora>.json tambem tem a base). Depois de recusar, nada e
## gravado por cima (nem mudando algo, nem perdendo o foco), e um segundo arquivo recusado
## nao apaga a copia do primeiro.
func _recusar_nao_apaga_o_arquivo() -> void:
	var guardado: Dictionary = jogo.exportar_estado()
	var pasta: String = save.caminho.get_base_dir()
	var prefixo: String = save.caminho.get_file().get_basename() + ".corrompido-"
	for a in DirAccess.get_files_at(pasta):
		if a.begins_with(prefixo):
			DirAccess.remove_absolute(pasta.path_join(a))
	var textos := []
	for caso in ["status 7", "criacao sem os 12 pontos"]:
		var ruim: Dictionary = jogo.exportar_estado()
		ruim["versao"] = save.VERSAO
		if caso == "status 7":
			ruim.personagem.status.forca = 7
		else:
			ruim.personagem.status = Status.iniciais()
			ruim.personagem.criado = true
		var texto := JSON.stringify(ruim)
		textos.append(texto)
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto)
		f.close()
		var gravacoes: int = save.gravacoes
		var ok: bool = save.carregar()
		var depois := FileAccess.get_file_as_string(save.caminho)
		var lido = JSON.parse_string(depois)
		var base_no_arquivo: bool = lido is Dictionary and lido.construcoes.size() == guardado.construcoes.size() \
			and lido.construcoes.any(func(c): return c.tipo == "castelo")
		r.checar("QA: save com %s e recusado, e o arquivo continua la igual (nao apaga nem regrava), com a base dentro" % caso,
			not ok and depois == texto and base_no_arquivo and save.gravacoes == gravacoes and not save.tem_mudanca()
			and save.estado_carga == "recusado")
		# depois de recusar: mudar algo, gravar, perder o foco ou fechar nao escrevem por cima
		jogo.marcar_mudanca()
		var gravou: bool = save.salvar_agora()
		save.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		r.checar("QA: (%s) depois de recusar, nada grava por cima do save.json ate o Novo jogo" % caso,
			not gravou and FileAccess.get_file_as_string(save.caminho) == texto and save.gravacoes == gravacoes)
	var copias := Array(DirAccess.get_files_at(pasta)).filter(func(a): return a.begins_with(prefixo))
	var conteudos := copias.map(func(a): return FileAccess.get_file_as_string(pasta.path_join(a)))
	r.checar("QA: as copias levam data e hora no nome; o segundo recusado nao apaga a copia do primeiro",
		copias.size() == 2 and textos[0] in conteudos and textos[1] in conteudos, str(copias))
	for a in copias:
		DirAccess.remove_absolute(pasta.path_join(a))
	# o carregar recusado comecou um jogo novo na memoria: volta a partida dos testes
	save.bloqueado = false
	jogo.aplicar_estado(guardado)
	_religar_nos()
	mapa._aplicar_modo(jogo.modo_camera)


## QA P3: com Agilidade 6 o heroi anda 3 casas em 1 s pelo passo de verdade (joystick todo).
func _andar_de_verdade() -> void:
	var heroi: Node2D = mapa.heroi
	var guardado_pos: Vector2 = heroi.pos_mapa
	# linha com 5 casas livres seguidas no eixo x do mapa
	var inicio := Vector2i(-1, -1)
	for y in range(mapa.INICIO_BASE + 2, mapa.INICIO_BASE + mapa.TAMANHO_BASE - 2):
		for x in range(mapa.INICIO_BASE + 2, mapa.INICIO_BASE + mapa.TAMANHO_BASE - 6):
			if inicio.x >= 0:
				continue
			var ok := true
			for dx in range(-1, 6):
				for dy in range(-1, 2):
					if not mapa.pode_andar(Vector2i(x + dx, y + dy)):
						ok = false
			if ok:
				inicio = Vector2i(x, y)
	var entrada: Vector2 = (mapa.centro_da_casa(Vector2i(1, 0)) - mapa.centro_da_casa(Vector2i.ZERO)).normalized()
	var resultados := {}
	var quadros := {}
	for ag in [1, 6]:
		var st := Status.iniciais()
		st.agilidade = ag
		st.forca = 6 if ag == 1 else 5   # os 12 pontos: 5+5+2 ou 5+4+3
		st.vigor = 6 if ag == 1 else 4
		if ag == 1:
			st.labia = 3
		var aceitou: bool = jogo.definir_status(st)
		r.checar("(teste valido) status com Agilidade %d aceitos" % ag, aceitou)
		heroi.pos_mapa = Vector2(inicio)
		heroi.position = heroi.mundo_de(heroi.pos_mapa)
		heroi.passo(Vector2.ZERO, 0.0)
		quadros[ag] = 0
		var antes := -1
		for i in 20:
			heroi.passo(entrada, 0.05)
			if antes >= 0 and heroi.sprite.frame != antes:
				quadros[ag] += 1
			antes = heroi.sprite.frame
		resultados[ag] = (heroi.pos_mapa - Vector2(inicio)).length()
	r.checar("QA: andando 1 s de verdade: Agilidade 1 = 1,7 casa, Agilidade 6 = 2,04 casas", inicio.x >= 0
		and absf(resultados[1] - 1.7) < 0.01 and absf(resultados[6] - 2.04) < 0.01, str(resultados))
	r.checar("Agilidade acelera o passo junto: 1 s correndo = uns 10 quadros (Agilidade 1) e 12 (Agilidade 6)",
		absi(quadros[1] - 10) <= 1 and absi(quadros[6] - 12) <= 1 and quadros[6] > quadros[1], str(quadros))
	heroi.pos_mapa = guardado_pos
	heroi.position = heroi.mundo_de(guardado_pos)
	heroi.andando = false
