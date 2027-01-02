extends RefCounted
## Testes do lote L1, parte 3: o acampamento do senhor da floresta no mundo grande
## (senhor/acampamento.gd). Os numeros e textos decididos estao escritos a mao. Cada regra tem uma
## copia quebrada que tem que reprovar:
## a) Novo jogo: o heroi acorda no ponto de nascer de sempre, com a fogueira do senhor (2x2), a
##    barraca (2x2) e o senhor ao lado, em terra, sem arvore, barrando o passo; a arte do L1b
##    (fogueira de 6 quadros, pe 32,104, chao queimado embaixo, barraca pe 32,88); a fogueira nao e
##    construcao do Jogo;
##    perto do senhor aparece a fala, e a do dia 1 aponta a vila a leste; reabrir poe tudo no mesmo
##    lugar; partida sem senhor nao tem acampamento (e ele nem processa);
## b) fim dos 3 dias com o mundo aberto: "+ Machado velho", o machado na mochila, a despedida; o
##    senhor e a fogueira so somem quando o senhor sai da tela, e o save grava "foi";
## c) partindo (lote L1b: longe no fim dos 3 dias; antes: fundou antes): some so fora da tela e
##    deixa o bilhete no lugar dele; pisar perto do bilhete mostra o texto e da o machado velho; o save grava;
## d) fundar em cima do acampamento na despedida (lote L1b: guiando nao funda): ele some na hora e o
##    senhor vai de vez, com o machado na mochila;
## e) a mochila na tela (ui/mochila.gd): o botao "Mochila" no mundo, no chao (80 px, dentro da tela,
##    sem cobrir outro botao), abre a lista (vazia ou com o machado velho, que nao se vende nem se
##    perde) e o Esc fecha;
## f) lote L1b: com o senhor guiando, "Fundar vila" nao abre a previa e mostra "Espere o senhor da
##    floresta" em cima do heroi (um so, mesmo tocando de novo); fundar_aqui nao funda;
## g) lote L1b: longe do senhor no fim dos 3 dias ele vai sem entregar o machado (sem "+ Machado
##    velho") e deixa o bilhete; o save grava; fundar longe do bilhete avisa "O senhor deixou um
##    bilhete no acampamento" e o machado continua no bilhete; fundar em cima do bilhete le ali.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const UiCabe := preload("res://testes/ui_cabe.gd")
const TEXTO_ESPERE := "Espere o senhor da floresta"  ## lote L1b
const TEXTO_BILHETE_AVISO := "O senhor deixou um bilhete no acampamento"  ## lote L1b
const Falas := preload("res://senhor/falas.gd")
const ACAMPAMENTO := "res://senhor/acampamento.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"

# numeros e textos escritos a mao
const T0 := 1_800_000_000
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const TELA := Vector2i(1280, 720)
const DIAS := 3
const LONGE := 60                 ## casas: o senhor fica fora da tela
const GANHOU := "+ Machado velho"
const MACHADO := "machado_velho"
const DISTANCIA_LONGE_BILHETE := 3  ## casas: daqui o bilhete ainda nao e lido

var r
var jogo: Node
var save: Node
var telas: Node


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	telas = r.root.get_node("Telas")
	var relogio: int = jogo.relogio_teste
	var no_process: bool = jogo.relogio_do_dia_no_process
	var hora: float = jogo.hora_do_dia
	var modo: String = jogo.modo_camera
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	for parte in [_acampamento, _fim_dos_dias, _partindo, _fundar_em_cima, _mochila_na_tela, _espere_o_senhor, _longe_no_fim]:
		await parte.call()
		_sair()
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes
	CopiaMapa.apagar()
	jogo.novo_jogo()
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	save.bloqueado = false
	save.carregar()
	jogo.hora_do_dia = hora
	jogo.modo_camera = modo
	jogo.relogio_do_dia_no_process = no_process
	jogo.relogio_teste = relogio


# ---------------------------------------------------------------- ajudantes

func _sair() -> void:
	jogo.modo_camera = "chao"
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	telas.trocando = false
	save.bloqueado = false


## Copia de um arquivo com um trecho trocado. null se o trecho nao aparece uma vez ou se nao compila.
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Partida do mundo 2027 sem vila, com o senhor no estado "estado" ("" = sem senhor) desde o dia 1.
func _partida(estado: String) -> void:
	jogo.relogio_teste = T0
	jogo.relogio_do_dia_no_process = false
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	jogo.hora_do_dia = 100.0
	if estado != "":
		jogo.comecar_acampamento()
		jogo.senhor["estado"] = estado


## Abre o mundo; com "s" (copia do acampamento), troca o acampamento de verdade por ela.
func _abrir(s: GDScript = null) -> Node:
	r.root.size = TELA
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	r.root.add_child(m)
	if s != null:
		var velho: Node = m.acampamento
		velho._tirar_acampamento()
		if velho.bilhete != null:
			velho.bilhete.free()
		m.remove_child(velho)
		velho.free()
		var a: Node = s.new()
		a.name = "Acampamento"
		m.add_child(a)
		m.acampamento = a
		a.configurar(m, m.casa_inicial_heroi())
	return m


func _fechar(m: Node) -> void:
	if is_instance_valid(m):
		r.root.remove_child(m)
		m.free()


## Poe o heroi em "casa" e a camera em cima dele, e espera uns quadros (a camera chega).
func _pisar(m: Node, casa: Vector2i) -> void:
	m.heroi.pos_mapa = Vector2(casa)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(casa, -1)
	m.heroi.camera.reset_smoothing()
	for i in 4:
		await r.process_frame


func _no_disco() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	return d if d is Dictionary else {}


func _ganhos(m: Node, texto: String) -> bool:
	return m.objetos.get_children().any(func(c): return c is Label and c.text == texto)


## O no do acampamento com o nome "nome" ("FogueiraSenhor", "Senhor", "BilheteSenhor") ou null.
func _no(m: Node, nome: String) -> Node:
	return m.objetos.get_node_or_null(nome)


# ---------------------------------------------------------------- a) o acampamento

func _erros_acampamento(s: GDScript) -> Array:
	var p := []
	_partida("guiando")
	var m := _abrir(s)
	await _pisar(m, NASCIMENTO_2027)
	var a: Node = m.acampamento
	var casas: Array = a.casas()
	if a.lugar.is_empty() or casas.size() != 9:
		_fechar(m)
		return ["lugar: o acampamento nao coube perto do nascimento (%s)" % [a.lugar]]
	if m.casa_inicial_heroi() != NASCIMENTO_2027 or NASCIMENTO_2027 in casas:
		p.append("nascer: nasce em %s e o acampamento %s" % [m.casa_inicial_heroi(), casas])
	var longe := 0
	for k: Vector2i in casas:
		longe = maxi(longe, maxi(absi(k.x - NASCIMENTO_2027.x), absi(k.y - NASCIMENTO_2027.y)))
		if m.chao_bloqueia(k) or m.natureza_na_casa(k) != "" or m.pode_andar(k):
			p.append("casas: %s na agua %s, natureza \"%s\", anda %s" % [k, m.chao_bloqueia(k), m.natureza_na_casa(k), m.pode_andar(k)])
	if longe > 3:
		p.append("ao lado: o acampamento vai ate %d casas do nascimento" % longe)
	if _no(m, "FogueiraSenhor") == null or _no(m, "Senhor") == null or not jogo.fogueira().is_empty() \
			or not jogo.construcoes.is_empty():
		p.append("fogueira: do senhor %s, senhor %s, do Jogo %s" % [_no(m, "FogueiraSenhor"), _no(m, "Senhor"), jogo.construcoes])
	if m.perto_da_fogueira():
		p.append("fogueira: a do senhor da o botao Construir")
	var barraca: Node = _no(m, "BarracaSenhor")
	var chao: Node = m.camada_chao.get_node_or_null("ChaoFogueiraSenhor") if m.camada_chao != null else null
	if barraca == null or chao == null or a.fogueira.hframes != 6 or a.fogueira.offset != -Vector2(32, 104) \
			or barraca.offset != -Vector2(32, 88) or chao.position != a.fogueira.position:
		p.append("arte: barraca %s, chao %s, fogueira %d quadros" % [barraca, chao, a.fogueira.hframes])
	var casa_senhor: Vector2i = a.lugar[1]
	await _pisar(m, casa_senhor + Vector2i(0, 3))
	if not a.fala.visible or a.fala.position.y < 60.0 or not (a.fala.text in Falas.GUIANDO[0]):
		p.append("fala: perto do senhor, visivel %s, \"%s\"" % [a.fala.visible, a.fala.text])
	await _pisar(m, casa_senhor + Vector2i(0, 8))
	if a.fala.visible:
		p.append("fala: longe do senhor a fala ficou")
	var lugar_antes: Array = a.lugar.duplicate()
	_fechar(m)
	m = _abrir(s)
	await _pisar(m, NASCIMENTO_2027)
	if m.acampamento.lugar != lugar_antes or _no(m, "Senhor") == null:
		p.append("reabrir: lugar %s (era %s)" % [m.acampamento.lugar, lugar_antes])
	_fechar(m)
	# sem senhor: nada
	_partida("")
	m = _abrir(s)
	await _pisar(m, NASCIMENTO_2027)
	if _no(m, "FogueiraSenhor") != null or _no(m, "Senhor") != null or m.acampamento.is_processing():
		p.append("sem senhor: tem acampamento (ou processa)")
	_fechar(m)
	return p


func _acampamento() -> void:
	r.checar("L1 a: a fala do dia 1 aponta a vila a leste", Falas.GUIANDO[0].any(func(x): return "leste" in x))
	var p: Array = await _erros_acampamento(null)
	r.checar("L1 a: o heroi acorda no nascimento com a fogueira do senhor e ele ao lado (terra, sem arvore, barrando); fala perto; reabre igual; sem senhor, nada",
		p.is_empty(), str(p))
	var copias := [
		["\t\tif casas_de(canto, casa_senhor, canto_barraca).all(func(k): return k != casa_nascer and not m.chao_bloqueia(k)):\n",
			"\t\tif true:\n\t\t\treturn [casa_nascer, casa_nascer, casa_nascer]\n", "nascer", "o acampamento em cima do heroi"],
		["\t\tmapa.ocupacao[k] = senhor if i == l.size() - 1 else fogueira\n", "\t\tpass\n", "casas", "o acampamento nao barra o passo"],
		["\tvar perto: bool = mapa.heroi.pos_mapa.distance_to(Vector2(lugar[1])) <= DISTANCIA_FALA\n",
			"\tvar perto := true\n", "fala", "a fala aparece longe"],
		["\tvar no_acampamento: bool = Jogo.senhor_no_acampamento() and not lugar.is_empty()\n",
			"\tvar no_acampamento: bool = not lugar.is_empty()\n", "sem senhor", "acampamento sem senhor"],
	]
	for c in copias:
		var s := _copia(ACAMPAMENTO, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_acampamento(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("L1 a: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- b) fim dos 3 dias

func _erros_fim(s: GDScript) -> Array:
	var p := []
	_partida("guiando")
	var m := _abrir(s)
	await _pisar(m, NASCIMENTO_2027)
	var a: Node = m.acampamento
	jogo.dia = 1 + DIAS - 1
	a._a_cada_segundo()
	if jogo.estado_senhor() != "guiando" or jogo.tem_item(MACHADO):
		p.append("dia 3: ja se despediu")
	jogo.dia = 1 + DIAS
	a._a_cada_segundo()
	await r.process_frame
	if jogo.estado_senhor() != "despedida" or not jogo.tem_item(MACHADO) or not _ganhos(m, GANHOU):
		p.append("fim: %s, machado %s, \"%s\" na tela %s" % [jogo.estado_senhor(), jogo.tem_item(MACHADO), GANHOU, _ganhos(m, GANHOU)])
	if _no(m, "Senhor") == null or _no(m, "FogueiraSenhor") == null:
		p.append("na tela: sumiu com o senhor na tela")
	await _pisar(m, NASCIMENTO_2027 + Vector2i(LONGE, 0))
	if _no(m, "Senhor") != null or _no(m, "FogueiraSenhor") != null or jogo.estado_senhor() != "foi":
		p.append("fora da tela: ficou %s, senhor %s" % [jogo.estado_senhor(), _no(m, "Senhor")])
	if _no_disco().get("senhor", {}).get("estado") != "foi":
		p.append("save: no disco o senhor esta %s" % [_no_disco().get("senhor")])
	for k: Vector2i in a.casas():
		if m.ocupacao.get(k) != null and not (m.ocupacao.get(k) is Sprite2D and m.ocupacao.get(k).has_meta("casa")):
			p.append("fora da tela: a casa %s ficou barrada" % k)
	_fechar(m)
	return p


func _fim_dos_dias() -> void:
	var p: Array = await _erros_fim(null)
	r.checar("L1 b: no fim dos 3 dias o senhor da o machado velho (\"+ Machado velho\") e some com a fogueira so fora da tela; o save grava",
		p.is_empty(), str(p))
	var copias := [
		["\t\t\t\tand _quadros > QUADROS_SEM_CONFERIR and not na_tela(senhor.global_position):\n",
			"\t\t\t\tand _quadros > QUADROS_SEM_CONFERIR:\n", "na tela", "some com o senhor na tela"],
		["\tsumiu_na_tela += 1\n\t_tirar_acampamento()\n\tJogo.senhor_saiu_da_tela()\n", "\tsumiu_na_tela += 1\n", "fora da tela", "nao some"],
		["\tJogo.conferir_senhor()\n\t_segundos += 1\n", "\t_segundos += 1\n", "fim", "o segundo nao confere o fim"],
		["\t\tmapa._mostrar_ganho(mapa.heroi.position + Vector2(0, ALTURA_GANHO), Falas.GANHOU_MACHADO)\n\t\tSave.salvar_agora.call_deferred()",
			"\t\tSave.salvar_agora.call_deferred()", "fim", "sem o aviso do machado"],
	]
	for c in copias:
		var s := _copia(ACAMPAMENTO, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_fim(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("L1 b: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- c) fundou antes: o bilhete

func _erros_partindo(s: GDScript) -> Array:
	var p := []
	_partida("bilhete")
	var n := _abrir(s)
	if not n.sem_objeto.has(n.acampamento.lugar[1]):
		p.append("bilhete: arvore pode cobrir")
	_fechar(n)
	_partida("partindo")
	var m := _abrir(s)
	await _pisar(m, NASCIMENTO_2027)
	var a: Node = m.acampamento
	if _no(m, "Senhor") == null or jogo.estado_senhor() != "partindo":
		p.append("na tela: sumiu com o senhor na tela (%s)" % jogo.estado_senhor())
	var casa_senhor: Vector2i = a.lugar[1]
	await _pisar(m, NASCIMENTO_2027 + Vector2i(LONGE, 0))
	var b: Node = _no(m, "BilheteSenhor")
	if _no(m, "Senhor") != null or jogo.estado_senhor() != "bilhete" or b == null or b.casa != casa_senhor:
		p.append("bilhete: ficou %s, bilhete %s" % [jogo.estado_senhor(), b])
	if jogo.tem_item(MACHADO):
		p.append("bilhete: o machado veio antes de ler")
	if _no_disco().get("senhor", {}).get("estado") != "bilhete":
		p.append("save: no disco o senhor esta %s" % [_no_disco().get("senhor")])
	await _pisar(m, casa_senhor + Vector2i(0, DISTANCIA_LONGE_BILHETE))
	if jogo.tem_item(MACHADO) or jogo.estado_senhor() != "bilhete":
		p.append("ler: leu de longe (a %d casas)" % DISTANCIA_LONGE_BILHETE)
	await _pisar(m, casa_senhor)
	if jogo.estado_senhor() != "foi" or not jogo.tem_item(MACHADO) or _no(m, "BilheteSenhor") != null:
		p.append("ler: ficou %s, machado %s, bilhete %s" % [jogo.estado_senhor(), jogo.tem_item(MACHADO), _no(m, "BilheteSenhor")])
	if a.texto_bilhete == null or not a.texto_bilhete.visible or a.texto_bilhete.text != Falas.BILHETE:
		p.append("ler: o texto do bilhete nao apareceu")
	if _no_disco().get("inventario", {}).get(MACHADO, 0) != 1.0:
		p.append("save: o machado nao foi gravado (%s)" % [_no_disco().get("inventario")])
	_fechar(m)
	return p


func _partindo() -> void:
	var p: Array = await _erros_partindo(null)
	r.checar("L1 c: fundou antes: o senhor some so fora da tela e deixa o bilhete; ler perto mostra o texto e da o machado velho; grava",
		p.is_empty(), str(p))
	var copias := [
		["\tvar com_bilhete: bool = Jogo.estado_senhor() == Jogo.SENHOR_BILHETE and not lugar.is_empty()\n",
			"\tvar com_bilhete := false\n", "bilhete", "sem bilhete no chao"],
		["\tif bilhete != null and mapa.heroi.pos_mapa.distance_to(Vector2(bilhete.casa)) <= DISTANCIA_BILHETE:\n",
			"\tif bilhete != null:\n", "ler", "le de longe"],
		["\t_mostrar_bilhete()\n\trefazer()\n\tSave.salvar_agora()\n", "\trefazer()\n\tSave.salvar_agora()\n", "ler", "sem o texto do bilhete"],
	]
	for c in copias:
		var s := _copia(ACAMPAMENTO, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_partindo(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("L1 c: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- d) fundar em cima

## Abre o mundo com o script do mapa trocado por "sm" (copia quebrada), ou o de verdade.
func _abrir_com_mapa(sm: GDScript) -> Node:
	if sm == null:
		return _abrir()
	r.root.size = TELA
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	m.set_script(sm)
	r.root.add_child(m)
	return m


func _erros_em_cima(sm: GDScript) -> Array:
	var p := []
	_partida("despedida")  # lote L1b: guiando nao funda
	jogo.dar_item(MACHADO)
	var m := _abrir_com_mapa(sm)
	await _pisar(m, NASCIMENTO_2027)
	if not m.fundar_aqui():
		_fechar(m)
		return ["fundar: nao fundou no nascimento (teste invalido)"]
	await r.process_frame
	if _no(m, "Senhor") != null or _no(m, "FogueiraSenhor") != null or _no(m, "BilheteSenhor") != null:
		p.append("em cima: o acampamento ficou dentro da vila")
	if jogo.estado_senhor() != "foi" or not jogo.tem_item(MACHADO):
		p.append("em cima: ficou %s, machado %s" % [jogo.estado_senhor(), jogo.tem_item(MACHADO)])
	if jogo.fogueira().is_empty():
		p.append("em cima: a vila ficou sem a fogueira dela")
	_fechar(m)
	return p


func _fundar_em_cima() -> void:
	var p: Array = await _erros_em_cima(null)
	r.checar("L1 d: fundar em cima do acampamento na despedida: ele some na hora e o senhor vai de vez (machado na mochila)",
		p.is_empty(), str(p))
	var s := CopiaMapa.copia("res://mundo/mapa_mundo.gd",
		"\tif acampamento != null:\n\t\tacampamento.depois_de_fundar(lugar)  # lote L1: a vila em cima do acampamento tira ele\n", "")
	var quebrou := false
	if s != null:
		quebrou = (await _erros_em_cima(s)).any(func(x): return x.begins_with("em cima"))
	r.checar("L1 d: copia quebrada (fundar nao confere o acampamento): o teste REPROVA", quebrou)



# ---------------------------------------------------------------- e) a mochila na tela

func _textos_da_mochila(hud: Node) -> String:
	return "\n".join(hud.mochila.lista.get_children().map(func(c): return c.text))


func _mochila_na_tela() -> void:
	_partida("")
	var m := _abrir()
	await _pisar(m, NASCIMENTO_2027)
	var hud: Node = m.hud
	var b: Button = hud.botao_mochila
	var p := []
	for lado in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		r.root.size = lado
		for i in 3:
			await r.process_frame
		var raizes := [hud]
		var nome := "mundo %dx%d" % [lado.x, lado.y]
		if not b.is_visible_in_tree():
			p.append("%s: sem o botao Mochila" % nome)
		p.append_array(UiCabe.problemas(raizes, Rect2(Vector2.ZERO, Vector2(lado))))
		p.append_array(UiCabe.botoes_pequenos(raizes))
		p.append_array(UiCabe.sobrepostos(raizes))
	r.root.size = TELA
	b.pressed.emit()
	await r.process_frame
	if not hud.mochila.visible or _textos_da_mochila(hud) != "A mochila está vazia.":
		p.append("vazia: aberta %s, \"%s\"" % [hud.mochila.visible, _textos_da_mochila(hud)])
	jogo.dar_item(MACHADO)
	await r.process_frame
	var texto := _textos_da_mochila(hud)
	if not ("Machado velho" in texto) or not ("Não se vende" in texto):
		p.append("com o machado: \"%s\"" % texto)
	p.append_array(UiCabe.problemas([hud.mochila], Rect2(Vector2.ZERO, Vector2(TELA))))
	if not hud.painel_aberto():
		p.append("aberta: o mapa nao sabe que a mochila esta aberta")
	if not hud._fechar_outro() or hud.mochila.visible:
		p.append("Esc: nao fechou a mochila")
	_fechar(m)
	r.checar("L1 e: o botao Mochila no mundo (80 px, cabe, sem cobrir outro) abre a lista (vazia ou com o machado velho, que fica) e o Esc fecha",
		p.is_empty(), str(p))


# ---------------------------------------------------------------- f) espere o senhor (lote L1b)

func _erros_espere(sm: GDScript) -> Array:
	var p := []
	_partida("guiando")
	var m := _abrir_com_mapa(sm)
	await _pisar(m, NASCIMENTO_2027)
	m.hud.fundar.pressed.emit()
	await r.process_frame
	m.hud.fundar.pressed.emit()
	await r.process_frame
	var avisos: int = m.objetos.get_children().filter(func(c): return c is Label and c.text == TEXTO_ESPERE).size()
	if m.previa != null:
		p.append("guiando: a previa de fundar abriu")
	if avisos != 1:
		p.append("aviso: %d \"%s\" na tela (era 1)" % [avisos, TEXTO_ESPERE])
	if m.fundar_aqui() or jogo.vila_fundada() or jogo.estado_senhor() != "guiando":
		p.append("guiando: fundou (o senhor ficou %s)" % jogo.estado_senhor())
	if m.previa != null:
		m.fechar_previa()
	_fechar(m)
	return p


func _espere_o_senhor() -> void:
	var p: Array = await _erros_espere(null)
	r.checar("L1b f: com o senhor guiando, Fundar vila nao abre a previa, avisa \"%s\" (um so) e nao funda" % TEXTO_ESPERE,
		p.is_empty(), str(p))
	var copias := [
		["\tif Jogo.senhor_segura_a_vila():\n\t\t_aviso_em_cima(TEXTO_ESPERE_SENHOR)\n\t\treturn\n", "", "guiando", "a previa abre com o senhor guiando"],
		["\t\t_aviso_em_cima(TEXTO_ESPERE_SENHOR)\n", "\t\tpass\n", "aviso", "sem o aviso"],
		["\tif heroi != null and not objetos.get_children().any(func(c): return c is Label and c.text == texto):\n",
			"\tif heroi != null:\n", "aviso", "o aviso repete"],
	]
	for c in copias:
		var s := CopiaMapa.copia("res://mundo/mapa_mundo.gd", c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_espere(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("L1b f: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- g) longe no fim (lote L1b)

## "sa": copia do acampamento; "sm": copia do mapa (so uma das duas).
func _erros_longe(sa: GDScript, sm: GDScript) -> Array:
	var p := []
	for em_cima in [false, true]:
		_partida("guiando")
		var m: Node = _abrir_com_mapa(sm) if sm != null else _abrir(sa)
		await _pisar(m, NASCIMENTO_2027 + Vector2i(LONGE, 0))
		var a: Node = m.acampamento
		jogo.dia = 1 + DIAS
		a._a_cada_segundo()
		for i in 3:
			await r.process_frame
		if jogo.tem_item(MACHADO) or _ganhos(m, GANHOU):
			p.append("longe: o machado veio na mao")
		if jogo.estado_senhor() != "bilhete" or _no(m, "BilheteSenhor") == null or _no(m, "Senhor") != null:
			p.append("longe: ficou %s, bilhete %s, senhor %s" % [jogo.estado_senhor(), _no(m, "BilheteSenhor"), _no(m, "Senhor")])
		if _no_disco().get("senhor", {}).get("estado") != "bilhete":
			p.append("save: no disco o senhor esta %s" % [_no_disco().get("senhor")])
		if a.bilhete == null:
			_fechar(m)
			return p
		if not em_cima:
			a.bilhete.casa = NASCIMENTO_2027 + Vector2i(LONGE, 0)  # o bilhete fora da vila
		await _pisar(m, NASCIMENTO_2027)
		if not m.fundar_aqui():
			_fechar(m)
			return p + ["fundar: nao fundou no nascimento (teste invalido)"]
		var avisos: int = m.objetos.get_children().filter(func(c): return c is Label and c.text == TEXTO_BILHETE_AVISO).size()
		if em_cima:
			if not jogo.tem_item(MACHADO) or jogo.estado_senhor() != "foi" or avisos != 0:
				p.append("em cima do bilhete: machado %s, ficou %s, %d avisos" % [jogo.tem_item(MACHADO), jogo.estado_senhor(), avisos])
		elif avisos != 1 or jogo.tem_item(MACHADO) or jogo.estado_senhor() != "bilhete":
			p.append("aviso: %d \"%s\", machado %s, ficou %s" % [avisos, TEXTO_BILHETE_AVISO, jogo.tem_item(MACHADO), jogo.estado_senhor()])
		_fechar(m)
	return p


func _longe_no_fim() -> void:
	var p: Array = await _erros_longe(null, null)
	r.checar("L1b g: longe no fim dos 3 dias o senhor vai sem entregar e deixa o bilhete; fundar longe dele avisa \"%s\"; em cima, le ali" % TEXTO_BILHETE_AVISO,
		p.is_empty(), str(p))
	var copias := [
		["\t\tand mapa.heroi.pos_mapa.distance_to(Vector2(lugar[1])) <= DISTANCIA_ENTREGA)\n", "\t\tor true)\n", "longe", "entrega de longe"],
		["\t\tif bilhete != null and area.has_point(bilhete.casa):\n\t\t\tler_bilhete()  # lote L1b: a vila cobre o bilhete: le ali\n",
			"\t\tpass\n", "em cima do bilhete", "a vila cobre o bilhete sem ler"],
	]
	for c in copias:
		var s := _copia(ACAMPAMENTO, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_longe(s, null)).any(func(x): return x.begins_with(c[2]))
		r.checar("L1b g: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
	var sm := CopiaMapa.copia("res://mundo/mapa_mundo.gd",
		"\t\t_aviso_em_cima(TEXTO_BILHETE_NO_ACAMPAMENTO)  # lote L1b: o senhor foi sem entregar o machado\n", "\t\tpass\n")
	var quebrou_aviso := false
	if sm != null:
		quebrou_aviso = (await _erros_longe(null, sm)).any(func(x): return x.begins_with("aviso"))
	r.checar("L1b g: copia quebrada (fundar sem o aviso do bilhete): o teste REPROVA", quebrou_aviso)
