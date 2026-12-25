extends RefCounted
## Lote C3: ver o que fica atras das construcoes altas. A transparencia (mundo/mapa_iso.gd)
## vale tambem para as tropas do patio e, no modo torre, para a previa e a construcao
## levantada; so contam os pontos em pixel pintado; o toque continua como estava. Tambem: o
## painel do quartel guardado mostra o tempo parado. Cada teste tem a sua copia quebrada.

const CopiaMapa := preload("res://testes/copia_mapa.gd")  ## M5f2: copias da base pela cadeia (camada da vila)
const T0 := 1_950_000_000
const MapaIso := preload("res://mundo/mapa_iso.gd")
const Movedor := preload("res://construir/movedor.gd")
const Painel := preload("res://quartel/painel_quartel.gd")
const TETO_MEDIA_MS := 1.0  ## custo da transparencia por quadro, base lotada (teste no PC)

var r
var jogo: Node
var mapa: Node2D
var save: Node
var _guardado: Dictionary
var _originais: Array
var _relogio_antes := -1


func rodar(executor, j: Node, m: Node2D, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	_guardado = jogo.exportar_estado()
	_originais = jogo.construcoes
	_relogio_antes = jogo.relogio_teste
	var modo_antes: String = jogo.modo_camera
	await _tropa_atras_da_fazenda()
	await _previa_atras_da_torre()
	await _levantada_e_soltar()
	await _levantada_perto_da_tropa()
	_arvore_atras_do_castelo()
	await _custo_base_lotada()
	_painel_guardado()
	jogo.relogio_teste = _relogio_antes
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	save.salvar()
	jogo.mudar_modo_camera(modo_antes)
	mapa._aplicar_modo(jogo.modo_camera)
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _castelo(n: int) -> void:
	var c: Dictionary = jogo.castelo()
	c["nivel"] = n
	c.fim_obra = T0 - 1


## Jogo novo com o castelo no nivel dado, na base, no modo dado.
func _jogo(nivel: int, modo: String) -> void:
	jogo.relogio_teste = T0
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	_castelo(nivel)
	jogo.cena_atual = "base"
	jogo.modo_camera = modo


func _abrir_base(s: GDScript = null) -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	if s != null:
		b.set_script(s)
	r.root.add_child(b)
	await r.process_frame
	await r.process_frame
	return b


func _fechar_base(b: Node) -> void:
	r.root.remove_child(b)
	b.free()


func _no(b: Node, id: int) -> Node2D:
	for n in b.objetos.get_children():
		if n.has_meta("id_unico") and int(n.get_meta("id_unico")) == id:
			return n
	return null


func _copia(caminho: String, trocas: Array) -> GDScript:
	if caminho == CopiaMapa.BASE:
		return CopiaMapa.copia_trocas(caminho, trocas)  # parte das regras mora na camada da vila (M5f2)
	var fonte := FileAccess.get_file_as_string(caminho)
	for t in trocas:
		if fonte.count(t[0]) != 1:
			return null
		fonte = fonte.replace(t[0], t[1])
	var s := GDScript.new()
	s.source_code = fonte
	return s if s.reload() == OK else null


## Objetos com alfa diferente de 1 (fora a lista dada).
func _outros_transparentes(b: Node, menos: Array) -> Array:
	var l := []
	for o in b.objetos.get_children():
		if o is Sprite2D and o.has_meta("casa") and not o in menos and not is_equal_approx(o.modulate.a, 1.0):
			l.append(o)
	return l


# ---------------------------------------------------------------- tropas

## Quartel no canto de cima da area do nivel 3 com 9 soldados no patio e a fazenda logo na
## frente do patio. Devolve [id do quartel, id da fazenda].
func _cenario_tropas(modo: String) -> Array:
	_jogo(3, modo)
	var a: int = mapa.CENTRO_BASE - 12  # inicio da area do nivel 3
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(a, a), true)
	var f: Dictionary = jogo.adicionar_construcao("fazenda", Vector2i(a, a + 6), true)
	jogo.exercito = {"soldado": 9}
	return [int(q.id_unico), int(f.id_unico)]


func _tropa_atras_da_fazenda() -> void:
	var ids := _cenario_tropas("chao")
	var b := await _abrir_base()
	var faz := _no(b, ids[1])
	var tropas: Array = b.tropas_patio.tropas()
	var cobre := tropas.any(func(t): return faz in b.objetos_cobrindo([t]))
	r.checar("C3: 9 soldados no patio e a fazenda na frente cobrindo algum deles (teste valido)",
		tropas.size() == 9 and cobre and b.reorganizou == false, "%d tropas" % tropas.size())
	b.atualizar_na_frente()
	r.checar("C3: tropa atras da fazenda deixa a fazenda meio transparente (e so ela)",
		is_equal_approx(faz.modulate.a, b.ALFA_NA_FRENTE) and _outros_transparentes(b, [faz]).is_empty()
		and is_equal_approx(faz.self_modulate.a, 1.0), str(_outros_transparentes(b, [faz])))
	var antes := JSON.stringify(jogo.construcoes)
	var grav: int = save.gravacoes
	await r.process_frame
	r.checar("C3: a transparencia nao muda o Jogo nem grava", JSON.stringify(jogo.construcoes) == antes
		and save.gravacoes == grav)
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	r.checar("C3: no modo torre (tropas a mostra) a fazenda continua transparente",
		is_equal_approx(faz.modulate.a, b.ALFA_NA_FRENTE))
	jogo.mudar_modo_camera("chao")
	_fechar_base(b)
	# copia quebrada: transparencia so para o heroi
	_cenario_tropas("chao")
	var s := _copia("res://base/mapa_base.gd", [["			if t.is_visible_in_tree():\n				lista.append(t)",
		"			if false:\n				lista.append(t)"]])
	var alfa := 0.0
	if s != null:
		var bq := await _abrir_base(s)
		bq.atualizar_na_frente()
		alfa = _no(bq, ids[1]).modulate.a
		_fechar_base(bq)
	r.checar("C3: copia quebrada (transparencia so para o heroi): a fazenda ficaria normal, o teste REPROVA",
		s != null and is_equal_approx(alfa, 1.0), str(alfa))


# ---------------------------------------------------------------- previa

func _previa_atras_da_torre() -> void:
	_jogo(1, "torre")
	jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 0}
	var b := await _abrir_base()
	var torre: Sprite2D = b.get_node("Objetos/TorreComando")
	var pos: Node2D = b.posicionador
	pos.comecar("torre_arqueiros")
	pos.mover_para(b.CASA_TORRE_COMANDO + Vector2i.UP)  # logo atras da torre de comando
	b.atualizar_na_frente()
	r.checar("C3: previa logo atras da torre de comando deixa a torre meio transparente",
		is_equal_approx(torre.modulate.a, b.ALFA_NA_FRENTE), str(torre.modulate.a))
	pos.mover_para(b.CASA_TORRE_COMANDO + Vector2i(0, 2))  # na frente
	b.atualizar_na_frente()
	r.checar("C3: previa na frente da torre: a torre fica normal", is_equal_approx(torre.modulate.a, 1.0))
	pos.mover_para(b.CASA_TORRE_COMANDO + Vector2i.UP)
	b.atualizar_na_frente()
	pos.cancelar()
	r.checar("C3: cancelar a previa: a torre volta ao normal na hora (sem esperar um quadro)",
		is_equal_approx(torre.modulate.a, 1.0) and _outros_transparentes(b, []).is_empty())
	_fechar_base(b)
	var s := _copia("res://base/mapa_base.gd", [["			lista.append(posicionador._previa)", "			pass"]])
	var alfa := 0.0
	if s != null:
		_jogo(1, "torre")
		jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 0}
		var bq := await _abrir_base(s)
		bq.posicionador.comecar("torre_arqueiros")
		bq.posicionador.mover_para(bq.CASA_TORRE_COMANDO + Vector2i.UP)
		bq.atualizar_na_frente()
		alfa = bq.get_node("Objetos/TorreComando").modulate.a
		bq.posicionador.cancelar()
		_fechar_base(bq)
	r.checar("C3: copia quebrada (a previa nao conta): a torre ficaria normal, o teste REPROVA",
		s != null and is_equal_approx(alfa, 1.0))


# ---------------------------------------------------------------- levantada

## Serraria (25,25) atras da fazenda (25,28), no nivel 1, modo torre. Devolve [ids].
func _cenario_levantar() -> Array:
	_jogo(1, "torre")
	var se: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(25, 25), true)
	var fa: Dictionary = jogo.adicionar_construcao("fazenda", Vector2i(25, 28), true)
	return [int(se.id_unico), int(fa.id_unico)]


func _levantar(b: Node, mov: Node2D, n: Node2D) -> void:
	mov.alvo = n
	mov._dedo = 0
	mov._inicio_tela = Vector2(640, 360)
	mov._levantar()


func _levantada_e_soltar() -> void:
	var ids := _cenario_levantar()
	var b := await _abrir_base()
	var se := _no(b, ids[0])
	var fa := _no(b, ids[1])
	var mov: Node2D = b.movedor
	r.checar("C3: serraria atras da fazenda, as duas no lugar (teste valido)", not b.reorganizou
		and fa in b.objetos_cobrindo([se]))
	_levantar(b, mov, se)
	r.checar("C3: levantar a serraria: ela fica com o alfa de levantada e a fazenda na frente fica transparente",
		mov.movendo and is_equal_approx(se.modulate.a, mov.ALFA_LEVANTADA) and is_equal_approx(fa.modulate.a, b.ALFA_NA_FRENTE),
		"%s %s" % [se.modulate.a, fa.modulate.a])
	await r.process_frame
	r.checar("C3: no quadro seguinte continua igual (o mapa e quem mexe no alfa, e nao apaga o de levantada)",
		is_equal_approx(se.modulate.a, mov.ALFA_LEVANTADA) and is_equal_approx(fa.modulate.a, b.ALFA_NA_FRENTE))
	mov._soltar()
	r.checar("C3: soltar: tudo volta a 1,0 na hora", is_equal_approx(se.modulate.a, 1.0) and _outros_transparentes(b, []).is_empty())
	_levantar(b, mov, se)
	mov.cancelar()
	r.checar("C3: cancelar: tudo volta a 1,0 na hora", is_equal_approx(se.modulate.a, 1.0) and _outros_transparentes(b, []).is_empty())
	_levantar(b, mov, se)
	jogo.mudar_modo_camera("chao")
	r.checar("C3: descer da torre com ela levantada: tudo volta a 1,0 (o que cobre o heroi segue a regra dele)",
		not mov.movendo and is_equal_approx(se.modulate.a, 1.0) and is_equal_approx(fa.modulate.a, 1.0)
		and _outros_transparentes(b, []).all(func(o): return o in b.objetos_na_frente_do_heroi()))
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	# copia quebrada: o cancelar nao devolve o alfa
	var s := _copia("res://construir/movedor.gd", [["	mapa.atualizar_na_frente()  # o alfa de levantada (e a transparencia por ela) volta na hora\n", ""]])
	var alfa := 1.0
	if s != null:
		var m2: Node2D = s.new()
		b.add_child(m2)
		m2.configurar(b)
		b.movedor = m2
		_levantar(b, m2, se)
		m2.cancelar()
		alfa = se.modulate.a
		b.movedor = mov
		b.remove_child(m2)
		m2.free()
	r.checar("C3: copia quebrada (cancelar nao devolve o alfa): a serraria ficaria apagada, o teste REPROVA",
		s != null and not is_equal_approx(alfa, 1.0), str(alfa))
	_fechar_base(b)


## Correcao do piscar (qa): quem clareou por cobrir algo so volta ao normal quando o corpo
## sai do retangulo do desenho. A construcao levantada nao entra nessa memoria: levantada e
## solta perto de uma tropa, sem cobrir, ela volta a 1,0 na hora, mesmo depois de passar
## por cima da tropa (cobrindo) no arrasto.
func _levantada_perto_da_tropa() -> void:
	var quebrada := _copia("res://base/mapa_base.gd", [["## Meio da area do castelo: a camera da torre",
		"func atualizar_na_frente() -> void:\n\tsuper()\n\tfor n in _na_frente:\n\t\t_clareados[n] = true\n\n\n## Meio da area do castelo: a camera da torre"]])
	var sem_erase := _copia("res://base/mapa_base.gd", [["		_clareados.erase(movedor.alvo)  # levantada nao guarda memoria: solta, volta na hora\n", ""]])
	var alfas_soltar := []
	var alfas_arrasto := []
	for script in [null, quebrada]:
		var ids := _cenario_tropas("torre")
		var se_d: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(23, 25), true)
		var b := await _abrir_base(script)
		var se := _no(b, int(se_d.id_unico))
		var mov: Node2D = b.movedor
		var tropas: Array = b.tropas_patio.tropas()
		var perto := false
		for t in tropas:
			for p in b.pontos_do_desenho(t, {}):
				if se.get_rect().has_point(se.to_local(p)) and se.global_position.y > t.global_position.y:
					perto = true
		b._clareados.clear()
		var cobre: bool = tropas.any(func(t): return se in b.objetos_cobrindo([t]))
		if script == null:
			r.checar("C3 (piscar): serraria perto do patio, na frente de uma tropa dentro do retangulo dela, sem cobrir pixel (teste valido)",
				not b.reorganizou and _no(b, ids[0]) != null and perto and not cobre, "perto %s cobre %s" % [perto, cobre])
		_levantar(b, mov, se)
		var levantada_ok: bool = is_equal_approx(se.modulate.a, mov.ALFA_LEVANTADA) and not b._clareados.has(se)
		await r.process_frame
		mov._soltar()
		alfas_soltar.append(se.modulate.a)
		if script == null:
			r.checar("C3 (piscar): levantada, a serraria tem o alfa de levantada e nao entra na memoria de quem clareou",
				levantada_ok, "%s %s" % [se.modulate.a, b._clareados.keys()])
		_fechar_base(b)
		jogo.aplicar_estado(_guardado)
		jogo.construcoes = _originais
	r.checar("C3 (piscar): soltar perto da tropa, sem cobrir: a serraria volta a 1,0 na hora", is_equal_approx(alfas_soltar[0], 1.0), str(alfas_soltar[0]))
	r.checar("C3 (piscar): copia quebrada (a levantada entra na memoria): ficaria meio transparente depois de solta, o teste REPROVA",
		quebrada != null and alfas_soltar.size() == 2 and not is_equal_approx(alfas_soltar[1], 1.0), str(alfas_soltar))
	# arrastada por cima de uma tropa (cobrindo) e solta ao lado, no lugar dela (sem cobrir)
	for script in [null, sem_erase]:
		_cenario_tropas("torre")
		var se_d: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(23, 25), true)
		var b := await _abrir_base(script)
		var se := _no(b, int(se_d.id_unico))
		var mov: Node2D = b.movedor
		var t: Node2D = b.tropas_patio.tropas()[0]
		_levantar(b, mov, se)
		se.global_position = t.global_position + Vector2(0, 6)  # o arrasto passa por cima da tropa
		var cobriu: bool = se in b.objetos_cobrindo([t])
		b.atualizar_na_frente()
		await r.process_frame
		mov._soltar()  # volta para o lugar dela, ao lado da tropa
		alfas_arrasto.append([cobriu, se.modulate.a])
		_fechar_base(b)
		jogo.aplicar_estado(_guardado)
		jogo.construcoes = _originais
	r.checar("C3 (piscar): arrastada por cima da tropa (cobrindo) e solta ao lado: volta a 1,0 na hora",
		alfas_arrasto[0][0] and is_equal_approx(alfas_arrasto[0][1], 1.0), str(alfas_arrasto[0]))
	r.checar("C3 (piscar): copia quebrada (sem tirar a levantada da memoria): ficaria meio transparente com a tropa ali, o teste REPROVA",
		sem_erase != null and alfas_arrasto.size() == 2 and alfas_arrasto[1][0] and not is_equal_approx(alfas_arrasto[1][1], 1.0),
		str(alfas_arrasto))


# ---------------------------------------------------------------- toque

func _arvore_atras_do_castelo() -> void:
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	var cast: Sprite2D = mapa.castelo
	var canto: Vector2i = cast.dados_casa()
	var tex: Texture2D = null
	for n in mapa.objetos.get_children():
		if n is Sprite2D and n.get_meta("nome", "") == "Árvore":
			tex = n.texture
	# uma casa logo atras (acima) do castelo onde o desenho dele cobre o chao
	var casa := Vector2i(-1, -1)
	var ponto := Vector2.ZERO
	for dx in cast.ficha.tamanho.x:
		var k := canto + Vector2i(dx, -1)
		for oy in range(-15, 16, 3):
			for ox in range(-15, 16, 3):
				var p: Vector2 = mapa.centro_da_casa(k) + Vector2(ox, oy)
				var l := cast.to_local(p)
				if ponto == Vector2.ZERO and mapa.casa_da_posicao(p) == k and cast.get_rect().has_point(l) and cast.is_pixel_opaque(l):
					ponto = p
					casa = k
	var tirado = mapa.ocupacao.get(casa)
	mapa.ocupacao.erase(casa)
	var arv: Sprite2D = mapa._criar_objeto(tex, -mapa.PE_ARVORE, "Árvore", casa, "ArvoreTesteC3")
	r.checar("C3: arvore logo atras do castelo, com o desenho do castelo por cima do ponto tocado (teste valido)",
		ponto != Vector2.ZERO)
	r.checar("C3: o toque continua achando a dona da casa: a arvore escondida atras do castelo",
		mapa.casa_tocada(ponto) == casa and mapa.ocupacao.get(mapa.casa_tocada(ponto)) == arv)
	var s := _copia("res://mundo/mapa_iso.gd", [["	if dono != null:\n		return chao_casa\n	if desenhado == null:", "	if desenhado == null:"]])
	var q := Vector2i(-1, -1)
	if s != null:
		q = s.casa_do_toque(casa, arv, cast)
	r.checar("C3: copia quebrada (o desenho ganha da dona): tocaria no castelo, o teste REPROVA", s != null and q != casa, str(q))
	mapa.ocupacao.erase(casa)
	if tirado != null:
		mapa.ocupacao[casa] = tirado
	mapa.objetos.remove_child(arv)
	arv.free()


# ---------------------------------------------------------------- custo

## Base do nivel 3 com o quartel 3 e 60 construcoes empilhadas em cima do castelo (todas
## mudam de lugar), e o exercito cheio (16).
func _cenario_lotado() -> void:
	_jogo(3, "chao")
	var a: Vector2i = mapa.CANTO_CASTELO
	var q: Dictionary = jogo.adicionar_construcao("quartel", a, true)
	q["nivel"] = 3
	var tipos := ["serraria", "pedreira", "mina_de_ouro", "fazenda", "torre_arqueiros"]
	for i in 60:
		jogo.adicionar_construcao(tipos[i % tipos.size()], a, true)
	jogo.exercito = {"soldado": 8, "arqueiro": 4, "mago": 4}


func _custo_base_lotada() -> void:
	_cenario_lotado()
	var b := await _abrir_base()
	var n_tropas: int = b.tropas_patio.tropas().size()
	var sem_patio: Array = b.quarteis_sem_patio()
	var medias := []
	for modo in ["chao", "torre"]:
		jogo.mudar_modo_camera(modo)
		if modo == "torre":
			jogo.recursos = {"ouro": 99999, "madeira": 99999, "pedra": 99999, "comida": 0}
			b.posicionador.comecar("serraria")
			b.posicionador.mover_para(Vector2i(b.inicio_area() + 2, b.inicio_area() + 2))
		await r.process_frame
		var t := Time.get_ticks_usec()
		for i in 200:
			b.atualizar_na_frente()
		medias.append((Time.get_ticks_usec() - t) / 200000.0)
		b.posicionador.cancelar()
	jogo.mudar_modo_camera("chao")
	var objetos: int = b.objetos.get_child_count()
	_fechar_base(b)
	DirAccess.remove_absolute(save.caminho_antes_reorganizar())
	r.checar("C3: custo da transparencia com a base lotada (%d objetos, %d tropas): %.3f ms por quadro no chao e %.3f na torre com a previa (teto %.1f ms)" % [objetos, n_tropas, medias[0], medias[1], TETO_MEDIA_MS],
		n_tropas == 16 and medias.all(func(m): return m < TETO_MEDIA_MS))
	r.checar("C3: quartel que a reorganizacao muda de lugar nao vai para onde o patio tem arvore ou pedra (sem aviso, as 16 tropas a mostra)",
		sem_patio.is_empty() and n_tropas == 16, "%d sem patio" % sem_patio.size())


# ---------------------------------------------------------------- painel do quartel guardado

## Quartel guardado em T0 com 1 soldado faltando 30 s; 20 s depois o painel mostra o tempo.
func _texto_guardado(script: GDScript) -> String:
	_jogo(1, "chao")
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(25, 25), true)
	jogo.fila = [{"id": 1, "tipo": "soldado", "inicio": T0 - 5, "fim": T0 + 30}]
	jogo.guardar_construcao(q)
	jogo.relogio_teste = T0 + 20
	var p: Node = script.new()
	var l := Label.new()
	p._tempos = [l]
	p._atualizar_tempos()
	var texto := l.text
	l.free()
	p.free()
	return texto


func _painel_guardado() -> void:
	var certo := _texto_guardado(Painel)
	r.checar("C3: painel do quartel guardado: o tempo fica parado (30 s), nao conta para 0", certo == "30 s", certo)
	var s := _copia("res://quartel/painel_quartel.gd", [["	var a := Jogo.hora_da_fila()", "	var a := Jogo.agora()"]])
	var errado := _texto_guardado(s) if s != null else "30 s"
	r.checar("C3: copia quebrada (painel com a hora de agora): contaria para 10 s, o teste REPROVA",
		s != null and errado != "30 s", errado)
	jogo.relogio_teste = T0
