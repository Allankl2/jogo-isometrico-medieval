extends RefCounted
## Testes do lote 3 da etapa 2: base e rua em casas quadradas de 32x32, chao nas folhas de
## cima, toque pela dona da casa, direcao reta (heroi, goblin e tropas) e camera.
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save) com a base aberta e rua(r, rua)
## com a rua aberta.

const Golpes := preload("res://combate/golpes.gd")
const Direcoes := preload("res://heroi/direcoes.gd")
const MapaIso := preload("res://mundo/mapa_iso.gd")
const CASA_PX := 32
const TOQUE_PX := 15.0  ## o toque ate 15 px do centro cai na mesma casa
const ALTURA_TELA := 720.0
const PASTA := "res://assets/tiles/topdown/"
## Fonte do TileSet -> arquivos de cada variacao (o mesmo de tools/folha_chao_cima.py).
const FONTES_BASE := [
	["grama/grama_1", "grama/grama_2", "grama/grama_3", "grama/grama_4"],
	["terra/terra_1", "terra/terra_2", "terra/terra_3", "terra/terra_4", "terra/terra_5"],
	["agua/agua_1", "agua/agua_2", "agua/agua_3"],
	["rocha/rocha_1", "rocha/rocha_2", "rocha/rocha_3"],
	["piso_pedra/lajes_1", "piso_pedra/lajes_2_musgo"],
]
const FONTES_RUA := [
	["terra/terra_1", "terra/terra_2", "terra/terra_3", "terra/terra_4", "terra/terra_5"],
	["rua/terra_roxa_1", "rua/terra_roxa_2", "rua/terra_roxa_3", "rua/terra_roxa_4"],
	["rua/grama_roxa_1", "rua/grama_roxa_2", "rua/grama_roxa_3"],
	["rua/estrada_1", "rua/estrada_2", "rua/estrada_3"],
	["rua/estrada_1", "rua/estrada_2", "rua/estrada_3"],  # anel do meio: a estrada normal (Allan)
	["rua/estrada_roxa_1", "rua/estrada_roxa_2", "rua/estrada_roxa_3"],
	["agua/agua_1", "agua/agua_2", "agua/agua_3"],
	["rua/agua_escura_1", "rua/agua_escura_2", "rua/agua_escura_3"],
	["rua/agua_roxa_1", "rua/agua_roxa_2", "rua/agua_roxa_3"],
]
const RETAS := {"direita": Vector2.RIGHT, "baixo": Vector2.DOWN, "cima": Vector2.UP, "esquerda": Vector2.LEFT}

var r
var jogo: Node
var mapa: Node
var save: Node


func rodar(executor, j: Node, m: Node, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	_casas(mapa, "base")
	_folhas(mapa.chao.tile_set, "folha_base.png", FONTES_BASE, "base")
	_base_cabe()
	await _toque_base_cheia()
	_direcao_reta_e_golpe()
	_agua_4_direcoes()
	_tropas_sem_trocar_de_lado()
	_tropa_perto_de_45()


## Parte da rua (chamada com a rua aberta).
func rua(executor, m: Node) -> void:
	r = executor
	_casas(m, "rua")
	_folhas(m.chao.tile_set, "folha_rua.png", FONTES_RUA, "rua")


# ---------------------------------------------------------------- casas e toque

## Casa -> centro -> casa volta na mesma, a casa mede 32x32 e o toque ate 15 px do centro
## (sem nada desenhado) cai nela, em todas as casas pintadas do mapa m.
func _casas(m: Node, nome: String) -> void:
	var erros := []
	var ts: TileSet = m.chao.tile_set
	if ts.tile_shape != TileSet.TILE_SHAPE_SQUARE or ts.tile_size != Vector2i(CASA_PX, CASA_PX):
		erros.append("TileSet %s %s" % [ts.tile_shape, ts.tile_size])
	var lado: Vector2 = m.centro_da_casa(Vector2i(1, 0)) - m.centro_da_casa(Vector2i.ZERO)
	var baixo: Vector2 = m.centro_da_casa(Vector2i(0, 1)) - m.centro_da_casa(Vector2i.ZERO)
	if lado != Vector2(CASA_PX, 0) or baixo != Vector2(0, CASA_PX):
		erros.append("eixos %s %s" % [lado, baixo])
	var casas: Array = m.chao.get_used_cells()
	for c: Vector2i in casas:
		var centro: Vector2 = m.centro_da_casa(c)
		if m.casa_da_posicao(centro) != c:
			erros.append("centro de %s" % c)
		for d in [Vector2(-TOQUE_PX, -TOQUE_PX), Vector2(TOQUE_PX, -TOQUE_PX), Vector2(-TOQUE_PX, TOQUE_PX),
				Vector2(TOQUE_PX, TOQUE_PX)]:
			if m.casa_da_posicao(centro + d) != c:
				erros.append("toque %s em %s" % [d, c])
		if erros.size() > 10:
			break
	r.checar("%s em casas quadradas de 32x32 (%d casas): casa -> centro -> casa volta igual; toque ate 15 px do centro cai na casa" % [nome, casas.size()],
		erros.is_empty() and casas.size() > 100, str(erros))


## Folha do chao: cada fonte do TileSet mostra, tile a tile, os pixels do PNG recebido,
## numa textura so, com a folga da Godot (use_texture_padding).
func _folhas(ts: TileSet, folha: String, fontes: Array, nome: String) -> void:
	var img: Image = load(PASTA + folha).get_image()
	r.checar("%s: chao das folhas de cima, cada tile igual ao PNG recebido (uma textura, com folga)" % nome,
		_problemas_folha(ts, img, folha, fontes).is_empty(), str(_problemas_folha(ts, img, folha, fontes)))
	var trocada := img.duplicate() as Image
	var p := trocada.get_pixel(40, 70)
	trocada.set_pixel(40, 70, Color(1.0 - p.r, p.g, p.b, p.a))
	r.checar("copia quebrada (%s com 1 pixel trocado na folha): o teste da folha REPROVA" % nome,
		not _problemas_folha(ts, trocada, folha, fontes).is_empty())


func _problemas_folha(ts: TileSet, img: Image, folha: String, fontes: Array) -> Array:
	var problemas := []
	if ts.get_source_count() != fontes.size():
		return ["%d fontes" % ts.get_source_count()]
	for i in fontes.size():
		var src := ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
		if src == null or not src.texture.resource_path.ends_with(folha) or not src.use_texture_padding:
			problemas.append("fonte %d" % i)
			continue
		if src.get_tiles_count() != fontes[i].size():
			problemas.append("fonte %d com %d tiles" % [i, src.get_tiles_count()])
			continue
		for t in fontes[i].size():
			var regiao := src.get_tile_texture_region(Vector2i(t, 0))
			var png: Image = load(PASTA + fontes[i][t] + ".png").get_image()
			png.convert(Image.FORMAT_RGBA8)
			var pedaco := img.get_region(regiao)
			pedaco.convert(Image.FORMAT_RGBA8)
			if pedaco.get_data() != png.get_data():
				problemas.append("%d:%d %s" % [i, t, fontes[i][t]])
	return problemas


## Com casas de 32 px, a area de cada nivel do castelo cabe na tela de 720 de altura no
## zoom 1 (niveis 1 e 2) ou e alcancada arrastando (3 e 4): a camera chega na area toda.
func _base_cabe() -> void:
	var cam: Camera2D = mapa.camera
	var limites := Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left,
		cam.limit_bottom - cam.limit_top)
	var erros := []
	for nivel in mapa.LADO_AREA_POR_NIVEL:
		var lado: int = mapa.LADO_AREA_POR_NIVEL[nivel]
		var a: int = mapa.CENTRO_BASE - lado / 2
		var area := Rect2(mapa.centro_da_casa(Vector2i(a, a)) - Vector2(16, 16), Vector2(lado, lado) * CASA_PX)
		var cabe := area.size.y <= ALTURA_TELA
		if cabe != (nivel <= 2):
			erros.append("nivel %d: %d px de altura" % [nivel, area.size.y])
		if not limites.encloses(area):
			erros.append("nivel %d: camera nao chega na area %s (limites %s)" % [nivel, area, limites])
	r.checar("a area de cada nivel do castelo: 14 e 18 casas cabem na tela (zoom 1), 24 arrastando; a camera chega em todas",
		erros.is_empty() and is_equal_approx(cam.ZOOM_MIN, 1.0) and is_equal_approx(cam.ZOOM_MAX, 2.0), str(erros))


## Base de nivel 1 cheia de construcoes (torres altas na frente de outras): tocar no centro
## de cada casa ocupada (e ate 15 px dele) escolhe a dona dela, nao quem cobre por cima.
func _toque_base_cheia() -> void:
	var guardado: Dictionary = jogo.exportar_estado()
	var nos_antes: Array = mapa.objetos.get_children()
	var nivel: int = jogo.nivel_castelo()
	var a: int = mapa.inicio_area()
	var b: int = mapa.fim_area()
	var tipos := ["torre_arqueiros", "serraria", "torre_arqueiros", "fazenda"]
	var k := 0
	for y in range(a, b + 1):
		for x in range(a, b + 1):
			var tipo: String = tipos[k % tipos.size()]
			var f: DadosConstrucao = jogo.ficha(tipo)
			var casas: Array = mapa.casas_da_area(Vector2i(x, y), f.tamanho)
			if mapa.motivo_nao_cabe(tipo, Vector2i(x, y)) != "" or casas.any(func(c): return mapa.ocupacao.has(c)):
				continue
			mapa.colocar_construcao(jogo.adicionar_construcao(tipo, Vector2i(x, y), true))
			k += 1
	var cobertas := 0
	var erros := []
	var erros_copia := []
	var copia := GDScript.new()
	copia.source_code = FileAccess.get_file_as_string("res://mundo/mapa_iso.gd").replace(
		"	if dono != null:\n		return chao_casa\n", "")
	var copia_ok := copia.source_code != FileAccess.get_file_as_string("res://mundo/mapa_iso.gd") \
		and copia.reload() == OK
	for c: Vector2i in mapa.ocupacao:
		var dono: Node = mapa.ocupacao[c]
		if not dono.has_meta("id_unico") or not mapa.dentro_da_area(c):
			continue
		for d in [Vector2.ZERO, Vector2(-TOQUE_PX, -TOQUE_PX), Vector2(TOQUE_PX, TOQUE_PX)]:
			var p: Vector2 = mapa.centro_da_casa(c) + d
			var desenhado: Node = mapa.objeto_na_posicao(p)
			if desenhado != null and desenhado != dono:
				cobertas += 1
			if mapa.ocupacao.get(mapa.casa_tocada(p)) != dono:
				erros.append("%s%s" % [c, d])
			if copia_ok and mapa.ocupacao.get(copia.casa_do_toque(mapa.casa_da_posicao(p), dono, desenhado)) != dono:
				erros_copia.append(c)
	r.checar("base de nivel %d cheia (%d construcoes novas, %d toques com outro desenho por cima): o toque escolhe a dona da casa" % [nivel, k, cobertas],
		erros.is_empty() and k >= 10 and cobertas > 0, str(erros.slice(0, 10)))
	r.checar("copia quebrada (o desenho de cima ganha da dona da casa): o teste do toque REPROVA",
		copia_ok and not erros_copia.is_empty())
	# desfaz: tira as construcoes novas e volta o Jogo
	for n in mapa.objetos.get_children():
		if not n in nos_antes:
			for c in mapa.ocupacao.keys():
				if mapa.ocupacao[c] == n:
					mapa.ocupacao.erase(c)
			mapa.objetos.remove_child(n)
			n.queue_free()
	jogo.aplicar_estado(guardado)
	await r.process_frame


# ---------------------------------------------------------------- direcao reta

## O heroi de verdade andando reto em cada direcao da tela olha para ela, e o golpe sai
## para a frente: o alvo 1 casa na frente esta na area e o de tras nao.
func _direcao_reta_e_golpe() -> void:
	var h: Node2D = mapa.heroi
	h.ativo = false
	var livre := _casa_livre_com_volta(3)
	var erros := []
	for d: String in RETAS:
		h.pos_mapa = Vector2(livre)
		h.position = h.mundo_de(h.pos_mapa)
		h.passo(RETAS[d], 0.05)
		h.passo(Vector2.ZERO, 0.05)
		if h.direcao != d:
			erros.append("andou para %s e olha para %s" % [d, h.direcao])
		var frente: Vector2 = Golpes.FRENTE[h.direcao]
		if not Golpes.na_area(Golpes.ESTOCADA, h.pos_mapa, frente, h.pos_mapa + RETAS[d]) \
				or Golpes.na_area(Golpes.ESTOCADA, h.pos_mapa, frente, h.pos_mapa - RETAS[d]):
			erros.append("golpe para %s nao acerta a frente" % d)
	h.pos_mapa = Vector2(livre)
	h.position = h.mundo_de(h.pos_mapa)
	r.checar("heroi andando reto nas 4 direcoes da tela olha para elas e o golpe acerta a frente, nao as costas",
		erros.is_empty(), str(erros))
	# a escolha de antes (quadrante da diagonal): para baixo virava "direita"
	var fonte := FileAccess.get_file_as_string("res://heroi/direcoes.gd")
	var velha := GDScript.new()
	velha.source_code = fonte.replace("	if v == Vector2.ZERO:\n		return de_nome(atual)\n",
		"	if v != Vector2.ZERO:\n		return DE_ISO[(\"sudeste\" if v.x >= 0.0 else \"sudoeste\") if v.y >= 0.0 else (\"nordeste\" if v.x >= 0.0 else \"noroeste\")]\n")
	var quebrou := false
	if velha.source_code != fonte and velha.reload() == OK:
		for d: String in RETAS:
			var nome: String = velha.reta_de(RETAS[d], "direita")
			if not Golpes.na_area(Golpes.ESTOCADA, Vector2.ZERO, Golpes.FRENTE[nome], RETAS[d]):
				quebrou = true
	r.checar("copia quebrada (direcao pelo quadrante da diagonal: para baixo vira direita): o teste do golpe REPROVA", quebrou)


## Empurrando reto contra o fosso nas 4 direcoes (da divisa), o heroi de verdade nao entra
## na agua, nao sai do lugar depois de encostar e fica parado (sem piscar para andando).
func _agua_4_direcoes() -> void:
	var h: Node2D = mapa.heroi
	var c: int = mapa.CENTRO_BASE
	var div_ini: int = mapa.INICIO_BASE - 1
	var div_fim: int = mapa.INICIO_BASE + mapa.TAMANHO_BASE
	var casos := {"cima": Vector2i(c + 4, div_ini), "baixo": Vector2i(c + 4, div_fim),
		"esquerda": Vector2i(div_ini, c + 5), "direita": Vector2i(div_fim, c + 5)}
	var erros := []
	for d: String in casos:
		var casa: Vector2i = casos[d]
		if not mapa.pode_andar(casa) or mapa.pode_andar(casa + Vector2i(RETAS[d])):
			erros.append("%s: casa %s nao e a divisa na beira do fosso" % [d, casa])
			continue
		h.pos_mapa = Vector2(casa)
		h.position = h.mundo_de(h.pos_mapa)
		for i in 20:
			h.passo(RETAS[d], 0.05)
		var parado: Vector2 = h.pos_mapa
		for i in 30:
			h.passo(RETAS[d], 0.05)
			if h.pos_mapa != parado or h.andando or not String(h.sprite.animation).begins_with("parado_"):
				erros.append("%s: passo %d em %s, %s" % [d, i, h.pos_mapa, h.sprite.animation])
				break
		if h.casa_de(h.pos_mapa) != casa or h.direcao != d:
			erros.append("%s: foi para %s olhando %s" % [d, h.casa_de(h.pos_mapa), h.direcao])
	h.passo(Vector2.ZERO, 0.05)
	h.pos_mapa = Vector2(mapa.casa_inicial_heroi())
	h.position = h.mundo_de(h.pos_mapa)
	r.checar("empurrando contra o fosso nas 4 direcoes: o heroi nao entra na agua, nao sai do lugar e fica parado",
		erros.is_empty(), str(erros))


## Tropas e goblin andando reto com o caminho tremendo um pouco (para cima e para baixo)
## mostram sempre a mesma arte, sem ficar trocando de lado.
func _tropas_sem_trocar_de_lado() -> void:
	var Tropa := preload("res://tropas/tropa.gd")
	r.checar("tropa e goblin andando reto com tremida: a arte nao troca de lado (direita = sudeste, baixo = sudoeste)",
		_trocas(Tropa) == 0, str(_trocas(Tropa)))
	var fonte := FileAccess.get_file_as_string("res://tropas/tropa.gd")
	var velha := GDScript.new()
	velha.source_code = fonte.replace(
		"	var reta: String = Direcoes.reta_de(v, Direcoes.DE_ISO.get(atual, \"\"))\n	return Direcoes.arte(reta)",
		"	if v.y >= 0.0:\n		return \"sudeste\" if v.x >= 0.0 else \"sudoeste\"\n	return \"nordeste\" if v.x >= 0.0 else \"noroeste\"")
	r.checar("copia quebrada (a escolha de antes, sem folga): o teste da tremida REPROVA",
		velha.source_code != fonte and velha.reload() == OK and _trocas(velha) > 0)


## QA (etapa 2): tropa andando perto da diagonal (45 graus, tremendo 5 graus para cada lado)
## nao fica trocando de lado; so troca quando a direcao passa de vez (60 graus).
func _tropa_perto_de_45() -> void:
	var Tropa := preload("res://tropas/tropa.gd")
	r.checar("tropa andando perto de 45 graus: a arte fica (so troca uma vez, ao passar para 60 graus)",
		_trocas_45(Tropa) == 1, str(_trocas_45(Tropa)))
	var fonte := FileAccess.get_file_as_string("res://tropas/tropa.gd")
	var sem_atual := GDScript.new()
	sem_atual.source_code = fonte.replace('Direcoes.reta_de(v, Direcoes.DE_ISO.get(atual, ""))', 'Direcoes.reta_de(v, "")')
	r.checar("copia quebrada (tropa sem levar em conta a arte de agora): o teste dos 45 graus REPROVA",
		sem_atual.source_code != fonte and sem_atual.reload() == OK and _trocas_45(sem_atual) > 1)


func _trocas_45(s: GDScript) -> int:
	var atual := "sudeste"
	var trocas := 0
	for i in 120:
		var novo: String = s.direcao_de(Vector2.from_angle(deg_to_rad(45.0 + (5.0 if i % 2 == 0 else -5.0))), atual)
		if novo != atual:
			trocas += 1
			atual = novo
	if s.direcao_de(Vector2.from_angle(deg_to_rad(60.0)), atual) != atual:
		trocas += 1
	return trocas


func _trocas(s: GDScript) -> int:
	var trocas := 0
	for caso in [[Vector2.RIGHT, Vector2.DOWN, "sudeste"], [Vector2.DOWN, Vector2.RIGHT, "sudoeste"]]:
		var atual: String = caso[2]
		for i in 40:
			var v: Vector2 = caso[0] + caso[1] * (0.05 if i % 2 == 0 else -0.05)
			var nova: String = s.direcao_de(v, atual)
			if nova != atual:
				trocas += 1
				atual = nova
	return trocas


func _casa_livre_com_volta(raio: int) -> Vector2i:
	for y in range(mapa.inicio_area(), mapa.fim_area() + 1):
		for x in range(mapa.inicio_area(), mapa.fim_area() + 1):
			var ok := true
			for dy in range(-raio, raio + 1):
				for dx in range(-raio, raio + 1):
					if not mapa.pode_andar(Vector2i(x + dx, y + dy)):
						ok = false
			if ok:
				return Vector2i(x, y)
	return mapa.casa_inicial_heroi()
