extends RefCounted
## Testes do lote M5b do mundo grande: o gerador de 192x192 (mundo/mundo_grande.gd) e as
## regras de fundar (mundo/fundacao.gd). So dados, sem cena. Cada regra com copia quebrada
## que reprova:
## - mesma semente = mesmo mundo; sementes diferentes = mundos diferentes;
## - mar nos 4 lados, sem fosso nem ponte; pedacos de 16x16 que remontam o mundo;
## - corrupcao: limpo ate 20 casas do centro, forte de 64 em diante;
## - o heroi nasce numa casa andavel da faixa seca, com arvores e pedras perto;
## - "redondo": toda casa andavel se liga ao nascimento; nenhuma lagoa perto do centro;
## - fundar: 26x26 em terra seca, sem agua nem mar, fora da corrupcao forte, longe da borda;
##   arvore e pedra nao impedem; o motivo quando nao da;
## - toda semente tem lugar de fundar que o heroi alcanca andando;
## - a chave Jogo.MUNDO_GRANDE nasce ligada (lote M5h2): o save do mundo e a v12 (lote D1) e, com a chave
##   desligada (testes da base e da rua antigas), continua a v10.
## Chamado por rodar_testes.gd: rodar(r). Nao mexe na partida.

const Grande := preload("res://mundo/mundo_grande.gd")
const Fundacao := preload("res://mundo/fundacao.gd")
const Gerador := preload("res://mundo/gerador_mundo.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const MapaBase := preload("res://base/mapa_base.gd")
const JogoScript := preload("res://autoload/jogo.gd")
const SaveScript := preload("res://autoload/save.gd")
const SEMENTES := [1, 2, 3, 7, 42, 99, 2026, 2027, 4096, 31337, 777777, 123456789,
	-5, -2027, 2147483647, 5000000000]
const SEMENTES_TABELA := [2027, -5, 31337]  ## onde a busca rapida e conferida casa a casa
const PASSO_TABELA := 7
## Teto do tempo de gerar no PC (provisorio, o mesmo do mundo 12x12 do lote M1).
const TETO_MS := 2500.0
## Numeros decididos, escritos a mao (e nao lidos do gerador): trocar uma constante reprova.
const MAR := 3
const LIMPO := 20.0
const FORTE := 64.0
const FORTE_FIM := 70.0  ## a borda irregular do forte vai de 64 a 70
const SEM_LAGOA := 30
const NASCE_ATE := 14.0
const PERTO := 12.0
const ARVORES := 6
const PEDRAS := 3
## Retrato de duas sementes: [resumo, centro seco, nascimento]. Mudou sem querer = reprova.
## Mudou de proposito = trocar aqui e dizer no CHANGELOG (depois do M5h, mundo salvo muda junto).
const RETRATO := {
	2027: ["de7aea4d48e0f2f8", Vector2i(96, 105), Vector2i(106, 104)],
	5000000000: ["30ba2dd665dc70eb", Vector2i(73, 91), Vector2i(81, 97)],
}
const LADO_TESTE := 64  ## mundos feitos a mao para as regras de fundar

var r
var _mundos := {}  ## semente -> dados (gerado uma vez por semente)


func rodar(executor) -> void:
	r = executor
	_chave_e_save()
	_mesma_semente()
	_corrupcao_regra()
	_por_semente()
	_pedacos()
	_garantir_perto()
	_area_da_vila()
	_regras_fundar()
	_lugar_mais_perto()
	_tabela_igual_ao_motivo()
	_lagoa_longe_do_centro_copia()
	_custo()


func _copia(arquivo: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(arquivo)
	if not de in fonte:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


func _mundo(semente: int) -> RefCounted:
	if not _mundos.has(semente):
		_mundos[semente] = Grande.gerar(semente)
	return _mundos[semente]


## Mundo pequeno feito a mao: tudo terra, nivel 0, sem mar e sem objetos.
static func _mundo_a_mao(lado := LADO_TESTE, mar := 0) -> RefCounted:
	var d: RefCounted = Dados.new(1, lado)
	d.borda_mar = mar
	for y in lado:
		for x in lado:
			var no_mar := x < mar or y < mar or x >= lado - mar or y >= lado - mar
			d.chao[y * lado + x] = Dados.AGUA if no_mar else Dados.TERRA
	return d


static func _por(d: RefCounted, casa: Vector2i, chao := -1, nivel := -1, objeto := -1) -> void:
	var i: int = d.indice(casa)
	if chao >= 0:
		d.chao[i] = chao
	if nivel >= 0:
		d.nivel[i] = nivel
	if objeto >= 0:
		d.objeto[i] = objeto


# ---------------------------------------------------------------- chave e save

func _chave_e_save() -> void:
	r.checar("mundo grande: a chave Jogo.MUNDO_GRANDE nasce ligada (M5h2); o save do mundo e a v12 (D1; a primeira do mundo foi a v11) e o da chave desligada continua a v10",
		JogoScript.MUNDO_GRANDE == true and SaveScript.VERSAO_MUNDO == 12 and SaveScript.VERSAO_PRIMEIRO_MUNDO == 11
		and SaveScript.VERSAO == 10)


# ---------------------------------------------------------------- mesma semente

func _mesma_semente() -> void:
	var a: RefCounted = _mundo(2027)
	var b: RefCounted = Grande.gerar(2027)
	r.checar("mundo grande, semente 2027: igual nas duas vezes (chao, corrupcao, objetos, centro e nascimento)",
		a.resumo() == b.resumo() and a.chao == b.chao and a.nivel == b.nivel and a.objeto == b.objeto
		and a.origem_corrupcao == b.origem_corrupcao and a.nascimento == b.nascimento,
		"%s / %s" % [a.resumo(), b.resumo()])
	var resumos := {}
	var nascimentos := {}
	for s in SEMENTES:
		resumos[_mundo(s).resumo()] = true
		nascimentos[_mundo(s).nascimento] = true
	r.checar("mundo grande: %d sementes diferentes dao %d mundos diferentes (inclusive negativas e acima de 2^32), com o heroi nascendo em lugares diferentes" % [SEMENTES.size(), SEMENTES.size()],
		resumos.size() == SEMENTES.size() and nascimentos.size() > 1, "%d mundos, %d nascimentos" % [resumos.size(), nascimentos.size()])
	for x in RETRATO:
		var d: RefCounted = _mundo(x)
		r.checar("mundo grande, semente %d: o mesmo mundo gravado no teste (nada mudou sem querer)" % x,
			d.resumo() == RETRATO[x][0] and d.origem_corrupcao == RETRATO[x][1] and d.nascimento == RETRATO[x][2],
			"%s %s %s" % [d.resumo(), d.origem_corrupcao, d.nascimento])
	# o resumo leva o numero da semente junto: aqui compara so as casas (5000000000 e 705032704
	# tem os mesmos 32 bits baixos)
	var g: RefCounted = _mundo(5000000000)
	var h: RefCounted = Grande.gerar(705032704)
	r.checar("mundo grande: sementes com os mesmos 32 bits baixos dao mundos diferentes (chao, corrupcao e objetos)",
		g.chao != h.chao and g.nivel != h.nivel and g.objeto != h.objeto)
	var s := _copia("res://mundo/mundo_grande.gd", "	var rng := Gerador._sorteio(semente, ETAPA_CENTRO)\n",
		"	var rng := RandomNumberGenerator.new()\n	rng.randomize()\n")
	r.checar("copia quebrada (centro sorteado sem a semente): o teste do mesmo mundo REPROVA",
		s != null and (s.gerar(2027).resumo() != a.resumo() or s.gerar(2027).resumo() != a.resumo()))


# ---------------------------------------------------------------- corrupcao

func _corrupcao_regra() -> void:
	r.checar("corrupcao: ate %d casas do centro e sempre limpa, antes de %d nunca forte, depois de %d sempre forte (qualquer ruido)" % [int(LIMPO), int(FORTE), int(FORTE_FIM)],
		Grande.nivel_corrupcao(0.0, 0.0) == 0 and Grande.nivel_corrupcao(Grande.RAIO_LIMPO, 0.0) == 0
		and Grande.nivel_corrupcao(Grande.RAIO_LIMPO, 1.0) == 0 and Grande.nivel_corrupcao(Grande.RAIO_LIMPO + 0.5, 0.0) == 1
		and Grande.nivel_corrupcao(40.0, 0.5) == 1 and Grande.nivel_corrupcao(Grande.RAIO_FORTE - 0.1, 1.0) == 1
		and Grande.nivel_corrupcao(Grande.RAIO_FORTE - 0.1, 0.0) == 1 and Grande.nivel_corrupcao(Grande.RAIO_FORTE, 0.0) == 2
		and Grande.nivel_corrupcao(Grande.RAIO_FORTE + Grande.IRREGULAR_FORTE, 1.0) == 2 and Grande.nivel_corrupcao(150.0, 0.3) == 2)
	var s := _copia("res://mundo/mundo_grande.gd", "	if distancia <= RAIO_LIMPO + ruido * IRREGULAR_LIMPO:\n",
		"	if distancia <= ruido * IRREGULAR_LIMPO:\n")
	r.checar("copia quebrada (sem o raio limpo): o teste da faixa limpa REPROVA",
		s != null and s.nivel_corrupcao(10.0, 0.0) != 0)
	var s2 := _copia("res://mundo/mundo_grande.gd", "	if distancia < RAIO_FORTE + ruido * IRREGULAR_FORTE:\n",
		"	if true:\n")
	r.checar("copia quebrada (sem a corrupcao forte): o teste do forte REPROVA",
		s2 != null and s2.nivel_corrupcao(100.0, 0.0) != 2)


# ---------------------------------------------------------------- regras em cada semente

## Problemas de um mundo gerado (lista vazia = tudo certo), por regra.
func _problemas(d: RefCounted) -> Dictionary:
	var p := {"tamanho": [], "mar": [], "limpo": [], "forte": [], "nascimento": [], "recursos": [],
		"redondo": [], "objetos": [], "lagoa": [], "fundar": [], "centro": [], "caminho": []}
	var lado: int = d.tamanho
	if lado != 192 or d.pedacos_de_lado() != 12 or not d.casas_ponte.is_empty() or d.borda_mar != MAR:
		p.tamanho.append([lado, d.pedacos_de_lado(), d.casas_ponte.size(), d.borda_mar])
	var centro: Vector2i = d.origem_corrupcao
	var sem_lagoa := Rect2i(centro - Vector2i.ONE * SEM_LAGOA, Vector2i.ONE * (2 * SEM_LAGOA + 1))
	var colunas := {}  # x com caminho
	var vistas := Gerador.alcancaveis(d)  # a partir do centro (d.chegada)
	for y in lado:
		for x in lado:
			var c := Vector2i(x, y)
			var t: int = d.chao_em(c)
			var dist := Vector2(c).distance_to(Vector2(centro))
			if ((x < MAR or y < MAR or x >= lado - MAR or y >= lado - MAR) and t != Dados.AGUA) or t == Dados.FOSSO:
				p.mar.append(c)
			if dist <= LIMPO and d.nivel_em(c) != 0:
				p.limpo.append(c)
			if (dist >= FORTE_FIM and d.nivel_em(c) != 2) \
					or (dist < FORTE and d.nivel_em(c) == 2):
				p.forte.append(c)
			if t == Dados.CAMINHO:
				colunas[x] = true
			if d.andavel(c) and not vistas.has(c):
				p.redondo.append(c)
			if sem_lagoa.has_point(c) and t == Dados.AGUA:
				p.lagoa.append(c)
			if d.objeto_em(c) != Dados.NADA:
				if t != Dados.TERRA or Gerador._tem_vizinho(d, c):
					p.objetos.append(c)
	var n: Vector2i = d.nascimento
	if not d.andavel(n) or d.nivel_em(n) != 0 or Vector2(n).distance_to(Vector2(centro)) > NASCE_ATE \
			or not vistas.has(n) or Grande._objeto_perto(d, n, 1):
		p.nascimento.append(n)
	if colunas.size() != lado - 2 * MAR:
		p.caminho.append(colunas.size())
	var arv := 0
	var ped := 0
	for y in range(n.y - int(PERTO), n.y + int(PERTO) + 1):
		for x in range(n.x - int(PERTO), n.x + int(PERTO) + 1):
			if Vector2(x, y).distance_to(Vector2(n)) <= PERTO:
				arv += int(d.objeto_em(Vector2i(x, y)) == Dados.ARVORE)
				ped += int(d.objeto_em(Vector2i(x, y)) == Dados.PEDRA)
	if arv < ARVORES or ped < PEDRAS:
		p.recursos.append([arv, ped])
	var lugar := Fundacao.lugar_mais_perto(d, n)
	if lugar == Fundacao.NENHUM or Fundacao.motivo_nao_funda(d, lugar) != "" or not vistas.has(lugar):
		p.fundar.append([lugar, Fundacao.motivo_nao_funda(d, lugar) if lugar != Fundacao.NENHUM else "nenhum"])
	if not Fundacao.pode_fundar(d, centro):
		p.centro.append(Fundacao.motivo_nao_funda(d, centro))
	return p


func _por_semente() -> void:
	var ruins := {}
	for s in SEMENTES:
		var p := _problemas(_mundo(s))
		for regra in p:
			if not p[regra].is_empty():
				if not ruins.has(regra):
					ruins[regra] = []
				ruins[regra].append("%d: %s" % [s, str(p[regra].slice(0, 3))])
	var textos := {
		"tamanho": "192x192 casas, 12x12 pedacos de 16x16, sem ponte",
		"mar": "mar nos 4 lados (%d casas) e so la; sem fosso" % Grande.BORDA_MAR,
		"limpo": "terra limpa (nivel 0) ate %d casas do centro seco" % int(Grande.RAIO_LIMPO),
		"forte": "corrupcao forte (nivel 2) nunca antes de %d casas do centro e sempre de %d em diante" % [int(Grande.RAIO_FORTE), int(Grande.RAIO_FORTE + Grande.IRREGULAR_FORTE)],
		"nascimento": "o heroi nasce numa casa andavel da faixa seca, a ate %d casas do centro" % Grande.RAIO_NASCIMENTO,
		"recursos": "%d arvores e %d pedras a ate %d casas do nascimento" % [Grande.MIN_ARVORES_PERTO, Grande.MIN_PEDRAS_PERTO, Grande.RAIO_RECURSOS],
		"redondo": "toda casa andavel se liga ao centro e ao nascimento (nenhuma area fechada)",
		"objetos": "arvores e pedras so na terra, sem encostar uma na outra",
		"lagoa": "nenhuma lagoa a ate %d casas do centro" % Grande.RAIO_SEM_LAGOA,
		"fundar": "tem lugar de fundar que o heroi alcanca andando do nascimento",
		"centro": "o centro seco sempre serve para fundar",
		"caminho": "o caminho vai de mar a mar, sem buraco",
	}
	for regra in textos:
		r.checar("mundo grande, %d sementes: %s" % [SEMENTES.size(), textos[regra]],
			not ruins.has(regra), str(ruins.get(regra, "")))


# ---------------------------------------------------------------- pedacos

func _pedacos() -> void:
	var d: RefCounted = _mundo(2027)
	var lado := Dados.LADO_PEDACO
	var ok := true
	for py in d.pedacos_de_lado():
		for px in d.pedacos_de_lado():
			var p: Dictionary = d.pedaco(Vector2i(px, py))
			for i in lado * lado:
				var c: Vector2i = p.canto + Vector2i(i % lado, i / lado)
				if p.chao[i] != d.chao_em(c) or p.nivel[i] != d.nivel_em(c) or p.objeto[i] != d.objeto_em(c):
					ok = false
	r.checar("mundo grande: os 144 pedacos de 16x16 remontam o mundo inteiro", ok)


# ---------------------------------------------------------------- arvores e pedras perto

func _garantir_perto() -> void:
	var d := _mundo_a_mao()
	d.origem_corrupcao = Vector2i(32, 32)
	d.nascimento = Vector2i(32, 32)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pos_a := Grande.garantir_perto(d, rng, Dados.ARVORE, Grande.MIN_ARVORES_PERTO)
	var pos_p := Grande.garantir_perto(d, rng, Dados.PEDRA, Grande.MIN_PEDRAS_PERTO)
	var de_novo := Grande.garantir_perto(d, rng, Dados.ARVORE, Grande.MIN_ARVORES_PERTO)
	var livre := true
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if d.objeto_em(d.nascimento + Vector2i(dx, dy)) != Dados.NADA:
				livre = false
	r.checar("mundo sem nada perto do nascimento ganha %d arvores e %d pedras perto dele, sem cobrir o nascimento (e nao poe mais se ja tem)" % [Grande.MIN_ARVORES_PERTO, Grande.MIN_PEDRAS_PERTO],
		pos_a == Grande.MIN_ARVORES_PERTO and pos_p == Grande.MIN_PEDRAS_PERTO and de_novo == 0 and livre
		and Grande.contar_perto(d, Dados.ARVORE) == Grande.MIN_ARVORES_PERTO
		and Grande.contar_perto(d, Dados.PEDRA) == Grande.MIN_PEDRAS_PERTO,
		"%d %d %d" % [pos_a, pos_p, de_novo])
	var s := _copia("res://mundo/mundo_grande.gd", "	while postos < faltam and tentativas < TENTATIVAS_RECURSO:\n",
		"	while false:\n")
	var d2 := _mundo_a_mao()
	d2.origem_corrupcao = Vector2i(32, 32)
	d2.nascimento = Vector2i(32, 32)
	r.checar("copia quebrada (sem o laco que garante as arvores): o teste das arvores perto REPROVA",
		s != null and s.garantir_perto(d2, rng, Dados.ARVORE, Grande.MIN_ARVORES_PERTO) < Grande.MIN_ARVORES_PERTO)


# ---------------------------------------------------------------- area de fundar

func _area_da_vila() -> void:
	var c := Vector2i(90, 70)
	var a := Fundacao.area(c)
	var base := Rect2i(MapaBase.no_centro_em(Vector2i.ONE * MapaBase.INICIO_BASE, c), Vector2i.ONE * MapaBase.TAMANHO_BASE)
	r.checar("fundar confere 26x26: a base 24x24 da vila com aquele centro (a mesma do mapa_base) mais o anel de 1 casa",
		a.size == Vector2i(26, 26) and a.grow(-1) == base and Fundacao.LADO == 26, "%s %s" % [a, base])


# ---------------------------------------------------------------- regras de fundar

func _regras_fundar() -> void:
	var c := Vector2i(32, 32)
	var a := Fundacao.area(c)
	var d := _mundo_a_mao()
	r.checar("fundar: terra seca, limpa e longe da borda serve (motivo vazio)",
		Fundacao.motivo_nao_funda(d, c) == "" and Fundacao.pode_fundar(d, c))
	for k in [c, a.position, a.end - Vector2i.ONE, c + Vector2i(5, -7)]:
		_por(d, k, -1, -1, Dados.ARVORE if k != a.position else Dados.PEDRA)
	_por(d, c + Vector2i(1, 1), Dados.CAMINHO)
	_por(d, c + Vector2i(-4, 2), -1, 1)
	r.checar("fundar: arvore, pedra, caminho e corrupcao de transicao (nivel 1) nao impedem",
		Fundacao.motivo_nao_funda(d, c) == "", Fundacao.motivo_nao_funda(d, c))

	var agua := _mundo_a_mao()
	_por(agua, a.position, Dados.AGUA)
	var agua_fora := _mundo_a_mao()
	_por(agua_fora, a.position - Vector2i(1, 0), Dados.AGUA)
	var fosso := _mundo_a_mao()
	_por(fosso, a.end - Vector2i.ONE, Dados.FOSSO)
	r.checar("fundar: lagoa no canto do 26x26 ou fosso na ultima casa impede (\"%s\"); lagoa logo fora nao" % Fundacao.MOTIVO_AGUA,
		Fundacao.motivo_nao_funda(agua, c) == Fundacao.MOTIVO_AGUA and Fundacao.motivo_nao_funda(fosso, c) == Fundacao.MOTIVO_AGUA
		and Fundacao.motivo_nao_funda(agua_fora, c) == "")

	var mar := _mundo_a_mao(LADO_TESTE, 3)
	r.checar("fundar: o 26x26 pegando 1 casa do mar impede (\"%s\"); encostado no mar, sem pegar, serve" % Fundacao.MOTIVO_MAR,
		Fundacao.motivo_nao_funda(mar, Vector2i(15, 32)) == Fundacao.MOTIVO_MAR
		and Fundacao.motivo_nao_funda(mar, Vector2i(49, 32)) == Fundacao.MOTIVO_MAR
		and Fundacao.motivo_nao_funda(mar, Vector2i(32, 49)) == Fundacao.MOTIVO_MAR
		and Fundacao.motivo_nao_funda(mar, Vector2i(16, 32)) == "" and Fundacao.motivo_nao_funda(mar, Vector2i(48, 48)) == "")

	var forte := _mundo_a_mao()
	_por(forte, a.end - Vector2i.ONE, -1, 2)
	var forte_fora := _mundo_a_mao()
	_por(forte_fora, a.end, -1, 2)
	r.checar("fundar: corrupcao forte na ultima casa do 26x26 impede (\"%s\"); logo fora nao" % Fundacao.MOTIVO_CORRUPCAO,
		Fundacao.motivo_nao_funda(forte, c) == Fundacao.MOTIVO_CORRUPCAO and Fundacao.motivo_nao_funda(forte_fora, c) == "")

	var borda := _mundo_a_mao()
	r.checar("fundar: o 26x26 encostando na borda do mundo (primeira ou ultima casa) impede (\"%s\"); uma casa para dentro serve" % Fundacao.MOTIVO_BORDA,
		Fundacao.motivo_nao_funda(borda, Vector2i(13, 32)) == Fundacao.MOTIVO_BORDA
		and Fundacao.motivo_nao_funda(borda, Vector2i(32, 13)) == Fundacao.MOTIVO_BORDA
		and Fundacao.motivo_nao_funda(borda, Vector2i(51, 32)) == Fundacao.MOTIVO_BORDA
		and Fundacao.motivo_nao_funda(borda, Vector2i(32, 51)) == Fundacao.MOTIVO_BORDA
		and Fundacao.motivo_nao_funda(borda, Vector2i(-40, 200)) == Fundacao.MOTIVO_BORDA
		and Fundacao.motivo_nao_funda(borda, Vector2i(14, 14)) == "" and Fundacao.motivo_nao_funda(borda, Vector2i(50, 50)) == "")

	var tudo := _mundo_a_mao(LADO_TESTE, 3)
	_por(tudo, a.position, Dados.AGUA)
	_por(tudo, c, -1, 2)
	r.checar("fundar: com varios problemas o motivo segue a ordem borda, mar, agua, corrupcao",
		Fundacao.motivo_nao_funda(tudo, c) == Fundacao.MOTIVO_AGUA
		and Fundacao.motivo_nao_funda(tudo, Vector2i(15, 32)) == Fundacao.MOTIVO_MAR
		and Fundacao.motivo_nao_funda(tudo, Vector2i(2, 32)) == Fundacao.MOTIVO_BORDA)

	var sa := _copia("res://mundo/fundacao.gd", "			if not mundo.em_terra(c):\n", "			if false:\n")
	r.checar("copia quebrada (fundar aceitando agua): o teste da lagoa REPROVA",
		sa != null and sa.motivo_nao_funda(agua, c) != Fundacao.MOTIVO_AGUA)
	var sc := _copia("res://mundo/fundacao.gd", "			elif mundo.nivel_em(c) >= NIVEL_FORTE:\n", "			elif false:\n")
	r.checar("copia quebrada (fundar ignorando a corrupcao forte): o teste da corrupcao REPROVA",
		sc != null and sc.motivo_nao_funda(forte, c) != Fundacao.MOTIVO_CORRUPCAO)
	var sb := _copia("res://mundo/fundacao.gd", "	return a.position.x < 1 or a.position.y < 1", "	return a.position.x < 0 or a.position.y < 0")
	r.checar("copia quebrada (fundar encostando na borda): o teste da borda REPROVA",
		sb != null and sb.motivo_nao_funda(borda, Vector2i(13, 32)) != Fundacao.MOTIVO_BORDA)


# ---------------------------------------------------------------- lugar mais perto

## Mundo partido por uma coluna de agua em x = 20: do lado esquerdo nao cabe a vila.
static func _mundo_partido() -> RefCounted:
	var d := _mundo_a_mao()
	for y in LADO_TESTE:
		_por(d, Vector2i(20, y), Dados.AGUA)
	return d


func _lugar_mais_perto() -> void:
	var d := _mundo_partido()
	var de_esq := Vector2i(5, 32)
	var de_dir := Vector2i(40, 30)
	var l_dir := Fundacao.lugar_mais_perto(d, de_dir)
	var l_perto := Fundacao.lugar_mais_perto(d, Vector2i(25, 32))
	r.checar("lugar de fundar: so do outro lado da agua = nenhum (o heroi nao chega andando)",
		Fundacao.lugar_mais_perto(d, de_esq) == Fundacao.NENHUM, str(Fundacao.lugar_mais_perto(d, de_esq)))
	r.checar("lugar de fundar: num lugar que ja serve e ele mesmo; perto da agua e o mais perto andando que serve",
		l_dir == de_dir and l_perto == Vector2i(34, 32) and Fundacao.pode_fundar(d, l_perto), "%s %s" % [l_dir, l_perto])
	var arv := _mundo_partido()
	_por(arv, Vector2i(26, 32), -1, -1, Dados.ARVORE)
	r.checar("lugar de fundar: partindo de cima de uma arvore (nao andavel) = nenhum",
		Fundacao.lugar_mais_perto(arv, Vector2i(26, 32)) == Fundacao.NENHUM)
	var s := _copia("res://mundo/fundacao.gd", "			if not vistas.has(v) and mundo.andavel(v):\n",
		"			if not vistas.has(v) and mundo.dentro(v):\n")
	r.checar("copia quebrada (procurando por cima da agua): o teste do heroi que nao chega REPROVA",
		s != null and s.lugar_mais_perto(d, de_esq) != Fundacao.NENHUM)


# ---------------------------------------------------------------- tabela = motivo

## A busca rapida (pela tabela) da a mesma resposta que motivo_nao_funda, casa a casa.
func _tabela_igual_ao_motivo() -> void:
	var difs := []
	var mao := _mundo_a_mao(LADO_TESTE, 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 6:
		_por(mao, Vector2i(rng.randi_range(0, LADO_TESTE - 1), rng.randi_range(0, LADO_TESTE - 1)), Dados.AGUA)
		_por(mao, Vector2i(rng.randi_range(0, LADO_TESTE - 1), rng.randi_range(0, LADO_TESTE - 1)), -1, 2)
	var mundos := [mao]
	for s in SEMENTES_TABELA:
		mundos.append(_mundo(s))
	for d in mundos:
		var t := Fundacao.tabela_ruins(d)
		var passo := 1 if d.tamanho == LADO_TESTE else PASSO_TABELA
		for y in range(0, d.tamanho, passo):
			for x in range(0, d.tamanho, passo):
				var c := Vector2i(x, y)
				if Fundacao.pode_pela_tabela(d, t, c) != Fundacao.pode_fundar(d, c):
					difs.append(c)
	r.checar("lugar de fundar: a busca rapida da a mesma resposta que o motivo em cada casa (mundo a mao e %d sementes)" % SEMENTES_TABELA.size(),
		difs.is_empty(), str(difs.slice(0, 5)))


# ---------------------------------------------------------------- lagoa longe do centro

func _lagoa_longe_do_centro_copia() -> void:
	var s := _copia("res://mundo/mundo_grande.gd", "	d.protegida = area_sem_lagoa(centro)\n", "	d.protegida = Rect2i()\n")
	var achou := false
	if s != null:
		for semente in [2027, 42, 7]:
			var d: RefCounted = s.gerar(semente)
			var a: Rect2i = Grande.area_sem_lagoa(d.origem_corrupcao)
			for y in range(a.position.y, a.end.y):
				for x in range(a.position.x, a.end.x):
					if d.chao_em(Vector2i(x, y)) == Dados.AGUA:
						achou = true
			if achou:
				break
	r.checar("copia quebrada (lagoas sem proteger o centro): o teste da lagoa perto do centro REPROVA", achou)


# ---------------------------------------------------------------- custo

func _custo() -> void:
	var t0 := Time.get_ticks_usec()
	var d: RefCounted = Grande.gerar(99)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	var lugar := Fundacao.lugar_mais_perto(d, d.nascimento)
	var ms_lugar := (Time.get_ticks_usec() - t0) / 1000.0
	r.checar("custo no PC: gerar o mundo grande (192x192) leva menos de %.0f ms" % TETO_MS, ms < TETO_MS, "%.1f ms" % ms)
	print("    (mundo grande: gerar %.1f ms; lugar de fundar %.1f ms em %s; consertos %d; resumo 2027 %s)"
		% [ms, ms_lugar, lugar, d.consertos, _mundo(2027).resumo()])
