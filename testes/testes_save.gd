extends RefCounted
## Testes do salvamento (autoload Save). Usa o arquivo de teste definido em
## rodar_testes.gd, nunca o save de verdade.


func rodar(r, jogo: Node, save: Node) -> void:
	var guardado: Dictionary = jogo.exportar_estado()
	_ida_e_volta(r, jogo, save)
	_arquivo_ruim(r, jogo, save)
	_gravacao_agrupada(r, jogo, save)
	jogo.relogio_teste = -1
	jogo.aplicar_estado(guardado)


func _ida_e_volta(r, jogo: Node, save: Node) -> void:
	jogo.relogio_teste = 1_800_000_000  # hora fixa: carregar confere o relogio
	jogo.novo_jogo()
	jogo.recursos = {"ouro": 123, "madeira": 45, "pedra": 6, "comida": 789}
	jogo.adicionar_construcao("serraria", Vector2i(24, 24))
	jogo.heroi = {"casa": [40, 21], "direcao": "noroeste"}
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
		"construcoes nao e lista": JSON.stringify(_estado_valido(jogo, {"construcoes": "x"})),
		"tipo de construcao que nao existe": JSON.stringify(_estado_valido(jogo, {"construcoes": [
			{"id_unico": 1, "tipo": "nave_espacial", "casa": [1, 1], "fim_obra": 0, "ultima_coleta": 0}]})),
		"recurso faltando": JSON.stringify(_estado_valido(jogo, {"recursos": {"ouro": 1}})),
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
	r.checar("copia do arquivo ruim guardada para analise",
		FileAccess.file_exists(save.caminho.get_basename() + ".corrompido.json"))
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

	jogo.heroi.casa = [33, 40]
	jogo.marcar_mudanca()  # o heroi andou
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
func _estado_valido(jogo: Node, trocar: Dictionary) -> Dictionary:
	var d: Dictionary = jogo.exportar_estado()
	d["versao"] = 1
	d.merge(trocar, true)
	return d
