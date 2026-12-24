extends RefCounted
## Testes das fichas de dados (construcoes/fichas e tropas/fichas).
## Chamado por rodar_testes.gd: rodar(r), onde r tem checar(nome, cond, motivo).

const PASTA_CONSTRUCOES := "res://construcoes/fichas/"
const PASTA_TROPAS := "res://tropas/fichas/"
const CONSTRUCOES := ["castelo", "torre_comando", "serraria", "fazenda", "quartel", "torre_arqueiros",
	"pedreira", "mina_de_ouro"]
const TROPAS := ["soldado", "arqueiro", "mago", "goblin", "esqueleto", "ogro"]


func rodar(r, jogo: Node) -> void:
	_estrutura_construcoes(r)
	_estrutura_tropas(r)
	_valores_do_gdd(r)
	_so_leitura(r, jogo)
	_velocidade_em_casas(r)
	_velocidades_etapa_2(r)
	_ritmo_do_andar(r)


func _estrutura_construcoes(r) -> void:
	for id in CONSTRUCOES:
		var f = load(PASTA_CONSTRUCOES + id + ".tres")
		if not (f is DadosConstrucao):
			r.checar("ficha %s carrega como DadosConstrucao" % id, false, "veio %s" % f)
			continue
		var erros := []
		if f.id != id: erros.append("id=%s" % f.id)
		if f.nome == "": erros.append("sem nome")
		if not f.tamanho in [Vector2i(1, 1), Vector2i(3, 3), Vector2i(4, 4)]: erros.append("tamanho=%s" % f.tamanho)
		if f.vida <= 0: erros.append("vida=%d" % f.vida)
		if f.tempo_obra < 0: erros.append("tempo_obra negativo")
		if f.producao_tipo != "" and not f.producao_tipo in ["ouro", "madeira", "pedra", "comida"]:
			erros.append("producao_tipo=%s" % f.producao_tipo)
		if f.textura == null:
			if not "textura" in f.provisorios: erros.append("sem textura e sem marcar provisorio")
		else:
			var tam: Vector2 = f.textura.get_size()
			if f.ponto_apoio.x <= 0 or f.ponto_apoio.y <= 0 or f.ponto_apoio.x > tam.x or f.ponto_apoio.y > tam.y:
				erros.append("ponto_apoio %s fora da imagem %s" % [f.ponto_apoio, tam])
		for campo in f.provisorios:
			if not campo in f:
				erros.append("provisorio desconhecido: %s" % campo)
		r.checar("ficha construcao %s valida" % id, erros.is_empty(), str(erros))


func _estrutura_tropas(r) -> void:
	for id in TROPAS:
		var f = load(PASTA_TROPAS + id + ".tres")
		if not (f is DadosTropa):
			r.checar("ficha %s carrega como DadosTropa" % id, false, "veio %s" % f)
			continue
		var erros := []
		if f.id != id: erros.append("id=%s" % f.id)
		if f.nome == "": erros.append("sem nome")
		if f.vida <= 0 or f.dano <= 0: erros.append("vida=%d dano=%d" % [f.vida, f.dano])
		if f.alcance < 1.0 or f.velocidade <= 0.0 or f.intervalo_ataque <= 0.0:
			erros.append("alcance/velocidade/intervalo invalidos")
		if f.animacoes == null or not f.animacoes.has_animation("andar_sudeste"):
			erros.append("sem animacoes")
		for campo in f.provisorios:
			if not campo in f:
				erros.append("provisorio desconhecido: %s" % campo)
		r.checar("ficha tropa %s valida" % id, erros.is_empty(), str(erros))


## Area, tamanho do PNG e pe de cada ficha (assets/construcoes/topdown/COMO_USAR.md).
const ARTE_C2 := {
	"castelo": [Vector2i(4, 4), Vector2(160, 192), Vector2(80, 184)],
	"quartel": [Vector2i(3, 3), Vector2(128, 176), Vector2(64, 168)],
	"serraria": [Vector2i(3, 3), Vector2(128, 176), Vector2(64, 168)],
	"fazenda": [Vector2i(3, 3), Vector2(128, 176), Vector2(64, 168)],
	"pedreira": [Vector2i(3, 3), Vector2(128, 176), Vector2(64, 168)],
	"mina_de_ouro": [Vector2i(3, 3), Vector2(128, 176), Vector2(64, 168)],
	"torre_arqueiros": [Vector2i(1, 1), Vector2(64, 136), Vector2(32, 128)],
	"torre_comando": [Vector2i(1, 1), Vector2(64, 136), Vector2(32, 128)],
}


## O que nao bate na arte de uma ficha: area e pe da tabela, 4 estagios do mesmo tamanho
## do PNG, o pe no meio (x) e embaixo da area (y = altura da area + o que sobra do PNG em
## cima), e nada pintado abaixo do pe.
func erros_da_arte(f: DadosConstrucao) -> Array:
	var e := []
	var t: Array = ARTE_C2[f.id]
	if f.tamanho != t[0]: e.append("area %s" % f.tamanho)
	if f.ponto_apoio != t[2]: e.append("pe %s" % f.ponto_apoio)
	if f.texturas_estagio.size() != 4: e.append("%d estagios" % f.texturas_estagio.size())
	for tex in f.texturas_estagio:
		if tex == null or tex.get_size() != t[1]:
			e.append("png %s" % (tex.get_size() if tex else null))
			continue
		var img := tex.get_image()
		if img.get_used_rect().end.y > int(f.ponto_apoio.y) + 1:
			e.append("pintado abaixo do pe em %s" % tex.resource_path.get_file())
	if f.ponto_apoio.x != t[1].x / 2.0: e.append("pe fora do meio")
	if f.textura != f.texturas_estagio[0] if not f.texturas_estagio.is_empty() else true: e.append("textura != estagio 1")
	return e


## Numeros que o GDD ja define (se o GDD mudar, mude a ficha e este teste juntos).
func _valores_do_gdd(r) -> void:
	var c := func(id): return load(PASTA_CONSTRUCOES + id + ".tres")
	var t := func(id): return load(PASTA_TROPAS + id + ".tres")
	r.checar("GDD: serraria 50 ouro, 10 s", c.call("serraria").custo == {"ouro": 50} and c.call("serraria").tempo_obra == 10)
	r.checar("GDD: fazenda 30 madeira, 10 s", c.call("fazenda").custo == {"madeira": 30} and c.call("fazenda").tempo_obra == 10)
	r.checar("GDD: quartel 60 madeira + 40 pedra, 20 s", c.call("quartel").custo == {"madeira": 60, "pedra": 40} and c.call("quartel").tempo_obra == 20)
	r.checar("GDD: torre 40 madeira + 40 pedra, 20 s", c.call("torre_arqueiros").custo == {"madeira": 40, "pedra": 40} and c.call("torre_arqueiros").tempo_obra == 20)
	r.checar("GDD: pedreira 50 ouro + 20 madeira, 10 s, produz pedra", c.call("pedreira").custo == {"ouro": 50, "madeira": 20}
		and c.call("pedreira").tempo_obra == 10 and c.call("pedreira").producao_tipo == "pedra")
	r.checar("GDD: mina de ouro 40 madeira + 20 pedra, 15 s, produz ouro", c.call("mina_de_ouro").custo == {"madeira": 40, "pedra": 20}
		and c.call("mina_de_ouro").tempo_obra == 15 and c.call("mina_de_ouro").producao_tipo == "ouro")
	var nivel := {}
	for id in ["serraria", "fazenda", "quartel", "pedreira", "mina_de_ouro", "torre_arqueiros"]:
		nivel[id] = c.call(id).nivel_castelo
	r.checar("GDD: castelo nivel 1 libera serraria, fazenda e quartel; nivel 2 pedreira, mina e torre",
		nivel == {"serraria": 1, "fazenda": 1, "quartel": 1, "pedreira": 2, "mina_de_ouro": 2, "torre_arqueiros": 2},
		str(nivel))
	var erros_arte := {}
	for id in ARTE_C2:
		var e := erros_da_arte(c.call(id))
		if not e.is_empty():
			erros_arte[id] = e
	r.checar("arte do lote C2 (COMO_USAR.md): castelo 4x4, producao e quartel 3x3, torres 1x1; 4 estagios do mesmo tamanho; pe no meio da borda de baixo da area e nada desenhado abaixo dele",
		erros_arte.is_empty(), str(erros_arte))
	# copia quebrada: a ficha (uma copia, a de verdade nao muda) com o pe no centro da area
	var no_centro: DadosConstrucao = c.call("castelo").duplicate()
	no_centro.ponto_apoio = Vector2(80, 184 - 64)
	r.checar("copia quebrada (pe no centro da area): o teste REPROVA", not erros_da_arte(no_centro).is_empty())
	r.checar("GDD: castelo 200 ouro, 30 s (area 4x4 da arte nova)", c.call("castelo").custo == {"ouro": 200} and c.call("castelo").tempo_obra == 30 and c.call("castelo").tamanho == Vector2i(4, 4))
	var tc = c.call("torre_comando")
	r.checar("torre de comando: sem custo, nao constroi, nao move, 1 por base",
		tc.custo.is_empty() and not tc.construivel and not tc.movivel and tc.maximo_por_base == 1
		and tc.textura == c.call("torre_arqueiros").textura and tc.tamanho == Vector2i.ONE)
	r.checar("castelo: nao aparece na loja, nao move, 1 por base", not c.call("castelo").construivel
		and not c.call("castelo").movivel and c.call("castelo").maximo_por_base == 1)
	r.checar("GDD: soldado 10 comida, 5 s", t.call("soldado").custo == {"comida": 10} and t.call("soldado").tempo_treino == 5)
	r.checar("GDD: arqueiro 15 comida, 8 s", t.call("arqueiro").custo == {"comida": 15} and t.call("arqueiro").tempo_treino == 8)
	r.checar("GDD: mago 30 comida + 10 ouro, 15 s", t.call("mago").custo == {"comida": 30, "ouro": 10} and t.call("mago").tempo_treino == 15)
	r.checar("GDD: monstros nao tem custo", TROPAS.slice(3).all(func(id): return t.call(id).custo.is_empty()))


## Regra de ouro: nenhuma operacao do jogo altera uma ficha. Roda as operacoes que usam
## fichas e compara cada uma com uma copia lida de novo do disco (sem cache).
func _so_leitura(r, jogo: Node) -> void:
	var fichas := []
	for id in CONSTRUCOES: fichas.append(PASTA_CONSTRUCOES + id + ".tres")
	for id in TROPAS: fichas.append(PASTA_TROPAS + id + ".tres")

	# operacoes: pagar e checar custo com o proprio Dictionary da ficha
	var original: Dictionary = jogo.recursos.duplicate()
	jogo.recursos = {"ouro": 9999, "madeira": 9999, "pedra": 9999, "comida": 9999}
	for caminho in fichas:
		var f = load(caminho)
		jogo.tem(f.custo)
		jogo.gastar(f.custo)
	jogo.recursos = original
	jogo.recursos_mudaram.emit()

	var mudaram := []
	for caminho in fichas:
		var usada = load(caminho)
		var do_disco = ResourceLoader.load(caminho, "", ResourceLoader.CACHE_MODE_IGNORE)
		for p in usada.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usada.get(p.name) != do_disco.get(p.name):
				mudaram.append("%s.%s" % [caminho.get_file(), p.name])
	r.checar("fichas continuam iguais ao disco depois das operacoes", mudaram.is_empty(), str(mudaram))


## Mapa de mentira so com o que goblin e tropa usam ao ligar: casa (x, y) -> pixels.
## lado 0: losango de 32x16 (o isometrico de hoje); lado 32: casa quadrada de 32x32.
const MAPA_FALSO := """extends Node2D
var lado := 0.0
func mundo_de(p: Vector2) -> Vector2:
	if lado == 0.0:
		return p.x * Vector2(16, 8) + p.y * Vector2(-16, 8)
	return p * lado
func centro_da_casa(c: Vector2i) -> Vector2:
	return mundo_de(Vector2(c) + Vector2(0.5, 0.5))
"""


## Velocidade da ficha em casas por segundo: o goblin e a tropa que luta andam o mesmo numero
## de casas no mapa isometrico e no de casas de 32 px (lote 1 da etapa 2).
func _velocidade_em_casas(r) -> void:
	var goblin := FileAccess.get_file_as_string("res://inimigos/goblin.gd")
	var luta := FileAccess.get_file_as_string("res://tropas/tropa_luta.gd")
	r.checar("velocidade em casas por segundo: goblin e soldado andam o mesmo numero de casas no mapa isometrico e no de 32 px (igual a ficha)",
		_problemas_velocidade(goblin, luta).is_empty(), str(_problemas_velocidade(goblin, luta)))
	var g_velho := goblin.replace("	velocidade = FICHA.velocidade\n",
		"	var passo_px: float = (m.centro_da_casa(Vector2i(1, 0)) - m.centro_da_casa(Vector2i.ZERO)).length()\n	velocidade = FICHA.velocidade / passo_px\n")
	var l_velho := luta.replace("	_velocidade = f.velocidade\n",
		"	var passo_px: float = (m.mundo_de(Vector2(1, 0)) - m.mundo_de(Vector2.ZERO)).length()\n	_velocidade = f.velocidade / passo_px\n")
	r.checar("copia quebrada (goblin dividindo pelo tamanho da casa): o teste da velocidade REPROVA",
		g_velho != goblin and not _problemas_velocidade(g_velho, luta).is_empty())
	r.checar("copia quebrada (tropa dividindo pelo tamanho da casa): o teste da velocidade REPROVA",
		l_velho != luta and not _problemas_velocidade(goblin, l_velho).is_empty())


func _problemas_velocidade(fonte_goblin: String, fonte_luta: String) -> Array:
	var problemas := []
	var sg := GDScript.new()
	sg.source_code = fonte_goblin
	var sl := GDScript.new()
	sl.source_code = fonte_luta
	var sm := GDScript.new()
	sm.source_code = MAPA_FALSO
	if sg.reload() != OK or sl.reload() != OK or sm.reload() != OK:
		return ["copia nao compila"]
	var soldado: DadosTropa = load(PASTA_TROPAS + "soldado.tres")
	var goblin: DadosTropa = load(PASTA_TROPAS + "goblin.tres")
	for lado in [0.0, 32.0]:
		var m: Node2D = sm.new()
		m.lado = lado
		var g: Node2D = sg.new()
		g.configurar(m, null, null, Vector2i(3, 3), 0.0)
		var t: Node2D = sl.new()
		t.configurar(m, soldado, Vector2(3, 3))
		if not is_equal_approx(g.velocidade, goblin.velocidade):
			problemas.append("goblin %.3f casas/s com casa de %d px (ficha %.3f)" % [g.velocidade, lado, goblin.velocidade])
		if not is_equal_approx(t._velocidade, soldado.velocidade):
			problemas.append("soldado %.3f casas/s com casa de %d px (ficha %.3f)" % [t._velocidade, lado, soldado.velocidade])
		g.free()
		t.free()
		m.free()
	return problemas


## Velocidades da etapa 2 (decisao do Allan, lote 4), em casas por segundo: heroi 1,7 (ate
## 2,04 com a Agilidade), goblin 1,35 e as tropas a 0,68 do que eram. O heroi corre mais que
## o goblin (pode fugir) e o goblin mais que as tropas.
func _velocidades_etapa_2(r) -> void:
	var h: Node = load("res://heroi/heroi.gd").new()
	var heroi: float = h.velocidade
	h.free()
	var v := {}
	for t in ["goblin", "soldado", "arqueiro", "esqueleto", "mago", "ogro"]:
		v[t] = (load("res://tropas/fichas/%s.tres" % t) as Resource).velocidade
	var certo := {"goblin": 1.35, "soldado": 1.14, "arqueiro": 1.14, "esqueleto": 1.14, "mago": 0.95, "ogro": 0.76}
	var erros := []
	for t in certo:
		if not is_equal_approx(v[t], certo[t]):
			erros.append("%s %s" % [t, v[t]])
	r.checar("velocidades da etapa 2: heroi 1,7, goblin 1,35, soldado/arqueiro/esqueleto 1,14, mago 0,95, ogro 0,76",
		is_equal_approx(heroi, 1.7) and erros.is_empty(), "heroi %s %s" % [heroi, erros])
	r.checar("o heroi corre mais que o goblin, e o goblin mais que qualquer tropa (mago e ogro os mais lentos)",
		heroi > v.goblin and v.goblin > v.soldado and v.soldado > v.mago and v.mago > v.ogro)
	r.checar("tropas a 0,68 da velocidade de antes da etapa 2 (1,6771 / 1,3975 / 1,118)",
		absf(v.soldado - 1.6771 * 0.68) < 0.005 and absf(v.mago - 1.3975 * 0.68) < 0.005 and absf(v.ogro - 1.118 * 0.68) < 0.005)


## QA (etapa 2): com a casa de 32 px e as velocidades novas, o "andar" (8 quadros/s na arte)
## faria o pe escorregar. Tropa.ritmo_andar liga o ritmo a velocidade: cada tropa anda no
## chao os mesmos px por quadro de antes da etapa 2 (velocidade antiga no isometrico / 8).
func _ritmo_do_andar(r) -> void:
	var fonte := FileAccess.get_file_as_string("res://tropas/tropa.gd")
	r.checar("o andar acompanha o chao: px por quadro iguais aos de antes da etapa 2 (soldado 3,75, goblin 4,5, mago 3,125, ogro 2,5)",
		_px_por_quadro_errados(load("res://tropas/tropa.gd")).is_empty(), str(_px_por_quadro_errados(load("res://tropas/tropa.gd"))))
	var fixo := GDScript.new()
	fixo.source_code = fonte.replace("	return vel_casas * casa_px / PX_POR_QUADRO_ANDAR.get(id, 3.75) / quadros_por_s", "	return 1.0")
	r.checar("copia quebrada (andar no ritmo fixo de 8 quadros/s): o teste REPROVA",
		fixo.source_code != fonte and fixo.reload() == OK and not _px_por_quadro_errados(fixo).is_empty())


## Tropas cujo andar, na velocidade da ficha e na casa de 32 px, nao passa um quadro a cada
## (px/s de antes da etapa 2) / 8 px. tropa = o script com ritmo_andar.
func _px_por_quadro_errados(tropa) -> Array:
	var antes := {"soldado": 1.6771, "arqueiro": 1.6771, "esqueleto": 1.6771, "mago": 1.3975, "ogro": 1.118, "goblin": 2.0125}
	var erros := []
	for t in antes:
		var f: Resource = load("res://tropas/fichas/%s.tres" % t)
		var fps: float = f.animacoes.get_animation_speed("andar_sudeste") * tropa.ritmo_andar(t, f.velocidade, 32.0, f.animacoes.get_animation_speed("andar_sudeste"))
		var px: float = f.velocidade * 32.0 / fps
		var era: float = antes[t] * 17.8885 / 8.0
		if absf(px - era) > 0.01:
			erros.append("%s %.2f px (era %.2f)" % [t, px, era])
	return erros
