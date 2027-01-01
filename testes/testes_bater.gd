extends RefCounted
## Testes do lote F1 (o heroi bate em arvore e pedra, a pe, no mundo grande). Os numeros
## decididos estao escritos a mao (nao lidos do codigo testado). Cada regra tem uma copia quebrada:
## a) 3 batidas derrubam (arvore e pedra), cada batida treme o desenho sem numero de dano, e as
##    batidas nao vao para o save (a foto do Jogo nao muda ate cair; o save segue a versao do mundo);
## b) derrubar e o limpar de sempre: +15 madeira ou pedra, "+15 madeira" na tela, Jogo.removidos e o
##    save no disco; a casa fica livre para andar; sem vila fundada;
## c) nao volta ao desmontar o pedaco, ao reabrir o mundo nem ao fundar a vila depois;
## d) cada golpe conta 1 batida em 1 so alvo, o mais perto dentro da area (arco com dois na area,
##    dois quadros de dano); as batidas sao por casa; golpe que acerta inimigo nao conta;
## d2) regras que faltavam (qa): a batida fica ao desmontar; bate para o lado do golpe; a tremida
##    volta a 0; so o forte alcanca 2 casas; goblin fora da area nao impede; so o ultimo quadro conta;
## e) leve: so as casas em volta do heroi (7x7) e so durante o golpe;
## f) base e rua antigas iguais (a espada nao limpa la); tropas e goblins nao batem em arvore;
## g) lote L1: so com a ferramenta certa. Sem machado a arvore nao cai, sem picareta a pedra nao
##    quebra (nem batida, nem recurso), e aparece o aviso. Nos testes de a) a f) o heroi tem o
##    machado velho e a picareta na mochila (antes do L1 batia com a mao).
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const Golpes := preload("res://combate/golpes.gd")
const BATER := "res://natureza/bater.gd"
const ESPADA := "res://heroi/espada.gd"
const MUNDO := "res://mundo/mapa_mundo.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const CENA_BASE := "res://base/base.tscn"

# numeros escritos a mao
const T0 := 1_800_000_000
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)
const TELA := Vector2i(1280, 720)
const BATIDAS := 3
const RENDE := 15
const TEXTO_MADEIRA := "+15 madeira"
const VERSAO_SAVE := 14  ## lote L1: o save sobe para a v14 (era a v13 do lote F2)
const MAXIMO_CASAS := 49   ## 7x7 em volta do heroi
const LONGE_MIN := 16      ## a arvore testada fica fora da vila que vai ser fundada no nascimento
const LONGE_MAX := 22
const QUADROS := 3
const PASTAS_SEM_BATER := ["res://inimigos", "res://tropas"]
const TEXTO_SEM_MACHADO := "Precisa de um machado"     ## lote L1
const TEXTO_SEM_PICARETA := "Precisa de uma picareta"

var r
var jogo: Node
var save: Node
var telas: Node
var _inimigo_s: GDScript


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	telas = r.root.get_node("Telas")
	var relogio: int = jogo.relogio_teste
	var modo: String = jogo.modo_camera
	var hora: float = jogo.hora_do_dia
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var da_base := _desligar_base()
	for parte in [_derrubar, _um_alvo, _regras, _leve, _base_e_rua, _quem_bate, _sem_ferramenta]:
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
	jogo.relogio_teste = relogio
	Engine.time_scale = 1.0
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


func _partida_no_mundo() -> void:
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	jogo.hora_do_dia = 100.0
	jogo.dar_item("machado_velho")  # lote L1: bater so rende com a ferramenta
	jogo.dar_item("picareta")


func _abrir(s: GDScript = null) -> Node:
	r.root.size = TELA
	r.root.content_scale_size = TELA
	var m: Node = load(CENA_MUNDO).instantiate()
	if s != null:
		m.set_script(s)
	r.root.add_child(m)
	return m


func _fechar(m: Node) -> void:
	if is_instance_valid(m):
		r.root.remove_child(m)
		m.free()


func _pisar(m: Node, casa: Vector2i) -> void:
	m.heroi.pos_mapa = Vector2(casa)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(casa, -1)


## Poe uma espada do script "s" (copia) no heroi, no lugar da de verdade (que fica parada).
func _trocar_espada(m: Node, s: GDScript) -> void:
	if s != null:
		var esp: Node = s.new()
		esp.name = "EspadaCopia"
		m.heroi.add_child(esp)
		m.heroi.espada = esp


## Um golpe inteiro da espada do heroi, quadro a quadro, olhando para "direcao". Os goblins de
## verdade saem do grupo "inimigos" (so o inimigo de teste conta).
func _golpe(m: Node, nome: String, direcao: String) -> void:
	for n in r.root.get_tree().get_nodes_in_group("inimigos"):
		if n.name != "InimigoTeste":
			n.remove_from_group("inimigos")
	var esp: Node = m.heroi.espada
	esp.cancelar()
	esp.relogio = esp.pronto_em
	m.heroi.direcao = direcao
	if not esp.atacar(nome):
		return
	for q in Golpes.GOLPES[nome].quadros_dano:
		esp.processar_quadro(q)
	esp.cancelar()


func _e_natureza(o) -> bool:
	return is_instance_valid(o) and o is Sprite2D and o.get_meta("nome", "") in ["Árvore", "Pedra"]


## Casa de uma arvore ou pedra "nome" montada, longe do nascimento (fora da vila), com a casa da
## esquerda sem nada (para o heroi ficar ali). (-1, -1) se nao achou.
func _achar(m: Node, nome: String) -> Vector2i:
	var melhor := Vector2i(-1, -1)
	var dist_melhor := 1 << 30
	for k: Vector2i in m.ocupacao:
		var o = m.ocupacao[k]
		if not _e_natureza(o) or o.get_meta("nome") != nome:
			continue
		var d := maxi(absi(k.x - NASCIMENTO_2027.x), absi(k.y - NASCIMENTO_2027.y))
		var h := k - Vector2i(1, 0)
		if d < LONGE_MIN or d > LONGE_MAX or m.ocupacao.has(h) or m.natureza_na_casa(h) != "":
			continue
		if d < dist_melhor:
			dist_melhor = d
			melhor = k
	return melhor


func _textos_numero(m: Node) -> int:
	var n := 0
	for pai in [m, m.objetos]:
		for c in pai.get_children():
			if c is Label and c.name != "TextoGanho" and c.name != "Balao":
				n += 1
	return n


func _removido(k: Vector2i) -> bool:
	return jogo.removidos.any(func(x): return int(x[0]) == k.x and int(x[1]) == k.y)


func _no_save(k: Vector2i) -> bool:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	if not (d is Dictionary) or not (d.get("removidos") is Array):
		return false
	return d.removidos.any(func(x): return int(x[0]) == k.x and int(x[1]) == k.y)


func _foto() -> String:
	return JSON.stringify(jogo.exportar_estado())


# ---------------------------------------------------------------- a, b, c) derrubar

## Arvore (ou pedra) de verdade, sem vila: estocada, arco e forte. Depois desmonta, reabre e funda.
## Problemas com o prefixo da regra.
func _erros_derrubar(nome: String, sm: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(sm)
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	var k := _achar(m, nome)
	if k.x < 0:
		_fechar(m)
		return ["sem %s montada longe do nascimento (teste invalido)" % nome]
	var h := k - Vector2i(1, 0)
	_pisar(m, h)
	await r.process_frame
	var obj: Sprite2D = m.ocupacao[k]
	var recurso := "madeira" if nome == "Árvore" else "pedra"
	var tinha: int = int(jogo.recursos.get(recurso, 0))
	var foto := _foto()
	var numeros := _textos_numero(m)
	var p := []
	# 1a batida
	_golpe(m, Golpes.ESTOCADA, "direita")
	var t = obj.get_meta("tremida") if obj.has_meta("tremida") else null
	if int(m.batidas.get(k, 0)) != 1 or m.ocupacao.get(k) != obj:
		p.append("uma batida: batidas %s, ainda na casa %s" % [m.batidas.get(k), m.ocupacao.get(k) == obj])
	if not (t is Tween) or not t.is_running():
		p.append("tremer: a batida nao tremeu o desenho")
	if _textos_numero(m) != numeros:
		p.append("sem numero: a batida mostrou numero de dano")
	if _foto() != foto or save.VERSAO_MUNDO != VERSAO_SAVE:
		p.append("fora do save: a batida mudou a foto do Jogo (ou o save nao e mais v14)")
	# 2a batida
	_golpe(m, Golpes.HORIZONTAL, "direita")
	if int(m.batidas.get(k, 0)) != 2 or m.ocupacao.get(k) != obj:
		p.append("duas batidas: batidas %s, ainda na casa %s (com 2 nao cai)" % [m.batidas.get(k), m.ocupacao.get(k) == obj])
	# 3a batida: cai
	_golpe(m, Golpes.VERTICAL, "direita")
	var ganho: Array = m.objetos.get_children().filter(func(c): return c is Label and c.name.begins_with("TextoGanho"))
	if m.ocupacao.has(k) or m.natureza_na_casa(k) != "" or not _removido(k) \
			or int(jogo.recursos.get(recurso, 0)) != tinha + RENDE:
		p.append("derrubar: na casa %s, natureza \"%s\", removida %s, %s %d (era %d)" % [m.ocupacao.has(k), m.natureza_na_casa(k), _removido(k), recurso, int(jogo.recursos.get(recurso, 0)), tinha + RENDE])
	if nome == "Árvore" and not ganho.any(func(c): return c.text == TEXTO_MADEIRA):
		p.append("derrubar: sem o \"+15 madeira\" na tela")
	if not _no_save(k):
		p.append("derrubar: o save no disco nao tem a casa em removidos")
	if not m.pode_andar(k) or m.batidas.has(k) or not is_zero_approx(obj.rotation):
		p.append("livre: anda %s, batidas %s, desenho torto %s" % [m.pode_andar(k), m.batidas.get(k), obj.rotation])
	# desmontar o pedaco e voltar
	_pisar(m, h - Vector2i(60, 0))
	await r.process_frame
	_pisar(m, h)
	await r.process_frame
	if _e_natureza(m.ocupacao.get(k)) or m.natureza_na_casa(k) != "":
		p.append("desmontar: voltou depois de desmontar o pedaco")
	# reabrir o mundo
	_fechar(m)
	m = _abrir(sm)
	_pisar(m, h)
	await r.process_frame
	if _e_natureza(m.ocupacao.get(k)) or m.natureza_na_casa(k) != "":
		p.append("reabrir: voltou ao reabrir o mundo")
	if not m.batidas.is_empty():
		p.append("reabrir: as batidas ficaram (eram so da memoria)")
	# fundar depois
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	if not m.fundar_aqui():
		p.append("fundar depois: nao fundou")
	else:
		_pisar(m, h)
		await r.process_frame
		if _e_natureza(m.ocupacao.get(k)) or m.natureza_na_casa(k) != "" or not _removido(k):
			p.append("fundar depois: fundar devolveu o que foi derrubado")
	_fechar(m)
	return p


func _derrubar() -> void:
	for nome in ["Árvore", "Pedra"]:
		var p: Array = await _erros_derrubar(nome, null)
		r.checar("F1 a-c: %s: 3 batidas derrubam (cada uma treme, sem numero, fora do save); derrubar e o limpar de sempre, sem vila; nao volta ao desmontar, reabrir nem fundar" % nome,
			p.is_empty(), str(p))
	var copias := [
		[BATER, "const BATIDAS_PARA_DERRUBAR := 3 ", "const BATIDAS_PARA_DERRUBAR := 2 ", "duas batidas", "2 batidas derrubam"],
		[MUNDO, "\t\tBater.parar_tremor(obj)\n\t\tlimpar(obj)\n", "\t\t_guardar_natureza(casa)\n", "derrubar", "derruba sem o limpar"],
		[MUNDO, "\t\tBater.tremer(obj)\n", "\t\tpass\n", "tremer", "a batida nao treme"],
		[MUNDO, "\t\tBater.tremer(obj)\n", "\t\tBater.tremer(obj)\n\t\tNumeroDano.mostrar(self, obj.global_position, 1)\n", "sem numero", "mostra numero de dano"],
		[MUNDO, "\t\tbatidas[casa] = n\n", "\t\tbatidas[casa] = n\n\t\tJogo.heroi[\"batidas\"] = n\n", "fora do save", "as batidas vao para o Jogo"],
		[MUNDO, "\t\tsem_objeto[casa] = true\n\treturn qtd", "\t\tpass\n\treturn qtd", "desmontar", "volta ao desmontar"],
		[MUNDO, "\t\t_marcar_removidos()  # lote F1", "\t\tpass  #", "reabrir", "sem vila o mundo ignora os removidos"],
		[MUNDO, "\tfor k in Jogo.removidos:\n\t\tsem_objeto[Vector2i(int(k[0]), int(k[1]))] = true\n", "", "fundar depois", "o mundo ignora os removidos"],
	]
	for c in copias:
		var s: GDScript = null
		if c[0] == MUNDO:
			s = CopiaMapa.copia(MUNDO, c[1], c[2])
		else:
			s = _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var q: Array = []
			if c[0] == MUNDO:
				q = await _erros_derrubar("Árvore", s)
			else:
				q = await _erros_derrubar_bater("Árvore", s)
			quebrou = q.any(func(x): return x.begins_with(c[3]))
		r.checar("F1 a-c: copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


## O mesmo derrubar, com o mapa do mundo usando a copia "sb" de natureza/bater.gd (gravada em user://).
func _erros_derrubar_bater(nome: String, sb: GDScript) -> Array:
	var caminho := "user://_copia_bater_f1.gd"
	var f := FileAccess.open(caminho, FileAccess.WRITE)
	f.store_string(sb.source_code)
	f.close()
	var sm := CopiaMapa.copia(MUNDO, "const Bater := preload(\"res://natureza/bater.gd\")", "var Bater = load(\"%s\")" % caminho)
	var p: Array = ["copia do mapa nao montou"]
	if sm != null:
		p = await _erros_derrubar(nome, sm)
	DirAccess.remove_absolute(caminho)
	return p


# ---------------------------------------------------------------- d) um alvo, por casa, inimigo

## Um quadrado de 5x5 casas sem nada perto do nascimento (para por arvores de teste). (-1, -1) se nao achou.
func _lugar_vazio(m: Node) -> Vector2i:
	for dy in range(-12, 13):
		for dx in range(-12, 13):
			var c := NASCIMENTO_2027 + Vector2i(dx, dy)
			var ok := true
			for y in range(-2, 3):
				for x in range(-2, 3):
					var k := c + Vector2i(x, y)
					if m.ocupacao.has(k) or m.natureza_na_casa(k) != "" or m.chao.get_cell_source_id(k) == -1:
						ok = false
			if ok:
				return c
	return Vector2i(-1, -1)


## Uma arvore de teste (sem arte) na casa "k" do mapa "m".
func _plantar(m: Node, k: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "ArvoreTeste"
	s.set_meta("nome", "Árvore")
	s.set_meta("casa", k)
	s.position = m.centro_da_casa(k)
	m.objetos.add_child(s)
	m.ocupacao[k] = s
	return s


func _inimigo_script() -> GDScript:
	if _inimigo_s == null:
		_inimigo_s = GDScript.new()
		_inimigo_s.source_code = "extends Node2D\nvar pos_mapa := Vector2.ZERO\nvar golpes := 0\nfunc esta_vivo() -> bool:\n\treturn true\nfunc receber_golpe(_d: int, _e: Vector2) -> void:\n\tgolpes += 1\n"
		_inimigo_s.reload()
	return _inimigo_s


## Duas arvores de teste: A em h+(1,0) e B em h+(1,1). Problemas com o prefixo da regra.
func _erros_um_alvo(se: GDScript, sb: GDScript) -> Array:
	_partida_no_mundo()
	var sm: GDScript = null
	var caminho := "user://_copia_bater_f1_alvo.gd"
	if sb != null:
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		f.store_string(sb.source_code)
		f.close()
		sm = CopiaMapa.copia(MUNDO, "const Bater := preload(\"res://natureza/bater.gd\")", "var Bater = load(\"%s\")" % caminho)
	var m := _abrir(sm)
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	_trocar_espada(m, se)
	var h := _lugar_vazio(m)
	var p := []
	if h.x < 0:
		_fechar(m)
		return ["sem lugar vazio (teste invalido)"]
	var a := h + Vector2i(1, 0)
	var b := h + Vector2i(1, 1)
	_plantar(m, a)
	_plantar(m, b)
	_pisar(m, h)
	# arco: as duas na area, dois quadros de dano: 1 batida, na mais perto
	_golpe(m, Golpes.HORIZONTAL, "direita")
	var na: int = int(m.batidas.get(a, 0))
	var nb: int = int(m.batidas.get(b, 0))
	if nb != 0:
		p.append("mais perto: o arco bateu na mais longe (A %d, B %d)" % [na, nb])
	if na != 1:
		p.append("um golpe: o arco contou %d batidas na mais perto (era 1)" % na)
	# golpe que acerta inimigo nao conta
	var g: Node2D = _inimigo_script().new()
	g.name = "InimigoTeste"
	g.pos_mapa = Vector2(h) + Vector2(0.9, 0.0)
	g.add_to_group("inimigos")
	m.add_child(g)
	var pediu: int = m.golpes_na_natureza
	_golpe(m, Golpes.ESTOCADA, "direita")
	if g.golpes != 1 or int(m.batidas.get(a, 0)) != na or m.golpes_na_natureza != pediu:
		p.append("inimigo: o golpe no inimigo (%d) tambem bateu na arvore (A %d, era %d)" % [g.golpes, int(m.batidas.get(a, 0)), na])
	m.remove_child(g)
	g.free()
	Engine.time_scale = 1.0  # a pausa de impacto do golpe no inimigo
	# por casa: B (de baixo) leva a sua, A fica como estava
	_pisar(m, h + Vector2i(0, 1))
	_golpe(m, Golpes.ESTOCADA, "direita")
	if int(m.batidas.get(b, 0)) != 1 or int(m.batidas.get(a, 0)) != na:
		p.append("por casa: A %d (era %d), B %d (era 1)" % [int(m.batidas.get(a, 0)), na, int(m.batidas.get(b, 0))])
	_fechar(m)
	if sb != null:
		DirAccess.remove_absolute(caminho)
	return p


func _um_alvo() -> void:
	var p: Array = await _erros_um_alvo(null, null)
	r.checar("F1 d: cada golpe conta 1 batida em 1 so alvo, o mais perto da area; batidas por casa; golpe no inimigo nao conta",
		p.is_empty(), str(p))
	var copias := [
		[BATER, "var e := Golpes.escolher_alvos(golpe, origem, frente, posicoes, 1)\n\treturn int(e[0])", "var e := Golpes.escolher_alvos(golpe, origem, frente, posicoes, 9)\n\treturn int(e[-1])", "mais perto", "bate na mais longe"],
		[ESPADA, "\t\tif quadro == g.quadros_dano.max() and not _bateu and _atingidos.is_empty():", "\t\tif _atingidos.is_empty():", "um golpe", "uma batida por quadro de dano"],
		[ESPADA, "and not _bateu and _atingidos.is_empty():", "and not _bateu:", "inimigo", "o golpe no inimigo tambem conta"],
		[MUNDO, "batidas.get(casa, 0)", "batidas.get(Vector2i.ZERO, 0) + batidas.size()", "por casa", "as batidas nao sao por casa"],
	]
	for c in copias:
		var s: GDScript = null
		if c[0] == MUNDO:
			s = CopiaMapa.copia(MUNDO, c[1], c[2])
		else:
			s = _copia(c[0], c[1], c[2])
		var quebrou := false
		if s != null:
			var q: Array = []
			if c[0] == BATER:
				q = await _erros_um_alvo(null, s)
			elif c[0] == ESPADA:
				q = await _erros_um_alvo(s, null)
			else:
				q = await _erros_um_alvo_mapa(s)
			quebrou = q.any(func(x): return x.begins_with(c[3]))
		r.checar("F1 d: copia quebrada (%s): o teste REPROVA" % c[4], quebrou)


## O mesmo teste de um alvo com o mapa do mundo do script "sm" (copia).
func _erros_um_alvo_mapa(sm: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(sm)
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	var h := _lugar_vazio(m)
	if h.x < 0:
		_fechar(m)
		return ["sem lugar vazio (teste invalido)"]
	var a := h + Vector2i(1, 0)
	var b := h + Vector2i(1, 1)
	_plantar(m, a)
	_plantar(m, b)
	_pisar(m, h)
	_golpe(m, Golpes.HORIZONTAL, "direita")
	var na: int = int(m.batidas.get(a, 0))
	_pisar(m, h + Vector2i(0, 1))
	_golpe(m, Golpes.ESTOCADA, "direita")
	var p := []
	if int(m.batidas.get(b, 0)) != 1 or int(m.batidas.get(a, 0)) != na:
		p.append("por casa: A %d (era %d), B %d (era 1)" % [int(m.batidas.get(a, 0)), na, int(m.batidas.get(b, 0))])
	_fechar(m)
	return p


# ---------------------------------------------------------------- d2) regras que faltavam (qa)

## Seis regras com o mapa "sm" e a espada "se" (copias; null = as de verdade). Problemas com o
## prefixo da regra: desmonta, lado, reta, area, goblin perto, ultimo quadro.
func _erros_regras(se: GDScript, sm: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(sm)
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	_trocar_espada(m, se)
	var p := []
	# 1. desmonta: a batida fica com o pedaco desmontado
	var k := _achar(m, "Árvore")
	if k.x < 0:
		p.append("sem arvore montada longe do nascimento (teste invalido)")
	else:
		var perto := k - Vector2i(1, 0)
		_pisar(m, perto)
		_golpe(m, Golpes.ESTOCADA, "direita")
		_pisar(m, perto - Vector2i(60, 0))
		await r.process_frame
		await r.process_frame
		_pisar(m, perto)
		await r.process_frame
		if int(m.batidas.get(k, 0)) != 1:
			p.append("desmonta: a arvore de %s ficou com %d batidas depois de desmontar o pedaco (era 1)" % [k, int(m.batidas.get(k, 0))])
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	var h := _lugar_vazio(m)
	if h.x < 0:
		_fechar(m)
		p.append("sem lugar vazio (teste invalido)")
		return p
	var c := h + Vector2i(-1, 0)
	var d := h + Vector2i(0, 2)
	var arvore_c := _plantar(m, c)
	_plantar(m, d)
	_pisar(m, h)
	# 2. lado: estocada para a esquerda bate em C
	_golpe(m, Golpes.ESTOCADA, "esquerda")
	if int(m.batidas.get(c, 0)) != 1:
		p.append("lado: estocada para a esquerda deixou C com %d (era 1)" % int(m.batidas.get(c, 0)))
	# 3. reta: depois da tremida, C volta a 0
	await r.root.get_tree().create_timer(0.4).timeout
	if not is_zero_approx(arvore_c.rotation):
		p.append("reta: 0,4 s depois C ficou torta (%.1f graus)" % arvore_c.rotation_degrees)
	# 4. area: para baixo, so o forte alcanca D (2 casas)
	_golpe(m, Golpes.ESTOCADA, "baixo")
	_golpe(m, Golpes.HORIZONTAL, "baixo")
	var depois_curtos := int(m.batidas.get(d, 0))
	_golpe(m, Golpes.VERTICAL, "baixo")
	if depois_curtos != 0 or int(m.batidas.get(d, 0)) != 1:
		p.append("area: D com %d depois da estocada e do arco (era 0) e %d depois do forte (era 1)" % [depois_curtos, int(m.batidas.get(d, 0))])
	# 5. goblin perto (fora da area): a batida conta
	var g: Node2D = _inimigo_script().new()
	g.name = "InimigoTeste"
	g.pos_mapa = Vector2(h) + Vector2(1.5, 0.0)
	g.add_to_group("inimigos")
	m.add_child(g)
	m.batidas[c] = 1
	_golpe(m, Golpes.ESTOCADA, "esquerda")
	if int(m.batidas.get(c, 0)) != 2 or g.golpes != 0:
		p.append("goblin perto: com o inimigo atras, C ficou com %d (era 2) e o inimigo levou %d (era 0)" % [int(m.batidas.get(c, 0)), g.golpes])
	# 6. ultimo quadro: o inimigo entra na area no quadro 2 do arco
	m.batidas[c] = 1
	var levou: int = g.golpes
	g.pos_mapa = Vector2(h) + Vector2(20.0, 0.0)
	var esp: Node = m.heroi.espada
	esp.cancelar()
	esp.relogio = esp.pronto_em
	m.heroi.direcao = "esquerda"
	if esp.atacar(Golpes.HORIZONTAL):
		esp.processar_quadro(1)
		g.pos_mapa = Vector2(h) + Vector2(-0.9, 0.0)
		esp.processar_quadro(2)
		esp.cancelar()
	if g.golpes != levou + 1 or int(m.batidas.get(c, 0)) != 1:
		p.append("ultimo quadro: o inimigo levou %d (era 1) e C ficou com %d (era 1)" % [g.golpes - levou, int(m.batidas.get(c, 0))])
	m.remove_child(g)
	g.free()
	Engine.time_scale = 1.0
	_fechar(m)
	return p


func _regras() -> void:
	var p: Array = await _erros_regras(null, null)
	r.checar("F1 d2: batida fica ao desmontar; bate para o lado do golpe; a tremida volta a 0; so o forte alcanca 2 casas; goblin fora da area nao impede; so o ultimo quadro conta",
		p.is_empty(), str(p))
	var bater_ok := "\t\tm.bater_na_natureza(golpe, heroi.pos_mapa, _frente)"
	var copias := [
		[MUNDO, "\tconferir_saque()\n", "\tconferir_saque()\n\tfor c in batidas.keys():\n\t\tif not ocupacao.has(c):\n\t\t\tbatidas.erase(c)\n", "desmonta", "a batida some ao desmontar o pedaco"],
		[ESPADA, bater_ok, "\t\tm.bater_na_natureza(golpe, heroi.pos_mapa, Vector2.RIGHT)", "lado", "bate sempre para a direita"],
		[MUNDO, "\t\tBater.tremer(obj)\n", "\t\tBater.tremer(obj).tween_property(obj, \"rotation_degrees\", 5.0, 0.02)\n", "reta", "a tremida termina torta"],
		[ESPADA, bater_ok, "\t\tm.bater_na_natureza(Golpes.HORIZONTAL, heroi.pos_mapa, _frente)", "area", "todo golpe usa a area do arco"],
		[ESPADA, "and not _bateu and _atingidos.is_empty():", "and not _bateu and get_tree().get_nodes_in_group(\"inimigos\").is_empty():", "goblin perto", "qualquer inimigo no mapa impede a batida"],
		[ESPADA, "quadro == g.quadros_dano.max()", "quadro == g.quadros_dano.min()", "ultimo quadro", "a batida conta no primeiro quadro de dano"],
	]
	for x in copias:
		var s: GDScript = CopiaMapa.copia(MUNDO, x[1], x[2]) if x[0] == MUNDO else _copia(x[0], x[1], x[2])
		var quebrou := false
		if s != null:
			var q: Array = []
			if x[0] == MUNDO:
				q = await _erros_regras(null, s)
			else:
				q = await _erros_regras(s, null)
			quebrou = q.any(func(t): return t.begins_with(x[3]))
		r.checar("F1 d2: copia quebrada (%s): o teste REPROVA" % x[4], quebrou)


# ---------------------------------------------------------------- e) leve

## So as casas em volta (7x7) e so no golpe: andar sem golpe nao pede nada; cada golpe pede 1 vez.
func _erros_leve(sm: GDScript, sb: GDScript) -> Array:
	var p := []
	var bater: GDScript = sb if sb != null else load(BATER)
	var casas: Array = bater.casas_em_volta(Vector2(NASCIMENTO_2027))
	if casas.size() > MAXIMO_CASAS or not casas.has(NASCIMENTO_2027 + Vector2i(2, 0)):
		p.append("casas: olha %d casas (no maximo 49, com as 2 da frente)" % casas.size())
	if sm == null and sb != null:
		return p
	_partida_no_mundo()
	var m := _abrir(sm)
	_pisar(m, NASCIMENTO_2027)
	await r.process_frame
	var antes: int = m.golpes_na_natureza
	for i in 20:
		await r.process_frame
	if m.golpes_na_natureza != antes:
		p.append("so no golpe: pediu %d vezes sem golpe" % (m.golpes_na_natureza - antes))
	_golpe(m, Golpes.ESTOCADA, "direita")
	if m.golpes_na_natureza != antes + 1:
		p.append("so no golpe: um golpe pediu %d vezes (era 1)" % (m.golpes_na_natureza - antes))
	_fechar(m)
	return p


func _leve() -> void:
	var p: Array = await _erros_leve(null, null)
	r.checar("F1 e: leve: so as casas em volta do heroi (7x7) e so durante o golpe", p.is_empty(), str(p))
	var sb := _copia(BATER, "\treturn ceili(maior + Golpes.RAIO_ALVO)", "\treturn ceili(maior + Golpes.RAIO_ALVO) + 8")
	var quebrou := sb != null and (await _erros_leve(null, sb)).any(func(x): return x.begins_with("casas"))
	r.checar("F1 e: copia quebrada (olha 19x19 casas): o teste REPROVA", quebrou)
	var sm := CopiaMapa.copia(MUNDO, "\tconferir_saque()\n", "\tconferir_saque()\n\tbater_na_natureza(Mira.ESTOCADA, heroi.pos_mapa, Vector2.RIGHT)\n")
	quebrou = sm != null and (await _erros_leve(sm, null)).any(func(x): return x.begins_with("so no golpe"))
	r.checar("F1 e: copia quebrada (o mundo olha a natureza a cada quadro): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- f) base, rua, tropas e goblins

## Na base antiga, 3 golpes numa arvore: ela fica e nada vai para removidos.
func _erros_base(se: GDScript) -> Array:
	jogo.relogio_teste = T0
	jogo.mundo_grande = false
	jogo.novo_jogo()
	var b: Node = load(CENA_BASE).instantiate()
	r.root.add_child(b)
	await r.process_frame
	_trocar_espada(b, se)
	var k := Vector2i(-1, -1)
	for c: Vector2i in b.ocupacao:
		var h := c - Vector2i(1, 0)
		if k.x < 0 and _e_natureza(b.ocupacao[c]) and not b.ocupacao.has(h) and b.dentro_do_mapa(h):
			k = c
	var p := []
	if k.x < 0:
		p.append("sem arvore na base (teste invalido)")
	else:
		var obj = b.ocupacao[k]
		var removidos: int = jogo.removidos.size()
		b.heroi.pos_mapa = Vector2(k - Vector2i(1, 0))
		b.heroi.position = b.heroi.mundo_de(b.heroi.pos_mapa)
		for nome in [Golpes.ESTOCADA, Golpes.HORIZONTAL, Golpes.VERTICAL]:
			_golpe(b, nome, "direita")
		if b.ocupacao.get(k) != obj or jogo.removidos.size() != removidos or b.has_method("bater_na_natureza"):
			p.append("base: a espada mexeu na arvore da base")
	r.root.remove_child(b)
	b.free()
	return p


func _base_e_rua() -> void:
	var p: Array = await _erros_base(null)
	var rua: GDScript = load("res://rua/mapa_rua.gd")
	if rua.get_script_method_list().any(func(x): return x.name == "bater_na_natureza"):
		p.append("rua: a rua bate na natureza")
	r.checar("F1 f: base e rua antigas iguais: a espada nao bate na arvore la", p.is_empty(), str(p))
	var se := _copia(ESPADA, "\tif m != null and m.has_method(\"bater_na_natureza\"):\n\t\tm.bater_na_natureza(golpe, heroi.pos_mapa, _frente)",
		"\tif m != null and m.has_method(\"limpar\"):\n\t\tm.limpar(m.ocupacao.get(Vector2i(heroi.pos_mapa.round() + _frente)))")
	var quebrou := se != null and (await _erros_base(se)).any(func(x): return x.begins_with("base"))
	r.checar("F1 f: copia quebrada (a espada limpa em qualquer mapa): o teste REPROVA", quebrou)


## Nenhum arquivo de goblin ou tropa chama a batida na natureza (so a espada do heroi).
func _erros_quem(extra: String) -> Array:
	var p := []
	for pasta in PASTAS_SEM_BATER:
		for arq in DirAccess.get_files_at(pasta):
			if arq.ends_with(".gd"):
				var fonte := FileAccess.get_file_as_string(pasta.path_join(arq)) + (extra if arq == "goblin.gd" else "")
				if "bater_na_natureza" in fonte:
					p.append("%s bate na natureza" % arq)
	return p


func _quem_bate() -> void:
	var p := _erros_quem("")
	r.checar("F1 f: tropas e goblins nao batem em arvore nem em pedra", p.is_empty(), str(p))
	r.checar("F1 f: copia quebrada (o goblin chama bater_na_natureza): o teste REPROVA",
		not _erros_quem("\nfunc _x(m):\n\tm.bater_na_natureza(\"estocada\", Vector2.ZERO, Vector2.RIGHT)\n").is_empty())


# ---------------------------------------------------------------- g) sem a ferramenta (lote L1)

## Sem machado, 4 golpes na arvore; so com o machado, 4 golpes na pedra: as duas ficam, sem
## batida, sem recurso, fora de removidos, e o aviso aparece. Com o mapa do script "sm" (copia).
func _erros_sem_ferramenta(sm: GDScript) -> Array:
	var p := []
	for caso in [["Árvore", [], "madeira", TEXTO_SEM_MACHADO], ["Pedra", ["machado_velho"], "pedra", TEXTO_SEM_PICARETA]]:
		_partida_no_mundo()
		jogo.inventario = {}
		for id in caso[1]:
			jogo.dar_item(id)
		var m := _abrir(sm)
		_pisar(m, NASCIMENTO_2027)
		await r.process_frame
		var k := _achar(m, caso[0])
		if k.x < 0:
			_fechar(m)
			p.append("sem %s montada longe do nascimento (teste invalido)" % caso[0])
			continue
		_pisar(m, k - Vector2i(1, 0))
		await r.process_frame
		var obj = m.ocupacao[k]
		var tinha: int = int(jogo.recursos.get(caso[2], 0))
		for g in [Golpes.ESTOCADA, Golpes.HORIZONTAL, Golpes.VERTICAL, Golpes.ESTOCADA]:
			_golpe(m, g, "direita")
		var aviso: bool = m.objetos.get_children().filter(func(c): return c is Label and c.text == caso[3]).size() == 1
		if m.ocupacao.get(k) != obj or m.batidas.has(k) or int(jogo.recursos.get(caso[2], 0)) != tinha or _removido(k):
			p.append("%s sem a ferramenta: ficou %s, batidas %s, %s %d (era %d), removida %s" % [caso[0],
				m.ocupacao.get(k) == obj, m.batidas.get(k), caso[2], int(jogo.recursos.get(caso[2], 0)), tinha, _removido(k)])
		if not aviso:
			p.append("%s sem a ferramenta: sem o aviso \"%s\"" % [caso[0], caso[3]])
		_fechar(m)
	return p


func _sem_ferramenta() -> void:
	var p: Array = await _erros_sem_ferramenta(null)
	r.checar("L1 g: sem machado a arvore nao cai e sem picareta a pedra nao quebra (sem batida nem recurso), com o aviso na tela",
		p.is_empty(), str(p))
	var copias := [
		["\tif not Jogo.tem_ferramenta(precisa):\n", "\tif false:\n", "Árvore sem a ferramenta: ficou", "bate com a mao como antes"],
		["\tif not Jogo.tem_ferramenta(precisa):\n", "\tif not Jogo.tem_ferramenta(\"machado\"):\n", "Pedra sem a ferramenta: ficou", "a pedra quebra com o machado"],
		["\t\t_mostrar_ganho(heroi.position + Vector2(0, ALTURA_TEXTO_SAQUE), String(TEXTO_SEM_FERRAMENTA.get(precisa, \"\")))\n", "\t\tpass\n", "Árvore sem a ferramenta: sem o aviso", "sem o aviso"],
	]
	for c in copias:
		var s: GDScript = CopiaMapa.copia(MUNDO, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_sem_ferramenta(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("L1 g: copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
