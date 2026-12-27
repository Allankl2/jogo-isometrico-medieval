extends RefCounted
## Testes do lote D5 (os goblins da noite, noite/bando_noite.gd). Os numeros decididos estao
## escritos a mao (nao lidos do codigo testado). Cada regra tem copia quebrada que reprova:
## a) chances da noite 1 a 8 (0, 0, 30, 40, 50, 60, 70, 70%); o segundo fica em 420 a 510; a
##    mesma semente e noite dao o mesmo sorteio (e outra semente muda algum);
## b) a rolagem que da nao resolve a noite; o bando nasce no segundo (nao antes), 3 goblins, com
##    contagem propria (fora dos 5 de dia, do tamanho_bando e do renascer_em), vez de atacar do
##    mesmo bando, perseguindo; nascer resolve a noite e grava; o morto solta moedas e nao volta;
##    quem sai da area montada some; reabrir (um no novo, a noite resolvida) nao repete;
## c) onde nasce: 14 a 22 casas do heroi, fora da tela, fora do 26x26 da vila e com a linha reta
##    sem agua ate o heroi (todas as casas em volta, conferidas uma a uma);
## d) o goblin da noite nasce perseguindo e nao desiste pela distancia;
## e) no amanhecer somem os vivos (e devolvem a vez de atacar); na torre ficam parados, nao nasce
##    ninguem ate descer, e no amanhecer somem mesmo na torre;
## f) o desmaio de noite resolve a noite e grava.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const BANDO := "res://noite/bando_noite.gd"
const GERADOR := "res://inimigos/gerador_goblins.gd"
const GOBLIN := "res://inimigos/goblin.gd"
const CENA_GOBLIN := "res://inimigos/goblin.tscn"
const MUNDO := "res://mundo/mapa_mundo.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"

# numeros escritos a mao
const T0 := 1_800_000_000
const SEMENTE := 2027
const NASC := Vector2i(106, 104)
const CASA_AGUA := Vector2i(106, 71)  ## semente 2027: o lago ao norte, a 6 casas do heroi
const TELA := Vector2i(1280, 720)
const CHANCES := [0.0, 0.0, 0.3, 0.4, 0.5, 0.6, 0.7, 0.7]  ## noites 1 a 8
const SEGUNDO_MIN := 420
const SEGUNDO_MAX := 510
const AMANHECER := 570.0
const HORA_DIA := 100.0
const HORA_NOITE := 450.0
const QTD := 3
const MAXIMO_DIA := 5
const DIST_MIN := 14.0
const DIST_MAX := 22.0
const PASSO_LINHA := 0.25
const RAIO_PE := 0.25
const LONGE := Vector2(500, 0)  ## para fora da area montada
const VOLTA := 23               ## casas em volta do heroi na conferencia das casas
const PASSO_VOLTA := 2

var r
var jogo: Node
var save: Node
var noite_vem := 0   ## a primeira noite (3 ou mais) em que o bando vem, pela semente
var noite_nao := 0   ## uma noite antes dela em que nao vem (ou a 2, tranquila)


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	var relogio: int = jogo.relogio_teste
	var modo: String = jogo.modo_camera
	var hora: float = jogo.hora_do_dia
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var da_base := _desligar_base()
	_chances()
	await _no_mundo()
	_sair()
	await _desmaio_copia()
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
	jogo.relogio_teste = relogio
	_religar_base(da_base)


# ---------------------------------------------------------------- ajudantes

func _desligar_base() -> Array:
	var tiradas := []
	for l in jogo.modo_camera_mudou.get_connections():
		var c: Callable = l.callable
		if c.get_method() == "_aplicar_modo" and is_instance_valid(c.get_object()):
			jogo.modo_camera_mudou.disconnect(c)
			tiradas.append(l)
	return tiradas


func _religar_base(tiradas: Array) -> void:
	for l in tiradas:
		var c: Callable = l.callable
		if c.is_valid() and not jogo.modo_camera_mudou.is_connected(c):
			jogo.modo_camera_mudou.connect(c, l.flags)
			c.call(jogo.modo_camera)


func _sair() -> void:
	jogo.modo_camera = "chao"
	jogo.mundo_grande = false
	jogo.relogio_teste = T0
	jogo.relogio_do_dia_no_process = false
	save.bloqueado = false


## Copia de um arquivo com um trecho trocado. null se o trecho nao aparece uma vez ou nao compila.
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _partida() -> void:
	save.bloqueado = false
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.relogio_do_dia_no_process = false
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	jogo.hora_do_dia = HORA_DIA


func _abrir(s: GDScript = null) -> Node:
	r.root.size = TELA
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	if s != null:
		m.set_script(s)
	r.root.add_child(m)
	m.bando_noite.set_process(false)  # o teste chama conferir() na mao
	return m


func _fechar(m: Node) -> void:
	if is_instance_valid(m):
		r.root.remove_child(m)
		m.free()


func _pisar(m: Node, casa: Vector2i) -> void:
	m.heroi.pos_mapa = Vector2(casa)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(casa, -1)
	for i in 3:
		await r.process_frame
	m.heroi.camera.reset_smoothing()
	await r.process_frame


## Um bando da noite do script "s" (null = o de verdade), fora da arvore (conferir na mao).
func _bando(m: Node, s: GDScript, g: Node) -> Node:
	var bn: Node = (s if s != null else load(BANDO)).new()
	bn.configurar(m, g)
	return bn


## Um bando de goblins novo (do script "s"; null = o de verdade) seguindo o heroi.
func _gerador(m: Node, s: GDScript) -> Node:
	var g: Node = (s if s != null else load(GERADOR)).new()
	g.name = "GoblinsTeste"
	m.add_child(g)
	g.seguir_heroi = true
	g.configurar(m, m.heroi)
	return g


func _soltar_gerador(m: Node, g: Node) -> void:
	g.limpar()
	m.remove_child(g)
	g.queue_free()


## noite_resolvida no arquivo do save.
func _noite_no_save() -> int:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	return int(_achar(d, "noite_resolvida", -1))


func _achar(d, chave: String, padrao):
	if d is Dictionary:
		if d.has(chave):
			return d[chave]
		for v in d.values():
			var a = _achar(v, chave, null)
			if a != null:
				return a
	elif d is Array:
		for v in d:
			var a = _achar(v, chave, null)
			if a != null:
				return a
	return padrao


# ---------------------------------------------------------------- a) chances e sorteio

func _erros_chances(s: GDScript) -> Array:
	var b: Node = s.new()
	var p := []
	for n in CHANCES.size():
		if not is_equal_approx(b.chance_da_noite(n + 1), CHANCES[n]):
			p.append("chance: noite %d com %s (era %s)" % [n + 1, b.chance_da_noite(n + 1), CHANCES[n]])
	var diferente := false
	for semente in [1, SEMENTE, 99991]:
		for n in range(1, 61):
			var a: Dictionary = b.sorteio_da_noite(semente, n)
			if a != b.sorteio_da_noite(semente, n):
				p.append("semente: a semente %d na noite %d deu dois sorteios" % [semente, n])
				break
			if int(a.segundo) < SEGUNDO_MIN or int(a.segundo) > SEGUNDO_MAX:
				p.append("segundo: %d na noite %d (era de %d a %d)" % [a.segundo, n, SEGUNDO_MIN, SEGUNDO_MAX])
				break
			if a != b.sorteio_da_noite(semente + 1, n):
				diferente = true
	if not diferente:
		p.append("semente: outra semente da sempre o mesmo sorteio")
	b.free()
	return p


func _chances() -> void:
	var p := _erros_chances(load(BANDO))
	r.checar("D5 a: chances das noites 1 a 8, segundo de 420 a 510, a mesma semente e noite dao o mesmo sorteio",
		p.is_empty(), str(p))
	var copias := [
		["const CHANCE_MAXIMA := 0.7", "const CHANCE_MAXIMA := 0.8", "chance", "teto de 80%"],
		["const CHANCE_A_MAIS := 0.1", "const CHANCE_A_MAIS := 0.05", "chance", "sobe 5% por noite"],
		["const PRIMEIRA_NOITE := 3", "const PRIMEIRA_NOITE := 2", "chance", "a noite 2 com bando"],
		["const SEGUNDO_MAXIMO := 510", "const SEGUNDO_MAXIMO := 569", "segundo", "nasce na noite toda"],
		["\trng.seed = hash([semente, n, \"bando_noite\"])", "\trng.randomize()", "semente", "sorteio sem a semente"],
	]
	for c in copias:
		var s := _copia(BANDO, c[0], c[1])
		r.checar("D5 a copia quebrada (%s): o teste REPROVA" % c[3],
			s != null and _erros_chances(s).any(func(x): return x.begins_with(c[2])))
	# as noites usadas no mundo, pelo sorteio de verdade
	var b: Node = load(BANDO).new()
	noite_vem = 0
	for n in range(3, 60):
		if b.sorteio_da_noite(SEMENTE, n).vem:
			noite_vem = n
			break
	noite_nao = 2
	for n in range(3, noite_vem):
		if not b.sorteio_da_noite(SEMENTE, n).vem:
			noite_nao = n
	b.free()


# ---------------------------------------------------------------- b) nascer, contar, resolver

func _erros_nascer(m: Node, sb: GDScript, sg: GDScript) -> Array:
	var p := []
	var g := _gerador(m, sg)
	var h: Vector2i = m.heroi.casa_de(m.heroi.pos_mapa)
	for k in MAXIMO_DIA:
		g.nascer(h + Vector2i(-25, -6 + 3 * k))
	var dia0: int = g.vivos().size()
	var tam: int = g.tamanho_bando
	var ren: int = g.renascer_em.size()
	if dia0 != MAXIMO_DIA:
		p.append("preparo: o bando de dia ficou com %d (eram 5)" % dia0)
	# a rolagem que da nao (e as noites 1 e 2)
	jogo.noite_resolvida = 0
	save.salvar_agora()
	var bn := _bando(m, sb, g)
	for n in [1, noite_nao]:
		jogo.dia = n
		jogo.hora_do_dia = HORA_NOITE
		bn.conferir()
		if jogo.noite_resolvida != n or g.vivos_da_noite().size() != 0:
			p.append("nao: na noite %d sem bando a noite ficou %d" % [n, jogo.noite_resolvida])
	# a noite com bando
	jogo.dia = noite_vem
	jogo.hora_do_dia = float(SEGUNDO_MIN)
	bn.conferir()
	var seg: int = bn.segundo
	if not bn.vem or seg < SEGUNDO_MIN or seg > SEGUNDO_MAX:
		p.append("preparo: na noite %d vem %s no segundo %d" % [noite_vem, bn.vem, seg])
	if seg > SEGUNDO_MIN:
		jogo.hora_do_dia = float(seg - 1)
		bn.conferir()
		if g.vivos_da_noite().size() != 0:
			p.append("cedo: nasceu antes do segundo %d" % seg)
	jogo.hora_do_dia = float(seg)
	bn.conferir()
	var ng: Array = g.vivos_da_noite()
	if ng.size() != QTD:
		p.append("nascer: nasceram %d da noite (eram 3)" % ng.size())
	if g.vivos().size() != dia0 or g.tamanho_bando != tam:
		p.append("contagem: o bando de dia foi para %d (era %d), tamanho %d (era %d)" % [g.vivos().size(), dia0, g.tamanho_bando, tam])
	for x in ng:
		if x.bando != g or x.estado != x.Estado.PERSEGUIR:
			p.append("persegue: %s fora do bando ou sem perseguir" % x.name)
	if jogo.noite_resolvida != noite_vem:
		p.append("resolve: o bando nasceu e a noite ficou %d (era %d)" % [jogo.noite_resolvida, noite_vem])
	if _noite_no_save() != noite_vem:
		p.append("grava: o save tem a noite %d (era %d)" % [_noite_no_save(), noite_vem])
	if ng.size() >= 2:
		var moedas: int = g.moedas.size()
		ng[0].morrer()
		if g.renascer_em.size() != ren or g.moedas.size() <= moedas:
			p.append("renascer: o da noite morto foi para o renascer (%d, era %d) ou sem moedas" % [g.renascer_em.size(), ren])
		jogo.hora_do_dia = float(seg) + 10.0
		bn.conferir()
		if g.vivos_da_noite().size() != ng.size() - 1:
			p.append("voltam: o morto voltou na mesma noite")
		ng[1].pos_mapa = ng[1].pos_mapa + LONGE
		bn.conferir()
		if ng[1] in g.vivos_da_noite():
			p.append("area: quem saiu da area montada continua")
	# reabrir: um no novo, a noite ja resolvida
	bn.sumir_todos()
	var bn2 := _bando(m, sb, g)
	jogo.hora_do_dia = float(seg) + 20.0
	bn2.conferir()
	if bn2.nascidos != 0 or g.vivos_da_noite().size() != 0:
		p.append("repete: reabrindo na noite resolvida nasceram %d" % bn2.nascidos)
	bn.free()
	bn2.free()
	_soltar_gerador(m, g)
	jogo.noite_resolvida = 0
	jogo.hora_do_dia = HORA_DIA
	return p


func _nascer(m: Node) -> void:
	var p: Array = _erros_nascer(m, null, null)
	r.checar("D5 b: rolagem que da nao resolve; o bando nasce no segundo, 3 com contagem propria, perseguindo; resolve e grava; o morto solta moedas e nao volta; fora da area some; reabrir nao repete",
		p.is_empty(), str(p))
	var copias := [
		[BANDO, "\tif nascidos == 0 and Jogo.noite_resolvida >= n:\n\t\treturn  # ja resolvida (o bando ja nasceu ou o heroi desmaiou): nao repete\n", "", "repete", "reabrir repete o bando"],
		[BANDO, "\tif nascidos > 0 and Jogo.noite_resolvida < noite:\n\t\tresolver(noite)\n", "", "resolve", "nascer nao resolve a noite"],
		[BANDO, "\tif not vem and Jogo.noite_resolvida < n:\n\t\tresolver(n)  # a rolagem deu nao\n", "", "nao", "a rolagem que da nao nao resolve"],
		[BANDO, "\tJogo.resolver_noite(n)\n\tSave.salvar_agora()", "\tJogo.resolver_noite(n)", "grava", "resolve sem gravar"],
		[BANDO, " or Jogo.hora_do_dia < _proxima:", ":", "cedo", "nasce logo que a noite comeca"],
		[BANDO, "const QTD := 3", "const QTD := 4", "nascer", "4 goblins"],
		[BANDO, "\tif _com_vivos:\n\t\t_tirar_de_fora()", "\tif false:\n\t\t_tirar_de_fora()", "area", "fora da area continua"],
		[GERADOR, "and g.esta_vivo() and not g.da_noite)", "and g.esta_vivo())", "contagem", "os da noite contam nos 5"],
		[GERADOR, "\tif not g.da_noite:  # lote D5: o da noite nao renasce\n\t\trenascer_em", "\tif true:\n\t\trenascer_em", "renascer", "o da noite renasce"],
		[GERADOR, "\tif not da_noite:  # o da noite: o bando_noite ja espera na torre e tem contagem propria\n", "\tif true:\n", "nascer", "os da noite dentro do maximo"],
	]
	for c in copias:
		var s := _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var sb: GDScript = s if c[0] == BANDO else null
			var sg: GDScript = s if c[0] == GERADOR else null
			quebrou = _erros_nascer(m, sb, sg).any(func(x): return x.begins_with(c[3]))
		r.checar("D5 b copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


# ---------------------------------------------------------------- c) onde nasce

## Os motivos (escritos aqui) de a casa "c" nao servir agora, com o heroi em "h".
func _motivos(m: Node, c: Vector2i, h: Vector2) -> Array:
	var l := []
	var d := Vector2(c).distance_to(h)
	if d < DIST_MIN or d > DIST_MAX:
		l.append("distancia")
	if not m.area_montada().has_point(c):
		l.append("area")
	if not m.cabe(Vector2(c), RAIO_PE, true):
		l.append("chao")
	if m.a_vista(c):
		l.append("tela")
	if m.nascer_proibido(c):
		l.append("vila")
	var passos := maxi(ceili(d / PASSO_LINHA), 1)
	for i in passos + 1:
		var q := Vector2(c).lerp(h, float(i) / passos)
		if m.chao_bloqueia(Vector2i(roundi(q.x), roundi(q.y))):
			l.append("agua")
			break
	return l


## Confere serve() em todas as casas em volta (de PASSO_VOLTA em PASSO_VOLTA) contra os motivos.
## "precisa": os motivos que tem que aparecer sozinhos em alguma casa (senao o teste nao prova).
func _conferir_casas(m: Node, bn: Node, tabela: Array, precisa: Array, p: Array) -> void:
	var sozinhos := {}
	var ja := {}
	for item in tabela:
		var c: Vector2i = item[0]
		var mot: Array = item[1]
		if mot.size() == 1:
			sozinhos[mot[0]] = true
		var esperado: bool = mot.is_empty()
		if bn.serve(c) != esperado:
			var chave: String = "serve" if mot.is_empty() else str(mot[0])
			if not ja.has(chave):
				ja[chave] = true
				p.append("%s: a casa %s (motivos %s) serve %s" % [chave, c, mot, not esperado])
	for x in precisa:
		if not sozinhos.has(x):
			p.append("preparo: nenhuma casa so com o motivo %s" % x)


func _tabela(m: Node) -> Array:
	var h: Vector2 = m.heroi.pos_mapa
	var t := []
	for dx in range(-VOLTA, VOLTA + 1, PASSO_VOLTA):
		for dy in range(-VOLTA, VOLTA + 1, PASSO_VOLTA):
			var c := Vector2i(roundi(h.x) + dx, roundi(h.y) + dy)
			t.append([c, _motivos(m, c, h)])
	return t


func _casas(m: Node) -> void:
	var copias := [
		[null, "", "", "", ""],
		[BANDO, "const DISTANCIA_MINIMA := 14.0", "const DISTANCIA_MINIMA := 8.0", "distancia", "nasce a 8 casas"],
		[BANDO, "const DISTANCIA_MAXIMA := 22.0", "const DISTANCIA_MAXIMA := 30.0", "distancia", "nasce a 30 casas"],
		[BANDO, "\tif mapa.a_vista(c) or mapa.nascer_proibido(c):", "\tif mapa.nascer_proibido(c):", "tela", "nasce na tela"],
		[BANDO, "\tif mapa.a_vista(c) or mapa.nascer_proibido(c):", "\tif mapa.a_vista(c):", "vila", "nasce na vila"],
		[BANDO, "\treturn linha_sem_agua(Vector2(c), h)", "\treturn true", "agua", "sem olhar a linha"],
		[BANDO, "\t\tif mapa.chao_bloqueia(Vector2i(roundi(p.x), roundi(p.y))):", "\t\tif false:", "agua", "a linha passa na agua"],
	]
	var scripts := []
	var achados := []
	for c in copias:
		scripts.append(null if c[0] == null else _copia(c[0], c[1], c[2]))
		achados.append([])
	# tres retratos: na vila no zoom 2 (a vila) e no zoom 1 (a tela); perto do lago (a agua)
	var cenas := [[NASC, 2.0, ["distancia", "vila"]], [NASC, 1.0, ["tela"]], [CASA_AGUA, 2.0, ["agua"]]]
	for cena in cenas:
		m.heroi.camera.zoom = Vector2.ONE * 2.0
		await _pisar(m, cena[0])
		m.heroi.camera.zoom = Vector2.ONE * cena[1]
		await r.process_frame
		var tabela := _tabela(m)
		for i in copias.size():
			if copias[i][0] != null and scripts[i] == null:
				continue
			var bn := _bando(m, scripts[i], m.goblins)
			_conferir_casas(m, bn, tabela, cena[2] if i == 0 else [], achados[i])
			bn.free()
	r.checar("D5 c: nasce a 14 a 22 casas, fora da tela, fora da vila e com a linha reta sem agua (casa por casa)",
		achados[0].is_empty(), str(achados[0]))
	for i in range(1, copias.size()):
		r.checar("D5 c copia quebrada (%s): o teste REPROVA" % copias[i][4],
			scripts[i] != null and achados[i].any(func(x): return x.begins_with(copias[i][3])))
	m.heroi.camera.zoom = Vector2.ONE * 2.0
	await _pisar(m, NASC)


# ---------------------------------------------------------------- d) o goblin da noite

func _erros_goblin(m: Node, s: GDScript) -> Array:
	var g: Node2D = load(CENA_GOBLIN).instantiate()
	if s != null:
		g.set_script(s)
	g.da_noite = true
	m.objetos.add_child(g)
	g.configurar(m, m.heroi, m.goblins, m.heroi.casa_de(m.heroi.pos_mapa) + Vector2i(16, 0), 0.0)
	var p := []
	if g.estado != g.Estado.PERSEGUIR:
		p.append("nasce: o goblin da noite nasceu sem perseguir")
	g.estado = g.Estado.PERSEGUIR
	g.pensar()
	if g.estado != g.Estado.PERSEGUIR:
		p.append("desiste: a 16 casas o goblin da noite desistiu")
	g.remove_from_group("inimigos")
	m.objetos.remove_child(g)
	g.free()
	return p


func _goblin(m: Node) -> void:
	var p := _erros_goblin(m, null)
	r.checar("D5 d: o goblin da noite nasce perseguindo e nao desiste pela distancia", p.is_empty(), str(p))
	var copias := [
		["\tif da_noite:\n\t\testado = Estado.PERSEGUIR  # vai atras do heroi desde que nasce\n", "", "nasce", "nasce parado"],
		["\t\t\tif d > DISTANCIA_DESISTIR and not da_noite:", "\t\t\tif d > DISTANCIA_DESISTIR:", "desiste", "desiste longe"],
	]
	for c in copias:
		var s := _copia(GOBLIN, c[0], c[1])
		r.checar("D5 d copia quebrada (%s): o teste REPROVA" % c[3],
			s != null and _erros_goblin(m, s).any(func(x): return x.begins_with(c[2])))


# ---------------------------------------------------------------- e) amanhecer e torre

func _erros_torre(m: Node, sb: GDScript, sg: GDScript) -> Array:
	var p := []
	var velho: Node = m.goblins
	var g := _gerador(m, sg)
	m.goblins = g  # o mapa para e solta este bando na torre
	var bn := _bando(m, sb, g)
	jogo.dia = noite_vem
	var seg: int = bn.sorteio_da_noite(SEMENTE, noite_vem).segundo
	# no chao: nasce e some no amanhecer, devolvendo a vez
	jogo.noite_resolvida = noite_vem - 1
	jogo.hora_do_dia = float(seg)
	bn.conferir()
	var ng: Array = g.vivos_da_noite()
	if ng.is_empty():
		p.append("preparo: no chao nao nasceu ninguem")
	else:
		g.pedir_vez(ng[0])
	jogo.hora_do_dia = AMANHECER
	bn.conferir()
	if not g.vivos_da_noite().is_empty():
		p.append("amanhecer: no chao ficaram %d" % g.vivos_da_noite().size())
	if ng.any(func(x): return x in g.atacantes):
		p.append("vez: o que sumiu ficou com a vez de atacar")
	# na torre: parados, sem nascer; desce e nasce; sobe e some no amanhecer
	bn.noite = 0
	jogo.noite_resolvida = noite_vem - 1
	jogo.hora_do_dia = float(seg)
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	bn.conferir()
	if not g.vivos_da_noite().is_empty():
		p.append("torre: nasceram %d na torre" % g.vivos_da_noite().size())
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	bn.conferir()
	ng = g.vivos_da_noite()
	if ng.size() != QTD:
		p.append("torre: ao descer nasceram %d (eram 3)" % ng.size())
	for x in ng:
		x.estado = x.Estado.ATACAR
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	if ng.any(func(x): return x.estado == x.Estado.ATACAR):
		p.append("vez: desce atacando")
	if ng.any(func(x): return x.process_mode != Node.PROCESS_MODE_DISABLED):
		p.append("parados: na torre um goblin da noite anda")
	jogo.hora_do_dia = AMANHECER
	bn.conferir()
	if not g.vivos_da_noite().is_empty():
		p.append("amanhecer: na torre ficaram %d" % g.vivos_da_noite().size())
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	bn.free()
	m.goblins = velho
	_soltar_gerador(m, g)
	jogo.noite_resolvida = 0
	jogo.hora_do_dia = HORA_DIA
	return p


func _torre(m: Node) -> void:
	var p: Array = await _erros_torre(m, null, null)
	r.checar("D5 e: no amanhecer somem os da noite (e soltam a vez); na torre parados e sem nascer, nascem ao descer e somem no amanhecer mesmo na torre",
		p.is_empty(), str(p))
	var copias := [
		[BANDO, "\tif bando.parados or mapa.heroi == null", "\tif mapa.heroi == null", "torre", "nasce na torre"],
		[BANDO, "\t\tif _com_vivos:\n\t\t\tsumir_todos()", "\t\tif false:\n\t\t\tsumir_todos()", "amanhecer", "nao somem no amanhecer"],
		[GERADOR, "func tirar(g: Node2D) -> void:\n\tsoltar_vez(g)\n", "func tirar(g: Node2D) -> void:\n", "vez", "some com a vez"],
		[GERADOR, "\tfor g in todos_vivos():\n\t\tg.process_mode", "\tfor g in vivos():\n\t\tg.process_mode", "parados", "os da noite andam na torre"],
	]
	for c in copias:
		var s := _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var sb: GDScript = s if c[0] == BANDO else null
			var sg: GDScript = s if c[0] == GERADOR else null
			quebrou = (await _erros_torre(m, sb, sg)).any(func(x): return x.begins_with(c[3]))
		r.checar("D5 e copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


# ---------------------------------------------------------------- f) desmaio

## O heroi desmaia de noite (o mapa ja aberto): a noite fica resolvida e gravada. Fecha o mapa
## logo depois (o aviso do desmaio nao chega a trocar a cena).
func _erros_desmaio(m: Node) -> Array:
	jogo.dia = noite_vem
	jogo.hora_do_dia = HORA_NOITE
	jogo.noite_resolvida = noite_vem - 1
	m._ao_desmaiar()
	var p := []
	if jogo.noite_resolvida != noite_vem or _noite_no_save() != noite_vem:
		p.append("desmaio: a noite ficou %d e o save %d (era %d)" % [jogo.noite_resolvida, _noite_no_save(), noite_vem])
	_fechar(m)
	return p


func _desmaio_copia() -> void:
	_partida()
	var s := CopiaMapa.copia(MUNDO, "\t\tJogo.resolver_noite(Jogo.numero_da_noite())  # lote D5: o bando da noite nao vem nesta noite\n", "")
	var quebrou := false
	if s != null:
		var m := _abrir(s)
		await _pisar(m, NASC)
		quebrou = _erros_desmaio(m).any(func(x): return x.begins_with("desmaio"))
	r.checar("D5 f copia quebrada (o desmaio nao resolve a noite): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- o mundo

func _no_mundo() -> void:
	_partida()
	var m := _abrir()
	await _pisar(m, NASC)
	if noite_vem == 0 or not m.fundar_aqui():
		r.checar("D5: abrir o mundo e fundar a vila (noite com bando %d)" % noite_vem, false)
		_fechar(m)
		return
	await r.process_frame
	await _sozinho(m)
	_nascer(m)
	await _casas(m)
	_goblin(m)
	await _torre(m)
	var p := _erros_desmaio(m)
	r.checar("D5 f: desmaiar de noite resolve a noite e grava", p.is_empty(), str(p))


func _sozinho(m: Node) -> void:
	var seg := float(m.bando_noite.sorteio_da_noite(SEMENTE, noite_vem).segundo)
	jogo.exercito = {"soldado": 1}
	var antes := str([jogo.construcoes, jogo.exercito, m.goblins.moedas])
	var v := []
	jogo.dia = noite_vem
	jogo.noite_resolvida = 0
	m.bando_noite.set_process(true)
	for p in [[seg, 0.1], [seg + 1, 2.0], [seg + 2, 2.0], [AMANHECER, 2.0]]:
		m.heroi.camera.zoom = Vector2.ONE * p[1]
		jogo.hora_do_dia = p[0]
		await r.process_frame
		await r.process_frame
		var ng: Array = m.goblins.vivos_da_noite()
		v.append(ng.size())
		if ng:
			ng[0].pos_mapa = m.heroi.pos_mapa
			ng[0].estado = ng[0].Estado.ATACAR
			v.append(ng[0].golpear_heroi())
	m.bando_noite.set_process(false)
	r.checar("D5: no mapa tenta a cada 2 s, nascem 3, ferem o heroi e somem",
		v == [0, 0, 3, true, 0] and antes == str([jogo.construcoes, jogo.exercito, m.goblins.moedas]), str(v))
	r.checar("D5: base e rua sem bando",
		not FileAccess.get_file_as_string("res://combate/luta_no_mapa.gd").contains("bando_noite"))
