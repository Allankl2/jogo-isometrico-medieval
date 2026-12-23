extends RefCounted
## Lote T1 da visao de cima: cena de teste em grade quadrada (testes/cenas/teste_cima.tscn),
## com tiles de cor lisa provisorios que o jogo de verdade nao pode usar.

const CENA := "res://testes/cenas/teste_cima.tscn"
const SCRIPT_CENA := "res://testes/cenas/teste_cima.gd"
const PASTA_LISOS := "res://assets/tiles/lisos/"
## Pastas que podem usar os tiles lisos (o resto e o jogo de verdade).
const PASTAS_DE_TESTE := ["res://testes/", "res://tools/", "res://assets/_preview/"]
const EXTENSOES := ["gd", "tscn", "tres", "cfg", "godot"]

var r


func rodar(executor) -> void:
	r = executor
	var m := _abrir()
	r.checar("cena de teste da visao de cima abre com o mapa 24x24 todo pintado (casas de 32x32)",
		m.chao.get_used_cells().size() == m.LADO * m.LADO and m.chao.tile_set.tile_size == Vector2i(32, 32)
		and m.chao.tile_set.tile_shape == TileSet.TILE_SHAPE_SQUARE)
	var p := _grade(m)
	r.checar("grade quadrada: casa -> centro -> mesma casa em todo o mapa (e em pontos ate 15 px do centro); a casa (1,0) fica 32 px a direita e a (0,1) 32 px abaixo",
		p.is_empty(), str(p.slice(0, 3)))
	p = _agua(m)
	r.checar("na cena de teste a agua bloqueia o passo; grama e terra deixam; fora do mapa bloqueia",
		p.is_empty(), str(p))
	m.free()

	var q := _abrir()
	var iso: TileSet = q.chao.tile_set.duplicate()
	iso.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	iso.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	iso.tile_size = Vector2i(32, 16)
	q.chao.tile_set = iso
	r.checar("copia quebrada (tile ainda em losango): o teste da grade REPROVA", not _grade(q).is_empty())
	q.free()

	var fonte := FileAccess.get_file_as_string(SCRIPT_CENA)
	var s := GDScript.new()
	s.source_code = fonte.replace("not chao.get_cell_source_id(casa) in BLOQUEIA", "true")
	var quebrada: Node2D = null
	if s.source_code != fonte and s.reload() == OK:
		quebrada = _abrir()
		quebrada.set_script(s)
		quebrada.chao = quebrada.get_node("Chao")
	r.checar("copia quebrada (agua deixa andar): o teste da agua REPROVA",
		quebrada != null and not _agua(quebrada).is_empty())
	if quebrada != null:
		quebrada.free()

	var arquivos := _arquivos_do_jogo("res://")
	var usam := _usam_lisos(arquivos)
	r.checar("o jogo de verdade nao usa os tiles lisos provisorios (%d arquivos conferidos; so testes/ e tools/ podem)" % arquivos.size(),
		arquivos.size() > 50 and usam.is_empty(), str(usam))
	arquivos["res://base/chao.tres"] = FileAccess.get_file_as_string("res://base/chao.tres") \
		+ '\n[ext_resource type="Texture2D" path="res://assets/tiles/lisos/grama.png" id="9_x"]\n'
	r.checar("copia quebrada (chao da base usando um tile liso): o teste do jogo de verdade REPROVA",
		not _usam_lisos(arquivos).is_empty())


func _abrir() -> Node2D:
	var m: Node2D = load(CENA).instantiate()
	m.chao = m.get_node("Chao")
	m._ready()
	return m


## Problemas na conversao casa <-> pixel da grade quadrada.
func _grade(m: Node2D) -> Array:
	var p := []
	var o: Vector2 = m.centro_da_casa(Vector2i.ZERO)
	if not (m.centro_da_casa(Vector2i(1, 0)) - o).is_equal_approx(Vector2(32, 0)):
		p.append("(1,0) - (0,0) = %s" % (m.centro_da_casa(Vector2i(1, 0)) - o))
	if not (m.centro_da_casa(Vector2i(0, 1)) - o).is_equal_approx(Vector2(0, 32)):
		p.append("(0,1) - (0,0) = %s" % (m.centro_da_casa(Vector2i(0, 1)) - o))
	for y in range(0, m.LADO, 3):
		for x in range(0, m.LADO, 3):
			var c := Vector2i(x, y)
			var centro: Vector2 = m.centro_da_casa(c)
			for d in [Vector2.ZERO, Vector2(15, 15), Vector2(-15, 15), Vector2(15, -15), Vector2(-15, -15)]:
				if m.casa_da_posicao(centro + d) != c:
					p.append("casa %s, ponto %s -> %s" % [c, d, m.casa_da_posicao(centro + d)])
					break
	return p


## Problemas no "pode andar" da cena (agua, grama, terra, fora do mapa).
func _agua(m: Node2D) -> Array:
	var p := []
	for c in [Vector2i(6, 5), Vector2i(9, 7), Vector2i(20, 14), Vector2i(0, 18)]:  # agua
		if m.pode_andar(c):
			p.append("agua anda %s" % c)
	for c in [Vector2i(0, 0), Vector2i(2, 2), Vector2i(13, 11), Vector2i(23, 23)]:  # grama e terra
		if not m.pode_andar(c):
			p.append("chao bloqueia %s" % c)
	for c in [Vector2i(-1, 0), Vector2i(24, 5), Vector2i(3, 24)]:
		if m.pode_andar(c):
			p.append("fora do mapa anda %s" % c)
	return p


## {caminho: texto} dos arquivos de texto do jogo de verdade (fora das pastas de teste).
func _arquivos_do_jogo(pasta: String) -> Dictionary:
	var d := {}
	for p in PASTAS_DE_TESTE:
		if pasta.begins_with(p):
			return d
	if pasta.begins_with("res://.") or pasta.begins_with("res://addons"):
		return d
	for f in DirAccess.get_files_at(pasta):
		if f.get_extension() in EXTENSOES:
			d[pasta + f] = FileAccess.get_file_as_string(pasta + f)
	for sub in DirAccess.get_directories_at(pasta):
		if not sub.begins_with("."):
			d.merge(_arquivos_do_jogo(pasta + sub + "/"))
	return d


func _usam_lisos(arquivos: Dictionary) -> Array:
	var usam := []
	for caminho in arquivos:
		if (arquivos[caminho] as String).contains(PASTA_LISOS) or (arquivos[caminho] as String).contains("chao_cima.tres"):
			usam.append(caminho)
	return usam
