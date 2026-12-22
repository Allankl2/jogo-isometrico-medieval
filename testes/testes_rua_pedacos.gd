extends RefCounted
## Testes do lote M2 do mapa novo: a rua sai do gerador do mundo (3x3 pedacos de 16x16),
## com reserva de nos, e o Telas gera o mundo numa thread. Chamado com a rua aberta (semente
## 2027). Cada regra com copia quebrada que reprova:
## - a rua e igualzinha aos dados do mundo da semente da partida;
## - desmontar e montar pedacos reaproveita os nos da reserva (nenhum no novo);
## - gerar o mundo nao trava a tela (thread; a tela continua desenhando);
## - fechar o jogo no meio da geracao nao estraga o save (o de antes abre igual);
## - o heroi sempre nasce numa casa livre, mesmo se a casa salva virou arvore ou agua.

const Gerador := preload("res://mundo/gerador_mundo.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const ResumoMapa := preload("res://medidor/resumo_mapa.gd")
## Tetos no PC (provisorios): montar um pedaco e chamar o preparar_mundo.
const TETO_MS_PEDACO := 8.0
const TETO_MS_PEDIR := 30.0

var r
var rua: Node


func rodar(executor, jogo: Node, mapa_rua: Node) -> void:
	r = executor
	rua = mapa_rua
	_igual_aos_dados(jogo)
	await _reserva()
	await _sem_travar()
	_fechar_no_meio(jogo)
	_heroi_em_casa_livre()


func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if not de in fonte:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


# ---------------------------------------------------------------- igual aos dados

## Diferencas entre a rua montada "m" e os dados do mundo "d".
func _diferencas(m: Node, d: RefCounted) -> Array:
	var p := []
	for y in d.tamanho:
		for x in d.tamanho:
			var c := Vector2i(x, y)
			var n: int = d.nivel_em(c)
			var t: int = d.chao_em(c)
			var f: int = m.chao.get_cell_source_id(c)
			var certo: int = m.CHAO[n]
			if t == Dados.AGUA or t == Dados.FOSSO:
				certo = m.AGUA[n]
			elif t == Dados.CAMINHO:
				certo = m.CAMINHO[n]
			if f != certo:
				p.append("chao %s: %d em vez de %d" % [c, f, certo])
			var o: int = d.objeto_em(c)
			var no: Node = m.ocupacao.get(c)
			if o != Dados.NADA and (no == null or no.get_meta("nome") != Dados.NOMES_OBJETO[o]):
				p.append("falta %s em %s" % [Dados.NOMES_OBJETO[o], c])
			if o == Dados.NADA and no is Sprite2D and no.has_meta("nome"):
				p.append("sobra objeto em %s" % c)
			if p.size() > 3:
				return p
	return p


func _igual_aos_dados(jogo: Node) -> void:
	var d: RefCounted = Gerador.gerar(jogo.semente_rua, rua.LADO_PEDACOS)
	var objetos := 0
	for n in rua.objetos.get_children():
		if n is Sprite2D and n.has_meta("nome"):
			objetos += 1
	var com_objeto := 0
	for i in d.objeto.size():
		if d.objeto[i] != Dados.NADA:
			com_objeto += 1
	var p := _diferencas(rua, d)
	r.checar("rua 3x3 pedacos (48x48) com a semente da partida (%d): cada casa e cada arvore/pedra iguais aos dados do gerador (%d objetos)" % [jogo.semente_rua, com_objeto],
		rua.semente == jogo.semente_rua and rua.TAMANHO == d.tamanho and p.is_empty() and objetos == com_objeto
		and rua.montados.size() == 9 and d.chegada == rua.CASA_CHEGADA_PONTE and d.casas_ponte == rua.CASAS_PONTE,
		"%s; %d objetos na cena" % [p, objetos])
	var outro: RefCounted = Gerador.gerar(jogo.semente_rua + 1, rua.LADO_PEDACOS)
	r.checar("conferencia: com os dados de outra semente a mesma rua da diferente (o teste enxerga a troca)",
		not _diferencas(rua, outro).is_empty())


# ---------------------------------------------------------------- reserva de nos

## Rua de prova com o script "s" (sem o _ready: nada de heroi, goblins nem camera), montando
## os dados da rua aberta.
func _rua_de_prova(s: GDScript) -> Node:
	var m: Node = load("res://rua/rua.tscn").instantiate()
	m.set_script(s)
	m.mundo = rua.mundo
	m.name = "RuaDeProva"
	m.visible = false
	r.root.add_child(m)
	m.hud.visible = false
	return m


## Monta tudo, desmonta 3 pedacos e monta de novo. Devolve [problemas, ms por pedaco].
func _ida_e_volta(s: GDScript) -> Array:
	var m := _rua_de_prova(s)
	var t0 := Time.get_ticks_usec()
	for py in 3:
		for px in 3:
			m.montar_pedaco(Vector2i(px, py))
	var ms := (Time.get_ticks_usec() - t0) / 9000.0
	var p := []
	var antes: String = ResumoMapa.resumo(m)
	var nos: int = m.nos_criados
	var ocupadas: int = m.ocupacao.size()
	var tirados := [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 1)]
	var na_reserva := 0
	for q in tirados:
		na_reserva += m.montados[q].size()
		m.desmontar_pedaco(q)
	var vazio := true
	for q in tirados:
		for y in 16:
			for x in 16:
				if m.chao.get_cell_source_id(q * 16 + Vector2i(x, y)) != -1 or m.ocupacao.has(q * 16 + Vector2i(x, y)):
					vazio = false
	if not vazio or m.tamanho_reserva() != na_reserva or m.ocupacao.size() != ocupadas - na_reserva:
		p.append("desmontar nao limpou: reserva %d de %d" % [m.tamanho_reserva(), na_reserva])
	for q in tirados:
		m.montar_pedaco(q)
	m.montar_pedaco(Vector2i(1, 1))  # montar de novo o que ja esta montado: nada muda
	if ResumoMapa.resumo(m) != antes:
		p.append("remontado ficou diferente")
	if m.nos_criados != nos or m.tamanho_reserva() != 0:
		p.append("criou %d nos novos (reserva com %d)" % [m.nos_criados - nos, m.tamanho_reserva()])
	if m.ocupacao.size() != ocupadas:
		p.append("ocupacao %d em vez de %d" % [m.ocupacao.size(), ocupadas])
	m.free()
	return [p, ms]


func _sem_ready(caminho_de: String = "", para: String = "") -> GDScript:
	var fonte := FileAccess.get_file_as_string("res://rua/mapa_rua.gd")
	var s := GDScript.new()
	s.source_code = fonte.replace("func _ready() -> void:", "func _ready_desligado() -> void:")
	if caminho_de != "":
		if not caminho_de in s.source_code:
			return null
		s.source_code = s.source_code.replace(caminho_de, para)
	return s if s.reload() == OK else null


func _reserva() -> void:
	var certo := _ida_e_volta(_sem_ready())
	r.checar("reserva de nos: desmontar 3 pedacos guarda as arvores e pedras; montar de novo reusa todas (nenhum no novo) e a rua fica igual",
		certo[0].is_empty(), str(certo[0]))
	r.checar("custo no PC: montar um pedaco (chao + objetos) leva menos de %.0f ms" % TETO_MS_PEDACO,
		certo[1] < TETO_MS_PEDACO, "%.2f ms" % certo[1])
	print("    (montar 1 pedaco: %.2f ms no PC)" % certo[1])
	var quebrada := _sem_ready("		_reserva.append(s)\n", "		s.queue_free()\n")
	r.checar("copia quebrada (desmontar joga os nos fora): o teste da reserva REPROVA",
		quebrada != null and not _ida_e_volta(quebrada)[0].is_empty())
	await r.process_frame


# ---------------------------------------------------------------- sem travar

## Pede o mundo grande (12x12, ~0,4 s no PC) e conta os quadros desenhados ate ficar pronto.
## Devolve [ms do pedido, quadros, pior quadro ms, thread da geracao].
func _pedir(t: Node) -> Array:
	var t0 := Time.get_ticks_usec()
	t.preparar_mundo(777, 12)
	var pedir_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var quadros := 0
	var pior := 0.0
	var ultimo := Time.get_ticks_usec()
	while not t.mundo_pronto() and quadros < 2000:
		await r.process_frame
		var agora := Time.get_ticks_usec()
		pior = maxf(pior, (agora - ultimo) / 1000.0)
		ultimo = agora
		quadros += 1
	var d: RefCounted = t.mundo_da_rua(777, 12)
	return [pedir_ms, quadros, pior, t.thread_do_ultimo_mundo, d.tamanho if d else 0]


func _sem_travar() -> void:
	var telas: Node = r.root.get_node("Telas")
	r.checar("a rua aberta veio do mundo gerado na thread do Telas (nao na principal)",
		telas.thread_do_ultimo_mundo != OS.get_main_thread_id())
	var v: Array = await _pedir(telas)
	r.checar("gerar o mundo nao trava a tela: o pedido volta em menos de %.0f ms e a tela continua desenhando ate o mundo ficar pronto (numa thread)" % TETO_MS_PEDIR,
		v[0] < TETO_MS_PEDIR and v[1] >= 3 and v[2] < 100.0 and v[3] != OS.get_main_thread_id() and v[4] == 192,
		"pedido %.1f ms, %d quadros, pior %.1f ms" % [v[0], v[1], v[2]])
	print("    (mundo 12x12 em segundo plano: pedido %.1f ms, %d quadros desenhados, pior quadro %.1f ms)" % [v[0], v[1], v[2]])
	var s := _copia("res://autoload/telas.gd",
		'	_tarefa_mundo = WorkerThreadPool.add_task(_gerar_na_thread.bind(semente, lado_pedacos), false, "mundo")\n',
		"	_gerar_na_thread(semente, lado_pedacos)\n	_mundo = _gerado\n	_mundo_chave = chave\n")
	var quebrou := false
	if s:
		var c: Node = s.new()
		var q: Array = await _pedir(c)
		quebrou = not (q[0] < TETO_MS_PEDIR and q[1] >= 3 and q[3] != OS.get_main_thread_id())
		c.free()
	r.checar("copia quebrada (gera direto, sem thread): o teste do sem travar REPROVA", quebrou)


# ---------------------------------------------------------------- heroi em casa livre

## Casas bloqueadas (arvore, pedra, agua, fosso) em que casa_livre_perto do heroi "h" nao
## acha uma casa livre.
func _presas(h: Node) -> Array:
	var p := []
	for y in rua.TAMANHO:
		for x in rua.TAMANHO:
			var c := Vector2i(x, y)
			if rua.pode_andar(c):
				continue
			var livre: Vector2i = h.casa_livre_perto(c)
			if not h.pode_ficar(Vector2(livre)):
				p.append(c)
	return p


func _heroi_em_casa_livre() -> void:
	var p := _presas(rua.heroi)
	r.checar("heroi salvo numa casa que virou arvore, pedra ou agua: vai para uma casa livre perto (todas as casas bloqueadas da rua)",
		p.is_empty(), str(p.slice(0, 5)))
	var s := _copia("res://heroi/heroi.gd", "			if d < melhor_d and pode_ficar(Vector2(c)):\n",
		"			if d < melhor_d:\n")
	var quebrou := false
	if s:
		var h: Node = s.new()
		h.mapa = rua
		quebrou = not _presas(h).is_empty()
		h.free()
	r.checar("copia quebrada (nao confere se a casa e livre): o teste da casa livre REPROVA", quebrou)


# ---------------------------------------------------------------- fechar no meio

## Grava, comeca a gerar o mundo grande com o Telas "t" e fecha o jogo no meio (pedido de
## fechar para o Save e o Telas, depois a saida da arvore). Devolve os problemas.
func _fechar_durante(t: Node, jogo: Node) -> Array:
	var save: Node = r.root.get_node("Save")
	var p := []
	var relogio: int = jogo.relogio_teste
	jogo.relogio_teste = jogo.hora_maxima  # hora parada na ja vista: abrir o save nao mexe na hora_maxima
	save.salvar()
	var texto := FileAccess.get_file_as_string(save.caminho)
	var antes: Dictionary = jogo.exportar_estado()
	var gravacoes: int = save.gravacoes
	t.preparar_mundo(4242, 12)
	if t.mundo_pronto():
		p.append("o mundo ficou pronto antes de fechar (o teste nao pegou o meio)")
	save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t._exit_tree()  # o que a Godot chama ao fechar: espera a thread terminar
	if not t.mundo_pronto() or t._tarefa_mundo != -1:
		p.append("a thread ficou rodando depois de fechar")
	if save.gravacoes != gravacoes or FileAccess.get_file_as_string(save.caminho) != texto:
		p.append("o save foi gravado durante a geracao")
	if FileAccess.file_exists(save.caminho.get_basename() + ".tmp"):
		p.append("sobrou um .tmp")
	var abriu: bool = save.carregar()
	var depois: Dictionary = jogo.exportar_estado()
	if not abriu or depois != antes:
		var dif := []
		for k in antes:
			if depois.get(k) != antes[k]:
				dif.append("%s: %s -> %s" % [k, antes[k], depois.get(k)])
		p.append("o save de antes nao abre igual %s" % str(dif))
	# volta o arquivo e o estado de antes (a copia quebrada pode ter gravado outro)
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(texto)
	f.close()
	save.carregar()
	jogo.relogio_teste = relogio
	return p


func _fechar_no_meio(jogo: Node) -> void:
	var telas: Node = r.root.get_node("Telas")
	var p := _fechar_durante(telas, jogo)
	r.checar("fechar o jogo no meio do Carregando (mundo 12x12 gerando): nada e gravado, a thread termina e o save de antes abre igual",
		p.is_empty(), str(p))
	var s := _copia("res://autoload/telas.gd", "	var chave := [semente, lado_pedacos]\n	if _mundo_chave == chave or",
		"	Jogo.semente_rua = semente\n	Save.salvar_agora()\n	var chave := [semente, lado_pedacos]\n	if _mundo_chave == chave or")
	var quebrou := false
	if s:
		var c: Node = s.new()
		quebrou = not _fechar_durante(c, jogo).is_empty()
		c.free()
	r.checar("copia quebrada (grava o save durante a geracao): o teste do fechar no meio REPROVA", quebrou)
