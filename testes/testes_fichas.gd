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


func _estrutura_construcoes(r) -> void:
	for id in CONSTRUCOES:
		var f = load(PASTA_CONSTRUCOES + id + ".tres")
		if not (f is DadosConstrucao):
			r.checar("ficha %s carrega como DadosConstrucao" % id, false, "veio %s" % f)
			continue
		var erros := []
		if f.id != id: erros.append("id=%s" % f.id)
		if f.nome == "": erros.append("sem nome")
		if f.tamanho != Vector2i(1, 1) and f.tamanho != Vector2i(2, 2): erros.append("tamanho=%s" % f.tamanho)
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
	var novas := []
	for id in ["fazenda", "pedreira", "mina_de_ouro"]:
		var f = c.call(id)
		if f.textura == null or f.textura.get_size() != Vector2(128, 128) or f.tamanho != Vector2i(2, 2) \
				or f.ponto_apoio != Vector2(64, 104):
			novas.append(id)
	r.checar("arte nova: fazenda, pedreira e mina 128x128, 2x2, pe em x 64, y 104", novas.is_empty(), str(novas))
	r.checar("GDD: castelo 200 ouro, 30 s, 2x2", c.call("castelo").custo == {"ouro": 200} and c.call("castelo").tempo_obra == 30 and c.call("castelo").tamanho == Vector2i(2, 2))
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
