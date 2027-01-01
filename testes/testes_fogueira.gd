extends RefCounted
## Testes do lote F2, commit 1 (dados): a vila comeca pela fogueira. So o Jogo e o Save, sem abrir
## o mundo (rapido). Os numeros decididos estao escritos a mao. Cada regra tem uma copia quebrada:
## a) fundar poe a fogueira no 2x2 do meio, de graca, sem castelo nem torre; vira Rei; antes de
##    fundar e com a fogueira o nivel do castelo e 0 e o desenho e o do estagio 1;
## b) na fogueira a loja libera 1 serraria e 1 fazenda; quartel e muro so com o castelo 1;
## c) virar castelo: 60 madeira + 30 pedra (sem ouro), castelo 1 em obra 30 s no mesmo lugar, a
##    torre pronta ja no comeco, nivel 0 na obra e 1 no fim; cobra uma vez so; sem recurso diz o
##    que falta; o castelo 2 segue com 200 ouro;
## d) Novo jogo no mundo: 50 comida e 0 do resto, atributos do heroi iguais; o comecar_no_mundo
##    nao mexe nos recursos (abrir um save sem vila mantem os dele);
## e) save v13: a fogueira grava e volta; no meio da obra reabre com a torre e sem cobrar de novo;
##    a v12 com vila abre igual; a v12 sem vila mantem os recursos; fogueira fora do lugar recusa;
## f) a fogueira nao se vende nem se limpa (e a ficha nao deixa mover nem por na loja);
## g) a chave dos testes antigos (fundar_com_castelo) nasce desligada e nada fora de testes/ a liga.
## So confere se compila no lote; quem roda e o qa.

const Status := preload("res://personagem/status.gd")
const JOGO := "res://autoload/jogo.gd"
const SAVE := "res://autoload/save.gd"
const FICHA := "res://construcoes/fichas/fogueira.tres"

# numeros escritos a mao
const T0 := 1_800_000_000
const CENTRO := Vector2i(100, 100)
const PORTAO := Vector2i(112, 99)
const FOGUEIRA_EM := Vector2i(99, 99)     ## o 2x2 do meio do 4x4 do castelo (centro - (1, 1))
const CASTELO_EM := Vector2i(98, 98)      ## canto do castelo (centro - (2, 2))
const TORRE_EM := Vector2i(103, 100)      ## torre de comando (centro + (3, 0))
const TEMPO := 30
const NOVO_MUNDO := {"ouro": 0, "madeira": 0, "pedra": 0, "comida": 50}
const MUITO := {"ouro": 500, "madeira": 200, "pedra": 100, "comida": 50}
const DEPOIS_DE_VIRAR := {"ouro": 500, "madeira": 140, "pedra": 70, "comida": 50}
const POUCO := {"ouro": 999, "madeira": 40, "pedra": 20, "comida": 50}
const TEXTO_FALTA := "Falta 20 madeira, 10 pedra"
const VERSAO := 14  ## lote L1: o save do mundo sobe para a v14 (era a v13 do F2)

var r
var jogo: Node
var save: Node


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	var relogio: int = jogo.relogio_teste
	var chave: bool = jogo.mundo_grande
	var modo: String = jogo.modo_camera
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	for parte in [_fundar, _loja, _virar, _novo_jogo, _save, _fixa, _chave]:
		parte.call()
		_sair()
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
	save.bloqueado = false


## Copia de um script com um trecho trocado. null se o trecho nao aparece uma vez ou nao compila.
func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Partida nova do mundo sem vila no Jogo "j" (o de verdade ou uma copia).
func _novo(j: Node) -> void:
	j.relogio_teste = T0
	j.mundo_grande = true
	j.fundar_com_castelo = false
	j.novo_jogo()
	j.comecar_no_mundo()


func _casa(c: Dictionary) -> Vector2i:
	return Vector2i(int(c.casa[0]), int(c.casa[1]))


func _gravar(d: Dictionary) -> void:
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()


func _no_disco() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	return d if d is Dictionary else {}


## Roda "erros" no Jogo de verdade e em cada copia quebrada do jogo.gd; cada copia tem que falhar
## pelo comeco da frase da sua regra.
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
		r.checar("F2 copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- a) fundar

func _erros_fundar(j: Node) -> Array:
	_novo(j)
	var p := []
	if j.nivel_castelo() != 0:
		p.append("antes: sem vila o nivel do castelo e %d (era 0)" % j.nivel_castelo())
	var antes: Dictionary = j.recursos.duplicate()
	if not j.fundar(CENTRO, PORTAO):
		return ["fogueira: nao fundou"]
	var f: Dictionary = j.fogueira()
	if f.is_empty() or _casa(f) != FOGUEIRA_EM or j.construcoes.size() != 1 or not j.castelo().is_empty() \
			or j.contar("torre_comando") != 0 or not j.obra_pronta(f) or j.recursos != antes:
		p.append("fogueira: %s, %d construcoes, recursos %s" % [f, j.construcoes.size(), j.recursos])
	if j.titulo_heroi() != "Rei":
		p.append("rei: o titulo e %s" % j.titulo_heroi())
	if j.nivel_castelo() != 0:
		p.append("nivel: com a fogueira o nivel do castelo e %d (era 0)" % j.nivel_castelo())
	if j.estagio_desenho({}, "serraria") != 1:
		p.append("estagio: o desenho na fogueira e o do estagio %d (era 1)" % j.estagio_desenho({}, "serraria"))
	return p


func _fundar() -> void:
	_com_copias_jogo("F2 a: fundar poe a fogueira acesa no 2x2 do meio, de graca, sem castelo nem torre; vira Rei; nivel do castelo 0 antes e com a fogueira; desenho do estagio 1",
		_erros_fundar, [
			["\t\tadicionar_construcao(TIPO_FOGUEIRA, Mapa.no_centro_em(Mapa.CANTO_FOGUEIRA, centro), true)",
				"\t\tadicionar_construcao(TIPO_FOGUEIRA, Mapa.no_centro_em(Mapa.CANTO_CASTELO, centro), true)", "fogueira", "a fogueira no canto do castelo"],
			["\tif c.is_empty():\n\t\treturn 0\n", "\tif c.is_empty():\n\t\treturn 1\n", "antes", "sem castelo o nivel e 1"],
			["\treturn maxi(1, nivel_castelo())", "\treturn nivel_castelo()", "estagio", "o desenho da fogueira usa o nivel 0"],
		])


# ---------------------------------------------------------------- b) loja

func _erros_loja(j: Node) -> Array:
	_novo(j)
	j.fundar(CENTRO, PORTAO)
	j.recursos = MUITO.duplicate()
	var p := []
	if j.motivo_nao_compra("serraria") != "" or j.motivo_nao_compra("fazenda") != "":
		p.append("libera: serraria \"%s\", fazenda \"%s\"" % [j.motivo_nao_compra("serraria"), j.motivo_nao_compra("fazenda")])
	if j.motivo_nao_compra("quartel") != "Castelo nível 1" or j.motivo_nao_compra("muro") != "Castelo nível 1" \
			or j.motivo_nao_compra("pedreira") != "Castelo nível 2":
		p.append("bloqueia: quartel \"%s\", muro \"%s\", pedreira \"%s\"" % [j.motivo_nao_compra("quartel"), j.motivo_nao_compra("muro"), j.motivo_nao_compra("pedreira")])
	j.construir("serraria", Vector2i(90, 90))
	j.construir("fazenda", Vector2i(90, 94))
	if j.motivo_nao_compra("serraria") != "Limite: 1" or j.motivo_nao_compra("fazenda") != "Limite: 1":
		p.append("limite: com uma de cada, serraria \"%s\", fazenda \"%s\"" % [j.motivo_nao_compra("serraria"), j.motivo_nao_compra("fazenda")])
	j.virar_castelo()
	j.relogio_teste = T0 + TEMPO
	if j.motivo_nao_compra("serraria") != "" or j.motivo_nao_compra("quartel") != "":
		p.append("castelo 1: serraria \"%s\", quartel \"%s\"" % [j.motivo_nao_compra("serraria"), j.motivo_nao_compra("quartel")])
	return p


func _loja() -> void:
	_com_copias_jogo("F2 b: na fogueira a loja libera 1 serraria e 1 fazenda; quartel e muro pedem o castelo 1; com o castelo 1 o limite da fogueira acaba",
		_erros_loja, [
			["if nivel_castelo() < f.nivel_castelo and not na_fogueira:", "if nivel_castelo() < f.nivel_castelo:", "libera", "a fogueira nao libera nada"],
			["const LIMITE_NA_FOGUEIRA := {\"serraria\": 1, \"fazenda\": 1}", "const LIMITE_NA_FOGUEIRA := {\"serraria\": 2, \"fazenda\": 2, \"quartel\": 1}", "limite", "duas de cada e o quartel na fogueira"],
			["var na_fogueira := nivel_castelo() == 0 and LIMITE_NA_FOGUEIRA.has(tipo)", "var na_fogueira := LIMITE_NA_FOGUEIRA.has(tipo)", "castelo 1", "o limite da fogueira fica com o castelo"],
		])


# ---------------------------------------------------------------- c) virar castelo

func _erros_virar(j: Node) -> Array:
	_novo(j)
	j.fundar(CENTRO, PORTAO)
	var p := []
	j.recursos = POUCO.duplicate()
	if j.virar_castelo() or j.motivo_nao_virar_castelo() != TEXTO_FALTA or j.recursos != POUCO or j.fogueira().is_empty():
		p.append("falta: sem recurso \"%s\", recursos %s" % [j.motivo_nao_virar_castelo(), j.recursos])
	j.recursos = MUITO.duplicate()
	if not j.virar_castelo():
		return p + ["custo: nao virou com recurso"]
	if j.recursos != DEPOIS_DE_VIRAR:
		p.append("custo: ficou %s (era %s)" % [j.recursos, DEPOIS_DE_VIRAR])
	var c: Dictionary = j.castelo()
	if c.is_empty() or _casa(c) != CASTELO_EM or int(c.get("nivel", 0)) != 1 or int(c.fim_obra) != T0 + TEMPO \
			or not j.fogueira().is_empty():
		p.append("castelo: %s, fogueira %s" % [c, j.fogueira()])
	var t: Array = j.construcoes.filter(func(x): return x.tipo == "torre_comando")
	if t.size() != 1 or _casa(t[0]) != TORRE_EM or not j.obra_pronta(t[0]):
		p.append("torre: %s" % [t])
	if j.virar_castelo() or j.recursos != DEPOIS_DE_VIRAR or j.contar("castelo") != 1 or j.contar("torre_comando") != 1:
		p.append("duas vezes: a segunda cobrou ou fez de novo (%s, %d castelos)" % [j.recursos, j.contar("castelo")])
	j.relogio_teste = T0 + TEMPO - 1
	var na_obra: int = j.nivel_castelo()
	j.relogio_teste = T0 + TEMPO
	if na_obra != 0 or j.nivel_castelo() != 1:
		p.append("obra: nivel %d na obra (era 0) e %d no fim (era 1)" % [na_obra, j.nivel_castelo()])
	if j.motivo_nao_melhorar() != "" or not j.melhorar_castelo() or int(j.recursos.ouro) != 300 \
			or int(j.recursos.madeira) != 140:
		p.append("castelo 2: melhorar custou %s (era 200 ouro)" % [j.recursos])
	return p


func _virar() -> void:
	_com_copias_jogo("F2 c: virar castelo cobra 60 madeira e 30 pedra uma vez so; castelo 1 em obra 30 s no mesmo lugar e a torre ja pronta; nivel 0 na obra; sem recurso diz o que falta; castelo 2 com 200 ouro",
		_erros_virar, [
			["const CUSTO_VIRAR_CASTELO := {\"madeira\": 60, \"pedra\": 30}", "const CUSTO_VIRAR_CASTELO := {\"madeira\": 60, \"pedra\": 30, \"ouro\": 10}", "custo", "cobra ouro"],
			["const TEMPO_VIRAR_CASTELO := 30", "const TEMPO_VIRAR_CASTELO := 10", "castelo", "obra de 10 s"],
			["\tadicionar_construcao(\"torre_comando\", casa_torre, true)\n", "", "torre", "sem a torre"],
			["\tif fogueira().is_empty() or not castelo().is_empty():\n\t\treturn \"?\"", "\tif false:\n\t\treturn \"?\"", "duas vezes", "vira de novo e cobra de novo"],
			["return n if obra_pronta(c) else maxi(0, n - 1)", "return n if obra_pronta(c) else maxi(1, n - 1)", "obra", "nivel 1 durante a obra"],
			["\t\treturn MOTIVO_FALTA % \", \".join(f.keys().map(func(k): return \"%d %s\" % [f[k], k]))", "\t\treturn MOTIVO_RECURSO", "falta", "sem dizer o que falta"],
			["\tvar f := ficha(\"castelo\")\n\tif not gastar(f.custo):", "\tvar f := ficha(\"castelo\")\n\tif not gastar(CUSTO_VIRAR_CASTELO):", "castelo 2", "o castelo 2 com o preco da fogueira"],
		])


# ---------------------------------------------------------------- d) novo jogo

## Novo jogo pelo Save "sv" (o de verdade ou uma copia) e o comecar_no_mundo do Jogo "j".
func _erros_novo(sv: Node, j: Node) -> Array:
	jogo.mundo_grande = true
	jogo.relogio_teste = T0
	jogo.recursos = MUITO.duplicate()
	var p := []
	if not sv.apagar_e_recomecar():
		return ["novo jogo: nao recomecou"]
	if jogo.recursos != NOVO_MUNDO:
		p.append("novo jogo: recursos %s (era %s)" % [jogo.recursos, NOVO_MUNDO])
	if jogo.personagem.status != Status.iniciais() or int(jogo.heroi.vida) != jogo.vida_maxima_heroi():
		p.append("atributos: %s, vida %s" % [jogo.personagem.status, jogo.heroi.vida])
	_novo(j)
	j.recursos = POUCO.duplicate()
	j.comecar_no_mundo()
	if j.recursos != POUCO:
		p.append("comecar: o comecar_no_mundo trocou os recursos (%s)" % [j.recursos])
	return p


func _novo_jogo() -> void:
	var p := _erros_novo(save, jogo)
	r.checar("F2 d: o Novo jogo no mundo comeca com 50 comida e 0 de ouro, madeira e pedra, com os atributos de sempre; o comecar_no_mundo nao mexe nos recursos",
		p.is_empty(), str(p))
	var ss := _copia(SAVE, "\t\tJogo.recursos_do_novo_jogo_no_mundo()  # lote F2: so a comida\n", "")
	var quebrou := false
	if ss != null:
		var c: Node = ss.new()
		c.caminho = save.caminho
		quebrou = _erros_novo(c, jogo).any(func(x): return x.begins_with("novo jogo"))
		c.free()
	r.checar("F2 copia quebrada (o Novo jogo com os recursos da base): o teste REPROVA", quebrou)
	var sj := _copia(JOGO, "\theroi[\"posicoes\"] = {}\n", "\theroi[\"posicoes\"] = {}\n\trecursos = RECURSOS_INICIAIS_MUNDO.duplicate()\n")
	quebrou = false
	if sj != null:
		var j: Node = sj.new()
		quebrou = _erros_novo(save, j).any(func(x): return x.begins_with("comecar"))
		j.free()
	r.checar("F2 copia quebrada (o comecar_no_mundo zera os recursos, ate abrindo save sem vila): o teste REPROVA", quebrou)


# ---------------------------------------------------------------- e) save

## Save "sv" (o de verdade ou uma copia), com o Jogo de verdade.
func _erros_save(sv: Node) -> Array:
	var p := []
	# a fogueira grava e volta
	_novo(jogo)
	jogo.fundar(CENTRO, PORTAO)
	jogo.recursos = POUCO.duplicate()
	var antes: Dictionary = jogo.exportar_estado()
	sv.salvar()
	var versao: int = int(_no_disco().get("versao", 0))
	jogo.novo_jogo()
	if not sv.carregar() or jogo.exportar_estado() != antes or versao != VERSAO:
		p.append("fogueira no save: versao %d, abriu %s, fogueira %s" % [versao, sv.estado_carga, jogo.fogueira()])
	sv.bloqueado = false
	# fogueira fora do lugar: recusa
	var torta := antes.duplicate(true)
	torta["versao"] = VERSAO
	torta.construcoes[0].casa = [FOGUEIRA_EM.x + 1, FOGUEIRA_EM.y]
	_gravar(torta)
	if sv.carregar():
		p.append("fora do lugar: abriu a vila com a fogueira fora do meio")
	sv.bloqueado = false
	# no meio da obra: reabre com a torre e sem cobrar de novo
	_novo(jogo)
	jogo.fundar(CENTRO, PORTAO)
	jogo.recursos = MUITO.duplicate()
	jogo.virar_castelo()
	sv.salvar()
	jogo.novo_jogo()
	jogo.relogio_teste = T0 + 10
	var abriu: bool = sv.carregar()
	var na_obra: int = jogo.nivel_castelo()
	jogo.relogio_teste = T0 + TEMPO
	if not abriu or jogo.recursos != DEPOIS_DE_VIRAR or jogo.contar("torre_comando") != 1 or not jogo.fogueira().is_empty() \
			or na_obra != 0 or jogo.nivel_castelo() != 1:
		p.append("meio da obra: abriu %s, recursos %s, torres %d, nivel %d e %d" % [abriu, jogo.recursos, jogo.contar("torre_comando"), na_obra, jogo.nivel_castelo()])
	sv.bloqueado = false
	# v12 com vila (castelo e torre): abre igual
	_novo(jogo)
	jogo.fundar_com_castelo = true
	jogo.fundar(CENTRO, PORTAO)
	jogo.fundar_com_castelo = false
	var com_vila: Dictionary = jogo.exportar_estado()
	var v12 := com_vila.duplicate(true)
	v12["versao"] = 12
	_gravar(v12)
	jogo.novo_jogo()
	if not sv.carregar() or _sem_l1(jogo.exportar_estado()) != _sem_l1(com_vila) or jogo.contar("castelo") != 1:
		p.append("v12 com vila: abriu %s, %d construcoes" % [sv.estado_carga, jogo.construcoes.size()])
	sv.bloqueado = false
	# v12 sem vila: mantem os recursos
	_novo(jogo)
	jogo.recursos = POUCO.duplicate()
	var sem_vila: Dictionary = jogo.exportar_estado()
	sem_vila["versao"] = 12
	_gravar(sem_vila)
	jogo.novo_jogo()
	if not sv.carregar() or jogo.recursos != POUCO or jogo.vila_fundada():
		p.append("v12 sem vila: recursos %s, vila %s" % [jogo.recursos, jogo.vila])
	sv.bloqueado = false
	return p


## Lote L1: a foto sem a mochila e o senhor (a v12 convertida ganha o machado velho e fica sem senhor).
func _sem_l1(d: Dictionary) -> Dictionary:
	var c := d.duplicate(true)
	c.erase("inventario")
	c.erase("senhor")
	return c


func _save() -> void:
	var p := _erros_save(save)
	r.checar("F2 e: save v13: a fogueira grava e volta; no meio da obra reabre com a torre e sem cobrar de novo; v12 com vila abre igual; v12 sem vila mantem os recursos; fogueira fora do meio recusa",
		p.is_empty(), str(p))
	var copias := [
		["const VERSAO_MUNDO := 14", "const VERSAO_MUNDO := 12", "fogueira no save", "o save continua v12"],
		["\t\tif c is Dictionary and c.get(\"tipo\") == Jogo.TIPO_FOGUEIRA and _casa(c.get(\"casa\")):", "\t\tif false:", "fogueira no save", "a vila com fogueira e recusada"],
		["\t\t\treturn Vector2i(int(c.casa[0]), int(c.casa[1])) == canto_fogueira", "\t\t\treturn true", "fora do lugar", "aceita a fogueira em qualquer lugar"],
	]
	for c in copias:
		var s := _copia(SAVE, c[0], c[1])
		var quebrou := false
		if s != null:
			var sv: Node = s.new()
			sv.caminho = save.caminho
			quebrou = _erros_save(sv).any(func(x): return x.begins_with(c[2]))
			sv.free()
		r.checar("F2 copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- f) fixa

func _erros_fixa(j: Node) -> Array:
	_novo(j)
	j.fundar(CENTRO, PORTAO)
	var p := []
	var f: DadosConstrucao = load(FICHA)
	if f == null or f.movivel or f.removivel or f.construivel or f.maximo_por_base != 1 or f.tamanho != Vector2i(2, 2):
		p.append("ficha: a fogueira se move, se vende ou vai para a loja")
	var c: Dictionary = j.fogueira()
	if not j.remover_construcao(c).is_empty() or j.fogueira().is_empty():
		p.append("vender: a fogueira foi vendida")
	if j.limpar_terreno(FOGUEIRA_EM, "Fogueira") != 0:
		p.append("limpar: a fogueira foi limpa")
	return p


func _fixa() -> void:
	_com_copias_jogo("F2 f: a fogueira nao se move, nao se vende, nao se limpa e nao vai para a loja",
		_erros_fixa, [
			["\tif f == null or not f.removivel:\n\t\treturn {}\n\tconstrucoes.erase(c)", "\tif f == null:\n\t\treturn {}\n\tconstrucoes.erase(c)", "vender", "qualquer construcao se vende"],
		])


# ---------------------------------------------------------------- g) a chave dos testes antigos

## Arquivos .gd fora de testes/ (e das pastas que nao vao no jogo): caminho -> texto.
func _scripts_do_jogo(pasta: String, saida: Dictionary) -> void:
	for sub in DirAccess.get_directories_at(pasta):
		var c := pasta.path_join(sub)
		if c in ["res://testes", "res://.godot", "res://assets/_preview", "res://builds"]:
			continue
		_scripts_do_jogo(c, saida)
	for arq in DirAccess.get_files_at(pasta):
		if arq.get_extension() == "gd":
			saida[pasta.path_join(arq)] = FileAccess.get_file_as_string(pasta.path_join(arq))


## Problemas da chave: o Jogo "j" novo (sem _novo) com ela ligada, ou algum script do jogo
## em "scripts" que a liga.
func _erros_chave(j: Node, scripts: Dictionary) -> Array:
	var p := []
	if j.fundar_com_castelo:
		p.append("nasce: fundar_com_castelo nasce ligada")
	for caminho in scripts:
		if "fundar_com_castelo = " in scripts[caminho]:
			p.append("liga: %s liga fundar_com_castelo" % caminho)
	return p


func _chave() -> void:
	var scripts := {}
	_scripts_do_jogo("res://", scripts)
	var j: Node = load(JOGO).new()
	var p := _erros_chave(j, scripts)
	j.free()
	r.checar("F2 g: fundar_com_castelo nasce desligada e nenhum script fora de testes/ a liga (%d scripts)" % scripts.size(),
		p.is_empty() and scripts.has(JOGO), str(p))
	var s := _copia(JOGO, "var fundar_com_castelo := false", "var fundar_com_castelo := true")
	var quebrou := false
	if s != null:
		var jc: Node = s.new()
		quebrou = _erros_chave(jc, scripts).any(func(x): return x.begins_with("nasce"))
		jc.free()
	r.checar("F2 copia quebrada (a chave nasce ligada): o teste REPROVA", quebrou)
	var ligando := scripts.duplicate()
	var mundo := "res://mundo/mapa_mundo.gd"
	ligando[mundo] = str(ligando.get(mundo, "")) + "\n\nfunc _ligar() -> void:\n\tJogo.fundar_com_castelo = true\n"
	var j2: Node = load(JOGO).new()
	r.checar("F2 copia quebrada (um script do jogo liga a chave): o teste REPROVA",
		_erros_chave(j2, ligando).any(func(x): return x.begins_with("liga")))
	j2.free()
