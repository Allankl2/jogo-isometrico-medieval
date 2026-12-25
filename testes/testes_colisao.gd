extends RefCounted
## Colisao do castelo (pedido do Allan, 24/12/2026): a area de construir continua 4x4, mas
## para andar o castelo barra so as 2 fileiras da frente (fileiras_bloqueiam_passo na ficha);
## as 2 de tras sao telhado e o heroi passa por tras do desenho (meio transparente, regra do C3).

const CopiaMapa := preload("res://testes/copia_mapa.gd")  ## M5f2: copias da base pela cadeia (camada da vila)
const T0 := 1_950_000_000
const FUNDO := 2  ## fileiras do castelo que barram o passo (ficha)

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
	jogo.relogio_teste = T0
	r.checar("colisao: a ficha do castelo barra o passo so nas %d fileiras da frente; as outras construcoes na area inteira" % FUNDO,
		jogo.ficha("castelo").fileiras_bloqueiam_passo == FUNDO
		and ["serraria", "fazenda", "quartel", "pedreira", "mina_de_ouro", "torre_arqueiros", "torre_comando"].all(
			func(t): return jogo.ficha(t).fileiras_bloqueiam_passo == 0))
	for nivel in [1, 2, 3, 4]:
		await _regras_por_nivel(nivel)
	await _copias_quebradas()
	await _heroi_anda_por_tras()
	await _sem_ficar_preso()
	jogo.relogio_teste = _relogio_antes
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
	jogo.mudar_modo_camera(modo_antes)
	mapa._aplicar_modo(jogo.modo_camera)
	await r.process_frame


# ---------------------------------------------------------------- ajudantes

func _jogo(nivel: int, extras: Array = []) -> void:
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	var c: Dictionary = jogo.castelo()
	c["nivel"] = nivel
	c.fim_obra = T0 - 1
	for e in extras:
		jogo.construcoes.append(e)
	jogo.cena_atual = "base"
	jogo.modo_camera = "chao"


func _c(id: int, tipo: String, casa: Vector2i) -> Dictionary:
	return {"id_unico": id, "tipo": tipo, "casa": [casa.x, casa.y], "fim_obra": T0 - 10, "ultima_coleta": T0 - 10}


func _abrir(s: GDScript = null) -> Node:
	var b: Node = load("res://base/base.tscn").instantiate()
	if s != null:
		b.set_script(s)
	r.root.add_child(b)
	await r.process_frame
	return b


func _fechar(b: Node) -> void:
	r.root.remove_child(b)
	b.free()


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


## [fileiras de tras, fileiras da frente] do castelo da base b.
func _partes(b: Node) -> Array:
	var canto: Vector2i = b.CANTO_CASTELO
	var tras := []
	var frente := []
	for k in b.casas_da_area(canto, Vector2i(4, 4)):
		if k.y >= canto.y + 4 - FUNDO:
			frente.append(k)
		else:
			tras.append(k)
	return [tras, frente]


# ---------------------------------------------------------------- regras em cada nivel

func _regras_por_nivel(nivel: int) -> void:
	var serraria := Vector2i(25, 25)
	_jogo(nivel, [_c(50, "serraria", serraria)])
	var b := await _abrir()
	var p := _partes(b)
	var tras: Array = p[0]
	var frente: Array = p[1]
	r.checar("colisao, castelo %d: as 8 casas de tras (telhado) deixam andar e as 8 da frente barram" % nivel,
		tras.all(func(k): return b.pode_andar(k)) and frente.all(func(k): return not b.pode_andar(k)))
	var ocupadas := true
	for k in tras + frente:
		ocupadas = ocupadas and not b.esta_livre(k) and b.motivo_casa_nao_serve(k) == b.MOTIVO_OCUPADA and b.motivo_casa_patio(k) != ""
	r.checar("colisao, castelo %d: ninguem constroi nas 16 casas (nem nas de tras) e o patio nao pega nenhuma" % nivel, ocupadas)
	var castelo: Node = b.ocupacao.get(b.CANTO_CASTELO)
	r.checar("colisao, castelo %d: tocar nas casas de tras acha o castelo" % nivel,
		tras.all(func(k): return b.ocupacao.get(b.casa_tocada(b.centro_da_casa(k))) == castelo))
	var area_serraria: Array = b.casas_da_area(serraria, jogo.ficha("serraria").tamanho)
	r.checar("colisao, castelo %d: a serraria continua barrando o passo na area inteira (3x3)" % nivel,
		area_serraria.all(func(k): return not b.pode_andar(k)))
	var nasce: Vector2i = b.casa_inicial_heroi()
	r.checar("colisao, castelo %d: a casa de nascer do heroi e as de tras do castelo tem caminho ate a torre" % nivel,
		b.pode_andar(nasce) and b.casa_com_caminho_ate_torre(nasce) == nasce
		and tras.all(func(k): return b.casa_com_caminho_ate_torre(k) == k))
	_fechar(b)


func _copias_quebradas() -> void:
	_jogo(1)
	var s := _copia("res://base/mapa_base.gd", [["\tif not (\"ficha\" in dono) or dono.ficha == null or dono.ficha.fileiras_bloqueiam_passo <= 0:\n\t\treturn true",
		"\tif true:\n\t\treturn true"]])
	var tras_livre := true
	if s != null:
		var b := await _abrir(s)
		tras_livre = _partes(b)[0].all(func(k): return b.pode_andar(k))
		_fechar(b)
	r.checar("colisao: copia quebrada (o castelo barra a area inteira, como antes): o teste REPROVA", s != null and not tras_livre)
	var s2 := _copia("res://base/mapa_base.gd", [["## Construcao com fileiras_bloqueiam_passo na ficha (o castelo)",
		"func esta_livre(casa: Vector2i) -> bool:\n\treturn dentro_do_mapa(casa) and (not ocupacao.has(casa) or not bloqueia_passo(ocupacao[casa], casa))\n\n\n## Construcao com fileiras_bloqueiam_passo na ficha (o castelo)"]])
	var constroi := false
	if s2 != null:
		var b2 := await _abrir(s2)
		constroi = _partes(b2)[0].any(func(k): return b2.motivo_casa_nao_serve(k) == "")
		_fechar(b2)
	r.checar("colisao: copia quebrada (o que deixa andar tambem deixa construir): daria para construir no telhado, o teste REPROVA",
		s2 != null and constroi)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


# ---------------------------------------------------------------- o heroi

## Anda o heroi pela direcao do mapa m (casas) por t segundos, em passos de 1/30 s.
func _andar(b: Node, m: Vector2, t: float) -> void:
	var tela: Vector2 = b.heroi._eixos.basis_xform(m).normalized()
	for i in int(t * 30.0):
		b.heroi.passo(tela, 1.0 / 30.0)


func _por(b: Node, p: Vector2) -> void:
	b.heroi.pos_mapa = p
	b.heroi.position = b.heroi.mundo_de(p)


func _heroi_anda_por_tras() -> void:
	_jogo(1)
	var b := await _abrir()
	var canto: Vector2i = b.CANTO_CASTELO
	# de cima, descendo pelo meio do castelo: entra no telhado e para na frente
	_por(b, Vector2(canto.x + 1, canto.y - 2))
	_andar(b, Vector2(0, 1), 2.0)
	var y: float = b.heroi.pos_mapa.y
	r.checar("colisao: o heroi desce por tras do castelo, passa pelo telhado e para antes das fileiras da frente (y %.2f)" % y,
		y > canto.y + 0.9 and y < canto.y + 4 - FUNDO - 0.2)
	b.atualizar_na_frente()
	var castelo: Node2D = b.ocupacao.get(canto)
	r.checar("colisao: com o heroi atras, o castelo fica meio transparente (regra do C3)",
		is_equal_approx(castelo.modulate.a, b.ALFA_NA_FRENTE), str(castelo.modulate.a))
	# dos lados, na frente: nao entra
	_por(b, Vector2(canto.x - 2, canto.y + 3))
	_andar(b, Vector2(1, 0), 2.0)
	var x_esq: float = b.heroi.pos_mapa.x
	_por(b, Vector2(canto.x + 5, canto.y + 3))
	_andar(b, Vector2(-1, 0), 2.0)
	var x_dir: float = b.heroi.pos_mapa.x
	r.checar("colisao: pelos lados, na frente, o heroi para encostado (x %.2f e %.2f)" % [x_esq, x_dir],
		x_esq < canto.x - 0.2 and x_esq > canto.x - 1.0 and x_dir > canto.x + 3.2 and x_dir < canto.x + 4.0)
	# pelos lados, atras: entra no telhado
	_por(b, Vector2(canto.x - 2, canto.y))
	_andar(b, Vector2(1, 0), 3.0)
	r.checar("colisao: pelo lado, na altura do telhado, o heroi entra por tras (x %.2f)" % b.heroi.pos_mapa.x,
		b.heroi.pos_mapa.x > canto.x + 0.5)
	b.atualizar_na_frente()
	_fechar(b)
	# castelo em obra (melhorando): igual
	_jogo(1)
	var c: Dictionary = jogo.castelo()
	c["nivel"] = 2
	c.fim_obra = T0 + 100
	b = await _abrir()
	var p := _partes(b)
	r.checar("colisao: castelo melhorando (em obra): as de tras deixam andar e as da frente barram",
		p[0].all(func(k): return b.pode_andar(k)) and p[1].all(func(k): return not b.pode_andar(k)))
	_fechar(b)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais


func _sem_ficar_preso() -> void:
	# save com o heroi no telhado: abre la mesmo (tem caminho)
	_jogo(1)
	var canto: Vector2i = mapa.CANTO_CASTELO
	var tras := canto + Vector2i(1, 0)
	jogo.heroi.posicoes["base"] = {"casa": [tras.x, tras.y], "direcao": "baixo"}
	var b := await _abrir()
	r.checar("colisao: save com o heroi atras do castelo: abre com ele la, com caminho ate a torre",
		b.heroi.casa_de(b.heroi.pos_mapa) == tras)
	# construiu em volta dele na torre (o telhado vira um bolso): ao descer ele sai
	var em_volta := []
	for x in range(canto.x - 1, canto.x + 5):
		em_volta.append(Vector2i(x, canto.y - 1))
	for y in range(canto.y, canto.y + 4 - FUNDO):
		em_volta.append(Vector2i(canto.x - 1, y))
		em_volta.append(Vector2i(canto.x + 4, y))
	var blocos := []
	for k in em_volta:
		if not b.ocupacao.has(k):
			var bl := Sprite2D.new()
			bl.set_meta("nome", "Bloco")
			b.objetos.add_child(bl)
			b.ocupacao[k] = bl
			blocos.append(k)
	r.checar("colisao: com tudo em volta ocupado, o telhado vira um bolso sem caminho (teste valido)",
		b.casa_com_caminho_ate_torre(tras) != tras)
	jogo.mudar_modo_camera("torre")
	await r.process_frame
	jogo.mudar_modo_camera("chao")
	await r.process_frame
	var casa: Vector2i = b.heroi.casa_de(b.heroi.pos_mapa)
	r.checar("colisao: ao descer da torre o heroi sai do bolso para uma casa com caminho ate a torre",
		casa != tras and b.casa_com_caminho_ate_torre(casa) == casa, str(casa))
	for k in blocos:
		b.ocupacao.erase(k)
	_fechar(b)
	# copia quebrada: descer sem tirar do bolso
	jogo.heroi.posicoes["base"] = {"casa": [tras.x, tras.y], "direcao": "baixo"}
	jogo.modo_camera = "chao"
	var s := _copia("res://base/mapa_base.gd", [["\tif no_chao:\n\t\t_heroi_com_caminho()  # construiu em volta dele na torre: nao fica preso\n", ""]])
	var preso := false
	if s != null:
		var b2 := await _abrir(s)
		for k in em_volta:
			if not b2.ocupacao.has(k):
				var bl := Sprite2D.new()
				b2.objetos.add_child(bl)
				b2.ocupacao[k] = bl
		jogo.mudar_modo_camera("torre")
		await r.process_frame
		jogo.mudar_modo_camera("chao")
		await r.process_frame
		preso = b2.heroi.casa_de(b2.heroi.pos_mapa) == tras
		for k in em_volta:
			b2.ocupacao.erase(k)
		_fechar(b2)
	r.checar("colisao: copia quebrada (descer sem tirar do bolso): o heroi ficaria preso, o teste REPROVA", s != null and preso)
	jogo.aplicar_estado(_guardado)
	jogo.construcoes = _originais
