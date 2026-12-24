extends RefCounted
## Testes do lote M4 do mapa novo: os pedacos da rua montam e desmontam conforme o heroi
## anda (janela 3x3 em volta dele, folga de 2 casas, no maximo 2 ms por quadro). Usa uma
## rua de prova de 8x8 pedacos (a do APK de teste) sem heroi nem goblins, e no fim a rua
## maior de verdade, aberta pelo Telas. Cada regra com copia quebrada que reprova.

const Gerador := preload("res://mundo/gerador_mundo.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const MapaRua := preload("res://rua/mapa_rua.gd")
const LADO := 8                ## pedacos de lado da rua de prova
const PASSO := 0.04            ## casas por quadro (2,5 casas/s a 60 quadros)
const RegraTempo := preload("res://testes/testes_tempo_regra.gd")

var r
var _mundo: RefCounted


func rodar(executor, jogo: Node, mapa_rua: Node) -> void:
	r = executor
	_mundo = Gerador.gerar(2027, LADO, false, Rect2i(), MapaRua.LINHA_PONTE)
	_janela()
	_orcamento()
	_folga()
	_andando()
	_fechar_montando(jogo)
	_rua_normal(mapa_rua)
	await r.process_frame


func _fonte(s: String, de := "", para := "") -> GDScript:
	var fonte := FileAccess.get_file_as_string("res://rua/mapa_rua.gd")
	var g := GDScript.new()
	g.source_code = fonte.replace("func _ready() -> void:", "func _ready_desligado() -> void:")
	if de != "":
		if not de in g.source_code:
			return null
		g.source_code = g.source_code.replace(de, para)
	return g if g.reload() == OK else null


## Rua de prova (sem o _ready: nada de heroi, goblins nem camera; sem heroi o _process nao
## mexe nos pedacos) com o mundo grande.
func prova(s: GDScript) -> Node:
	var m: Node = load("res://rua/rua.tscn").instantiate()
	m.set_script(s)
	m.name = "RuaGrandeDeProva"
	m.visible = false
	r.root.add_child(m)
	m.hud.visible = false
	m.usar_mundo(_mundo)
	return m


# ---------------------------------------------------------------- janela

## Problemas da janela montada com o heroi em "casa" (depois de montar tudo).
func _problemas_janela(m: Node, casa: Vector2i) -> Array:
	var p := []
	var ph: Vector2i = MapaRua.pedaco_da_casa(casa)
	var c := Vector2i(clampi(ph.x, 1, LADO - 2), clampi(ph.y, 1, LADO - 2))
	var esperado := {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			esperado[c + Vector2i(dx, dy)] = true
	for q in esperado:
		if not m.pedaco_pronto(q):
			p.append("pedaco %s da janela nao montou" % q)
	for q in m._linhas:
		if not esperado.has(q):
			p.append("pedaco %s fora da janela montado" % q)
	if not esperado.has(ph):
		p.append("o pedaco do heroi %s ficou fora" % ph)
	var area := Rect2i((c - Vector2i.ONE) * 16, Vector2i(48, 48))
	if m.chao.get_used_rect() != area:
		p.append("chao pintado em %s, janela %s" % [m.chao.get_used_rect(), area])
	var objs := 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if _mundo.objeto_em(Vector2i(x, y)) != Dados.NADA:
				objs += 1
	if m.ocupacao.size() != objs:
		p.append("%d objetos na ocupacao, %d nos dados da janela" % [m.ocupacao.size(), objs])
	var fora := area.position + Vector2i(-1, 5)
	if m.dentro_do_mapa(fora) and _mundo.andavel(fora) and m.pode_andar(fora):
		p.append("da para andar fora da janela em %s" % fora)
	return p


func _rodar_janela(s: GDScript) -> Array:
	var m := prova(s)
	var p := []
	for casa in [Vector2i(2, 24), Vector2i(40, 24), Vector2i(100, 90), Vector2i(127, 127), Vector2i(70, 3)]:
		m.atualizar_pedacos(casa, -1)
		for e in _problemas_janela(m, casa):
			p.append("%s: %s" % [casa, e])
	m.free()
	return p


func _janela() -> void:
	var p := _rodar_janela(_fonte(""))
	r.checar("rua 8x8 pedacos: com o heroi em 5 lugares (ponte, meio, cantos), monta so os 3x3 em volta dele (puxados para dentro na borda); fora da janela nao tem chao nem se anda",
		p.is_empty(), str(p.slice(0, 4)))
	var q := _fonte("", "	return absi(p.x - centro.x) <= JANELA and absi(p.y - centro.y) <= JANELA",
		"	return absi(p.x - centro.x) <= JANELA + 1 and absi(p.y - centro.y) <= JANELA + 1")
	r.checar("copia quebrada (janela 5x5): o teste da janela REPROVA", q != null and not _rodar_janela(q).is_empty())


# ---------------------------------------------------------------- orcamento

## Heroi na ponte (tudo montado), pula para longe e conta os quadros ate a janela nova
## ficar pronta. Devolve [quadros, pior us, linhas no primeiro quadro, linhas esperadas].
func _rodar_orcamento(s: GDScript, orcamento: int) -> Array:
	var m := prova(s)
	m.atualizar_pedacos(Vector2i(2, 24), -1)
	var quadros := 0
	var pior := 0
	var primeiro := 0
	var linhas := 0
	var tempos := []
	while quadros < 1000:
		var n: int = m.atualizar_pedacos(Vector2i(100, 90), orcamento)
		if quadros == 0:
			primeiro = n
		linhas += n
		pior = maxi(pior, m.trabalho_us)
		tempos.append(m.trabalho_us / 1000.0)
		quadros += 1
		if not m.ha_trabalho():
			break
	m.free()
	return [quadros, pior, primeiro, linhas, RegraTempo.erro_montagem(tempos)]


func _orcamento() -> void:
	var v := _rodar_orcamento(_fonte(""), MapaRua.ORCAMENTO_US)
	r.checar("no maximo 2 ms por quadro: trocar a janela inteira (9 pedacos sai, 9 entram) leva varios quadros; no PC no maximo 1 passa de %.1f ms e a mediana fica ate %.1f ms" % [RegraTempo.PICO_MONTAGEM_MS, RegraTempo.MEDIANA_MONTAGEM_MS],
		v[0] >= 2 and v[4] == "" and v[3] == 18 * 16, "%d quadros, pior %.2f ms, %d linhas; %s" % [v[0], v[1] / 1000.0, v[3], v[4]])
	print("    (trocar a janela: %d quadros, pior %.2f ms, %d linhas de casas)" % [v[0], v[1] / 1000.0, v[3]])
	var um := _rodar_orcamento(_fonte(""), 1)
	r.checar("com orcamento minimo, uma linha de casas por quadro (288 quadros)", um[2] == 1 and um[0] == 288,
		"%d quadros, %d no primeiro" % [um[0], um[2]])
	var q := _fonte("", "		if orcamento_us >= 0 and Time.get_ticks_usec() - t0 >= orcamento_us:\n", "		if false:\n")
	var w := _rodar_orcamento(q, MapaRua.ORCAMENTO_US) if q else [1, 0, 0, 0, ""]
	r.checar("copia quebrada (monta tudo num quadro so): o teste do orcamento REPROVA",
		q != null and not (w[0] >= 2 and w[4] == ""), "%d quadros, pior %.2f ms" % [w[0], w[1] / 1000.0])


# ---------------------------------------------------------------- folga

## Anda o heroi pelas casas (x, 24) e devolve em que x a janela trocou.
func _trocas(s: GDScript, xs: Array) -> Array:
	var m := prova(s)
	var trocas := []
	m.atualizar_pedacos(Vector2i(24, 24), -1)
	var antes: Vector2i = m.pedaco_do_heroi
	for x in xs:
		m.atualizar_pedacos(Vector2i(x, 24), -1)
		if m.pedaco_do_heroi != antes:
			trocas.append(x)
			antes = m.pedaco_do_heroi
	m.free()
	return trocas


func _folga() -> void:
	# borda entre os pedacos 1 e 2 em x = 32; vai e volta 1 casa em cima dela, depois passa
	var xs := [30, 31, 32, 33, 32, 31, 32, 33, 31, 33, 34, 33, 31, 30, 29]
	var t := _trocas(_fonte(""), xs)
	r.checar("folga de 2 casas: andar para la e para ca em cima da borda nao troca a janela; troca 2 casas depois dela (x = 34 e, na volta, x = 29)",
		t == [34, 29], str(t))
	var q := _fonte("", "const FOLGA_PEDACO := 2", "const FOLGA_PEDACO := 0")
	r.checar("copia quebrada (sem folga): o teste da folga REPROVA", q != null and _trocas(q, xs) != [34, 29])


# ---------------------------------------------------------------- andando

## Anda da ponte ate a outra borda pelo caminho, PASSO casas por quadro, com o orcamento
## de verdade. Devolve [problemas, nos criados, objetos no mundo, maior janela, pior us].
func _rodar_andando(s: GDScript) -> Array:
	var m := prova(s)
	var p := []
	var pos := Vector2(2, 24)
	m.atualizar_pedacos(Vector2i(pos), -1)
	var maior := 0
	var pior := 0
	var tempos := []
	while pos.x < 126:
		pos.x += PASSO
		var y := pos.y
		for d in 3:  # segue o caminho (sobe ou desce no maximo 1 por coluna)
			for yy in [y, y + d, y - d]:
				if m.no_caminho(Vector2i(roundi(pos.x), int(yy))):
					y = yy
		pos.y = y
		var casa := Vector2i(roundi(pos.x), roundi(pos.y))
		m.atualizar_pedacos(casa)
		pior = maxi(pior, m.trabalho_us)
		tempos.append(m.trabalho_us / 1000.0)
		maior = maxi(maior, m.ocupacao.size())
		if not m.pedaco_pronto(MapaRua.pedaco_da_casa(casa)):
			p.append("o pedaco do heroi nao estava pronto em %s" % casa)
		var frente := casa + Vector2i(10, 0)
		if m.dentro_do_mapa(frente) and m.chao.get_cell_source_id(frente) == -1:
			p.append("10 casas a frente sem chao em %s" % casa)
		if p.size() > 3:
			break
	var total := 0
	for o in _mundo.objeto:
		if o != Dados.NADA:
			total += 1
	var nos: int = m.nos_criados
	m.free()
	return [p, nos, total, maior, pior, RegraTempo.erro_montagem(tempos)]


func _andando() -> void:
	var v := _rodar_andando(_fonte(""))
	r.checar("andando da ponte ate a outra borda (126 casas): o pedaco do heroi esta sempre montado e o chao 10 casas a frente ja esta la",
		v[0].is_empty(), str(v[0]))
	r.checar("reserva: andando o mundo todo, cria so os nos de uma janela (%d nos para %d objetos no mundo)" % [v[1], v[2]],
		v[1] <= v[3] + 40 and v[2] > 2 * v[1], "%d nos, janela ate %d" % [v[1], v[3]])
	r.checar("andando: montando no PC, no maximo 1 quadro passa de %.1f ms e a mediana fica ate %.1f ms (pior %.2f ms)" % [RegraTempo.PICO_MONTAGEM_MS, RegraTempo.MEDIANA_MONTAGEM_MS, v[4] / 1000.0],
		v[5] == "", v[5])
	print("    (andando 126 casas: pior quadro de montagem %.2f ms; %d nos criados)" % [v[4] / 1000.0, v[1]])
	var q := _fonte("", "		_reserva.append(s)\n", "		s.queue_free()\n")
	var w := _rodar_andando(q) if q else [[], 0, 1, 0, 0]
	r.checar("copia quebrada (desmontar joga os nos fora): o teste da reserva andando REPROVA",
		q != null and not (w[1] <= w[3] + 40 and w[2] > 2 * w[1]), "%d nos" % w[1])


# ---------------------------------------------------------------- fechar no meio

## Grava, troca a janela da rua de prova e fecha o jogo com a montagem no meio (pedido de
## fechar para o Save e para a rua, depois a rua sai da arvore). Devolve os problemas.
func _fechar_durante(s: GDScript, jogo: Node) -> Array:
	var save: Node = r.root.get_node("Save")
	var p := []
	var relogio: int = jogo.relogio_teste
	jogo.relogio_teste = jogo.hora_maxima  # hora parada: abrir o save nao mexe na hora_maxima
	save.salvar()
	var texto := FileAccess.get_file_as_string(save.caminho)
	var antes: Dictionary = jogo.exportar_estado()
	var gravacoes: int = save.gravacoes
	var m := prova(s)
	m.atualizar_pedacos(Vector2i(2, 24), -1)
	m.atualizar_pedacos(Vector2i(100, 90), 1)  # uma linha so: a janela nova fica pela metade
	if not m.ha_trabalho():
		p.append("a montagem terminou antes de fechar (o teste nao pegou o meio)")
	save.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	m.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	m.free()
	if save.gravacoes != gravacoes or FileAccess.get_file_as_string(save.caminho) != texto:
		p.append("o save foi gravado durante a montagem")
	if FileAccess.file_exists(save.caminho.get_basename() + ".tmp"):
		p.append("sobrou um .tmp")
	if not save.carregar() or jogo.exportar_estado() != antes:
		p.append("o save de antes nao abre igual")
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(texto)
	f.close()
	save.carregar()
	jogo.relogio_teste = relogio
	return p


func _fechar_montando(jogo: Node) -> void:
	var p := _fechar_durante(_fonte(""), jogo)
	r.checar("fechar o jogo no meio da montagem de um pedaco: nada e gravado e o save de antes abre igual",
		p.is_empty(), str(p))
	var q := _fonte("", "	_linhas[p] = y + 1\n",
		"	_linhas[p] = y + 1\n	Jogo.guardar_posicao_heroi(\"rua\", p * 16 + Vector2i(0, y), \"sul\")\n")
	r.checar("copia quebrada (a montagem grava no estado da partida): o teste do fechar no meio REPROVA",
		q != null and not _fechar_durante(q, jogo).is_empty())


# ---------------------------------------------------------------- rua normal

func _rua_normal(rua: Node) -> void:
	var ruins := []
	for casa in [Vector2i(2, 24), Vector2i(0, 0), Vector2i(47, 47), Vector2i(47, 0), Vector2i(20, 40)]:
		rua.atualizar_pedacos(casa)
		if rua.montados.size() != 9 or rua.ha_trabalho() or rua.area_montada() != Rect2i(0, 0, 48, 48):
			ruins.append(casa)
	rua.atualizar_pedacos(rua.heroi.casa_de(rua.heroi.pos_mapa))
	r.checar("rua normal 3x3: com o heroi em qualquer lugar os 9 pedacos ficam montados (nada a montar nem desmontar)",
		ruins.is_empty(), str(ruins))
	r.checar("a rua maior (8x8) so existe no APK de teste: no PC e no APK normal a rua tem 3x3 pedacos",
		MapaRua.lado_pedacos() == 3 and MapaRua.LADO_PEDACOS_TESTE == LADO and MapaRua.MARCA_APK_TESTE == "medidor")
	var q := _fonte("", "	return LADO_PEDACOS_TESTE if OS.has_feature(MARCA_APK_TESTE) else LADO_PEDACOS\n",
		"	return LADO_PEDACOS_TESTE\n")
	r.checar("copia quebrada (rua maior sempre): o teste do APK de teste REPROVA", q != null and q.lado_pedacos() != 3)


# ---------------------------------------------------------------- rua maior de verdade

## A rua maior do APK de teste aberta pelo Telas (lado forcado em LADO), com o heroi
## atravessando ela pelo caminho em quadros de verdade (0,25 casa por quadro, para o teste
## andar rapido). Chamado com a base aberta; volta para a base no fim.
func rua_grande(executor, jogo: Node) -> void:
	r = executor
	var telas: Node = r.root.get_node("Telas")
	var base: Node = r.current_scene
	var posicoes: Dictionary = jogo.heroi.posicoes.duplicate(true)
	MapaRua.lado_forcado = LADO
	jogo.semente_rua = jogo.SEMENTE_ANTIGA_RUA
	var ok: bool = telas.ir_para("rua") and await r._esperar_troca(base)
	var rua: Node = r.current_scene
	ok = ok and rua.has_method("nome_cena") and rua.nome_cena() == "rua"
	r.checar("rua maior (8x8 pedacos, 128x128 casas) abre pelo Telas: heroi na chegada da ponte, 9 pedacos montados, camera com os limites do mundo todo",
		ok and rua.tamanho == 128 and rua.montados.size() == 9 and not rua.ha_trabalho()
		and rua.heroi.casa_de(rua.heroi.pos_mapa) == rua.CASA_CHEGADA_PONTE
		and rua.heroi.camera.limit_right >= rua.centro_da_casa(Vector2i(127, 0)).x,
		str(rua.get("tamanho")) if ok else str(r.current_scene))
	if ok:
		rua.goblins.limpar()
		var h: Node2D = rua.heroi
		var pos := Vector2(rua.CASA_CHEGADA_PONTE)
		var problemas := []
		var pior := 0
		var quadros := 0
		var trocas := 0
		var tempos := []
		var ultimo: Vector2i = rua.centro
		while pos.x < 125 and quadros < 2000:
			pos.x += 0.25
			for yy in [pos.y, pos.y + 1, pos.y - 1]:
				if rua.no_caminho(Vector2i(roundi(pos.x), int(yy))):
					pos.y = yy
					break
			h.pos_mapa = pos
			h.position = h.mundo_de(pos)
			await r.process_frame
			quadros += 1
			pior = maxi(pior, rua.trabalho_us)
			tempos.append(rua.trabalho_us / 1000.0)
			if rua.centro != ultimo:
				trocas += 1
				ultimo = rua.centro
			if not rua.pedaco_pronto(rua.pedaco_da_casa(h.casa_de(h.pos_mapa))):
				problemas.append("pedaco do heroi sem montar em %s" % pos)
			if problemas.size() > 3:
				break
		var erro := RegraTempo.erro_montagem(tempos)
		r.checar("andando na rua maior de verdade (%d quadros, %d trocas de janela): o pedaco do heroi sempre montado; montando, no maximo 1 quadro passa de %.1f ms e a mediana fica ate %.1f ms (pior %.2f ms)" % [quadros, trocas, RegraTempo.PICO_MONTAGEM_MS, RegraTempo.MEDIANA_MONTAGEM_MS, pior / 1000.0],
			problemas.is_empty() and trocas >= LADO - 3 and erro == "" and rua.montados.size() <= 9 + 9, "%s %s" % [problemas, erro])
		print("    (rua maior: %d quadros, %d trocas de janela, pior quadro de montagem %.2f ms)" % [quadros, trocas, pior / 1000.0])
		var fora := []
		for i in 5:
			var g: Node2D = rua.goblins.nascer()
			if g != null and not rua.area_montada().has_point(Vector2i(g.pos_mapa.round())):
				fora.append(g.pos_mapa)
		r.checar("na rua maior os goblins nascem so na parte montada", fora.is_empty(), str(fora))
		rua.goblins.limpar()
	MapaRua.lado_forcado = 0
	jogo.heroi.posicoes = posicoes
	if r.current_scene != base and r.current_scene.has_method("nome_cena"):
		var antes: Node = r.current_scene
		ok = telas.ir_para("base", "salvo") and await r._esperar_troca(antes)
		r.checar("volta da rua maior para a base", ok and r.current_scene.nome_cena() == "base")


# ---------------------------------------------------------------- troca so com o mundo pronto

## Quadros que o teste segura a geracao do mundo depois de a cena da rua ja ter carregado.
## Assim o mundo fica pronto DEPOIS da cena em qualquer maquina (rapida ou lenta).
const QUADROS_SEGURANDO := 20

var _entrou_sem_mundo := 0


## Copia do Telas com a geracao na thread presa ate o teste soltar (static var segurar).
## sem_espera: tira do _process a espera do mundo pronto (copia quebrada).
func _telas_segurando(sem_espera: bool) -> GDScript:
	var fonte := FileAccess.get_file_as_string("res://autoload/telas.gd")
	var s := GDScript.new()
	var a := "func _gerar_na_thread(semente: int, lado_pedacos: int) -> void:\n"
	s.source_code = fonte.replace(a, "static var segurar := true\n\n\n" + a
		+ "	while segurar:\n		OS.delay_msec(2)\n")
	# geracao presa numa thread propria: com poucos nucleos ela nao pode ocupar a vaga de
	# tarefas em segundo plano que o carregamento da cena usa
	s.source_code = s.source_code.replace('_gerar_na_thread.bind(semente, lado_pedacos), false, "mundo")',
		'_gerar_na_thread.bind(semente, lado_pedacos), true, "mundo")')
	if sem_espera:
		s.source_code = s.source_code.replace(
			"	if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS or not mundo_pronto():\n",
			"	if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS:\n")
	if s.source_code.count("while segurar") != 1 or not s.source_code.contains('lado_pedacos), true, "mundo")') or (sem_espera and s.source_code.contains("or not mundo_pronto()")):
		return null
	return s if s.reload() == OK else null


## Na hora em que a cena nova entra na arvore (antes do _ready dela): o mundo do Telas "t"
## ja estava pronto?
func _ao_entrar(n: Node, t: Node) -> void:
	if n.get_parent() == r.root and n.has_method("nome_cena") and not t.mundo_pronto():
		_entrou_sem_mundo += 1


## Atravessa para a rua com a copia "s" do Telas, segurando a geracao do mundo ate a cena
## da rua ter carregado e mais QUADROS_SEGURANDO quadros. Conta as vezes em que a cena
## entrou com o mundo ainda gerando (tem que ser 0) e os quadros que esperaram o mundo.
## Volta para a base pelo Telas de verdade. Devolve [cedo, esperando, abriu, tamanho].
func _trocar_com(s: GDScript, jogo: Node, semente: int) -> Array:
	var base: Node = r.current_scene
	var t: Node = s.new()
	t.name = "TelasCopia"
	r.root.add_child(t)
	s.segurar = true
	MapaRua.lado_forcado = 12
	jogo.semente_rua = semente
	_entrou_sem_mundo = 0
	var olhar := _ao_entrar.bind(t)
	r.node_added.connect(olhar)
	var esperando := 0
	var abriu := false
	var tamanho := 0
	var carregada := -1
	if t.ir_para("rua"):
		for i in 1500:
			await r.process_frame
			if s.segurar and carregada < 0 and ResourceLoader.load_threaded_get_status(t._caminho) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				carregada = i
			if s.segurar and (carregada >= 0 and i - carregada >= QUADROS_SEGURANDO or i > 1000):
				s.segurar = false
			if r.current_scene == base and not t.mundo_pronto():
				esperando += 1
			if r.current_scene != base and not t.trocando and not s.segurar:
				await r.process_frame
				abriu = r.current_scene.has_method("nome_cena") and r.current_scene.nome_cena() == "rua"
				tamanho = r.current_scene.get("tamanho") if abriu else 0
				break
	s.segurar = false
	r.node_added.disconnect(olhar)
	MapaRua.lado_forcado = 0
	var telas: Node = r.root.get_node("Telas")
	if r.current_scene != base:
		var antes: Node = r.current_scene
		if telas.ir_para("base", "salvo"):
			await r._esperar_troca(antes)
	t.queue_free()
	await r.process_frame
	return [_entrou_sem_mundo, esperando, abriu, tamanho]


## Chamado com a base aberta (depois da rua maior).
func troca_so_com_mundo(executor, jogo: Node) -> void:
	r = executor
	var posicoes: Dictionary = jogo.heroi.posicoes.duplicate(true)
	var s := _telas_segurando(false)
	var v: Array = await _trocar_com(s, jogo, 31337) if s != null else [-1, 0, false, 0]
	r.checar("a tela so troca para a rua com o mundo pronto: com a geracao segura %d quadros depois da cena carregar, esperou %d quadros e nao trocou antes (rua 12x12; nao depende da maquina)" % [QUADROS_SEGURANDO, v[1]],
		v[0] == 0 and v[1] >= QUADROS_SEGURANDO and v[2] and v[3] == 192, str(v))
	var q := _telas_segurando(true)
	var quebrou := false
	if q != null:
		var w: Array = await _trocar_com(q, jogo, 4242)
		quebrou = w[0] > 0
	r.checar("copia quebrada (troca sem esperar o mundo): o teste da troca REPROVA", quebrou)
	jogo.heroi.posicoes = posicoes
	jogo.semente_rua = jogo.SEMENTE_ANTIGA_RUA
