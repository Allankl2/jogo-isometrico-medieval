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
## g) commit 3 (arte): a fogueira usa a arte (6 quadros, pe (80, 152)) e anima; a terra fica na
##    camada do chao (depois do Chao, antes dos Objetos), no encaixe da fogueira, uma so mesmo com
##    o pedaco desmontado e montado de novo, e some ao virar castelo.
## So confere se compila no lote; quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const VilaNoMapa := preload("res://construcoes/vila_no_mapa.gd")
const MUNDO := "res://mundo/mapa_mundo.gd"
const MOVEDOR := "res://construir/movedor.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"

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
	# g) arte e terra
	var f: Node2D = m.fogueira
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
	# e) virar pelo balao, tocado duas vezes, com o heroi e um goblin no lugar do castelo
	jogo.recursos = MUITO.duplicate()
	m._ao_tocar_torre(m.centro_da_casa(CANTO_FOGUEIRA))
	m.heroi.pos_mapa = Vector2(CANTO_4X4)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.goblins.limpar()
	m.goblins.nascer(TORRE)
	b.botao.pressed.emit()
	b.botao.pressed.emit()
	if jogo.recursos != DEPOIS or m.fogueira != null or m.castelo == null or jogo.contar("torre_comando") != 1 \
			or m.construcoes_nos.size() != 2:
		p.append("virar: recursos %s, fogueira %s, castelo %s, %d nos" % [jogo.recursos, m.fogueira, m.castelo, m.construcoes_nos.size()])
	if m.lado_area() != LADO_AREA_1:
		p.append("area: na obra do castelo 1 o lado e %d" % m.lado_area())
	if not _terras(m).is_empty():
		p.append("terra some: ficou %d terra depois de virar castelo" % _terras(m).size())
	var proibidas: Dictionary = m.casas_reservadas()
	var presos := []
	if proibidas.has(m.heroi.casa_de(m.heroi.pos_mapa)):
		presos.append("heroi em %s" % m.heroi.casa_de(m.heroi.pos_mapa))
	for g in m.goblins.vivos():
		if proibidas.has(Vector2i(roundi(g.pos_mapa.x), roundi(g.pos_mapa.y))):
			presos.append("goblin em %s" % g.pos_mapa)
	if not presos.is_empty() or m.goblins.vivos().is_empty():
		p.append("tirar: ficou no lugar do castelo %s (%d goblins)" % [presos, m.goblins.vivos().size()])
	# o botao volta a "Subir na torre" perto da torre
	jogo.mudar_modo_camera("chao")
	_por(m, Vector2(NASC + Vector2i(12, 0)))
	await r.process_frame
	_por(m, Vector2(TORRE + Vector2i(1, 0)))
	await r.process_frame
	if not m.hud.subir.visible or m.hud.subir.text != "Subir na torre":
		p.append("texto: perto da torre o botao \"%s\" (visivel %s)" % [m.hud.subir.text, m.hud.subir.visible])
	_fechar(m)
	return p


## As terras da fogueira (sprites com a textura dela) em qualquer lugar do mapa.
func _terras(m: Node) -> Array:
	var achadas := []
	var tex := load(TERRA)
	for n in m.find_children("*", "Sprite2D", true, false):
		if n.texture == tex:
			achadas.append(n)
	return achadas


func _regras() -> void:
	var p: Array = await _erros(null)
	r.checar("F2 mapa: area 14x14 no nivel 0; fogueira com a arte animada e a terra no chao (uma so, some ao virar); o 4x4 e a torre reservados (anda, nao constroi); Construir a 1,5 casa da borda abre a visao de cima no meio dela; o balao diz o que falta; virar cobra uma vez, troca pelos castelo e torre e tira quem esta embaixo; volta o Subir na torre; nao se move",
		p.is_empty(), str(p))
	var copias := [
		["\tif fogueira != null and casas_reservadas().has(casa) and ocupacao.get(casa) != fogueira:\n\t\treturn MOTIVO_LUGAR_CASTELO\n", "", "reservada", "o lugar do castelo aceita obra"],
		["VilaNoMapa.perto_da_area(heroi, fogueira.dados_casa(), fogueira.ficha.tamanho, DISTANCIA_CONSTRUIR_FOGUEIRA)",
			"heroi.pos_mapa.distance_to(Vector2(fogueira.dados_casa()) + Vector2(0.5, 0.5)) <= DISTANCIA_CONSTRUIR_FOGUEIRA", "botao", "1,5 casa medido ate o meio"],
		["fogueira == null and Jogo.contar(\"torre_comando\") > 0 \\\n\t\tand ", "", "sem torre", "Subir na torre sem a torre"],
		["\tif castelo == null and fogueira != null:\n\t\treturn VilaNoMapa.centro_da_area(self, fogueira.dados_casa(), fogueira.ficha.tamanho)\n", "", "camera", "a visao de cima no heroi"],
		["\tif obj != null and obj == fogueira:\n\t\tmostrar_balao_fogueira()\n\t\treturn\n", "", "balao", "tocar na fogueira nao mostra o balao"],
		["\ttirar_do_castelo()\n\tif balao_acao != null:", "\tif balao_acao != null:", "tirar", "virar sem tirar quem esta embaixo"],
		["\t\thud.definir_texto_subir(fogueira != null)\n\t\t_perto_torre = perto", "\t\t_perto_torre = perto", "texto", "o botao continua Construir"],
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
