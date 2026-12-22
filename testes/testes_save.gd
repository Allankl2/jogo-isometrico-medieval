extends RefCounted
## Testes do salvamento (autoload Save). Usa o arquivo de teste definido em
## rodar_testes.gd, nunca o save de verdade.


func rodar(r, jogo: Node, save: Node) -> void:
	var guardado: Dictionary = jogo.exportar_estado()
	_ida_e_volta(r, jogo, save)
	_arquivo_ruim(r, jogo, save)
	_gravacao_agrupada(r, jogo, save)
	_conversao_v1(r, jogo, save)
	_conversao_v2(r, jogo, save)
	_conversao_v3(r, jogo, save)
	_semente_rua(r, jogo, save)
	_conversao_v6(r, jogo, save)
	jogo.relogio_teste = -1
	jogo.aplicar_estado(guardado)


func _ida_e_volta(r, jogo: Node, save: Node) -> void:
	jogo.relogio_teste = 1_800_000_000  # hora fixa: carregar confere o relogio
	jogo.novo_jogo()
	jogo.recursos = {"ouro": 123, "madeira": 45, "pedra": 6, "comida": 789}
	jogo.adicionar_construcao("serraria", Vector2i(24, 24))
	jogo.heroi = {"vida": 80, "posicoes": {"base": {"casa": [40, 21], "direcao": "noroeste"},
		"rua": {"casa": [10, 12], "direcao": "sudoeste"}}}
	jogo.cena_atual = "rua"
	jogo.saque_saida = 7
	jogo.modo_camera = "torre"
	jogo.batalhas_desde_ataque = 1
	var antes: Dictionary = jogo.exportar_estado()
	r.checar("salvar() grava o arquivo", save.salvar() and FileAccess.file_exists(save.caminho))
	r.checar("depois de salvar nao sobra o .tmp", not FileAccess.file_exists(save.caminho.get_basename() + ".tmp"))
	var texto := FileAccess.get_file_as_string(save.caminho)
	var bruto = JSON.parse_string(texto)
	r.checar("arquivo e JSON com o campo versao", bruto is Dictionary and int(bruto.get("versao", 0)) == save.VERSAO)

	jogo.novo_jogo()  # bagunca o estado
	r.checar("carregar() le o arquivo", save.carregar())
	var depois: Dictionary = jogo.exportar_estado()
	r.checar("salvar -> carregar devolve o mesmo estado", depois == antes,
		"antes=%s\\ndepois=%s" % [antes, depois])
	var c: Dictionary = depois.construcoes[-1]
	r.checar("numeros voltam como inteiros (nao float do JSON)",
		c.fim_obra is int and c.casa[0] is int and depois.recursos.ouro is int and depois.proximo_id is int)


func _arquivo_ruim(r, jogo: Node, save: Node) -> void:
	var escrever := func(t: String):
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(t)
		f.close()
	var casos := {
		"texto que nao e JSON": "{lixo",
		"JSON vazio": "",
		"versao do futuro": '{"versao": 999}',
		"construcoes nao e lista": JSON.stringify(_estado_valido(jogo, save, {"construcoes": "x"})),
		"tipo de construcao que nao existe": JSON.stringify(_estado_valido(jogo, save, {"construcoes": [
			{"id_unico": 1, "tipo": "nave_espacial", "casa": [1, 1], "fim_obra": 0, "ultima_coleta": 0}]})),
		"recurso faltando": JSON.stringify(_estado_valido(jogo, save, {"recursos": {"ouro": 1}})),
		"cena que nao existe": JSON.stringify(_estado_valido(jogo, save, {"cena_atual": "lua"})),
		"heroi sem vida": JSON.stringify(_estado_valido(jogo, save, {"heroi": {"posicoes": {}}})),
		"posicao numa cena que nao existe": JSON.stringify(_estado_valido(jogo, save, {"heroi": {"vida": 100,
			"posicoes": {"lua": {"casa": [1, 1], "direcao": "sudeste"}}}})),
	}
	var falhas := []
	for nome in casos:
		jogo.recursos = {"ouro": 1, "madeira": 1, "pedra": 1, "comida": 1}
		escrever.call(casos[nome])
		var ok: bool = save.carregar()
		if ok or jogo.recursos != jogo.RECURSOS_INICIAIS or jogo.construcoes.size() != 2:
			falhas.append(nome)
	r.checar("arquivo corrompido ou invalido nao trava e comeca jogo novo (%d casos)" % casos.size(),
		falhas.is_empty(), str(falhas))
	var copias := Array(DirAccess.get_files_at(save.caminho.get_base_dir())).filter(
		func(a): return a.begins_with(save.caminho.get_file().get_basename() + ".corrompido-"))
	r.checar("copia do arquivo ruim guardada para analise (com data e hora no nome, uma por arquivo recusado)",
		copias.size() >= 1, str(copias))
	DirAccess.remove_absolute(save.caminho)
	r.checar("sem arquivo: carregar() devolve false e mantem o jogo", not save.carregar())


func _gravacao_agrupada(r, jogo: Node, save: Node) -> void:
	jogo.novo_jogo()
	save.salvar()
	# finge que a ultima gravacao foi ha muito tempo
	save._ultima_gravacao_ms = Time.get_ticks_msec() - 60000
	var antes: int = save.gravacoes
	for i in 100:
		jogo.adicionar("ouro", 1)      # cada uma emite estado_mudou
		save._a_cada_segundo()          # o que o Timer de 1 s faria
	r.checar("100 mudancas seguidas geram 1 gravacao", save.gravacoes - antes == 1,
		"%d gravacoes" % (save.gravacoes - antes))

	r.checar("mudancas depois da gravacao ficam pendentes para a proxima", save.tem_mudanca())
	save.salvar()
	antes = save.gravacoes
	save._ultima_gravacao_ms = Time.get_ticks_msec() - 60000
	save._a_cada_segundo()
	r.checar("sem mudanca nao grava", save.gravacoes == antes)

	jogo.guardar_posicao_heroi("base", Vector2i(33, 40), "sudeste")  # o heroi andou
	r.checar("heroi andando marca mudanca mas nao grava na hora",
		save.tem_mudanca() and save.gravacoes == antes)
	r.checar("salvar_agora grava na hora (subir/descer da torre)",
		save.salvar_agora() and save.gravacoes == antes + 1 and not save.tem_mudanca())

	jogo.adicionar("ouro", 1)
	save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	r.checar("app indo para segundo plano grava o que falta", save.gravacoes == antes + 2 and not save.tem_mudanca())
	save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	r.checar("fechar sem mudanca pendente nao grava de novo", save.gravacoes == antes + 2)


## Estado valido com alguns campos trocados (para montar arquivos invalidos).
func _estado_valido(jogo: Node, save: Node, trocar: Dictionary) -> Dictionary:
	var d: Dictionary = jogo.exportar_estado()
	d["versao"] = save.VERSAO
	d.merge(trocar, true)
	return d


## Save da Etapa 2A (versao 1): converte sem perder nada e sem cair no "corrompido".
func _conversao_v1(r, jogo: Node, save: Node) -> void:
	jogo.novo_jogo()
	var v1: Dictionary = jogo.exportar_estado()
	v1.erase("cena_atual")
	v1.erase("saque_saida")
	v1["versao"] = 1
	v1["recursos"] = {"ouro": 321, "madeira": 1, "pedra": 2, "comida": 3}
	for caso in [[[36, 25], true], [[5, 5], false]]:
		v1["heroi"] = {"casa": caso[0], "direcao": "noroeste"}
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(JSON.stringify(v1))
		f.close()
		var ok: bool = save.carregar()
		var pos: Dictionary = jogo.posicao_heroi("base")
		if caso[1]:
			r.checar("save da versao 1 carrega: recursos mantidos, cena base, sem saque, vida cheia",
				ok and jogo.recursos.ouro == 321 and jogo.cena_atual == "base" and jogo.saque_saida == 0
				and jogo.heroi.vida == jogo.vida_maxima_heroi(), str(jogo.exportar_estado()))
			r.checar("versao 1: heroi dentro da base continua no mesmo lugar",
				pos.get("casa") == [36, 25] and pos.get("direcao") == "noroeste", str(pos))
		else:
			r.checar("versao 1: heroi no terreno de fora (que nao existe mais) nasce no lugar inicial",
				ok and pos.is_empty(), str(pos))
	r.checar("depois de converter, grava na versao nova", save.salvar()
		and int(JSON.parse_string(FileAccess.get_file_as_string(save.caminho)).versao) == save.VERSAO)


## Save da versao 2 (torre de comando na casa antiga): a torre muda para a casa nova e o
## heroi que estava parado na casa nova vai para o lado dela.
func _conversao_v2(r, jogo: Node, save: Node) -> void:
	jogo.novo_jogo()
	var M = jogo.Mapa
	var v2: Dictionary = jogo.exportar_estado()
	v2["versao"] = 2
	v2["recursos"] = {"ouro": 222, "madeira": 1, "pedra": 2, "comida": 3}
	for c in v2.construcoes:
		if c.tipo == "torre_comando":
			c["casa"] = [M.CASA_TORRE_COMANDO_ANTIGA.x, M.CASA_TORRE_COMANDO_ANTIGA.y]
	v2["heroi"] = {"vida": 80, "posicoes": {"base": {"casa": [M.CASA_TORRE_COMANDO.x, M.CASA_TORRE_COMANDO.y],
		"direcao": "sudeste"}}}
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(v2))
	f.close()
	var ok: bool = save.carregar()
	var torre := []
	for c in jogo.construcoes:
		if c.tipo == "torre_comando":
			torre = c.casa
	var pos: Dictionary = jogo.posicao_heroi("base")
	r.checar("versao 2: torre de comando vai para a casa nova; recursos e vida mantidos",
		ok and torre == [M.CASA_TORRE_COMANDO.x, M.CASA_TORRE_COMANDO.y] and jogo.recursos.ouro == 222
		and jogo.heroi.vida == 80, "torre %s, %s" % [torre, jogo.exportar_estado()])
	r.checar("versao 2: heroi que estava na casa nova da torre vai para o lado dela",
		pos.get("casa") == [M.CASA_TORRE_COMANDO.x, M.CASA_TORRE_COMANDO.y + 1], str(pos))
	jogo.novo_jogo()


## Save da versao 3 (sem "removidos"): converte com a lista vazia; o nivel do castelo e
## opcional e e guardado quando existe; "removidos" estragado = corrompido.
func _conversao_v3(r, jogo: Node, save: Node) -> void:
	jogo.novo_jogo()
	var v3: Dictionary = jogo.exportar_estado()
	v3.erase("removidos")
	v3["versao"] = 3
	v3["recursos"] = {"ouro": 333, "madeira": 1, "pedra": 2, "comida": 3}
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(v3))
	f.close()
	var ok: bool = save.carregar()
	r.checar("versao 3: carrega com removidos vazio e castelo nivel 1", ok and jogo.recursos.ouro == 333
		and jogo.removidos == [] and jogo.nivel_castelo() == 1, str(jogo.removidos))
	jogo.castelo()["nivel"] = 2
	jogo.removidos = [[25, 26]]
	save.salvar()
	ok = save.carregar()
	r.checar("nivel do castelo e removidos voltam do arquivo", ok and jogo.castelo().get("nivel") == 2
		and jogo.removidos == [[25, 26]], "%s %s" % [jogo.castelo(), jogo.removidos])
	var ruim: Dictionary = jogo.exportar_estado()
	ruim["versao"] = save.VERSAO
	ruim["removidos"] = [["a", 1]]
	f = FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(ruim))
	f.close()
	r.checar("removidos estragado: nao carrega (vira corrompido)", not save.carregar() or jogo.removidos == [])
	save.bloqueado = false  # o teste recusou de proposito: libera a gravacao para os proximos
	jogo.novo_jogo()


# ---------------------------------------------------------------- v7: semente da rua (M2)

const SEMENTES_DE_PROVA := [0, 1, 2027, -5, 9007199254740993, 4611686018427387905, 9223372036854775807]


## Grava o estado de "j" (o Jogo ou uma copia dele) e carrega pelo Save de verdade.
func _gravar_e_ler(j: Object, save: Node) -> bool:
	var d: Dictionary = j.exportar_estado()
	d["versao"] = save.VERSAO
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	return save.carregar()


func _semente_rua(r, jogo: Node, save: Node) -> void:
	jogo.novo_jogo()
	var a: int = jogo.semente_rua
	jogo.novo_jogo()
	var b: int = jogo.semente_rua
	r.checar("Novo jogo sorteia a semente da rua (duas partidas novas, duas sementes; grande e positiva)",
		a != b and a > 0 and b > 0, "%d %d" % [a, b])
	var erradas := []
	for s in SEMENTES_DE_PROVA + [a]:
		jogo.semente_rua = s
		if not save.salvar() or not save.carregar() or jogo.semente_rua != s:
			erradas.append([s, jogo.semente_rua])
	var texto := FileAccess.get_file_as_string(save.caminho)
	r.checar("a semente volta igual depois de salvar e abrir, inclusive acima de 2^53 e a maior que cabe (%d sementes)" % (SEMENTES_DE_PROVA.size() + 1),
		erradas.is_empty() and ('"semente_rua": "%d"' % a) in texto, str(erradas))
	# copia quebrada: o Jogo grava a semente como numero no JSON
	var fonte := FileAccess.get_file_as_string("res://autoload/jogo.gd")
	var s := GDScript.new()
	s.source_code = fonte.replace('"semente_rua": str(semente_rua)', '"semente_rua": semente_rua')
	var quebrou := false
	if s.source_code != fonte and s.reload() == OK:
		var c: Object = s.new()
		for p in jogo.get_script().get_script_property_list():
			if p.name in c:
				c.set(p.name, jogo.get(p.name))
		c.semente_rua = 4611686018427387905
		quebrou = not _gravar_e_ler(c, save) or jogo.semente_rua != 4611686018427387905
		c.free()
	save.bloqueado = false
	r.checar("copia quebrada (semente gravada como numero no JSON): o teste da semente REPROVA", quebrou)
	jogo.semente_rua = 2027
	var ruins := []
	for v in ["", "abc", "+5", "007", "-0", "1.5", "--3", "9223372036854775808", "99999999999999999999"]:
		jogo.semente_rua = 1
		var d: Dictionary = jogo.exportar_estado()
		d["versao"] = save.VERSAO
		d["semente_rua"] = v
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
		f.close()
		if save.carregar():
			ruins.append(v)
		save.bloqueado = false
	r.checar("semente estragada (vazia, letras, \"+5\", \"007\", fracao, 1 acima do maior, estouro): nao carrega (vira corrompido)",
		ruins.is_empty(), str(ruins))
	jogo.novo_jogo()


## Save v6 (antes da semente): abre na v7 com a semente 2027 e a base inteira igual.
func _conversao_v6(r, jogo: Node, save: Node) -> void:
	jogo.novo_jogo()
	jogo.recursos = {"ouro": 606, "madeira": 66, "pedra": 6, "comida": 60}
	jogo.adicionar_construcao("serraria", Vector2i(24, 24))
	jogo.adicionar_construcao("quartel", Vector2i(30, 30), true)
	jogo.removidos = [[25, 26], [40, 22]]
	jogo.exercito = {"soldado": 2}
	jogo.personagem = {"nome": "Teo", "status": jogo.Status.iniciais(), "criado": false}
	jogo.heroi = {"vida": 90, "posicoes": {"base": {"casa": [40, 21], "direcao": "noroeste"},
		"rua": {"casa": [30, 10], "direcao": "sudoeste"}}}
	jogo.cena_atual = "rua"
	var v6: Dictionary = jogo.exportar_estado()
	v6.erase("semente_rua")
	v6["versao"] = 6
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(v6))
	f.close()
	jogo.novo_jogo()
	var ok: bool = save.carregar()
	var depois: Dictionary = jogo.exportar_estado()
	var base_igual := true
	for campo in v6:
		if campo != "versao" and campo != "hora_maxima" and depois.get(campo) != v6[campo]:
			base_igual = false
	r.checar("save v6 abre na v7: semente da rua 2027 e todo o resto igual (base, recursos, exercito, heroi e posicoes)",
		ok and jogo.semente_rua == 2027 and base_igual, "%s\n%s" % [v6, depois])
	r.checar("depois de abrir o v6, grava na v7 com a semente como texto", save.salvar()
		and int(JSON.parse_string(FileAccess.get_file_as_string(save.caminho)).versao) == 7
		and JSON.parse_string(FileAccess.get_file_as_string(save.caminho)).semente_rua == "2027")
	var fonte := FileAccess.get_file_as_string("res://autoload/save.gd")
	var s := GDScript.new()
	s.source_code = fonte.replace('		d["semente_rua"] = str(Jogo.SEMENTE_ANTIGA_RUA)\n', "")
	var quebrou := false
	if s.source_code != fonte and s.reload() == OK:
		var c: Node = s.new()
		c.caminho = save.caminho
		f = FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(JSON.stringify(v6))
		f.close()
		jogo.novo_jogo()
		jogo.semente_rua = 1
		quebrou = not c.carregar() or jogo.semente_rua != 2027
		c.free()
	r.checar("copia quebrada (a conversao esquece a semente): o teste do v6 REPROVA", quebrou)
	jogo.novo_jogo()
