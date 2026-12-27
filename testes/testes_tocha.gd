extends RefCounted
## Testes do lote F3, commit 1: a tocha. Os numeros decididos estao escritos a mao. Cada regra tem
## uma copia quebrada que reprova:
## a) a ficha: 5 madeira, na hora, 1x1, em sequencia, removivel, nao se move, nao barra o passo,
##    a arte de 4 estagios (6 quadros de 110 ms, pe (32, 88)); esta na loja;
## b) comprar cobra 5 madeira e ja fica pronta; remover devolve os 5;
## c) limite: 2 na fogueira (tambem nos 30 s da obra do castelo 1), 4/6/8/10 no castelo 1/2/3/4;
## d) o desenho: estagio 1 na fogueira, o nivel do castelo depois;
## e) no mapa: a tocha entra no ultimo caminho do heroi ate o portao (nao fecha a passagem), o
##    heroi anda por ela e a busca passa; nao entra no lugar do castelo nem da torre; nao se move;
##    remover devolve os 5;
## f) commit 2 (luz): a fogueira da luz de 6 casas na base do fogo e a tocha de 4 na base do fogo
##    dela; ao virar castelo a luz nao some (o castelo 1 em obra ja ilumina, no meio da area, com 6);
## g) commit 3 (desmaio): com a fogueira o heroi acorda na casa da frente dela (o Jogo e o mapa na
##    mesma casa) e, ao abrir, ve "Construir"; com o castelo, ao lado da torre como antes;
## h) a previa de construir e o cartao da loja mostram uma tocha so (o primeiro quadro, 64x96), nao
##    a fila dos 6 quadros.
## Leve: os dados sem cena; o mapa abre o mundo uma vez por copia. So confere se compila no lote;
## quem roda e o qa.

const CopiaMapa := preload("res://testes/copia_mapa.gd")
const JOGO := "res://autoload/jogo.gd"
const MUNDO := "res://mundo/mapa_mundo.gd"
const FICHA := "res://construcoes/fichas/tocha.tres"
const LUZES := "res://noite/luzes_vila.gd"
const POSICIONADOR := "res://construir/posicionador.gd"
const LOJA := "res://construir/loja.gd"
const QUADRO := Vector2(64, 96)  ## um quadro da tira 384x96 da tocha
const CENA_MUNDO := "res://mundo/mundo.tscn"

# numeros escritos a mao
const T0 := 1_800_000_000
const CENTRO := Vector2i(100, 100)
const PORTAO := Vector2i(112, 99)
const TEMPO_VIRAR := 30
const CUSTO := {"madeira": 5}
const LIMITES := [2, 4, 6, 8, 10]   ## fogueira, castelo 1, 2, 3, 4
const QUADROS := 6
const MS_QUADRO := 110
const PE := Vector2(32, 88)
const ESTAGIOS := 4
const RICO := {"ouro": 0, "madeira": 500, "pedra": 500, "comida": 50}
const SEMENTE := 2027
const NASC := Vector2i(106, 104)
const CANTO_4X4 := Vector2i(104, 102)
const CANTO_FOGUEIRA_LUZ := Vector2i(105, 103)  ## o 2x2 do meio (centro - (1, 1))
const TORRE := Vector2i(109, 104)
const MOTIVO_GUARDADO := "lugar do castelo"
const TELA := Vector2i(1280, 720)
const HORA_NOITE := 450.0
const CASA_PX := 32.0
const RAIO_FOGO := 6.0
const RAIO_TOCHA := 4.0
const PE_FOGUEIRA := Vector2(80, 152)
const FOGO_FOGUEIRA := Vector2(80, 128)
const PE_TOCHA := Vector2(32, 88)
const FOGO_TOCHA_1 := Vector2(32, 42)
const TOLERANCIA := 0.5
const QUADROS_ABRIR := 3
const FRENTE_DADOS := Vector2i(100, 101)   ## frente da fogueira com o centro (100, 100): centro + (0, 1)
const TORRE_DADOS := Vector2i(102, 101)    ## ao lado da torre: centro + (2, 1)
const FRENTE := Vector2i(106, 105)         ## frente da fogueira no mundo (centro (106, 104) + (0, 1))
const VIZINHOS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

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
	var chave: bool = jogo.mundo_grande
	var modo: String = jogo.modo_camera
	var hora: float = jogo.hora_do_dia
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	for parte in [_ficha, _comprar, _limite, _estagio, _acordar]:
		parte.call()
		_sair()
	await _mapa()
	_sair()
	await _luz()
	_sair()
	await _quadro()
	_sair()
	jogo.hora_do_dia = hora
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
	jogo.mundo_grande = chave
	jogo.modo_camera = modo
	jogo.relogio_teste = relogio


# ---------------------------------------------------------------- ajudantes

func _sair() -> void:
	jogo.relogio_teste = T0
	jogo.mundo_grande = false
	jogo.fundar_com_castelo = false
	jogo.modo_camera = "chao"
	telas.trocando = false
	save.bloqueado = false


func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Partida nova do mundo, vila fundada com a fogueira, no Jogo "j" (o de verdade ou uma copia).
func _vila_dados(j: Node) -> void:
	j.relogio_teste = T0
	j.mundo_grande = true
	j.fundar_com_castelo = false
	j.novo_jogo()
	j.comecar_no_mundo()
	j.fundar(CENTRO, PORTAO)
	j.recursos = RICO.duplicate()


## Roda "erros" no Jogo de verdade e em cada copia quebrada do jogo.gd ([de, para, prefixo, nome]).
func _com_copias_jogo(titulo: String, erros: Callable, copias: Array) -> void:
	var p: Array = erros.call(jogo)
	r.checar(titulo, p.is_empty(), str(p))
	for c in copias:
		var s := _copia(JOGO, c[0], c[1])
		var quebrou := false
		if s != null:
			var j: Node = s.new()
			quebrou = (erros.call(j) as Array).any(func(x): return x.begins_with(c[2]))
			j.free()
		r.checar("F3 copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- a) a ficha

func _erros_ficha(f: DadosConstrucao, j: Node) -> Array:
	var p := []
	if f.custo != CUSTO or f.tempo_obra != 0 or f.tamanho != Vector2i.ONE:
		p.append("compra: custo %s, obra %d s, tamanho %s" % [f.custo, f.tempo_obra, f.tamanho])
	if f.movivel or not f.removivel or not f.em_sequencia or not f.construivel:
		p.append("jeito: move %s, remove %s, sequencia %s, loja %s" % [f.movivel, f.removivel, f.em_sequencia, f.construivel])
	if f.barra_passo:
		p.append("passo: a tocha barra quem anda")
	if f.quadros != QUADROS or f.ms_quadro != MS_QUADRO or f.ponto_apoio != PE or f.texturas_estagio.size() != ESTAGIOS \
			or f.texturas_estagio.any(func(t): return t == null):
		p.append("arte: %d quadros de %d ms, pe %s, %d estagios" % [f.quadros, f.ms_quadro, f.ponto_apoio, f.texturas_estagio.size()])
	if not "tocha" in j.TIPOS_LOJA:
		p.append("loja: a tocha nao esta na loja")
	return p


func _ficha() -> void:
	var f: DadosConstrucao = load(FICHA)
	var p := _erros_ficha(f, jogo)
	r.checar("F3 a: tocha de 5 madeira, na hora, 1x1, em sequencia, removivel, sem mover e sem barrar; arte de 4 estagios (6 quadros de 110 ms, pe (32, 88)); na loja",
		p.is_empty(), str(p))
	var trocas := [["custo", {"madeira": 6}, "compra"], ["tempo_obra", 5, "compra"], ["movivel", true, "jeito"],
		["removivel", false, "jeito"], ["em_sequencia", false, "jeito"], ["barra_passo", true, "passo"],
		["quadros", 1, "arte"], ["ponto_apoio", Vector2(32, 96), "arte"]]
	for t in trocas:
		var g: DadosConstrucao = f.duplicate()
		g.set(t[0], t[1])
		r.checar("F3 copia quebrada (ficha com %s = %s): o teste REPROVA" % [t[0], t[1]],
			_erros_ficha(g, jogo).any(func(x): return x.begins_with(t[2])))
	var s := _copia(JOGO, ", \"muro\", \"tocha\"]", ", \"muro\"]")
	var quebrou := false
	if s != null:
		var j: Node = s.new()
		quebrou = _erros_ficha(f, j).any(func(x): return x.begins_with("loja"))
		j.free()
	r.checar("F3 copia quebrada (a tocha fora da loja): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- b) comprar e remover

func _erros_comprar(j: Node) -> Array:
	_vila_dados(j)
	var p := []
	var c: Dictionary = j.construir("tocha", CENTRO + Vector2i(4, 4))
	if c.is_empty() or not j.obra_pronta(c) or int(j.recursos.madeira) != int(RICO.madeira) - 5:
		p.append("comprar: entrou %s, pronta %s, madeira %d" % [not c.is_empty(), not c.is_empty() and j.obra_pronta(c), int(j.recursos.madeira)])
		return p
	var volta: Dictionary = j.remover_construcao(c)
	if volta != CUSTO or int(j.recursos.madeira) != int(RICO.madeira) or j.contar("tocha") != 0:
		p.append("devolve: voltou %s, madeira %d, %d tochas" % [volta, int(j.recursos.madeira), j.contar("tocha")])
	return p


func _comprar() -> void:
	_com_copias_jogo("F3 b: a tocha cobra 5 madeira e ja fica pronta; remover devolve os 5", _erros_comprar, [
		["\tfor tipo in devolvido:\n\t\tadicionar(tipo, devolvido[tipo])\n", "", "devolve", "remover sem devolver"],
	])


# ---------------------------------------------------------------- c) limite

## Poe tochas (pela compra de verdade) ate parar; devolve quantas entraram.
func _encher(j: Node, inicio: int) -> int:
	var n := 0
	for i in 12:
		if j.construir("tocha", CENTRO + Vector2i(-10 + inicio + i, 10)).is_empty():
			break
		n += 1
	return n


func _erros_limite(j: Node) -> Array:
	_vila_dados(j)
	var p := []
	var na_fogueira := _encher(j, 0)
	if na_fogueira != LIMITES[0] or j.motivo_nao_compra("tocha") != "Limite: %d" % LIMITES[0]:
		p.append("fogueira: entraram %d (eram %d), motivo \"%s\"" % [na_fogueira, LIMITES[0], j.motivo_nao_compra("tocha")])
	j.virar_castelo()
	var na_obra := _encher(j, 2)
	if na_obra != 0 or j.motivo_nao_compra("tocha") != "Limite: %d" % LIMITES[0]:
		p.append("obra: nos 30 s da obra entraram mais %d, motivo \"%s\"" % [na_obra, j.motivo_nao_compra("tocha")])
	j.relogio_teste = T0 + TEMPO_VIRAR
	var total := na_fogueira + na_obra
	for nivel in range(1, 5):
		j.castelo()["nivel"] = nivel
		j.castelo().fim_obra = T0
		total += _encher(j, total)
		if total != LIMITES[nivel]:
			p.append("castelo: no nivel %d ficaram %d tochas (eram %d)" % [nivel, total, LIMITES[nivel]])
	return p


func _limite() -> void:
	_com_copias_jogo("F3 c: tochas ate 2 na fogueira (tambem nos 30 s da obra) e 4/6/8/10 no castelo 1/2/3/4", _erros_limite, [
		["{0: 2, 1: 4, 2: 6, 3: 8, 4: 10}", "{0: 3, 1: 4, 2: 6, 3: 8, 4: 10}", "fogueira", "3 na fogueira"],
		["{0: 2, 1: 4, 2: 6, 3: 8, 4: 10}", "{0: 2, 1: 4, 2: 5, 3: 8, 4: 10}", "castelo", "5 no castelo 2"],
		["LIMITE_TOCHAS_POR_NIVEL.get(nivel_castelo(),", "LIMITE_TOCHAS_POR_NIVEL.get(int(castelo().get(\"nivel\", 0)),", "obra", "na obra ja vale o castelo 1"],
		["\tif tipo == TIPO_TOCHA and contar(tipo) >= limite_tochas():  # lote F3\n\t\treturn MOTIVO_LIMITE % limite_tochas()\n", "", "fogueira", "sem limite"],
	])


# ---------------------------------------------------------------- d) o desenho

func _erros_estagio(j: Node) -> Array:
	_vila_dados(j)
	var p := []
	if j.estagio_desenho({}, "tocha") != 1:
		p.append("fogueira: na fogueira a tocha usa o estagio %d" % j.estagio_desenho({}, "tocha"))
	j.virar_castelo()
	j.relogio_teste = T0 + TEMPO_VIRAR
	for nivel in range(1, 5):
		j.castelo()["nivel"] = nivel
		if j.estagio_desenho({}, "tocha") != nivel:
			p.append("castelo: no castelo %d a tocha usa o estagio %d" % [nivel, j.estagio_desenho({}, "tocha")])
	return p


func _estagio() -> void:
	_com_copias_jogo("F3 d: a tocha usa o estagio 1 na fogueira e o do nivel do castelo depois", _erros_estagio, [
		["return maxi(1, nivel_castelo())  # lote F2", "return nivel_castelo()  # lote F2", "fogueira", "estagio 0 na fogueira"],
	])


# ---------------------------------------------------------------- g) o desmaio (commit 3)

func _erros_acordar(j: Node) -> Array:
	_vila_dados(j)
	var p := []
	j.acordar_na_vila()
	var casa = j.posicao_heroi("mundo").get("casa", [])
	if casa != [FRENTE_DADOS.x, FRENTE_DADOS.y]:
		p.append("fogueira: com a fogueira acordou em %s (era %s)" % [casa, FRENTE_DADOS])
	j.virar_castelo()
	j.acordar_na_vila()
	casa = j.posicao_heroi("mundo").get("casa", [])
	if casa != [TORRE_DADOS.x, TORRE_DADOS.y]:
		p.append("castelo: com o castelo acordou em %s (era %s)" % [casa, TORRE_DADOS])
	return p


func _acordar() -> void:
	_com_copias_jogo("F3 g: com a fogueira o heroi acorda na frente dela; com o castelo, ao lado da torre", _erros_acordar, [
		["Mapa.CASA_FRENTE_FOGUEIRA if not fogueira().is_empty() else Mapa.CASA_INICIAL_HEROI", "Mapa.CASA_INICIAL_HEROI", "fogueira", "acorda na torre com a fogueira"],
		["Mapa.CASA_FRENTE_FOGUEIRA if not fogueira().is_empty() else Mapa.CASA_INICIAL_HEROI", "Mapa.CASA_FRENTE_FOGUEIRA", "castelo", "acorda na frente com o castelo"],
	])


# ---------------------------------------------------------------- e) no mapa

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


func _pisar(m: Node, casa: Vector2i) -> void:
	m.heroi.pos_mapa = Vector2(casa)
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	m.atualizar_pedacos(casa, -1)


## Casa da vila onde ela e as 4 vizinhas aceitam obra e que a busca alcanca. (-1, -1) se nao achar.
func _casa_para_cercar(m: Node) -> Vector2i:
	var antes: Dictionary = m.alcancaveis()
	var a: Vector2i = m.canto_area()
	var b: Vector2i = m.ultima_da_area()
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var h := Vector2i(x, y)
			if m.motivo_casa_nao_serve(h) != "" or not antes.has(h):
				continue
			if VIZINHOS.all(func(v): return m.motivo_casa_nao_serve(h + v) == ""):
				return h
	return Vector2i(-1, -1)


## Mundo do script "sm": funda com a fogueira, cerca o heroi com 3 muros e poe a tocha na ultima
## casa do caminho. Problemas com o prefixo da regra.
func _erros_mapa(sm: GDScript) -> Array:
	save.bloqueado = false
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.fundar_com_castelo = false
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	var m := _abrir(sm)
	_pisar(m, NASC)
	await r.process_frame
	if not m.fundar_aqui():
		_fechar(m)
		return ["mapa: nao fundou"]
	jogo.recursos = RICO.duplicate()
	var p := []
	if m.motivo_nao_cabe("tocha", CANTO_4X4) != MOTIVO_GUARDADO or m.motivo_nao_cabe("tocha", TORRE) != MOTIVO_GUARDADO:
		p.append("guardado: tocha no lugar do castelo \"%s\", da torre \"%s\"" % [m.motivo_nao_cabe("tocha", CANTO_4X4), m.motivo_nao_cabe("tocha", TORRE)])
	var h := _casa_para_cercar(m)
	if h.x < 0:
		_fechar(m)
		return p + ["mapa: sem casa para cercar o heroi"]
	_pisar(m, h)
	var vao: Vector2i = h + VIZINHOS[0]
	for u in VIZINHOS:  # o vao e a vizinha que continua ligada ao portao com as outras 3 fechadas
		var fechadas := {}
		for v in VIZINHOS:
			if v != u:
				fechadas[h + v] = true
		if m.alcancaveis(fechadas).has(h):
			vao = h + u
			break
	for v in VIZINHOS:
		if h + v != vao:
			m.colocar_construcao(jogo.adicionar_construcao("muro", h + v, true))
	if m.motivo_nao_cabe("torre_arqueiros", vao) != m.MOTIVO_FECHA_PASSAGEM:
		p.append("mapa: o cerco nao fecha nem a torre (\"%s\"), teste invalido" % m.motivo_nao_cabe("torre_arqueiros", vao))
	if m.motivo_nao_cabe("tocha", vao) != "" or not m.construir("tocha", vao):
		p.append("passagem: a tocha no ultimo caminho do heroi nao entrou (\"%s\")" % m.motivo_nao_cabe("tocha", vao))
		_fechar(m)
		return p
	var no: Node2D = m.ocupacao.get(vao)
	if not m.pode_andar(vao) or not m.cabe(Vector2(vao), m.heroi.RAIO_PE) or not m.alcancaveis().has(h):
		p.append("passo: anda na tocha %s, cabe %s, a busca chega no heroi %s" % [m.pode_andar(vao), m.cabe(Vector2(vao), m.heroi.RAIO_PE), m.alcancaveis().has(h)])
	if m.movedor.pode_mover(no):
		p.append("mover: a tocha pode ser movida")
	var madeira := int(jogo.recursos.madeira)
	if m.remover_construcao(no) != CUSTO.madeira or int(jogo.recursos.madeira) != madeira + CUSTO.madeira or m.ocupacao.has(vao):
		p.append("remover: madeira %d (era %d), a casa ainda ocupada %s" % [int(jogo.recursos.madeira), madeira + CUSTO.madeira, m.ocupacao.has(vao)])
	# g) o desmaio: o mapa e o Jogo na mesma casa; abrir de novo mostra "Construir" (so o de verdade)
	if m.casa_de_nascer_na_vila() != FRENTE:
		p.append("acordar: o mapa guarda %s para o heroi acordar (era %s, a do Jogo)" % [m.casa_de_nascer_na_vila(), FRENTE])
	if sm == null:
		jogo.acordar_na_vila()
		_fechar(m)
		m = _abrir(null)
		if m.heroi.casa_de(m.heroi.pos_mapa) != FRENTE or not m.hud.subir.visible or m.hud.subir.text != "Construir":
			p.append("acordar: acordou em %s, botao visivel %s, \"%s\"" % [m.heroi.casa_de(m.heroi.pos_mapa), m.hud.subir.visible, m.hud.subir.text])
	_fechar(m)
	return p


func _mapa() -> void:
	var p: Array = await _erros_mapa(null)
	r.checar("F3 e: no mapa a tocha entra no ultimo caminho do heroi, nao barra quem anda nem a busca; fora do lugar do castelo e da torre; nao se move; remover devolve os 5. F3 g: o desmaio acorda na frente da fogueira, a mesma casa no mapa, com Construir",
		p.is_empty(), str(p))
	var copias := [
		["\tif not Jogo.ficha(tipo).barra_passo:\n\t\treturn false  # lote F3: quem nao barra o passo (a tocha) nunca fecha a passagem\n", "", "passagem", "a tocha fecha a passagem"],
		["\tif \"ficha\" in dono and dono.ficha != null and not dono.ficha.barra_passo:\n\t\treturn false  # lote F3: a tocha nao barra quem anda\n", "", "passo", "a tocha barra quem anda"],
		["\tif fogueira != null and casas_reservadas().has(casa) and ocupacao.get(casa) != fogueira:\n\t\treturn MOTIVO_LUGAR_CASTELO\n", "", "guardado", "tocha no lugar do castelo"],
		["\treturn Jogo.casa_de_acordar_na_vila()", "\treturn MapaBase.no_centro_em(MapaBase.CASA_INICIAL_HEROI, Jogo.centro_vila)", "acordar", "o mapa guarda outra casa para acordar"],
	]
	for c in copias:
		var s := CopiaMapa.copia(MUNDO, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_mapa(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("F3 copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- f) a luz (commit 2)

func _param(e: CanvasLayer, nome: String):
	return (e.retangulo.material as ShaderMaterial).get_shader_parameter(nome)


## As luzes da vila no shader agora, de noite e com a conta feita agora: [[centro, raio], ...].
func _luzes(e: CanvasLayer) -> Array:
	jogo.hora_do_dia = HORA_NOITE
	e._luzes_postas = []
	e.definir_luzes([])
	e.atualizar()
	var l := []
	var cs: PackedVector2Array = _param(e, "luzes")
	var rs: PackedFloat32Array = _param(e, "raios")
	for i in int(_param(e, "qtd_luzes")):
		l.append([cs[i], rs[i]])
	return l


## [centro na tela, raio em px] do ponto "no_mapa" (px do mapa) com "raio" casas.
func _luz_em(m: Node, no_mapa: Vector2, raio: float) -> Array:
	var ct: Transform2D = m.get_viewport().get_canvas_transform()
	return [ct * m.to_global(no_mapa), raio * CASA_PX * ct.get_scale().x]


func _tem(lista: Array, luz: Array) -> bool:
	return lista.any(func(l): return l[0].distance_to(luz[0]) <= TOLERANCIA and absf(l[1] - luz[1]) <= TOLERANCIA)


## Mundo com a fogueira, uma tocha e a vila virando castelo, com as luzes do script "sl" (null = as
## de verdade). Problemas com o prefixo da regra.
func _erros_luz(sl: GDScript) -> Array:
	save.bloqueado = false
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.fundar_com_castelo = false
	jogo.relogio_do_dia_no_process = false
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	var m := _abrir(null)
	_pisar(m, NASC)
	await r.process_frame
	if not m.fundar_aqui():
		_fechar(m)
		return ["luz: nao fundou"]
	var e: CanvasLayer = m.camada_escuro
	if sl != null:
		var lv: Node = sl.new()
		lv.mapa = m
		e.add_child(lv)
		e.luzes_vila = lv
	jogo.recursos = RICO.duplicate()
	var casa_tocha := NASC + Vector2i(-4, 3)
	m.construir("tocha", casa_tocha)
	for i in QUADROS_ABRIR:
		await r.process_frame
	m.heroi.camera.reset_smoothing()
	await r.process_frame
	var p := []
	var l := _luzes(e)
	var fogo := _luz_em(m, m.pe_da_area(CANTO_FOGUEIRA_LUZ, Vector2i(2, 2)) + FOGO_FOGUEIRA - PE_FOGUEIRA, RAIO_FOGO)
	if not _tem(l, fogo):
		p.append("fogueira: sem a luz de 6 casas na base do fogo (%s)" % [l])
	var tocha := _luz_em(m, m.pe_da_area(casa_tocha, Vector2i.ONE) + FOGO_TOCHA_1 - PE_TOCHA, RAIO_TOCHA)
	if not _tem(l, tocha) or l.size() != 2:
		p.append("tocha: sem a luz de 4 casas na base do fogo, ou %d luzes (eram 2)" % l.size())
	if not m.virar_castelo():
		p.append("luz: nao virou castelo")
	for i in QUADROS_ABRIR:
		await r.process_frame
	m.heroi.camera.reset_smoothing()
	await r.process_frame
	l = _luzes(e)
	var castelo := _luz_em(m, m.centro_da_area(CANTO_4X4, Vector2i(4, 4)), RAIO_FOGO)
	if not _tem(l, castelo) or _tem(l, fogo):
		p.append("virar: na obra do castelo 1 a luz do castelo %s, a da fogueira ainda %s" % [_tem(l, castelo), _tem(l, fogo)])
	_fechar(m)
	return p


func _luz() -> void:
	var p: Array = await _erros_luz(null)
	r.checar("F3 f: a fogueira da luz de 6 casas na base do fogo, a tocha de 4 na dela; virar castelo nao apaga (o castelo 1 em obra ilumina no meio, com 6)",
		p.is_empty(), str(p))
	var copias := [
		["const TIPOS_COM_LUZ := [\"fogueira\", \"castelo\", \"tocha\"]", "const TIPOS_COM_LUZ := [\"castelo\", \"tocha\"]", "fogueira", "a fogueira nao da luz"],
		["const FOGO_FOGUEIRA := Vector2(80, 128)", "const FOGO_FOGUEIRA := Vector2(80, 152)", "fogueira", "a luz da fogueira no pe"],
		["\treturn c.get(\"tipo\", \"\") in TIPOS_COM_LUZ and not Jogo.esta_guardada(c)", "\treturn c.get(\"tipo\", \"\") in TIPOS_COM_LUZ and not Jogo.esta_guardada(c) and Jogo.obra_pronta(c)", "virar", "virar castelo apaga a vila"],
	]
	for c in copias:
		var s := _copia(LUZES, c[0], c[1])
		var quebrou := false
		if s != null:
			quebrou = (await _erros_luz(s)).any(func(x): return x.begins_with(c[2]))
		r.checar("F3 copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- h) um quadro so na loja e na previa

## Tamanho do desenho da tocha na previa do posicionador do script "sp" e no cartao da loja do
## script "sl" (null = os de verdade do mapa e do HUD), no mundo "m" ja fundado. Problemas.
func _erros_quadro(m: Node, sp: GDScript, sl: GDScript) -> Array:
	var pos: Node2D = m.posicionador
	if sp != null:
		pos = sp.new()
		m.add_child(pos)
		pos.configurar(m)
	pos.comecar("tocha")
	var na_previa: Vector2 = pos._previa.texture.get_size() if pos._previa.texture != null else Vector2.ZERO
	pos.cancelar()
	if sp != null:
		m.remove_child(pos)
		pos.free()
	var loja: Control = m.hud.loja
	if sl != null:
		loja = sl.new()
		m.hud.add_child(loja)
	loja.atualizar()
	var tex: Texture2D = loja._artes["tocha"].texture
	var no_cartao: Vector2 = tex.get_size() if tex != null else Vector2.ZERO
	if sl != null:
		m.hud.remove_child(loja)
		loja.free()
	var p := []
	if na_previa != QUADRO:
		p.append("previa: a tocha na previa mede %s (era %s)" % [na_previa, QUADRO])
	if no_cartao != QUADRO:
		p.append("loja: a tocha no cartao mede %s (era %s)" % [no_cartao, QUADRO])
	return p


func _quadro() -> void:
	save.bloqueado = false
	jogo.relogio_teste = T0
	jogo.mundo_grande = true
	jogo.fundar_com_castelo = false
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	var m := _abrir(null)
	_pisar(m, NASC)
	await r.process_frame
	if not m.fundar_aqui():
		_fechar(m)
		r.checar("F3 h: fundar para ver a previa e a loja", false, "nao fundou")
		return
	jogo.recursos = RICO.duplicate()
	var p := _erros_quadro(m, null, null)
	r.checar("F3 h: a previa e o cartao da loja mostram uma tocha so (o primeiro quadro, 64x96)", p.is_empty(), str(p))
	var sp := _copia(POSICIONADOR, "ficha.primeiro_quadro(_previa.texture)", "_previa.texture")
	r.checar("F3 copia quebrada (a previa com os 6 quadros): o teste REPROVA",
		sp != null and _erros_quadro(m, sp, null).any(func(x): return x.begins_with("previa")))
	var sl := _copia(LOJA, ".primeiro_quadro(_artes[tipo].texture)", ".textura")
	r.checar("F3 copia quebrada (o cartao com os 6 quadros): o teste REPROVA",
		sl != null and _erros_quadro(m, null, sl).any(func(x): return x.begins_with("loja")))
	_fechar(m)
