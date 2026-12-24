extends RefCounted
## Testes do estado da partida e do tempo real (autoload Jogo).
## Usa Jogo.relogio_teste para simular a hora, sem esperar de verdade.

const T0 := 1_000_000  ## hora simulada (segundos Unix)


func rodar(r, jogo: Node, mapa: Node) -> void:
	var guardado := {
		"recursos": jogo.recursos.duplicate(), "construcoes": jogo.construcoes.duplicate(true),
		"proximo_id": jogo.proximo_id, "heroi": jogo.heroi.duplicate(true),
	}
	_jogo_novo(r, jogo, mapa)
	_obra_e_producao(r, jogo)
	_relogio_voltando(r, jogo)
	_sinal_so_com_mudanca(r, jogo)
	_construcao_sem_arte(r, jogo, mapa)
	# devolve o estado como estava
	jogo.relogio_teste = -1
	jogo.recursos = guardado.recursos
	jogo.construcoes = guardado.construcoes
	jogo.proximo_id = guardado.proximo_id
	jogo.heroi = guardado.heroi
	jogo.recursos_mudaram.emit()


func _jogo_novo(r, jogo: Node, mapa: Node) -> void:
	jogo.novo_jogo()
	var tipos: Array = jogo.construcoes.map(func(c): return c.tipo)
	var castelo: Dictionary = jogo.construcoes[0]
	var torre: Dictionary = jogo.construcoes[1]
	r.checar("jogo novo comeca com castelo e torre de comando", tipos == ["castelo", "torre_comando"], str(tipos))
	r.checar("castelo e torre nas casas do mapa e prontos", castelo.casa == [mapa.CANTO_CASTELO.x, mapa.CANTO_CASTELO.y]
		and torre.casa == [mapa.CASA_TORRE_COMANDO.x, mapa.CASA_TORRE_COMANDO.y]
		and jogo.obra_pronta(castelo) and jogo.obra_pronta(torre), "%s / %s" % [castelo, torre])
	r.checar("jogo novo: recursos iniciais, modo chao, contador zerado",
		jogo.recursos == jogo.RECURSOS_INICIAIS and jogo.modo_camera == "chao" and jogo.batalhas_desde_ataque == 0)
	var pos: Dictionary = jogo.posicao_heroi("base")
	var casa_heroi := Vector2i(pos.casa[0], pos.casa[1])
	r.checar("heroi comeca numa casa livre ao lado da torre", mapa.esta_livre(casa_heroi)
		and (casa_heroi - mapa.CASA_TORRE_COMANDO).length() <= 1.5, str(jogo.heroi))
	r.checar("jogo novo: na base, sem saque, heroi com vida cheia e sem posicao na rua",
		jogo.cena_atual == "base" and jogo.saque_saida == 0 and jogo.heroi.vida == jogo.vida_maxima_heroi()
		and jogo.posicao_heroi("rua").is_empty())
	r.checar("estado so tem dados simples (passa por JSON sem perder nada)",
		JSON.parse_string(JSON.stringify(jogo.construcoes)) != null and _so_dados_simples(jogo.construcoes)
		and _so_dados_simples(jogo.heroi) and _so_dados_simples(jogo.recursos))
	# o mapa montou os nos a partir da lista
	var no_castelo: Node = mapa.get_node_or_null("Objetos/Castelo")
	var no_torre: Node = mapa.get_node_or_null("Objetos/TorreComando")
	r.checar("mapa monta castelo e torre a partir de Jogo.construcoes", no_castelo != null and no_torre != null
		and no_castelo.dados.tipo == "castelo" and no_torre.get_meta("casa") == mapa.CASA_TORRE_COMANDO)
	r.checar("castelo do mapa ocupa as 4 casas certas", [Vector2i(31, 31), Vector2i(32, 31), Vector2i(31, 32),
		Vector2i(32, 32)].all(func(c): return mapa.ocupacao.get(c) == no_castelo))
	r.checar("um unico Timer de 1 s no Jogo", jogo.get_children().filter(func(n): return n is Timer).size() == 1
		and is_equal_approx(jogo.get_node("Segundo").wait_time, 1.0))


func _obra_e_producao(r, jogo: Node) -> void:
	jogo.relogio_teste = T0
	var s: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(25, 25))
	r.checar("obra recem-comecada: nao pronta, faltam 10 s, nada produzido",
		not jogo.obra_pronta(s) and jogo.segundos_para_terminar(s) == 10 and jogo.producao_acumulada(s) == 0,
		"pronta=%s faltam=%s prod=%s" % [jogo.obra_pronta(s), jogo.segundos_para_terminar(s), jogo.producao_acumulada(s)])
	jogo.relogio_teste = T0 + 10
	r.checar("depois de 10 s a obra fica pronta", jogo.obra_pronta(s) and jogo.segundos_para_terminar(s) == 0)
	jogo.relogio_teste = T0 + 10 + 60
	r.checar("1 minuto depois: 6 de madeira (6 por minuto)", jogo.producao_acumulada(s) == 6,
		"prod=%s" % jogo.producao_acumulada(s))
	jogo.relogio_teste = T0 + 10 + 3600
	r.checar("1 hora depois: para na capacidade (60)", jogo.producao_acumulada(s) == 60,
		"prod=%s" % jogo.producao_acumulada(s))
	var madeira: int = jogo.recursos.madeira
	var veio: int = jogo.coletar(s)
	r.checar("coletar passa a producao para os recursos e zera", veio == 60
		and jogo.recursos.madeira == madeira + 60 and jogo.producao_acumulada(s) == 0,
		"veio=%s madeira %s -> %s" % [veio, madeira, jogo.recursos.madeira])
	r.checar("coletar sem nada guardado devolve 0", jogo.coletar(s) == 0)
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(36, 36))
	jogo.relogio_teste = T0 + 999999
	r.checar("construcao que nao produz acumula 0", jogo.producao_acumulada(q) == 0)


func _relogio_voltando(r, jogo: Node) -> void:
	jogo.relogio_teste = T0
	jogo.verificar_relogio()
	var s: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(25, 28), true)
	jogo.relogio_teste = T0 + 20
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(28, 36))  # obra de 20 s: termina em T0+40
	jogo.relogio_teste = T0 + 30
	jogo.verificar_relogio()
	var prod_antes: int = jogo.producao_acumulada(s)  # 3 (30 s a 6 por minuto)
	jogo.relogio_teste = T0 + 30 - 86400  # o jogador voltou o relogio 1 dia
	r.checar("relogio voltando: decorrido nunca negativo", jogo.decorrido(T0) == 0)
	r.checar("relogio voltando: faltam >= 0 s (sem numero negativo)", jogo.segundos_para_terminar(q) >= 0)
	jogo.verificar_relogio()  # o Timer de 1 s faz isto sozinho
	r.checar("relogio voltando: obra pronta continua pronta e a producao guardada nao some",
		jogo.obra_pronta(s) and jogo.producao_acumulada(s) == prod_antes,
		"pronta=%s prod=%s (antes %s)" % [jogo.obra_pronta(s), jogo.producao_acumulada(s), prod_antes])
	r.checar("relogio voltando: obra em andamento continua faltando os mesmos 10 s",
		jogo.segundos_para_terminar(q) == 10 and not jogo.obra_pronta(q), "faltam %s" % jogo.segundos_para_terminar(q))
	jogo.relogio_teste = T0 + 30 - 86400 + 60
	r.checar("relogio voltando: a producao segue contando dali", jogo.producao_acumulada(s) == prod_antes + 6,
		"prod=%s" % jogo.producao_acumulada(s))


func _sinal_so_com_mudanca(r, jogo: Node) -> void:
	jogo.recursos = {"ouro": 10, "madeira": 10, "pedra": 0, "comida": 10}
	var n := [0]
	var contar := func(): n[0] += 1
	jogo.recursos_mudaram.connect(contar)
	jogo.adicionar("ouro", 0)
	jogo.adicionar("pedra", -5)  # ja esta em 0
	jogo.gastar({})
	jogo.gastar({"ouro": 0})
	r.checar("recursos_mudaram nao e emitido sem mudanca", n[0] == 0, "emitiu %d vezes" % n[0])
	jogo.adicionar("ouro", 1)
	r.checar("recursos_mudaram e emitido 1 vez quando muda", n[0] == 1, "emitiu %d vezes" % n[0])
	jogo.recursos_mudaram.disconnect(contar)


func _construcao_sem_arte(r, jogo: Node, mapa: Node) -> void:
	var c: Dictionary = jogo.adicionar_construcao("fazenda", Vector2i(40, 22), true)
	# a fazenda ja tem arte: a copia sem textura faz o papel de uma ficha cuja arte ainda nao existe
	var sem_arte: DadosConstrucao = jogo.ficha("fazenda").duplicate()
	sem_arte.textura = null
	sem_arte.texturas_estagio = []
	var n: Node2D = mapa.CENA_CONSTRUCAO.instantiate()
	n.configurar(c, sem_arte, mapa)
	mapa.add_child(n)
	r.checar("construcao sem arte (textura vazia) entra no mapa sem erro e sem desenho",
		n.texture == null and n.get_meta("nome") == "Fazenda" and jogo.ficha("fazenda").textura != null)
	n.queue_free()
	# fichas continuam so leitura depois de tudo isso
	var f = load("res://construcoes/fichas/serraria.tres")
	var d = ResourceLoader.load("res://construcoes/fichas/serraria.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	r.checar("ficha da serraria igual ao disco depois de obra, producao e coleta",
		f.custo == d.custo and f.capacidade == d.capacidade and f.producao_por_minuto == d.producao_por_minuto)


func _so_dados_simples(v) -> bool:
	match typeof(v):
		TYPE_DICTIONARY:
			return v.keys().all(func(k): return k is String) and v.values().all(_so_dados_simples)
		TYPE_ARRAY:
			return v.all(_so_dados_simples)
		TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_BOOL:
			return true
	return false
