extends RefCounted
## Testes do lote F2, commit 2 (mapa): a fogueira no mundo grande. Os numeros decididos estao
## escritos a mao. Uma abertura do mundo para o caminho certo e uma copia quebrada por regra:
## a) com a fogueira, o 4x4 do castelo e a casa da torre nao aceitam obra, mas o heroi anda por
##    elas; so o 2x2 da fogueira barra;
## b) a 1,5 casa da borda da fogueira aparece "Construir" (mais longe, nao); sem torre nao ha
##    "Subir na torre";
## c) "Construir" abre a visao de cima com a camera no meio da fogueira;
## d) tocar na fogueira mostra "Virar castelo" e, sem recurso, o que falta;
## e) virar pelo balao (tocado duas vezes) cobra uma vez; somem a fogueira, entram o castelo e a
##    torre; quem esta no 4x4 ou na casa da torre sai (heroi e goblin); depois o botao volta a
##    "Subir na torre";
## f) a fogueira nao se move;
## h) com a fogueira e na obra do castelo 1 (nivel 0), a area da vila e a do castelo 1 (14x14);
## i) logo ao fundar o heroi fica na frente da fogueira, com "Construir" a vista; o selo do topo
##    diz "Fogueira" e, depois de virar, "Torre de comando";
## j) fechar e abrir de novo perto da fogueira: ela, uma terra so e "Construir" logo ao abrir;
## e) tambem: quem so encosta no castelo sai; as moedas tambem; o arquivo ja tem o castelo e o
##    custo logo depois de virar;
## g) commit 3 (arte): a fogueira usa a arte (6 quadros, pe (80, 152)) e anima; a terra fica na
##    camada do chao (depois do Chao, antes dos Objetos), no encaixe da fogueira, uma so mesmo com
##    o pedaco desmontado e montado de novo, e some ao virar castelo.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const VilaNoMapa := preload("res://construcoes/vila_no_mapa.gd")
const MUNDO := "res://mundo/mapa_mundo.gd"
const MOVEDOR := "res://construir/movedor.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"
const CENA_HUD := "res://ui/hud.tscn"
const HUD := "res://ui/hud.gd"
const NOME_MUNDO := "mundo"

# numeros escritos a mao
const T0 := 1_800_000_000
const SEMENTE := 2027
const NASC := Vector2i(106, 104)              ## centro da vila (nascimento da semente 2027)
const CANTO_FOGUEIRA := Vector2i(105, 103)    ## o 2x2 do meio (centro - (1, 1))
const CANTO_4X4 := Vector2i(104, 102)         ## centro - (2, 2)
const TORRE := Vector2i(109, 104)             ## centro + (3, 0)
const PERTO := Vector2(103.5, 103.5)          ## 1,5 casa da borda esquerda do 2x2 (2 casas do meio)
const LONGE := Vector2(102.5, 103.5)          ## 2,5 casas da borda
const TELA := Vector2i(1280, 720)
const ZERO := {"ouro": 0, "madeira": 0, "pedra": 0, "comida": 50}
const MUITO := {"ouro": 0, "madeira": 100, "pedra": 50, "comida": 50}
const DEPOIS := {"ouro": 0, "madeira": 40, "pedra": 20, "comida": 50}
const TEXTO_FALTA := "Falta 60 madeira, 30 pedra"
const MOTIVO := "lugar do castelo"
const LADO_AREA_1 := 14  ## area do castelo 1 (decisao do Allan, 20/12)
const PE_FOGUEIRA := Vector2(80, 152)
const QUADROS_FOGUEIRA := 6
const LADO_PEDACO := 16  ## casas de lado de um pedaco
const REABRIR := Vector2i(104, 104)         ## onde o heroi esta ao abrir de novo (1 casa da fogueira)
const HEROI_ENCOSTA := Vector2(-0.55, 3)     ## a partir do canto do 4x4: fora das casas, encostando no castelo
const GOBLIN_ENCOSTA := Vector2(-0.55, 2)
const QTD_MOEDAS := 2
const SELO_FOGUEIRA := "Fogueira"
const SELO_TORRE := "Torre de comando"
const TERRA := "res://assets/construcoes/topdown/fogueira/fogueira_chao.png"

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
	var modo: String = jogo.modo_camera
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	var da_base := _desligar_base()
	await _regras()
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
	jogo.fundar_com_castelo = false
	jogo.relogio_teste = T0
	jogo.relogio_do_dia_no_process = false
	telas.trocando = false
	save.bloqueado = false


func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _abrir(s: GDScript) -> Node:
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


func _por(m: Node, p: Vector2) -> void:
	m.heroi.pos_mapa = p
	m.heroi.position = m.heroi.mundo_de(p)
	m.atualizar_pedacos(Vector2i(roundi(p.x), roundi(p.y)), -1)


# ---------------------------------------------------------------- o caminho todo

## O mundo do script "sm" (null = o de verdade): funda com a fogueira e passa por todas as
## regras. Problemas com o prefixo da regra.
func _erros(sm: GDScript) -> Array:
	save.bloqueado = false
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.fundar_com_castelo = false
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	var m := _abrir(sm)
	_por(m, Vector2(NASC))
	await r.process_frame
	if not m.fundar_aqui() or m.fogueira == null:
		_fechar(m)
		return ["fogueira: nao fundou com a fogueira"]
	var p := []
	# i) logo ao fundar (sem esperar quadro): na frente da fogueira, com "Construir"; selo "Fogueira"
	if not m.hud.subir.visible or m.hud.subir.text != "Construir":
		p.append("frente: heroi em %s, botao visivel %s, \"%s\"" % [m.heroi.pos_mapa, m.hud.subir.visible, m.hud.subir.text])
	if m.hud.selo.text != SELO_FOGUEIRA:
		p.append("selo: com a fogueira o selo e \"%s\"" % m.hud.selo.text)
	# g) arte e terra
	var f: Node2D = m.fogueira
	if not f.is_processing():
		p.append("arte: a fogueira nao anima (sem _process)")
	if f.texture == null or f.hframes != QUADROS_FOGUEIRA or f.offset != -PE_FOGUEIRA:
		p.append("arte: textura %s, %d quadros, offset %s" % [f.texture, f.hframes, f.offset])
	f._process(0.12)
	if f.frame != 1:
		p.append("arte: depois de 120 ms o quadro e %d" % f.frame)
	var p_pedaco: Vector2i = CANTO_FOGUEIRA / LADO_PEDACO
	m.desmontar_pedaco(p_pedaco)
	m.montar_pedaco(p_pedaco)
	m._por_terra_fogueira(f)  # mais uma vez, como numa vila montada de novo
	var terras := _terras(m)
	if terras.size() != 1:
		p.append("uma so: %d terras" % terras.size())
	else:
		var t: Sprite2D = terras[0]
		var camada: Node = t.get_parent()
		if camada.get_parent() != m or camada.get_index() <= m.chao.get_index() or camada.get_index() >= m.objetos.get_index() \
				or t.z_index != 0 or camada.z_index != 0 or t.position != f.position or t.offset != -PE_FOGUEIRA:
			p.append("terra: camada %d (chao %d, objetos %d), z %d, em %s (fogueira %s), offset %s" % [camada.get_index(),
				m.chao.get_index(), m.objetos.get_index(), t.z_index, t.position, f.position, t.offset])
	# h) area do nivel 0
	if m.lado_area() != LADO_AREA_1:
		p.append("area: com a fogueira o lado e %d" % m.lado_area())
	# a) casas reservadas
	if m.motivo_casa_nao_serve(CANTO_4X4) != MOTIVO or m.motivo_casa_nao_serve(TORRE) != MOTIVO \
			or m.motivo_nao_cabe("serraria", CANTO_4X4 - Vector2i(2, 0)) == "":
		p.append("reservada: canto do 4x4 \"%s\", torre \"%s\"" % [m.motivo_casa_nao_serve(CANTO_4X4), m.motivo_casa_nao_serve(TORRE)])
	if not m.pode_andar(CANTO_4X4) or not m.pode_andar(TORRE) or m.pode_andar(CANTO_FOGUEIRA):
		p.append("andar: no canto do 4x4 %s, na torre %s, na fogueira %s" % [m.pode_andar(CANTO_4X4), m.pode_andar(TORRE), m.pode_andar(CANTO_FOGUEIRA)])
	# f) nao se move
	if m.movedor.pode_mover(m.fogueira):
		p.append("mover: a fogueira pode ser movida")
	# b) botao Construir a 1,5 casa da borda; sem torre nao ha Subir
	_por(m, Vector2(TORRE + Vector2i(1, 0)))
	await r.process_frame
	if m.hud.subir.visible:
		p.append("sem torre: o botao aparece ao lado da casa da torre (\"%s\")" % m.hud.subir.text)
	_por(m, LONGE)
	await r.process_frame
	var longe: bool = m.hud.subir.visible
	_por(m, PERTO)
	await r.process_frame
	if longe or not m.hud.subir.visible or m.hud.subir.text != "Construir":
		p.append("botao: longe %s, perto %s, texto \"%s\"" % [longe, m.hud.subir.visible, m.hud.subir.text])
	# j) fechar e abrir de novo com o heroi perto: a fogueira, uma terra e "Construir" logo ao abrir
	_fechar(m)
	jogo.modo_camera = "chao"
	jogo.guardar_posicao_heroi(NOME_MUNDO, REABRIR, "baixo")
	m = _abrir(sm)
	if m.fogueira == null or _terras(m).size() != 1 or not m.hud.subir.visible or m.hud.subir.text != "Construir":
		p.append("reabrir: fogueira %s, %d terras, botao visivel %s, \"%s\"" % [m.fogueira, _terras(m).size(), m.hud.subir.visible, m.hud.subir.text])
		_fechar(m)
		return p
	# c) a visao de cima no meio da fogueira
	m.hud.subir.pressed.emit()
	var meio: Vector2 = VilaNoMapa.centro_da_area(m, CANTO_FOGUEIRA, Vector2i(2, 2))
	if not m.na_torre() or not m.camera.position.is_equal_approx(meio):
		p.append("camera: na torre %s, camera %s (era %s)" % [m.na_torre(), m.camera.position, meio])
	# d) balao com o que falta
	jogo.recursos = ZERO.duplicate()
	m._ao_tocar_torre(m.centro_da_casa(CANTO_FOGUEIRA))
	var b: Node = m.balao_acao
	if not b.visible or b.titulo.text != "Fogueira" or not b.motivo.visible or b.motivo.text != TEXTO_FALTA:
		p.append("balao: visivel %s, \"%s\", motivo \"%s\"" % [b.visible, b.titulo.text, b.motivo.text])
	# e) virar pelo balao, tocado duas vezes, com o heroi e um goblin encostando no castelo, outro
	# goblin na casa da torre e moedas no canto do 4x4
	jogo.recursos = MUITO.duplicate()
	m._ao_tocar_torre(m.centro_da_casa(CANTO_FOGUEIRA))
	m.heroi.pos_mapa = Vector2(CANTO_4X4) + HEROI_ENCOSTA
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.goblins.limpar()
	m.goblins.definir_parados(false)
	m.goblins.nascer(TORRE)
	var g2: Node2D = m.goblins.nascer(CANTO_4X4 + Vector2i(0, 2))
	if g2 != null:
		g2.pos_mapa = Vector2(CANTO_4X4) + GOBLIN_ENCOSTA
		g2.position = m.mundo_de(g2.pos_mapa)
	m.goblins.soltar_moedas(Vector2(CANTO_4X4), QTD_MOEDAS)
	for mo in m.goblins.moedas:
		mo.pos_mapa = Vector2(CANTO_4X4)
		mo.position = m.mundo_de(mo.pos_mapa)
	b.botao.pressed.emit()
	b.botao.pressed.emit()
	if jogo.recursos != DEPOIS or m.fogueira != null or m.castelo == null or jogo.contar("torre_comando") != 1 \
			or m.construcoes_nos.size() != 2:
		p.append("virar: recursos %s, fogueira %s, castelo %s, %d nos" % [jogo.recursos, m.fogueira, m.castelo, m.construcoes_nos.size()])
	var arq = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	var no_arquivo: bool = arq is Dictionary and arq.get("construcoes", []).any(func(c): return c is Dictionary and c.get("tipo") == "castelo") \
		and arq.get("recursos", {}).get("madeira", -1) == DEPOIS.madeira and arq.get("recursos", {}).get("pedra", -1) == DEPOIS.pedra
	if not no_arquivo:
		p.append("gravar: logo depois de virar o arquivo nao tem o castelo e o custo")
	if m.hud.selo.text != SELO_TORRE:
		p.append("selo: depois de virar o selo e \"%s\"" % m.hud.selo.text)
	if m.lado_area() != LADO_AREA_1:
		p.append("area: na obra do castelo 1 o lado e %d" % m.lado_area())
	if not _terras(m).is_empty():
		p.append("terra some: ficou %d terra depois de virar castelo" % _terras(m).size())
	var proibidas: Dictionary = m.casas_reservadas()
	var quem := {"heroi": [m.heroi], "goblin": m.goblins.vivos(), "moedas": m.goblins.moedas}
	if m.goblins.vivos().size() != 2 or m.goblins.moedas.size() != QTD_MOEDAS:
		p.append("tirar: %d goblins e %d moedas (eram 2 e %d)" % [m.goblins.vivos().size(), m.goblins.moedas.size(), QTD_MOEDAS])
	for nome in quem:
		for n in quem[nome]:
			var pos: Vector2 = n.pos_mapa
			if proibidas.has(Vector2i(roundi(pos.x), roundi(pos.y))):
				p.append(("moedas" if nome == "moedas" else "tirar") + ": %s ficou no lugar do castelo, em %s" % [nome, pos])
			elif not m.cabe(pos, m.heroi.RAIO_PE):
				p.append(("moedas" if nome == "moedas" else "encosta") + ": %s ficou encostado no castelo, em %s" % [nome, pos])
	# o botao volta a "Subir na torre" perto da torre (sem afastar o heroi antes: so o virar troca)
	jogo.mudar_modo_camera("chao")
	_por(m, Vector2(TORRE + Vector2i(1, 0)))
	await r.process_frame
	if not m.hud.subir.visible or m.hud.subir.text != "Subir na torre":
		p.append("texto: perto da torre o botao \"%s\" (visivel %s)" % [m.hud.subir.text, m.hud.subir.visible])
	_fechar(m)
	return p


## O selo do HUD (script "s", null = o de verdade) com e sem a fogueira. Problemas com "selo".
func _erros_selo(s: GDScript) -> Array:
	var h: Node = load(CENA_HUD).instantiate()
	if s != null:
		h.set_script(s)
	r.root.add_child(h)
	h.definir_texto_subir(true)
	var com: String = h.selo.text
	h.definir_texto_subir(false)
	var sem: String = h.selo.text
	r.root.remove_child(h)
	h.free()
	if com != SELO_FOGUEIRA or sem != SELO_TORRE:
		return ["selo: com a fogueira \"%s\", com a torre \"%s\"" % [com, sem]]
	return []


## As terras da fogueira (sprites com a textura dela) em qualquer lugar do mapa.
func _terras(m: Node) -> Array:
	var achadas := []
	var tex := load(TERRA)
	for n in m.find_children("*", "Sprite2D", true, false):
		if n.texture == tex:
			achadas.append(n)
	return achadas


func _regras() -> void:
	var p: Array = (await _erros(null)) + _erros_selo(null)
	r.checar("F2 mapa: heroi na frente da fogueira com Construir; selo Fogueira e depois Torre de comando; abrir de novo mostra a fogueira, uma terra e Construir; area 14x14 no nivel 0; fogueira com a arte animada e a terra no chao (uma so, some ao virar); o 4x4 e a torre reservados (anda, nao constroi); Construir a 1,5 casa da borda abre a visao de cima no meio dela; o balao diz o que falta; virar cobra uma vez, troca pelos castelo e torre e tira quem esta embaixo ou encostado (heroi, goblins, moedas) e grava na hora; volta o Subir na torre; nao se move",
		p.is_empty(), str(p))
	var copias := [
		["\tif fogueira != null and casas_reservadas().has(casa) and ocupacao.get(casa) != fogueira:\n\t\treturn MOTIVO_LUGAR_CASTELO\n", "", "reservada", "o lugar do castelo aceita obra"],
		["VilaNoMapa.perto_da_area(heroi, fogueira.dados_casa(), fogueira.ficha.tamanho, DISTANCIA_CONSTRUIR_FOGUEIRA)",
			"heroi.pos_mapa.distance_to(Vector2(fogueira.dados_casa()) + Vector2(0.5, 0.5)) <= DISTANCIA_CONSTRUIR_FOGUEIRA", "botao", "1,5 casa medido ate o meio"],
		["fogueira == null and Jogo.contar(\"torre_comando\") > 0 \\\n\t\tand ", "", "sem torre", "Subir na torre sem a torre"],
		["\tif castelo == null and fogueira != null:\n\t\treturn VilaNoMapa.centro_da_area(self, fogueira.dados_casa(), fogueira.ficha.tamanho)\n", "", "camera", "a visao de cima no heroi"],
		["\tif obj != null and obj == fogueira:\n\t\tmostrar_balao_fogueira()\n\t\treturn\n", "", "balao", "tocar na fogueira nao mostra o balao"],
		["\ttirar_do_castelo()\n\tif balao_acao != null:", "\tif balao_acao != null:", "tirar", "virar sem tirar quem esta embaixo"],
		["\thud.definir_texto_subir(false)  # o botao e o selo voltam a ser da torre\n", "", "texto", "virar sem voltar o botao a Subir na torre"],
		["or not cabe(pos, heroi.RAIO_PE)", "", "encosta", "virar sem tirar quem so encosta"],
		["for n in goblins.vivos() + goblins.moedas:", "for n in goblins.vivos():", "moedas", "virar sem tirar as moedas"],
		["\tSave.salvar_agora()  # virar castelo e mudanca importante: grava na hora\n", "", "gravar", "virar sem gravar na hora"],
		["\t_perto_torre = perto_da_torre() or perto_da_fogueira()\n\thud.definir_texto_subir(fogueira != null)\n\thud.mostrar_subir(_perto_torre)\n\n\nfunc _process",
			"\t_perto_torre = perto_da_torre() or perto_da_fogueira()\n\thud.mostrar_subir(_perto_torre)\n\n\nfunc _process", "reabrir", "abrir de novo sem o texto Construir"],
		["\t\tperto = MapaBase.CASA_FRENTE_FOGUEIRA", "\t\tpass", "frente", "ao fundar o heroi longe da fogueira"],
		["\tconferir_botao_subir()  # lote F2", "\t# lote F2", "frente", "ao fundar o botao so no proximo quadro"],
		["LADO_AREA_POR_NIVEL.get(maxi(1, Jogo.nivel_castelo()),", "LADO_AREA_POR_NIVEL.get(Jogo.nivel_castelo(),", "area", "a area da fogueira cai na maior"],
		["\t\tmove_child(camada_chao, objetos.get_index())\n", "", "terra", "a terra por cima de quem anda"],
		["\tif terra_fogueira == null or not is_instance_valid(terra_fogueira):\n", "\tif true:\n", "uma so", "a terra repete"],
		["\t_tirar_terra_fogueira()  # some junto: nada sobra embaixo do castelo\n", "", "terra some", "a terra fica depois de virar castelo"],
	]
	for c in copias:
		var s := CopiaMapa.copia(MUNDO, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("F2 mapa copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
	# a fogueira nao se move: a copia do movedor deixa mover qualquer construcao
	var sv := _copia(MOVEDOR, "return n is Node2D and \"dados\" in n and n.ficha != null and n.ficha.movivel", "return n is Node2D and \"dados\" in n")
	var quebrou := false
	if sv != null:
		jogo.mundo_grande = true
		jogo.novo_jogo()
		jogo.comecar_no_mundo()
		jogo.semente_mundo = SEMENTE
		var m := _abrir(null)
		_por(m, Vector2(NASC))
		await r.process_frame
		if m.fundar_aqui() and m.fogueira != null:
			var mov: Node = sv.new()
			quebrou = mov.pode_mover(m.fogueira)
			mov.free()
		_fechar(m)
	r.checar("F2 mapa copia quebrada (o movedor move a fogueira): o teste REPROVA", quebrou)
	# o selo: a copia do HUD nao troca o texto do selo
	var sh := _copia(HUD, "\tselo.text = TEXTO_SELO_FOGUEIRA if com_fogueira else TEXTO_SELO_TORRE\n", "")
	r.checar("F2 mapa copia quebrada (o selo continua Torre de comando com a fogueira): o teste REPROVA",
		sh != null and _erros_selo(sh).any(func(x): return x.begins_with("selo")))
