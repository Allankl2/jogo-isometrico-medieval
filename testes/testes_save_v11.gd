extends RefCounted
## Testes do lote M5c do mundo grande: o save v11 atras da chave Jogo.mundo_grande.
## - chave desligada: o jogo grava e abre a v10 como antes e recusa a v11 sem gravar por cima;
## - chave ligada: saves v6 a v10 viram v11 sem perder nada (construcoes, guardadas, muros,
##   tropas, ouro, obras), com a vila padrao marcada para ir para o mundo e a copia de antes
##   (que nunca e regravada); a v11 grava e abre igual;
## - o centro da vila sai do save antes de a base abrir, e a grade das tropas assina o canto
##   da area (x e y);
## - mudar a vila de lugar anda tudo a mesma diferenca, guardadas e muros tambem.
## Os numeros decididos estao escritos a mao (nao lidos do codigo testado).
## Chamado por rodar_testes.gd: rodar(r, jogo, mapa, save). Usa o arquivo de save de teste.

const T0 := 1_800_000_000
const V10 := 10
const V11 := 11
const NOME_COPIA := ".antes_mundo_v11.json"  ## save.antes_mundo_v11.json, ao lado do save
const CENTRO_PADRAO := Vector2i(32, 32)
const VILA_PADRAO := {"centro": [32, 32], "portao": [44, 31], "fundada_em": 0}  ## portao = chegada da ponte
const CENTRO_OUTRO := Vector2i(90, 70)
const CASTELO_OUTRO := [88, 68]          ## castelo 4x4 da vila com o centro em (90, 70)
const CANTO_AREA_OUTRO := Vector2i(83, 63)  ## area 14x14 (castelo nivel 1) em volta de (90, 70)
const DIF := Vector2i(58, 38)            ## de (32, 32) para (90, 70)
const SEMENTE := 987654321987654321      ## acima de 2^53: o save guarda como texto
const SEMENTE_ANTIGA := 2027             ## a do save de antes da semente (v6)
const HEROI_BASE := [40, 21]
const RECURSOS := {"ouro": 4321, "madeira": 210, "pedra": 99, "comida": 7}
const FILA := [{"id": 1, "tipo": "soldado", "inicio": T0 - 10, "fim": T0 + 50}]
const EXERCITO := {"soldado": 3, "arqueiro": 1}
const REMOVIDOS := [[25, 26]]

var r
var jogo: Node
var mapa: Node2D
var save: Node
var _corrompidos_antes: Array


func rodar(executor, j: Node, m: Node2D, s: Node) -> void:
	r = executor
	jogo = j
	mapa = m
	save = s
	var guardado: Dictionary = jogo.exportar_estado()
	var relogio_antes: int = jogo.relogio_teste
	_corrompidos_antes = _corrompidos()
	jogo.relogio_teste = T0
	_v6_a_v10(false)
	_v6_a_v10(true)
	_v11_com_a_chave_desligada()
	_copia_nao_regravada()
	await _centro_do_save()
	_mudar_vila()
	_copias_quebradas()
	_limpar()
	jogo.mundo_grande = false
	jogo.relogio_teste = relogio_antes
	jogo.novo_jogo()
	jogo.aplicar_estado(guardado)


# ---------------------------------------------------------------- ajudantes

func _caminho_copia() -> String:
	return save.caminho.get_basename() + NOME_COPIA


func _corrompidos() -> Array:
	var pasta: String = save.caminho.get_base_dir()
	var prefixo: String = save.caminho.get_file().get_basename() + ".corrompido-"
	return Array(DirAccess.get_files_at(pasta)).filter(func(a): return a.begins_with(prefixo))


func _limpar() -> void:
	var pasta: String = save.caminho.get_base_dir()
	for c in _corrompidos():
		if not c in _corrompidos_antes:
			DirAccess.remove_absolute(pasta.path_join(c))
	DirAccess.remove_absolute(_caminho_copia())
	DirAccess.remove_absolute(save.caminho)
	save.bloqueado = false
	save.estado_carga = "sem_save"


func _gravar(d: Dictionary) -> String:
	var texto := JSON.stringify(d)
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(texto)
	f.close()
	return texto


func _no_arquivo() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	return d if d is Dictionary else {}


## Partida com de tudo (chave desligada: a foto sai como um save v10): recursos, uma serraria
## em obra, um quartel nivel 2, uma fazenda guardada, 2 muros, fila e exercito.
func _partida() -> Dictionary:
	var ligada: bool = jogo.mundo_grande
	jogo.mundo_grande = false
	jogo.novo_jogo()
	jogo.relogio_teste = T0
	jogo.semente_rua = SEMENTE
	jogo.recursos = RECURSOS.duplicate()
	var serraria: Dictionary = jogo.adicionar_construcao("serraria", Vector2i(24, 24), true)
	serraria.fim_obra = T0 + 500  # obra ainda correndo
	var q: Dictionary = jogo.adicionar_construcao("quartel", Vector2i(36, 24), true)
	q["nivel"] = 2
	var f: Dictionary = jogo.adicionar_construcao("fazenda", Vector2i(24, 36), true)
	f["guardada"] = true
	f["guardada_em"] = T0 - 100
	jogo.adicionar_construcao("muro", Vector2i(26, 35), true)
	jogo.adicionar_construcao("muro", Vector2i(27, 35), true)
	jogo.fila = FILA.duplicate(true)
	jogo.exercito = EXERCITO.duplicate()
	jogo.removidos = REMOVIDOS.duplicate(true)
	jogo.heroi = {"vida": 90, "posicoes": {"base": {"casa": HEROI_BASE.duplicate(), "direcao": "esquerda"}}}
	var d: Dictionary = jogo.exportar_estado()
	d["versao"] = V10
	jogo.mundo_grande = ligada
	return d


## A partida como um save da versao v (6 a 10), com o que cada versao tinha.
static func _na_versao(base: Dictionary, v: int) -> Dictionary:
	var d := base.duplicate(true)
	d["versao"] = v
	if v <= 9:
		d.erase("limpar_patios")
		d.erase("avisar_reorganizada")
	if v <= 8:  # guardada so existe da v9 em diante
		for c in d.construcoes:
			c.erase("guardada")
			c.erase("guardada_em")
	if v <= 7:
		d.heroi.posicoes.base.direcao = "noroeste"  # nome antigo (v8: vira "esquerda")
	if v <= 6:
		d.erase("semente_rua")
	return d


## O que nao bateu entre a partida "base" e o Jogo depois de abrir o save v.
func _problemas(base: Dictionary, v: int, ligada: bool) -> Array:
	var p := []
	if jogo.recursos != RECURSOS:
		p.append("recursos %s" % jogo.recursos)
	if jogo.construcoes.size() != base.construcoes.size():
		p.append("construcoes %d de %d" % [jogo.construcoes.size(), base.construcoes.size()])
	for c in base.construcoes:
		var achou: Dictionary = {}
		for k in jogo.construcoes:
			if int(k.id_unico) == int(c.id_unico):
				achou = k
		var guardada: bool = c.get("guardada", false) and v >= 9
		if achou.is_empty() or achou.tipo != c.tipo or achou.casa != c.casa or achou.fim_obra != c.fim_obra \
				or achou.ultima_coleta != c.ultima_coleta or achou.get("nivel") != c.get("nivel") \
				or achou.get("guardada", false) != guardada or (guardada and achou.get("guardada_em") != c.guardada_em):
			p.append("%s#%d: %s" % [c.tipo, int(c.id_unico), achou])
	if jogo.fila != FILA or jogo.exercito != EXERCITO or jogo.proximo_id != base.proximo_id:
		p.append("tropas %s %s %d" % [jogo.fila, jogo.exercito, jogo.proximo_id])
	if jogo.removidos != REMOVIDOS:
		p.append("removidos %s" % [jogo.removidos])
	var h: Dictionary = jogo.posicao_heroi("base")
	if h.get("casa") != HEROI_BASE or h.get("direcao") != "esquerda" or jogo.heroi.vida != 90:
		p.append("heroi %s" % [jogo.heroi])
	var semente := SEMENTE_ANTIGA if v == 6 else SEMENTE
	if jogo.semente_rua != semente:
		p.append("semente %d" % jogo.semente_rua)
	if jogo.centro_vila != CENTRO_PADRAO:
		p.append("centro %s" % jogo.centro_vila)
	if ligada and (jogo.vila != VILA_PADRAO or not jogo.mudar_para_mundo or jogo.semente_mundo != semente):
		p.append("mundo %s %s %d" % [jogo.vila, jogo.mudar_para_mundo, jogo.semente_mundo])
	if not ligada and jogo.mudar_para_mundo:
		p.append("marca com a chave desligada")
	return p


# ---------------------------------------------------------------- v6 a v10

func _v6_a_v10(ligada: bool) -> void:
	var base := _partida()
	jogo.mundo_grande = ligada
	for v in range(6, 11):
		DirAccess.remove_absolute(_caminho_copia())
		var texto := _gravar(_na_versao(base, v))
		jogo.novo_jogo()  # bagunca o estado
		var abriu: bool = save.carregar()
		var p := _problemas(base, v, ligada) if abriu else ["nao abriu"]
		var gravou: bool = save.salvar()
		var arq := _no_arquivo()
		var versao_ok := int(arq.get("versao", 0)) == (V11 if ligada else V10)
		var campos_ok: bool = arq.has("vila") == ligada and arq.has("semente_mundo") == ligada \
			and arq.has("mudar_para_mundo") == ligada and (not ligada or arq.semente_mundo == str(SEMENTE_ANTIGA if v == 6 else SEMENTE))
		var copia_ok: bool = FileAccess.file_exists(_caminho_copia()) == ligada \
			and (not ligada or FileAccess.get_file_as_string(_caminho_copia()) == texto)
		var foto: Dictionary = jogo.exportar_estado()
		var de_novo: bool = save.carregar() and jogo.exportar_estado() == foto
		r.checar("chave %s: save v%d abre sem perder nada (construcoes, guardada, muros, tropas, ouro, obras) e grava na v%d%s" % [
				"ligada" if ligada else "desligada", v, V11 if ligada else V10,
				", com a vila padrao marcada para o mundo e a copia de antes" if ligada else ", sem vila e sem copia"],
			abriu and p.is_empty() and gravou and versao_ok and campos_ok and copia_ok and de_novo,
			"%s versao %s campos %s copia %s de novo %s" % [p, arq.get("versao"), campos_ok, copia_ok, de_novo])
	jogo.mundo_grande = false


# ---------------------------------------------------------------- v11 com a chave desligada

func _v11_com_a_chave_desligada() -> void:
	jogo.mundo_grande = true
	_partida()
	jogo.vila = {"centro": [90, 70], "portao": [102, 69], "fundada_em": T0}
	var d: Dictionary = jogo.exportar_estado()
	d["versao"] = V11
	var texto := _gravar(d)
	jogo.mundo_grande = false
	var abriu: bool = save.carregar()
	var gravou: bool = save.salvar()
	r.checar("chave desligada: um save v11 e recusado e nada grava por cima dele",
		not abriu and save.estado_carga == "recusado" and save.bloqueado and not gravou
		and FileAccess.get_file_as_string(save.caminho) == texto and jogo.centro_vila == CENTRO_PADRAO)
	save.bloqueado = false
	jogo.novo_jogo()
	r.checar("chave desligada: o jogo novo grava a v10, sem vila, sem semente do mundo e sem a marca",
		save.salvar() and int(_no_arquivo().get("versao", 0)) == V10 and not _no_arquivo().has("vila")
		and not _no_arquivo().has("semente_mundo") and not _no_arquivo().has("mudar_para_mundo"))


# ---------------------------------------------------------------- copia de antes do mundo

func _copia_nao_regravada() -> void:
	var base := _partida()
	jogo.mundo_grande = true
	DirAccess.remove_absolute(_caminho_copia())
	var primeiro := _gravar(base)
	save.carregar()
	var outro := base.duplicate(true)
	outro.recursos.ouro = 1
	_gravar(outro)
	save.carregar()
	save.salvar()
	save.carregar()
	r.checar("chave ligada: a copia de antes do mundo (save%s) e a do primeiro save antigo e nunca e regravada" % NOME_COPIA,
		FileAccess.file_exists(_caminho_copia()) and FileAccess.get_file_as_string(_caminho_copia()) == primeiro
		and int(_no_arquivo().get("versao", 0)) == V11)
	jogo.mundo_grande = false


# ---------------------------------------------------------------- centro da vila no save

func _centro_do_save() -> void:
	jogo.mundo_grande = true
	jogo.novo_jogo(CENTRO_OUTRO)
	jogo.relogio_teste = T0
	save.salvar()
	var arq := _no_arquivo()
	jogo.novo_jogo()  # volta o centro padrao
	var abriu: bool = save.carregar()
	r.checar("chave ligada: a vila com o centro em (90, 70) grava na v11 e volta com o centro, o portao e o castelo dela antes de a base abrir",
		abriu and arq.get("vila", {}).get("centro") == [90, 70] and jogo.centro_vila == CENTRO_OUTRO
		and jogo.vila.portao == [102, 69] and jogo.castelo().casa == CASTELO_OUTRO and not jogo.mudar_para_mundo,
		"%s %s %s" % [arq.get("vila"), jogo.centro_vila, jogo.castelo()])
	var b: Node = load("res://base/base.tscn").instantiate()
	r.root.add_child(b)
	await r.process_frame
	var ass: Array = b.tropas_patio.caminho.assinatura()
	r.checar("a base aberta depois do save fica no centro (90, 70) e a grade das tropas assina o canto da area (83, 63), com x e y",
		b.centro_vila == CENTRO_OUTRO and b.canto_castelo() == Vector2i(88, 68) and ass[0] == CANTO_AREA_OUTRO,
		"%s %s %s" % [b.centro_vila, b.canto_castelo(), ass])
	var fonte := FileAccess.get_file_as_string("res://caminho/caminho_base.gd")
	var s := GDScript.new()
	s.source_code = fonte.replace("	return [mapa.canto_area(), mapa.lado_area()", "	return [mapa.inicio_area(), mapa.lado_area()")
	var quebrou := false
	if s.source_code != fonte and s.reload() == OK:
		quebrou = s.new(b).assinatura()[0] != CANTO_AREA_OUTRO
	r.checar("copia quebrada (grade assinando so o x da area): o teste do canto da area REPROVA", quebrou)
	r.root.remove_child(b)
	b.free()
	jogo.mundo_grande = false


# ---------------------------------------------------------------- mudar a vila de lugar

func _mudar_vila() -> void:
	var base := _partida()
	jogo.mundo_grande = true
	DirAccess.remove_absolute(_caminho_copia())
	_gravar(base)
	save.carregar()
	jogo.mudar_vila_para(CENTRO_OUTRO)
	var p := []
	for c in base.construcoes:
		var achou: Dictionary = {}
		for k in jogo.construcoes:
			if int(k.id_unico) == int(c.id_unico):
				achou = k
		var esperada := [int(c.casa[0]) + DIF.x, int(c.casa[1]) + DIF.y]
		if achou.is_empty() or achou.casa != esperada or achou.fim_obra != c.fim_obra \
				or achou.get("guardada", false) != c.get("guardada", false) or achou.get("nivel") != c.get("nivel"):
			p.append("%s#%d %s" % [c.tipo, int(c.id_unico), achou])
	if jogo.construcoes.size() != base.construcoes.size():
		p.append("construcoes %d" % jogo.construcoes.size())
	if jogo.posicao_heroi("base").get("casa") != [98, 59]:
		p.append("heroi %s" % [jogo.heroi])
	if jogo.removidos != [[83, 64]]:
		p.append("removidos %s" % [jogo.removidos])
	if jogo.vila != {"centro": [90, 70], "portao": [102, 69], "fundada_em": 0} or jogo.centro_vila != CENTRO_OUTRO:
		p.append("vila %s %s" % [jogo.vila, jogo.centro_vila])
	if jogo.recursos != RECURSOS or jogo.fila != FILA or jogo.exercito != EXERCITO:
		p.append("recursos ou tropas")
	var arq := _no_arquivo()
	r.checar("mudar a vila para (90, 70): tudo anda (58, 38), guardada e muros tambem, nada some, a marca sai e grava na v11 com a copia de antes",
		p.is_empty() and not jogo.mudar_para_mundo and int(arq.get("versao", 0)) == V11
		and arq.get("mudar_para_mundo") == false and FileAccess.file_exists(_caminho_copia()), str(p))
	jogo.mundo_grande = false


# ---------------------------------------------------------------- copias quebradas

func _copia_de(arquivo: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(arquivo)
	if not de in fonte:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Abre o save que esta no arquivo com uma copia do Save e devolve se abriu.
func _carregar_com(s: GDScript) -> bool:
	var c: Node = s.new()
	c.caminho = save.caminho
	var ok: bool = c.carregar()
	c.free()
	return ok


func _copias_quebradas() -> void:
	var base := _partida()
	# conversor perdendo as guardadas
	jogo.mundo_grande = true
	var s := _copia_de("res://autoload/save.gd", '				limpa["guardada"] = true\n', "				pass\n")
	var quebrou := false
	if s != null:
		_gravar(base)
		jogo.novo_jogo()
		quebrou = not _carregar_com(s) or not _problemas(base, V10, true).is_empty()
	r.checar("copia quebrada (o save esquecendo as guardadas): o teste do v10 com a chave ligada REPROVA", quebrou)
	# v10 -> v11 sem a marca de ir para o mundo
	s = _copia_de("res://autoload/save.gd", '		d["mudar_para_mundo"] = true\n', "")
	quebrou = false
	if s != null:
		_gravar(base)
		jogo.novo_jogo()
		quebrou = not _carregar_com(s) or not _problemas(base, V10, true).is_empty()
	r.checar("copia quebrada (a conversao para a v11 sem a marca de ir para o mundo): o teste REPROVA", quebrou)
	# sem a copia de antes do mundo
	s = _copia_de("res://autoload/save.gd", "		copiar_antes_do_mundo()\n", "		pass\n")
	quebrou = false
	if s != null:
		DirAccess.remove_absolute(_caminho_copia())
		_gravar(base)
		_carregar_com(s)
		quebrou = not FileAccess.file_exists(_caminho_copia())
	r.checar("copia quebrada (abrindo o save antigo sem guardar a copia de antes): o teste da copia REPROVA", quebrou)
	# copia regravada
	s = _copia_de("res://autoload/save.gd", "	var destino := caminho_antes_do_mundo()\n	if FileAccess.file_exists(destino):\n		return true\n",
		"	var destino := caminho_antes_do_mundo()\n	DirAccess.remove_absolute(destino)\n")
	quebrou = false
	if s != null:
		DirAccess.remove_absolute(_caminho_copia())
		var primeiro := _gravar(base)
		_carregar_com(s)
		var outro := base.duplicate(true)
		outro.recursos.ouro = 1
		_gravar(outro)
		_carregar_com(s)
		quebrou = FileAccess.get_file_as_string(_caminho_copia()) != primeiro
	r.checar("copia quebrada (copia de antes regravada no segundo save antigo): o teste da copia REPROVA", quebrou)
	# v11 com a chave desligada
	jogo.mundo_grande = false
	s = _copia_de("res://autoload/save.gd", "	return VERSAO_MUNDO if Jogo.mundo_grande else VERSAO\n", "	return VERSAO_MUNDO\n")
	quebrou = false
	if s != null:
		jogo.novo_jogo()
		var c: Node = s.new()
		c.caminho = save.caminho
		c.salvar()
		c.free()
		quebrou = int(_no_arquivo().get("versao", 0)) != V10
	r.checar("copia quebrada (gravando a v11 com a chave desligada): o teste da v10 REPROVA", quebrou)
	# centro da vila ignorado ao abrir
	jogo.mundo_grande = true
	s = _copia_de("res://autoload/jogo.gd", "		centro_vila = Vector2i(int(v.centro[0]), int(v.centro[1]))\n",
		"		centro_vila = Mapa.CENTRO_PADRAO\n")
	quebrou = false
	if s != null:
		jogo.novo_jogo(CENTRO_OUTRO)
		var d: Dictionary = jogo.exportar_estado()
		var copia: Node = s.new()
		copia.mundo_grande = true
		copia.aplicar_estado(d)
		quebrou = copia.centro_vila != CENTRO_OUTRO
		copia.free()
	r.checar("copia quebrada (o centro da vila nao sai do save): o teste do centro REPROVA", quebrou)
	# mudar a vila esquecendo as guardadas
	s = _copia_de("res://autoload/jogo.gd", "	for c in n.construcoes:\n		c[\"casa\"]",
		"	for c in n.construcoes.filter(func(x): return not x.get(\"guardada\", false)):\n		c[\"casa\"]")
	quebrou = false
	if s != null:
		var d := base.duplicate(true)
		d["vila"] = VILA_PADRAO.duplicate(true)
		var n: Dictionary = s.deslocar_vila(d, DIF)
		for c in n.construcoes:
			if c.get("guardada", false) and c.casa != [24 + DIF.x, 36 + DIF.y]:
				quebrou = true
	r.checar("copia quebrada (mudar a vila sem andar as guardadas): o teste de mudar a vila REPROVA", quebrou)
	jogo.mundo_grande = false
	jogo.novo_jogo()
