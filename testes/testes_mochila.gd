extends RefCounted
## Testes do lote L1, parte 1: a mochila (inventario/itens.gd e Jogo.inventario), o estado do
## senhor da floresta no Jogo e o save v14. Os numeros decididos estao escritos a mao (nao lidos do
## codigo testado). Cada regra tem uma copia quebrada que tem que reprovar:
## a) o machado velho e ferramenta de machado, nao se vende, nao se perde no desmaio e e unico; a
##    arvore pede machado e a pedra pede picareta;
## b) dar_item: item que nao existe nao entra; o unico fica com 1; tem_ferramenta ve o machado;
## c) Novo jogo no mundo: mochila vazia e o senhor guiando desde o dia em que acordou;
## d) o senhor: guia 3 dias; no comeco do 4o dia se despede e da o machado; lote L1b: com ele
##    guiando nao funda (na despedida funda); longe dele no fim dos 3 dias, "partindo" sem o
##    machado; sair da tela:
##    despedida vira "foi", partindo vira "bilhete"; ler o bilhete da o machado; o relogio do dia
##    virando o dia confere sozinho;
## e) save v14: vai e volta igual; a v13 ganha o machado velho e fica sem senhor; valor estranho na
##    mochila ou no senhor se conserta sem recusar o save.
## So confere se compila no lote; quem roda e o qa.

const JOGO := "res://autoload/jogo.gd"
const SAVE := "res://autoload/save.gd"
const Itens := preload("res://inventario/itens.gd")

# numeros escritos a mao
const T0 := 1_800_000_000
const DIAS := 3
const VERSAO := 14
const MACHADO := "machado_velho"
const CENTRO := Vector2i(96, 96)
const PORTAO := Vector2i(96, 108)

var r
var jogo: Node
var save: Node


func rodar(executor, j: Node, s: Node) -> void:
	r = executor
	jogo = j
	save = s
	var relogio: int = jogo.relogio_teste
	var chave: bool = jogo.mundo_grande
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	for parte in [_itens, _dar, _novo_jogo, _senhor, _save]:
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
	jogo.relogio_teste = relogio


# ---------------------------------------------------------------- ajudantes

func _sair() -> void:
	jogo.relogio_teste = T0
	jogo.mundo_grande = false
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
	j.novo_jogo()
	j.comecar_no_mundo()


func _gravar(d: Dictionary) -> void:
	var f := FileAccess.open(save.caminho, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()


func _no_disco() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	return d if d is Dictionary else {}


## Roda "erros" no Jogo de verdade e em cada copia quebrada do jogo.gd.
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
		r.checar("L1 copia quebrada (%s): o teste REPROVA" % c[3], quebrou)


# ---------------------------------------------------------------- a) itens

func _itens() -> void:
	r.checar("L1 a: o machado velho e o machado, nao se vende, nao se perde no desmaio e e unico",
		Itens.existe(MACHADO) and Itens.ferramenta(MACHADO) == "machado" and not Itens.pode_vender(MACHADO)
		and not Itens.perde_no_desmaio(MACHADO) and Itens.maximo(MACHADO) == 1 and Itens.nome(MACHADO) == "Machado velho")
	r.checar("L1 a: a arvore pede machado, a pedra pede picareta; a picareta existe (vem no proximo lote)",
		Itens.ferramenta_para("Árvore") == "machado" and Itens.ferramenta_para("Pedra") == "picareta"
		and Itens.ferramenta("picareta") == "picareta" and not Itens.existe("espada_de_pau"))


# ---------------------------------------------------------------- b) dar_item

func _erros_dar(j: Node) -> Array:
	_novo(j)
	var p := []
	if j.dar_item("espada_de_pau") != 0 or not j.inventario.is_empty():
		p.append("nao existe: entrou na mochila %s" % [j.inventario])
	if j.tem_ferramenta("machado"):
		p.append("sem machado: tem_ferramenta ja via o machado")
	var entrou: int = j.dar_item(MACHADO)
	var de_novo: int = j.dar_item(MACHADO, 5)
	if entrou != 1 or de_novo != 0 or j.quantidade_item(MACHADO) != 1:
		p.append("unico: entrou %d e %d, ficou %d (era 1, 0 e 1)" % [entrou, de_novo, j.quantidade_item(MACHADO)])
	if not j.tem_ferramenta("machado") or j.tem_ferramenta("picareta") or j.tem_ferramenta(""):
		p.append("ferramenta: machado %s, picareta %s" % [j.tem_ferramenta("machado"), j.tem_ferramenta("picareta")])
	return p


func _dar() -> void:
	_com_copias_jogo("L1 b: item que nao existe nao entra; o machado velho fica com 1; tem_ferramenta ve so o machado",
		_erros_dar, [
			["\tvar fica := mini(tinha + qtd, Itens.maximo(id))\n", "\tvar fica := tinha + qtd\n", "unico", "o unico passa de 1"],
			["\tif not Itens.existe(id) or qtd <= 0:\n", "\tif qtd <= 0:\n", "nao existe", "aceita item que nao existe"],
		])


# ---------------------------------------------------------------- c) Novo jogo

func _novo_jogo() -> void:
	jogo.mundo_grande = true
	jogo.relogio_teste = T0
	jogo.dar_item(MACHADO)
	jogo.dia = 5
	var recomecou: bool = save.apagar_e_recomecar()
	r.checar("L1 c: o Novo jogo no mundo comeca com a mochila vazia e o senhor guiando desde o dia 1",
		recomecou and jogo.inventario.is_empty() and jogo.senhor == {"estado": "guiando", "desde_dia": 1}
		and jogo.senhor_no_acampamento() and jogo.dia_com_senhor() == 1,
		"%s %s" % [jogo.inventario, jogo.senhor])
	var s := _copia(SAVE, "\t\tJogo.comecar_acampamento()  # lote L1: acorda no acampamento do senhor da floresta\n", "")
	var quebrou := false
	if s != null:
		var sv: Node = s.new()
		sv.caminho = save.caminho
		sv.apagar_e_recomecar()
		quebrou = jogo.senhor_no_acampamento() == false
		sv.free()
	r.checar("L1 copia quebrada (o Novo jogo sem o acampamento): o teste REPROVA", quebrou)
	jogo.mundo_grande = true
	jogo.novo_jogo()
	r.checar("L1 c: partida de teste (novo_jogo) nao tem senhor nem mochila", jogo.senhor.is_empty()
		and jogo.inventario.is_empty() and jogo.estado_senhor() == "foi" and not jogo.senhor_no_acampamento())


# ---------------------------------------------------------------- d) senhor

func _erros_senhor(j: Node) -> Array:
	var p := []
	# os 3 dias
	_novo(j)
	j.dia = 2
	j.comecar_acampamento()
	for d in [2, 3, 4]:
		j.dia = d
		if j.conferir_senhor() or j.estado_senhor() != "guiando" or j.tem_item(MACHADO):
			p.append("3 dias: no dia %d do relogio (dia %d do guia) ja se despediu" % [d, j.dia_com_senhor()])
	j.dia = 2 + DIAS
	j.senhor_perto = true  # lote L1b: so entrega o machado na mao com o heroi perto
	var foi: bool = j.conferir_senhor()
	if not foi or j.estado_senhor() != "despedida" or j.quantidade_item(MACHADO) != 1 or not j.senhor_no_acampamento():
		p.append("fim: %s, %s, machado %d" % [foi, j.estado_senhor(), j.quantidade_item(MACHADO)])
	if j.conferir_senhor() or j.quantidade_item(MACHADO) != 1:
		p.append("fim: se despediu duas vezes")
	j.senhor_saiu_da_tela()
	if j.estado_senhor() != "foi" or j.senhor_no_acampamento():
		p.append("sair da tela: na despedida ficou %s" % j.estado_senhor())
	# lote L1b: longe no fim dos 3 dias, ele vai sem entregar o machado ("partindo")
	_novo(j)
	j.comecar_acampamento()
	if j.senhor_perto:
		p.append("longe: o Novo jogo comeca com o heroi perto do senhor")
	j.dia = 1 + DIAS
	var foi_longe: bool = j.conferir_senhor()
	if not foi_longe or j.estado_senhor() != "partindo" or j.tem_item(MACHADO) or not j.senhor_no_acampamento():
		p.append("longe: %s, ficou %s, machado %s" % [foi_longe, j.estado_senhor(), j.tem_item(MACHADO)])
	# o relogio virando o dia confere sozinho
	_novo(j)
	j.comecar_acampamento()
	j.senhor_perto = true
	j.dia = DIAS
	j.hora_do_dia = j.DURACAO_DIA_TOTAL - 0.1
	j.avancar_relogio(0.2)
	if j.dia != DIAS + 1 or j.estado_senhor() != "despedida" or not j.tem_item(MACHADO):
		p.append("relogio: no dia %d o senhor esta %s, machado %s" % [j.dia, j.estado_senhor(), j.tem_item(MACHADO)])
	# lote L1b: com o senhor guiando nao funda; na despedida funda
	_novo(j)
	j.comecar_acampamento()
	if j.fundar(CENTRO, PORTAO) or j.vila_fundada() or j.estado_senhor() != "guiando" or not j.senhor_segura_a_vila():
		p.append("fundar antes: fundou com o senhor guiando (ficou %s)" % j.estado_senhor())
	j.senhor["estado"] = "despedida"
	if j.senhor_segura_a_vila() or not j.fundar(CENTRO, PORTAO):
		return p + ["fundar: nao fundou na despedida"]
	if j.estado_senhor() != "despedida":
		p.append("fundar: na despedida o senhor ficou %s" % j.estado_senhor())
	# "partindo": some ao sair da tela e deixa o bilhete
	_novo(j)
	j.comecar_acampamento()
	j.senhor["estado"] = "partindo"
	if j.tem_item(MACHADO) or not j.senhor_no_acampamento():
		p.append("partindo: machado %s, no acampamento %s" % [j.tem_item(MACHADO), j.senhor_no_acampamento()])
	j.dia = 1 + DIAS
	if j.conferir_senhor() or j.tem_item(MACHADO):
		p.append("fundar antes: partindo ainda se despediu no fim dos 3 dias")
	if j.ler_bilhete():
		p.append("bilhete: leu antes de o senhor sumir")
	j.senhor_saiu_da_tela()
	if j.estado_senhor() != "bilhete" or j.senhor_no_acampamento() or j.tem_item(MACHADO):
		p.append("bilhete: ao sair da tela ficou %s, machado %s" % [j.estado_senhor(), j.tem_item(MACHADO)])
	var leu: bool = j.ler_bilhete()
	if not leu or j.estado_senhor() != "foi" or j.quantidade_item(MACHADO) != 1 or j.ler_bilhete():
		p.append("bilhete: leu %s, ficou %s, machado %d" % [leu, j.estado_senhor(), j.quantidade_item(MACHADO)])
	return p


func _senhor() -> void:
	_com_copias_jogo("L1 d: o senhor guia 3 dias e da o machado no 4o; com ele guiando nao funda (L1b); partindo: some ao sair da tela e deixa o bilhete, que da o machado",
		_erros_senhor, [
			["const DIAS_DO_SENHOR := 3\n", "const DIAS_DO_SENHOR := 2\n", "3 dias", "guia so 2 dias"],
			["\tif senhor_perto:\n\t\tsenhor[\"estado\"] = SENHOR_DESPEDIDA\n", "\tif true:\n\t\tsenhor[\"estado\"] = SENHOR_DESPEDIDA\n", "longe", "entrega o machado de longe"],
			["\tsenhor_perto = false\n", "\tsenhor_perto = true\n", "longe", "o Novo jogo fica perto"],
			["\tif senhor_segura_a_vila():\n\t\treturn false  # lote L1b: nao funda enquanto o senhor guia\n", "", "fundar antes", "funda com o senhor guiando"],
			["\t\tconferir_senhor()  # lote L1: no fim dos 3 dias o senhor da o machado\n", "", "relogio", "o relogio nao confere o senhor"],
			["\tsenhor[\"estado\"] = SENHOR_FOI\n\tdar_item(Itens.MACHADO_VELHO)\n", "\tsenhor[\"estado\"] = SENHOR_FOI\n", "bilhete", "o bilhete nao da o machado"],
		])


# ---------------------------------------------------------------- e) save v14

func _erros_save(sv: Node) -> Array:
	var p := []
	# vai e volta igual
	_novo(jogo)
	jogo.dia = 2
	jogo.comecar_acampamento()
	jogo.dar_item(MACHADO)
	var antes: Dictionary = jogo.exportar_estado()
	sv.salvar()
	var versao: int = int(_no_disco().get("versao", 0))
	jogo.novo_jogo()
	if not sv.carregar() or jogo.exportar_estado() != antes or versao != VERSAO:
		p.append("v14: versao %d, abriu %s, mochila %s, senhor %s" % [versao, sv.estado_carga, jogo.inventario, jogo.senhor])
	sv.bloqueado = false
	# v13: ganha o machado e fica sem senhor
	_novo(jogo)
	var v13: Dictionary = jogo.exportar_estado()
	v13.erase("inventario")
	v13.erase("senhor")
	v13["versao"] = 13
	_gravar(v13)
	jogo.novo_jogo()
	if not sv.carregar() or jogo.inventario != {MACHADO: 1} or jogo.senhor_no_acampamento() or jogo.estado_senhor() != "foi":
		p.append("v13: abriu %s, mochila %s, senhor %s" % [sv.estado_carga, jogo.inventario, jogo.senhor])
	sv.bloqueado = false
	# valor estranho: conserta sem recusar
	var casos := [
		[{"inventario": {"espada_de_pau": 3, MACHADO: 7}, "senhor": {"estado": "dormindo", "desde_dia": 1}}, {MACHADO: 1}, {}],
		[{"inventario": [MACHADO], "senhor": "guiando"}, {}, {}],
		[{"inventario": {MACHADO: -2}, "senhor": {"estado": "guiando", "desde_dia": "x"}}, {}, {"estado": "guiando", "desde_dia": 4}],
		[{"inventario": {MACHADO: 0.5}, "senhor": {"estado": "bilhete", "desde_dia": 99}}, {}, {"estado": "bilhete", "desde_dia": 4}],
	]
	for c in casos:
		_novo(jogo)
		jogo.dia = 4
		var d: Dictionary = jogo.exportar_estado()
		d["versao"] = VERSAO
		d.merge(c[0], true)
		_gravar(d)
		jogo.novo_jogo()
		if not sv.carregar() or jogo.inventario != c[1] or jogo.senhor != c[2]:
			p.append("estranho %s: abriu %s, mochila %s, senhor %s" % [c[0], sv.estado_carga, jogo.inventario, jogo.senhor])
		sv.bloqueado = false
	return p


func _save() -> void:
	var p := _erros_save(save)
	r.checar("L1 e: save v14 vai e volta com a mochila e o senhor; a v13 ganha o machado velho e fica sem senhor; valor estranho se conserta",
		p.is_empty(), str(p))
	var copias := [
		["\t\td[\"inventario\"] = {Jogo.Itens.MACHADO_VELHO: 1}\n", "\t\td[\"inventario\"] = {}\n", "v13", "a v13 fica sem o machado"],
		["const VERSAO_MUNDO := 14", "const VERSAO_MUNDO := 13", "v14", "o save continua v13"],
		["\t\tlimpo[id] = int(minf(float(q), Jogo.Itens.maximo(id)))\n", "\t\tlimpo[id] = int(q)\n", "estranho", "a mochila aceita 7 machados velhos"],
	]
	for c in copias:
		var s := _copia(SAVE, c[0], c[1])
		var quebrou := false
		if s != null:
			var sv: Node = s.new()
			sv.caminho = save.caminho
			quebrou = _erros_save(sv).any(func(x): return x.begins_with(c[2]))
			sv.free()
		r.checar("L1 copia quebrada (%s): o teste REPROVA" % c[3], quebrou)
