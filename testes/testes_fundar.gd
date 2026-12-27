extends RefCounted
## Testes do lote M5e (mundo grande, atras da chave Jogo.mundo_grande): fundar a vila. Mundos
## feitos a mao (numeros escritos a mao) e o mundo da semente 2027; cada regra tem uma copia
## quebrada que reprova:
## - cada motivo de recusa (borda, mar, agua, corrupcao forte), pelas tabelas de somas, igual
##   ao motivo_nao_funda do M5b, e a previa mostrando o motivo;
## - portao: a ponta da cruz mais perto do caminho do mundo (fora da vila), com desempate;
## - passagem livre do portao ate o 14x14, num mundo cheio de arvores e em varias sementes;
## - confirmar duas vezes funda uma vez so; o saque vira ouro;
## - cancelar (botao e Voltar do Android) fecha a previa e o toque volta a atacar;
## - fundar na cena: castelo e torre barrando o passo, heroi numa casa livre e com caminho ate
##   o portao (nao preso), titulo "Rei", grava na hora; salvar e reabrir da a mesma vila;
## - o botao e a previa cabem em 1280x720 e 1600x720 sem cobrir joystick, vida e saque;
## - chave desligada: nada disso existe e o save e o de hoje.
## Abre o mundo fora do Telas (como os testes do M5d), com a base aberta por baixo.

const Fundacao := preload("res://mundo/fundacao.gd")
const Dados := preload("res://mundo/dados_mundo.gd")
const MundoGrande := preload("res://mundo/mundo_grande.gd")
const MapaBase := preload("res://base/mapa_base.gd")
const PreviaFundar := preload("res://fundar/previa_fundar.gd")
const Mira := preload("res://combate/mira.gd")
const Moeda := preload("res://inimigos/moeda.gd")
const VilaPronta := preload("res://testes/vila_pronta.gd")
const FUNDACAO := "res://mundo/fundacao.gd"
const JOGO := "res://autoload/jogo.gd"
const MUNDO := "res://mundo/mapa_mundo.gd"
const PREVIA := "res://fundar/previa_fundar.gd"
const CENA_MUNDO := "res://mundo/mundo.tscn"

# numeros escritos a mao
const SEMENTE := 2027
const NASCIMENTO_2027 := Vector2i(106, 104)  ## da para fundar onde o heroi nasce (M5b)
const PORTAO_2027 := Vector2i(118, 103)      ## ponta da direita da vila com centro (106, 104)
const SEMENTES_PASSAGEM := [2027, 7, 99, 31337]
const CASA_MAR_2027 := Vector2i(14, 100)     ## a area de 26x26 pega x = 1 e 2 (mar)
const CASA_BORDA_2027 := Vector2i(12, 100)   ## a area sai do mundo (x = -1)
const LADO_FEITO := 60                       ## mundo feito a mao: 60x60
const MAR_FEITO := 3                         ## com 3 casas de mar em volta
const CENTRO_FEITO := Vector2i(30, 30)
const BORDA_FEITO := Vector2i(13, 30)        ## area de 0 a 25: encosta na borda
const MAR_PERTO_FEITO := Vector2i(15, 30)    ## area de 2 a 27: pega x = 2 (mar)
const LAGOA_FEITO := Vector2i(30, 40)        ## dentro da area de (30, 30)
const ROXO_FEITO := Vector2i(25, 25)
# portao da vila com centro (30, 30): pontas da cruz no anel em volta do 24x24
const PONTA_DIREITA := Vector2i(42, 29)
const PONTA_BAIXO := Vector2i(29, 42)
const PONTA_ESQUERDA := Vector2i(17, 29)
const PONTA_CIMA := Vector2i(29, 17)
# mundo de 40x40 cheio de arvores na area da vila de centro (20, 20)
const LADO_MATA := 40
const CENTRO_MATA := Vector2i(20, 20)
const PORTAO_MATA := Vector2i(32, 19)
const LIMPAS_MATA := 202                     ## 14x14 = 196 + as 6 do portao (32..27, 19)
const CASTELO_EM := Vector2i(-2, -2)         ## canto do castelo a partir do centro
const TORRE_EM := Vector2i(3, 0)             ## torre de comando a partir do centro
const SAQUE := 23
const TETO_MS_MIL := 100.0                   ## 1000 conferencias da previa (PC), bem folgado
const TELAS := [Vector2i(1280, 720), Vector2i(1600, 720)]
const TELA := Vector2i(1280, 720)
const LADO_MINIMO_BOTAO := 80.0
const T0 := 1_800_000_000
const CONTRASTE_MINIMO := 4.5                ## texto legivel no fundo (WCAG AA)
const MARGEM_TEXTO := 16.0                   ## texto da previa: 16 px das bordas
const PE_CASTELO := Vector2(48, 112)         ## pe do castelo 4x4: centro do canto + (1,5 x 32, 3,5 x 32)
const PRESOS := [Vector2i(-2, 0), Vector2i(0, 1), Vector2i(3, 0)]  ## do centro: castelo (frente) e torre
const ANDOU := Vector2i(3, 2)                ## o heroi anda da casa do nascimento ate ela + isto
const ABERTURA_CERCA := Vector2i(12, 19)     ## unica abertura da cerca em volta do 14x14 da mata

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
	jogo.relogio_teste = T0
	var texto_save := FileAccess.get_file_as_string(save.caminho)
	for parte in [_motivos, _tabelas_do_mundo, _portao, _passagem, _passagem_cercada, _duas_vezes_e_saque, _chave_desligada]:
		parte.call()
		jogo.mundo_grande = false
	for parte in [_botoes_cabem, _previa, _previa_segue, _cancelar, _toque_cortado, _desmaio, _fundar_na_cena, _goblins_presos]:
		await parte.call()
		jogo.mundo_grande = false
	jogo.novo_jogo()
	if texto_save != "":
		var f := FileAccess.open(save.caminho, FileAccess.WRITE)
		f.store_string(texto_save)
		f.close()
	save.carregar()
	jogo.relogio_teste = relogio


# ---------------------------------------------------------------- ajudantes

func _copia(caminho: String, de: String, para: String) -> GDScript:
	var fonte := FileAccess.get_file_as_string(caminho)
	if fonte.count(de) != 1:
		return null
	var s := GDScript.new()
	s.source_code = fonte.replace(de, para)
	return s if s.reload() == OK else null


## Mundo feito a mao: lado x lado de terra seca, sem objetos, com "mar" casas de mar em volta.
func _mundo_feito(lado: int, mar := 0) -> RefCounted:
	var d: RefCounted = Dados.new(0, lado)
	d.borda_mar = mar
	for y in lado:
		for x in lado:
			if x < mar or y < mar or x >= lado - mar or y >= lado - mar:
				d.chao[d.indice(Vector2i(x, y))] = Dados.AGUA
	return d


## Partida nova do mundo (chave ligada, sem vila) na semente 2027, com o saque dado.
func _partida_no_mundo(saque := 0) -> void:
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	jogo.semente_mundo = SEMENTE
	jogo.saque_saida = saque


func _abrir(s: GDScript = null) -> Node:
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
	if m.previa != null:
		m.previa.atualizar()


## true se do portao se chega andando (4 lados, so por terra sem objeto ou casa limpa, dentro
## dos 26x26) ate o 14x14 da vila. Nos dados, sem cena.
func _chega(d: RefCounted, centro: Vector2i, portao: Vector2i, limpas: Array) -> bool:
	var limite := Fundacao.area(centro)
	var alvo := Fundacao.area_limpa(centro)
	var livre := func(c: Vector2i) -> bool:
		return limite.has_point(c) and d.em_terra(c) and (d.objeto_em(c) == Dados.NADA or c in limpas)
	if not livre.call(portao):
		return false
	var vistas := {portao: true}
	var fila: Array[Vector2i] = [portao]
	var i := 0
	while i < fila.size():
		var c: Vector2i = fila[i]
		i += 1
		if alvo.has_point(c):
			return true
		for l in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var v: Vector2i = c + l
			if not vistas.has(v) and livre.call(v):
				vistas[v] = true
				fila.append(v)
	return false


## O mesmo na cena: do heroi ate o portao pisando so onde o mapa deixa (castelo e torre barram).
func _heroi_chega_ao_portao(m: Node, portao: Vector2i) -> bool:
	var de: Vector2i = m.heroi.casa_de(m.heroi.pos_mapa)
	var c0 := Vector2i(int(jogo.vila.centro[0]), int(jogo.vila.centro[1]))
	var limite := Fundacao.area(c0)
	var vistas := {de: true}
	var fila: Array[Vector2i] = [de]
	var i := 0
	while i < fila.size():
		var c: Vector2i = fila[i]
		i += 1
		if c == portao:
			return true
		for l in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			var v: Vector2i = c + l
			if not vistas.has(v) and limite.has_point(v) and m.pode_andar(v):
				vistas[v] = true
				fila.append(v)
	return false


# ---------------------------------------------------------------- motivos de recusa

## [centro, motivo esperado] nos mundos feitos a mao (cada um com o seu defeito).
func _casos_motivo() -> Array:
	var limpo := _mundo_feito(LADO_FEITO, MAR_FEITO)
	var lagoa := _mundo_feito(LADO_FEITO, MAR_FEITO)
	lagoa.chao[lagoa.indice(LAGOA_FEITO)] = Dados.AGUA
	var roxo := _mundo_feito(LADO_FEITO, MAR_FEITO)
	roxo.nivel[roxo.indice(ROXO_FEITO)] = 2
	return [[limpo, CENTRO_FEITO, ""], [_mundo_feito(LADO_FEITO, MAR_FEITO), BORDA_FEITO, Fundacao.MOTIVO_BORDA],
		[_mundo_feito(LADO_FEITO, MAR_FEITO), MAR_PERTO_FEITO, Fundacao.MOTIVO_MAR],
		[lagoa, CENTRO_FEITO, Fundacao.MOTIVO_AGUA], [roxo, CENTRO_FEITO, Fundacao.MOTIVO_CORRUPCAO]]


## Casos em que a regra "f" (Fundacao ou uma copia) erra o motivo.
func _erros_motivo(f) -> Array:
	var erros := []
	for caso in _casos_motivo():
		var d: RefCounted = caso[0]
		d.tabelas_fundar = {}
		var m: String = f.motivo_pela_tabela(d, caso[1])
		if m != caso[2] or Fundacao.motivo_nao_funda(d, caso[1]) != caso[2]:
			erros.append("%s: %s" % [caso[1], m])
	return erros


func _motivos() -> void:
	var e := _erros_motivo(Fundacao)
	r.checar("fundar: cada motivo de recusa pelas tabelas de somas (borda, mar, agua, corrupcao forte) e igual ao do M5b; lugar bom da \"\"",
		e.is_empty(), str(e))
	var quebras := [
		["	if encosta_na_borda(mundo, centro):\n		return MOTIVO_BORDA\n	if mundo.tabelas_fundar.is_empty():",
			"	if mundo.tabelas_fundar.is_empty():"],
		["	if _soma(t.mar, l, a) > 0:\n		return MOTIVO_MAR\n", ""],
		["	if _soma(t.agua, l, a) > 0:\n		return MOTIVO_AGUA\n", ""],
		["	if _soma(t.forte, l, a) > 0:\n		return MOTIVO_CORRUPCAO\n", ""]]
	var reprovaram := 0
	for q in quebras:
		var s := _copia(FUNDACAO, q[0], q[1])
		if s and not _erros_motivo(s).is_empty():
			reprovaram += 1
	r.checar("copias quebradas (a previa sem cada motivo: borda, mar, agua, corrupcao): o teste dos motivos REPROVA nas 4",
		reprovaram == 4, "%d de 4" % reprovaram)


## Mundo de verdade: o Telas ja entrega as tabelas prontas e elas dao o mesmo motivo do M5b.
func _tabelas_do_mundo() -> void:
	var d: RefCounted = telas.mundo_grande_de(SEMENTE)
	var pronta: bool = not d.tabelas_fundar.is_empty()
	var diferentes := []
	for y in range(0, d.tamanho, 16):
		for x in range(0, d.tamanho, 16):
			var c := Vector2i(x, y)
			if Fundacao.motivo_pela_tabela(d, c) != Fundacao.motivo_nao_funda(d, c):
				diferentes.append(c)
	var t0 := Time.get_ticks_usec()
	for i in 1000:
		Fundacao.motivo_pela_tabela(d, NASCIMENTO_2027)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	r.checar("mundo grande: as tabelas da previa ja vem prontas do Telas, dao o mesmo motivo do M5b em 144 lugares e 1000 conferencias levam menos de %.0f ms" % TETO_MS_MIL,
		pronta and diferentes.is_empty() and ms < TETO_MS_MIL, "%s %s %.1f ms" % [pronta, diferentes.slice(0, 5), ms])
	print("    (previa de fundar: 1000 conferencias em %.1f ms)" % ms)


# ---------------------------------------------------------------- portao

## [mundo, portao esperado] para a vila de centro (30, 30) num mundo de 60x60 sem mar.
func _casos_portao() -> Array:
	var sem := _mundo_feito(LADO_FEITO)
	var esquerda := _mundo_feito(LADO_FEITO)
	for y in LADO_FEITO:
		esquerda.chao[esquerda.indice(Vector2i(5, y))] = Dados.CAMINHO
	var baixo := _mundo_feito(LADO_FEITO)
	for x in LADO_FEITO:
		baixo.chao[baixo.indice(Vector2i(x, 55))] = Dados.CAMINHO
	var empate := _mundo_feito(LADO_FEITO)  # 8 casas da direita e 8 da esquerda: ganha a direita
	empate.chao[empate.indice(Vector2i(50, 29))] = Dados.CAMINHO
	empate.chao[empate.indice(Vector2i(9, 29))] = Dados.CAMINHO
	var dentro := _mundo_feito(LADO_FEITO)  # caminho dentro da vila nao conta: vale o de cima
	dentro.chao[dentro.indice(Vector2i(40, 40))] = Dados.CAMINHO
	dentro.chao[dentro.indice(Vector2i(29, 2))] = Dados.CAMINHO
	return [[sem, PONTA_DIREITA], [esquerda, PONTA_ESQUERDA], [baixo, PONTA_BAIXO], [empate, PONTA_DIREITA],
		[dentro, PONTA_CIMA]]


func _erros_portao(f) -> Array:
	var erros := []
	for caso in _casos_portao():
		var p: Vector2i = f.portao(caso[0], CENTRO_FEITO)
		if p != caso[1]:
			erros.append("%s em vez de %s" % [p, caso[1]])
	return erros


## true se a casa e do anel em volta do 24x24 da vila de centro (30, 30) e da linha da cruz.
func _no_anel(p: Vector2i) -> bool:
	return Fundacao.area(CENTRO_FEITO).has_point(p) and not Fundacao.area_base(CENTRO_FEITO).has_point(p) \
		and (p.x == CENTRO_FEITO.x - 1 or p.y == CENTRO_FEITO.y - 1)


func _portao() -> void:
	var e := _erros_portao(Fundacao)
	var pontas := []
	for ponta in Fundacao.PONTAS:
		pontas.append(Fundacao.ponta_da_cruz(CENTRO_FEITO, ponta))
	var no_anel: bool = pontas.all(_no_anel)
	r.checar("portao: casa do anel em volta do 24x24, no fim do braco da cruz mais perto do caminho do mundo (sem caminho e no empate: direita; caminho dentro da vila nao conta)",
		e.is_empty() and no_anel and pontas == [PONTA_DIREITA, PONTA_BAIXO, PONTA_ESQUERDA, PONTA_CIMA], str(e))
	var d: RefCounted = telas.mundo_grande_de(SEMENTE)
	r.checar("portao no mundo da semente 2027 com a vila no nascimento (106, 104): (118, 103)",
		Fundacao.portao(d, NASCIMENTO_2027) == PORTAO_2027, str(Fundacao.portao(d, NASCIMENTO_2027)))
	var reprovaram := 0
	for q in [["		if d >= 0 and (melhor_d < 0 or d < melhor_d):", "		if false:"],
			["			if not base.has_point(c):\n				caminho.append(c)", "			caminho.append(c)"]]:
		var s := _copia(FUNDACAO, q[0], q[1])
		if s and not _erros_portao(s).is_empty():
			reprovaram += 1
	r.checar("copias quebradas (portao sempre na direita; caminho de dentro da vila contando): o teste do portao REPROVA nas 2",
		reprovaram == 2, "%d de 2" % reprovaram)


# ---------------------------------------------------------------- passagem livre

## Mundo de 40x40 com arvore em todas as casas da area da vila de centro (20, 20).
func _mata() -> RefCounted:
	var d := _mundo_feito(LADO_MATA)
	var a := Fundacao.area(CENTRO_MATA)
	for y in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			d.objeto[d.indice(Vector2i(x, y))] = Dados.ARVORE
	return d


## Problemas da regra "f" na mata e nos mundos "mundos" ([dados, centro, portao]).
func _erros_passagem(f, mundos: Array) -> Array:
	var erros := []
	var mata := _mata()
	var limpas_mata: Array = f.casas_limpas(mata, CENTRO_MATA, PORTAO_MATA)
	if limpas_mata.size() != LIMPAS_MATA or not _chega(mata, CENTRO_MATA, PORTAO_MATA, limpas_mata):
		erros.append("mata: %d limpas" % limpas_mata.size())
	for w in mundos:
		var limpas: Array = f.casas_limpas(w[0], w[1], w[2])
		var a := Fundacao.area_limpa(w[1])
		var sobrou := false
		for y in range(a.position.y, a.end.y):
			for x in range(a.position.x, a.end.x):
				var c := Vector2i(x, y)
				if w[0].objeto_em(c) != Dados.NADA and not c in limpas:
					sobrou = true
		if sobrou or not _chega(w[0], w[1], w[2], limpas) or limpas.any(func(c): return w[0].objeto_em(c) == Dados.NADA):
			erros.append("semente %d: %d limpas, sobrou %s" % [w[0].semente, limpas.size(), sobrou])
	return erros


func _passagem() -> void:
	var mundos := []
	for sem in SEMENTES_PASSAGEM:
		var d: RefCounted = telas.mundo_grande_de(sem) if sem == SEMENTE else MundoGrande.gerar(sem)
		var lugar := Fundacao.lugar_mais_perto(d, d.nascimento)
		if lugar == Fundacao.NENHUM:
			r.checar("a semente %d tem lugar de fundar perto do nascimento" % sem, false)
			continue
		mundos.append([d, lugar, Fundacao.portao(d, lugar)])
	var e := _erros_passagem(Fundacao, mundos)
	r.checar("fundar limpa o 14x14 e as arvores e pedras que fecham a passagem ate o portao: livre na mata (202 casas) e nas sementes %s" % [SEMENTES_PASSAGEM],
		e.is_empty() and mundos.size() == SEMENTES_PASSAGEM.size(), str(e))
	var reprovaram := 0
	for q in [["	for c in passagem(mundo, centro, casa_portao):", "	for c in passagem(mundo, centro, casa_portao).slice(0, 0):"],
			["			if mundo.objeto_em(c) != Dados.NADA:\n				lista.append(c)\n", "			pass\n"]]:
		var s := _copia(FUNDACAO, q[0], q[1])
		if s and not _erros_passagem(s, mundos).is_empty():
			reprovaram += 1
	r.checar("copias quebradas (sem abrir a passagem; sem limpar o 14x14): o teste da passagem REPROVA nas 2",
		reprovaram == 2, "%d de 2" % reprovaram)


## Mundo de 40x40 sem objetos, com uma cerca de arvores em volta do 14x14 da vila de centro
## (20, 20) e uma abertura so, do lado contrario ao portao (32, 19).
func _cercado() -> RefCounted:
	var d := _mundo_feito(LADO_MATA)
	var a := Fundacao.area_limpa(CENTRO_MATA).grow(1)
	for y in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			var c := Vector2i(x, y)
			var na_cerca: bool = x == a.position.x or y == a.position.y or x == a.end.x - 1 or y == a.end.y - 1
			if na_cerca and c != ABERTURA_CERCA:
				d.objeto[d.indice(c)] = Dados.ARVORE
	return d


## Problemas da regra "f" no cercado: a volta pela abertura nao tira arvore nenhuma.
func _erros_cercado(f) -> Array:
	var d := _cercado()
	var limpas: Array = f.casas_limpas(d, CENTRO_MATA, PORTAO_MATA)
	if not limpas.is_empty() or not _chega(d, CENTRO_MATA, PORTAO_MATA, limpas):
		return ["%d limpas: %s" % [limpas.size(), limpas]]
	return []


func _passagem_cercada() -> void:
	var e := _erros_cercado(Fundacao)
	r.checar("14x14 cercado de arvores com uma abertura do outro lado: a passagem da a volta e nao tira nenhuma arvore",
		e.is_empty(), str(e))
	var s := _copia(FUNDACAO, "var passo := 0 if limpa.has_point(v) or mundo.objeto_em(v) == Dados.NADA else 1",
		"var passo := 0")
	r.checar("copia quebrada (a passagem vai reto, sem contar as arvores): o teste do cercado REPROVA",
		s != null and not _erros_cercado(s).is_empty())


# ---------------------------------------------------------------- uma vez so e o saque

## Funda duas vezes no Jogo "j" (o de verdade ou uma copia). Devolve os problemas.
func _fundar_duas_vezes(j: Node) -> Array:
	j.relogio_teste = T0  # a copia tambem: fundada_em na hora parada
	VilaPronta.ligar(j)  # lote F2: o fundar de antes da fogueira (a copia tambem)
	j.mundo_grande = true
	j.novo_jogo()
	j.comecar_no_mundo()
	j.saque_saida = SAQUE
	var ouro: int = j.recursos.ouro
	var centro := Vector2i(100, 100)
	var portao := Vector2i(112, 99)
	var p := []
	var primeira: bool = j.fundar(centro, portao)
	var segunda: bool = j.fundar(centro + Vector2i(20, 0), portao)
	if not primeira or segunda:
		p.append("fundou %s e %s" % [primeira, segunda])
	if j.contar("castelo") != 1 or j.contar("torre_comando") != 1 or j.construcoes.size() != 2:
		p.append("%d construcoes" % j.construcoes.size())
	if j.vila != {"centro": [100, 100], "portao": [112, 99], "fundada_em": T0}:
		p.append("vila %s" % j.vila)
	var castelo: Dictionary = j.castelo()
	if castelo.is_empty() or Vector2i(castelo.casa[0], castelo.casa[1]) != centro + CASTELO_EM or j.nivel_castelo() != 1 \
			or not j.obra_pronta(castelo):
		p.append("castelo %s" % castelo)
	var torre: Array = j.construcoes.filter(func(c): return c.tipo == "torre_comando")
	if torre.size() != 1 or Vector2i(torre[0].casa[0], torre[0].casa[1]) != centro + TORRE_EM:
		p.append("torre %s" % [torre])
	if j.recursos.ouro != ouro + SAQUE or j.saque_saida != 0:
		p.append("ouro %d (antes %d), saque %d" % [j.recursos.ouro, ouro, j.saque_saida])
	if j.recursos.madeira != j.RECURSOS_INICIAIS.madeira or j.recursos.pedra != j.RECURSOS_INICIAIS.pedra:
		p.append("cobrou: %s" % j.recursos)
	if j.titulo_heroi() != "Rei" or j.centro_vila != centro:
		p.append("%s %s" % [j.titulo_heroi(), j.centro_vila])
	return p


func _duas_vezes_e_saque() -> void:
	var antes: Dictionary = jogo.exportar_estado()
	var chave: bool = jogo.mundo_grande
	jogo.mundo_grande = true
	jogo.novo_jogo()
	jogo.comecar_no_mundo()
	var titulo_antes: String = jogo.titulo_heroi()
	var p := _fundar_duas_vezes(jogo)
	r.checar("fundar duas vezes funda uma vez so: castelo nivel 1 em (98, 98) e torre em (103, 100), vila {centro, portao, fundada_em}, sem cobrar nada; o saque (23) vira ouro; \"Sobrevivente\" vira \"Rei\"",
		p.is_empty() and titulo_antes == "Sobrevivente", str(p))
	jogo.mundo_grande = chave
	jogo.novo_jogo()
	var quebras := [["	if not mundo_grande or vila_fundada() or cena_atual != CENA_MUNDO:",
			"	if not mundo_grande or cena_atual != CENA_MUNDO:", "duas vezes"],
		["		adicionar(\"ouro\", qtd)\n	estado_mudou.emit()\n	return true\n", "		pass\n	estado_mudou.emit()\n	return true\n", "saque"]]
	for q in quebras:
		var s := _copia(JOGO, q[0], q[1])
		var quebrou := false
		if s:
			var c: Node = s.new()
			quebrou = not _fundar_duas_vezes(c).is_empty()
			c.free()
		r.checar("copia quebrada (%s: %s): o teste de fundar REPROVA" % [q[2],
			"funda de novo com a vila ja fundada" if q[2] == "duas vezes" else "o saque nao vira ouro"], quebrou)
	jogo.aplicar_estado(antes)


# ---------------------------------------------------------------- chave desligada

## Problemas de fundar com a chave desligada no Jogo "j": mesmo com a partida no mundo e sem
## vila (o que o jogo de hoje nunca tem), nada acontece.
func _fundar_sem_chave(j: Node) -> Array:
	j.mundo_grande = false
	j.novo_jogo()
	var antes: Array = j.construcoes.duplicate(true)
	j.vila = {}
	j.cena_atual = "mundo"
	var p := []
	if j.fundar(Vector2i(100, 100), Vector2i(112, 99)) or j.construcoes != antes or not j.vila.is_empty():
		p.append("fundou sem a chave")
	return p


func _chave_desligada() -> void:
	var p := _fundar_sem_chave(jogo)
	jogo.novo_jogo()
	var d: Dictionary = jogo.exportar_estado()
	var base: Node = r.current_scene
	var hud = base.get("hud") if base else null
	var hud_igual: bool = hud != null and not hud.fundar.visible and not hud.titulo_heroi.visible and not hud.previa_aberta
	r.checar("chave desligada: fundar nao faz nada, o save continua o de hoje (v10, sem vila) e a base nao mostra \"Fundar vila\" nem o titulo",
		p.is_empty() and not d.has("vila") and save.versao() == 10 and jogo.vila_fundada() and hud_igual, "%s %s" % [p, hud_igual])
	var s := _copia(JOGO, "	if not mundo_grande or vila_fundada() or cena_atual != CENA_MUNDO:",
		"	if vila_fundada() or cena_atual != CENA_MUNDO:")
	var quebrou := false
	if s:
		var c: Node = s.new()
		quebrou = not _fundar_sem_chave(c).is_empty()
		c.free()
	r.checar("copia quebrada (funda sem a chave): o teste da chave desligada REPROVA", quebrou)
	jogo.novo_jogo()


# ---------------------------------------------------------------- botao e previa na tela

## Problemas do botao "b" (Control) na tela "tela": pelo menos 80x80, inteiro na tela, na
## metade da direita (o joystick nasce na esquerda) e longe da barra de cima (vida e saque).
func _onde_esta(b: Control, topo: Rect2, tela: Vector2) -> String:
	var g := b.get_global_rect()
	if not b.is_visible_in_tree():
		return "%s escondido" % b.name
	if g.size.x < LADO_MINIMO_BOTAO or g.size.y < LADO_MINIMO_BOTAO:
		return "%s %s" % [b.name, g.size]
	if not Rect2(Vector2.ZERO, tela).encloses(g) or g.position.x < tela.x / 2.0 or g.intersects(topo):
		return "%s em %s" % [b.name, g]
	return ""


func _botoes_cabem() -> void:
	var tam_antes: Vector2i = r.root.size
	var cs_antes: Vector2i = r.root.content_scale_size
	for tam in TELAS:
		r.root.size = tam
		r.root.content_scale_size = TELA
		_partida_no_mundo()
		var m := _abrir()
		await r.process_frame
		var tela: Vector2 = m.get_viewport().get_visible_rect().size
		var hud: CanvasLayer = m.hud
		var topo: Rect2 = hud.get_node("Raiz/Topo").get_global_rect()
		var p := []
		p.append(_onde_esta(hud.fundar, topo, tela))
		var vida_saque: bool = hud.vida.is_visible_in_tree() and hud.saque.is_visible_in_tree() \
			and hud.titulo_heroi.is_visible_in_tree() and hud.titulo_heroi.text == "Sobrevivente"
		var lugar_fundar: Rect2 = hud.fundar.get_global_rect()
		var barra: StyleBoxFlat = hud.get_node("Raiz/Topo").get_theme_stylebox("panel")
		var c_titulo := _contraste(hud.titulo_heroi.get_theme_color("font_color"), barra.bg_color)
		if c_titulo < CONTRASTE_MINIMO:
			p.append("titulo pouco legivel na barra (contraste %.1f)" % c_titulo)
		hud.fundar.pressed.emit()
		await r.process_frame
		if m.previa == null:
			p.append("a previa nao abriu")
		else:
			if m.previa.confirmar.get_global_rect().intersects(lugar_fundar):
				p.append("Confirmar no lugar do \"Fundar vila\" (2 toques fundam sem ver)")
			p.append(_desligado_legivel(m.previa.confirmar))
			p.append(_onde_esta(m.previa.confirmar, topo, tela))
			p.append(_onde_esta(m.previa.cancelar, topo, tela))
			if m.previa.confirmar.get_global_rect().intersects(m.previa.cancelar.get_global_rect()):
				p.append("Confirmar em cima do Cancelar")
			var t: Label = m.previa.texto
			var tr := t.get_global_rect()
			if not t.is_visible_in_tree() or tr.intersects(topo) or not Rect2(Vector2.ZERO, tela).encloses(tr) \
					or tr.position.y < topo.end.y or absf(tr.position.x - MARGEM_TEXTO) > 1.0 \
					or absf(tr.end.x - (tela.x - MARGEM_TEXTO)) > 1.0 or absf(tr.get_center().x - tela.x / 2.0) > 1.0:
				p.append("texto em %s (barra ate %.0f)" % [tr, topo.end.y])
			if hud.fundar.visible:
				p.append("Fundar vila continua com a previa aberta")
		p = p.filter(func(x): return x != "")
		r.checar("tela %dx%d: \"Fundar vila\", Confirmar e Cancelar com 80 px ou mais, embaixo a direita, sem cobrir joystick, vida e saque; Confirmar fora do lugar do \"Fundar vila\"; texto no meio, abaixo da barra; titulo \"Sobrevivente\" e Confirmar desligado legiveis" % [tam.x, tam.y],
			p.is_empty() and vida_saque, str(p))
		_fechar(m)
	r.root.size = tam_antes
	r.root.content_scale_size = cs_antes


## Luminancia relativa (WCAG) da cor.
func _luminancia(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


## Contraste (WCAG) entre a cor do texto e a do fundo: 1 (igual) a 21 (preto no branco).
func _contraste(a: Color, b: Color) -> float:
	var la := _luminancia(a)
	var lb := _luminancia(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## "" se o botao "b" desligado aparece: fundo cheio (sem transparencia) e texto que se le nele.
func _desligado_legivel(b: Button) -> String:
	var sb = b.get_theme_stylebox("disabled")
	var cor_texto := b.get_theme_color("font_disabled_color")
	if not (sb is StyleBoxFlat) or sb.bg_color.a < 0.9 or cor_texto.a < 0.9:
		return "%s desligado some (%s, texto %s)" % [b.name, sb, cor_texto]
	var c := _contraste(cor_texto, sb.bg_color)
	if c < CONTRASTE_MINIMO:
		return "%s desligado pouco legivel (contraste %.1f)" % [b.name, c]
	return ""


## Casa do mundo "d" onde a previa da o motivo "motivo" (procura de 4 em 4 casas).
func _casa_com_motivo(d: RefCounted, motivo: String) -> Vector2i:
	for y in range(16, d.tamanho - 16, 4):
		for x in range(16, d.tamanho - 16, 4):
			if Fundacao.motivo_pela_tabela(d, Vector2i(x, y)) == motivo:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _previa() -> void:
	_partida_no_mundo()
	var m := _abrir()
	m.hud.fundar.pressed.emit()
	var pv: Node2D = m.previa
	var abriu: bool = pv != null and not m.entrada_ataque.ativo and m.joystick.ativo and m.heroi.ativo \
		and not m.hud.fundar.visible and m.hud.previa_aberta
	r.checar("\"Fundar vila\" abre a previa: o toque deixa de atacar, o joystick e o heroi continuam andando",
		abriu, str(pv))
	if pv == null:
		_fechar(m)
		return
	_pisar(m, NASCIMENTO_2027)
	var bom: bool = pv.pode() and pv.cor() == pv.COR_PODE and pv.texto.text == pv.TEXTO_PODE and not pv.confirmar.disabled \
		and pv.area_cheia() == Rect2i(NASCIMENTO_2027 - Vector2i(7, 7), Vector2i(14, 14)) \
		and pv.area_contorno() == Rect2i(NASCIMENTO_2027 - Vector2i(12, 12), Vector2i(24, 24))
	r.checar("previa num lugar bom: 14x14 verde centrado no heroi, contorno do 24x24, \"Fundar a vila aqui?\" e Confirmar ligado",
		bom, "%s %s %s" % [pv.motivo, pv.area_cheia(), pv.area_contorno()])
	var d: RefCounted = m.mundo
	var errados := []
	for caso in [[CASA_BORDA_2027, Fundacao.MOTIVO_BORDA], [CASA_MAR_2027, Fundacao.MOTIVO_MAR],
			[_casa_com_motivo(d, Fundacao.MOTIVO_AGUA), Fundacao.MOTIVO_AGUA],
			[_casa_com_motivo(d, Fundacao.MOTIVO_CORRUPCAO), Fundacao.MOTIVO_CORRUPCAO]]:
		_pisar(m, caso[0])
		var recusou: bool = not m.fundar_aqui() and not jogo.vila_fundada() and jogo.construcoes.is_empty()
		if caso[0].x < 0 or pv.motivo != caso[1] or pv.texto.text != caso[1] or pv.cor() != pv.COR_NAO_PODE \
				or not pv.confirmar.disabled or not recusou or m.previa != pv:
			errados.append("%s: %s" % [caso[0], pv.motivo])
	r.checar("previa seguindo o heroi: vermelha com o motivo na borda, no mar, na agua e na corrupcao forte; Confirmar ali nao funda",
		errados.is_empty(), str(errados))
	var espada: Node = m.heroi.espada
	espada.cancelar()
	espada.pronto_em = espada.relogio
	m.joystick.toque_rapido.emit(m.get_viewport().get_visible_rect().get_center())
	r.checar("com a previa aberta o toque rapido nao ataca", not espada.golpeando)
	_fechar(m)


# ---------------------------------------------------------------- previa segue o heroi

## Abre a previa no mapa "m": a de verdade (pelo botao) ou a copia "s", ligada como o mapa liga.
func _abrir_previa(m: Node, s: GDScript) -> Node2D:
	if s == null:
		m.hud.fundar.pressed.emit()
		return m.previa
	var pv: Node2D = s.new()
	pv.name = "PreviaFundar"
	m.add_child(pv)
	m.move_child(pv, m.objetos.get_index())
	pv.configurar(m)
	pv.confirmou.connect(m.fundar_aqui)
	pv.cancelou.connect(m.fechar_previa)
	m.previa = pv
	return pv


## O heroi anda com a previa aberta (no mundo ou na copia "s" da previa). Devolve os problemas.
func _previa_segue_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir()
	var arvore: SceneTree = m.get_tree()
	var voltar_antes: bool = arvore.quit_on_go_back
	arvore.quit_on_go_back = true
	_pisar(m, NASCIMENTO_2027)
	var pv := _abrir_previa(m, s)
	var p := []
	if pv == null:
		_fechar(m)
		arvore.quit_on_go_back = voltar_antes
		return ["nao abriu"]
	if arvore.quit_on_go_back:
		p.append("com a previa o Voltar ainda fecha o jogo")
	var c := NASCIMENTO_2027 + ANDOU
	m.heroi.pos_mapa = Vector2(c)  # anda sem avisar a previa: ela acha sozinha no quadro
	m.heroi.position = m.heroi.mundo_de(m.heroi.pos_mapa)
	await r.process_frame
	await r.process_frame
	if pv.centro != c or pv.area_cheia() != Rect2i(c - Vector2i(7, 7), Vector2i(14, 14)) \
			or pv.area_contorno() != Rect2i(c - Vector2i(12, 12), Vector2i(24, 24)):
		p.append("previa em %s com o heroi em %s" % [pv.centro, c])
	var q: Rect2 = pv._retangulo(pv.area_cheia())
	var dentro := [c - Vector2i(7, 7), c + Vector2i(6, 6), c + Vector2i(6, -7), c + Vector2i(-7, 6)]
	var fora := [c - Vector2i(8, 8), c + Vector2i(7, 7), c + Vector2i(7, 0), c + Vector2i(0, -8)]
	if not dentro.all(func(k): return q.has_point(m.centro_da_casa(k))) or fora.any(func(k): return q.has_point(m.centro_da_casa(k))):
		p.append("quadrado desenhado em %s" % q)
	if pv.get_parent() != m.objetos.get_parent() or pv.get_index() >= m.objetos.get_index():
		p.append("previa por cima dos objetos")
	pv.cancelar.pressed.emit()
	await r.process_frame
	if m.previa != null or not arvore.quit_on_go_back:
		p.append("ao fechar o Voltar nao voltou a fechar o jogo")
	_fechar(m)
	arvore.quit_on_go_back = voltar_antes
	return p


func _previa_segue() -> void:
	var p: Array = await _previa_segue_no(null)
	r.checar("a previa segue o heroi sozinha (a cada quadro): quadrado de 14x14 nas casas em volta dele, abaixo das arvores e pedras; o Voltar volta a fechar o jogo como antes",
		p.is_empty(), str(p))
	var s := _copia(PREVIA, "func _process(_delta: float) -> void:\n\tatualizar()\n", "func _process(_delta: float) -> void:\n\tpass\n")
	var quebrou := false
	if s:
		quebrou = not (await _previa_segue_no(s)).is_empty()
	r.checar("copia quebrada (a previa nao segue o heroi): o teste da previa seguindo REPROVA", quebrou)


# ---------------------------------------------------------------- toque cortado

## Toque no Confirmar: aperta e solta (cortado pelo aparelho ou nao) no meio do botao.
func _tocar(m: Node, b: Button, cortado: bool) -> void:
	var meio := b.get_global_rect().get_center()
	for apertado in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = apertado
		e.canceled = cortado and not apertado
		e.position = meio
		e.global_position = meio
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if apertado else 0
		m.get_viewport().push_input(e, true)
	await r.process_frame
	await r.process_frame


## Toque cortado e depois inteiro no Confirmar (previa de verdade ou a copia "s"). Problemas.
func _toque_cortado_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir()
	_pisar(m, NASCIMENTO_2027)
	var pv := _abrir_previa(m, s)
	await r.process_frame
	var p := []
	if pv == null or not pv.pode():
		_fechar(m)
		return ["sem previa boa"]
	await _tocar(m, pv.confirmar, true)
	if jogo.vila_fundada() or m.previa == null:
		p.append("toque cortado fundou")
	elif pv.confirmar.disabled:
		p.append("Confirmar ficou desligado depois do toque cortado")
	if m.previa != null:
		await _tocar(m, pv.confirmar, false)
		if not jogo.vila_fundada():
			p.append("toque inteiro nao fundou")
	_fechar(m)
	return p


func _toque_cortado() -> void:
	var p: Array = await _toque_cortado_no(null)
	r.checar("toque cortado pelo aparelho no Confirmar nao funda (e o Confirmar volta a ligar); o toque inteiro funda",
		p.is_empty(), str(p))
	var s := _copia(PREVIA, "\t\tconfirmar.disabled = true\n\t\tatualizar.call_deferred(true)\n", "\t\tpass\n")
	var quebrou := false
	if s:
		quebrou = (await _toque_cortado_no(s)).has("toque cortado fundou")
	r.checar("copia quebrada (toque cortado vale como Confirmar): o teste do toque cortado REPROVA", quebrou)


# ---------------------------------------------------------------- desmaio

## Desmaia com a previa aberta (no mundo ou na copia "s" do mapa). Devolve os problemas.
func _desmaio_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	_pisar(m, NASCIMENTO_2027)
	m.hud.fundar.pressed.emit()
	var p := []
	if m.previa == null:
		_fechar(m)
		return ["nao abriu"]
	m.heroi.desmaiar()
	if m.previa != null or m.hud.previa_aberta:
		p.append("a previa continuou aberta")
	m.hud.fundar.pressed.emit()
	if m.previa != null:
		p.append("desmaiado abriu a previa")
	if m.fundar_aqui() or jogo.vila_fundada() or not jogo.construcoes.is_empty():
		p.append("desmaiado fundou")
	_fechar(m)
	return p


func _desmaio() -> void:
	var p: Array = _desmaio_no(null)
	r.checar("desmaiar com a previa aberta fecha a previa; desmaiado nao abre a previa nem funda",
		p.is_empty(), str(p))
	var quebras := [["	fechar_previa()\n	super()", "	super()", "a previa continuou aberta", "desmaiar nao fecha a previa"],
		["	if previa != null or Jogo.vila_fundada() or heroi == null or heroi.desmaiado:", "	if previa != null or Jogo.vila_fundada() or heroi == null:", "desmaiado abriu a previa", "desmaiado abre a previa"],
		["	if Jogo.vila_fundada() or heroi == null or heroi.desmaiado:\n		return false", "	if Jogo.vila_fundada() or heroi == null:\n		return false", "desmaiado fundou", "desmaiado funda"]]
	for q in quebras:
		var s := _copia(MUNDO, q[0], q[1])
		var quebrou := false
		if s:
			quebrou = _desmaio_no(s).has(q[2])
		r.checar("copia quebrada (%s): o teste do desmaio REPROVA" % q[3], quebrou)


# ---------------------------------------------------------------- cancelar

## Abre o mundo (ou a copia "s"), abre a previa e cancela pelo botao e pelo Voltar do Android.
## Devolve os problemas.
func _cancelar_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	var p := []
	var voltar_antes: bool = m.get_tree().quit_on_go_back
	m.hud.fundar.pressed.emit()
	if m.previa == null:
		_fechar(m)
		return ["nao abriu"]
	m.previa.cancelar.pressed.emit()
	await r.process_frame
	if m.previa != null or not m.entrada_ataque.ativo or not m.hud.fundar.visible or m.hud.previa_aberta:
		p.append("Cancelar: previa %s, ataque %s" % [m.previa, m.entrada_ataque.ativo])
	m.hud.fundar.pressed.emit()
	if m.previa == null or m.get_tree().quit_on_go_back:
		p.append("o Voltar ainda fecha o jogo com a previa aberta")
	if m.previa != null:
		m.previa.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await r.process_frame
	await r.process_frame
	if m.previa != null or not m.entrada_ataque.ativo or not m.hud.fundar.visible:
		p.append("Voltar: previa %s" % m.previa)
	if m.get_tree().quit_on_go_back != voltar_antes:
		p.append("o Voltar do Android nao voltou a ser como antes")
	if jogo.vila_fundada() or not jogo.construcoes.is_empty():
		p.append("fundou")
	_fechar(m)
	return p


func _cancelar() -> void:
	var p: Array = await _cancelar_no(null)
	r.checar("Cancelar e o Voltar do Android fecham a previa sem fundar: o toque volta a atacar e o \"Fundar vila\" volta",
		p.is_empty(), str(p))
	var s := _copia(MUNDO, "		entrada_ataque.definir_ativo(true)\n", "		pass\n")
	var quebrou := false
	if s:
		quebrou = not (await _cancelar_no(s)).is_empty()
	r.checar("copia quebrada (cancelar sem devolver o ataque): o teste do cancelar REPROVA", quebrou)
	# previa quebrada (o Voltar nao cancela), ligada direto no mundo
	s = _copia(PREVIA, "		cancelou.emit.call_deferred()  # fora do aviso que passa por todos os nos",
		"		pass")
	quebrou = false
	if s:
		_partida_no_mundo()
		var m := _abrir()
		var pv: Node2D = s.new()
		m.add_child(pv)
		pv.configurar(m)
		var cancelou := [false]
		pv.cancelou.connect(func(): cancelou[0] = true)
		pv.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await r.process_frame
		quebrou = not cancelou[0]
		m.remove_child(pv)
		pv.free()
		_fechar(m)
	r.checar("copia quebrada (o Voltar do Android nao cancela a previa): o teste do cancelar REPROVA", quebrou)


# ---------------------------------------------------------------- fundar na cena

## Funda no mundo (ou na copia "s") pelo botao, no nascimento da semente 2027, com saque.
## Devolve [mapa, problemas].
func _fundar_pelo_botao(s: GDScript) -> Array:
	_partida_no_mundo(SAQUE)
	var ouro: int = jogo.recursos.ouro
	var m := _abrir(s)
	_pisar(m, NASCIMENTO_2027)
	m.hud.fundar.pressed.emit()
	var p := []
	if m.previa == null:
		return [m, ["a previa nao abriu"]]
	m.previa.confirmar.pressed.emit()
	await r.process_frame
	var c := NASCIMENTO_2027
	if not jogo.vila_fundada() or jogo.vila.get("centro") != [c.x, c.y] or jogo.vila.get("portao") != [PORTAO_2027.x, PORTAO_2027.y]:
		p.append("vila %s" % jogo.vila)
	if m.construcoes_nos.size() != 2 or jogo.construcoes.size() != 2:
		p.append("%d nos" % m.construcoes_nos.size())
	if m.pode_andar(c + TORRE_EM) or m.pode_andar(c + CASTELO_EM + Vector2i(1, 3)) or not m.pode_andar(c + CASTELO_EM + Vector2i(1, 0)):
		p.append("castelo ou torre nao barram como na base")
	if jogo.recursos.ouro != ouro + SAQUE or jogo.saque_saida != 0:
		p.append("ouro %d saque %d" % [jogo.recursos.ouro, jogo.saque_saida])
	var pe: Vector2 = m.centro_da_casa(c + CASTELO_EM) + PE_CASTELO
	var castelo: Array = m.construcoes_nos.values().filter(func(n): return n.dados.tipo == "castelo")
	if castelo.size() != 1 or not castelo[0].global_position.is_equal_approx(pe):
		p.append("castelo desenhado fora do pe %s" % pe)
	var casa: Vector2i = m.heroi.casa_de(m.heroi.pos_mapa)
	if not m.heroi.pode_ficar(m.heroi.pos_mapa) or not _heroi_chega_ao_portao(m, PORTAO_2027) \
			or jogo.posicao_heroi("mundo").get("casa") != [casa.x, casa.y]:
		p.append("heroi preso em %s" % casa)
	var sobrou: Array = m.limpas.keys().filter(func(k): return _natureza_em(m, k))
	if m.limpas.is_empty() or not sobrou.is_empty():
		p.append("arvores nas casas limpas: %s" % [sobrou])
	if m.previa != null or not m.entrada_ataque.ativo or m.hud.fundar.visible or m.hud.titulo_heroi.text != "Rei":
		p.append("previa %s, titulo %s" % [m.previa, m.hud.titulo_heroi.text])
	var arq = JSON.parse_string(FileAccess.get_file_as_string(save.caminho))
	if not (arq is Dictionary) or arq.vila.get("centro") != [float(c.x), float(c.y)] or int(arq.recursos.ouro) != ouro + SAQUE \
			or int(arq.saque_saida) != 0 or arq.construcoes.size() != 2 or arq.cena_atual != "mundo":
		p.append("nao gravou na hora")
	if m.fundar_aqui() or jogo.construcoes.size() != 2:
		p.append("fundou de novo")
	return [m, p]


## true se na casa do mapa ha uma arvore ou pedra montada.
func _natureza_em(m: Node, k: Vector2i) -> bool:
	return m.ocupacao.has(k) and m.ocupacao[k].get_meta("nome", "") in ["Árvore", "Pedra"]


## Desenho da vila aberta agora: [castelo e torre (tipo e casa), casas que a regra limpa,
## casa do heroi, arvores e pedras que aparecem nessas casas, casas onde se pisa entre elas].
func _retrato(m: Node) -> Array:
	var nos := []
	for id in m.construcoes_nos:
		nos.append([m.construcoes_nos[id].dados.tipo, m.construcoes_nos[id].dados_casa()])
	nos.sort()
	var v: Dictionary = jogo.vila
	var limpas: Array = Fundacao.casas_limpas(m.mundo, Vector2i(int(v.centro[0]), int(v.centro[1])),
		Vector2i(int(v.portao[0]), int(v.portao[1])))
	var natureza := limpas.filter(func(k): return _natureza_em(m, k))
	var pisa := limpas.filter(func(k): return m.pode_andar(k))
	return [nos, limpas, m.heroi.casa_de(m.heroi.pos_mapa), natureza, pisa.size()]


func _fundar_na_cena() -> void:
	var res: Array = await _fundar_pelo_botao(null)
	var m: Node = res[0]
	r.checar("fundar pelo botao: vila no heroi com o portao em (118, 103), castelo desenhado no pe (canto + (48, 112)), castelo e torre barrando o passo, saque virou ouro, heroi livre e com caminho ate o portao, \"Rei\", gravou na hora e nao funda de novo",
		res[1].is_empty(), str(res[1]))
	var antes := _retrato(m)
	_fechar(m)
	save.carregar()
	m = _abrir()
	var depois := _retrato(m)
	r.checar("salvar e reabrir: a mesma vila (castelo, torre, casas limpas sem arvore) e o heroi no mesmo lugar; \"Rei\" e sem o botao",
		antes == depois and not antes[1].is_empty() and antes[3].is_empty() and antes[0].size() == 2
		and m.hud.titulo_heroi.text == "Rei" and not m.hud.fundar.visible,
		"%s\n%s" % [antes, depois])
	_fechar(m)
	# copia quebrada: fundar sem tirar o heroi do centro (fica embaixo do castelo)
	var s := _copia(MUNDO, "	_heroi_ao_lado_da_torre()\n", "")
	var quebrou := false
	if s:
		var q: Array = await _fundar_pelo_botao(s)
		quebrou = q[1].any(func(x): return x.begins_with("heroi preso"))
		_fechar(q[0])
	r.checar("copia quebrada (o heroi fica no centro, embaixo do castelo): o teste do heroi preso REPROVA", quebrou)
	# copia quebrada: reabrir sem montar a vila
	s = _copia(MUNDO, "	montar_vila()  # antes dos pedacos", "	pass  # antes dos pedacos")
	quebrou = false
	if s:
		var q: Array = await _fundar_pelo_botao(null)
		var a := _retrato(q[0])
		_fechar(q[0])
		save.carregar()
		var m2 := _abrir(s)
		quebrou = _retrato(m2) != a
		_fechar(m2)
	r.checar("copia quebrada (reabrir o mundo sem montar a vila): o teste do salvar e reabrir REPROVA", quebrou)
	# copia quebrada: castelo desenhado no canto, fora do pe
	s = _copia(MUNDO, "	return VilaNoMapa.pe_da_area(self, canto, tamanho)", "	return centro_da_casa(canto)")
	quebrou = false
	if s:
		var q: Array = await _fundar_pelo_botao(s)
		quebrou = q[1].any(func(x): return x.begins_with("castelo desenhado"))
		_fechar(q[0])
	r.checar("copia quebrada (castelo desenhado no canto): o teste do pe do castelo REPROVA", quebrou)


# ---------------------------------------------------------------- goblins e moedas presos

## Funda com goblins e moedas nas casas do castelo e da torre (no mundo ou na copia "s").
## Devolve os problemas.
func _presos_no(s: GDScript) -> Array:
	_partida_no_mundo()
	var m := _abrir(s)
	_pisar(m, NASCIMENTO_2027)
	m.goblins.limpar()
	var c := NASCIMENTO_2027
	for d in PRESOS:
		m.goblins.nascer(c + d)
		var moeda: Node2D = Moeda.new()
		moeda.pos_mapa = Vector2(c + d)
		moeda.nasceu = m.goblins.relogio
		m.objetos.add_child(moeda)
		moeda.position = m.mundo_de(moeda.pos_mapa)
		m.goblins.moedas.append(moeda)
	var p := []
	if m.goblins.vivos().size() != PRESOS.size() or not m.fundar_aqui():
		p.append("nao fundou com %d goblins" % m.goblins.vivos().size())
	var todos: Array = m.goblins.vivos() + m.goblins.moedas
	if todos.size() != 2 * PRESOS.size():
		p.append("%d goblins e moedas" % todos.size())
	for n in todos:
		if not m.cabe(n.pos_mapa, m.heroi.RAIO_PE) or not n.position.is_equal_approx(m.mundo_de(n.pos_mapa)):
			p.append("preso em %s" % n.pos_mapa)
	_fechar(m)
	return p


func _goblins_presos() -> void:
	var p: Array = _presos_no(null)
	r.checar("goblins e moedas em (-2, 0), (0, 1) e (3, 0) do centro (castelo e torre): depois de fundar ninguem fica preso",
		p.is_empty(), str(p))
	var s := _copia(MUNDO, "	_soltar_presos()\n", "")
	var quebrou := false
	if s:
		quebrou = _presos_no(s).any(func(x): return x.begins_with("preso"))
	r.checar("copia quebrada (fundar sem soltar quem ficou embaixo): o teste dos presos REPROVA", quebrou)
