extends RefCounted
## Gerador do mundo por semente (lote M1 do mapa novo). Gera os DADOS do mundo inteiro de
## uma vez (mundo/dados_mundo.gd), sem nenhum no: o mundo tem fim (ate 192x192 casas), entao
## cabe na memoria, e andar nunca precisa gerar nada (so mostrar). Mesma semente e mesmo
## tamanho = mesmo mundo, em qualquer aparelho.
## Um bioma so por enquanto: a corrupcao (rua/bioma.gd), com a faixa de terra seca e segura
## perto da ponte e o roxo mais longe. Decisoes do Allan (22/12).
## Ordem: fosso (e mar, se pedido) > caminho da ponte ate a outra borda > lagoas > nivel de
## corrupcao > arvores e pedras > conferencia do "redondo" (nenhuma area fechada).
## Cada etapa tem o proprio sorteio (semente + numero da etapa): mudar uma nao muda as outras.
## Ainda nao e usado pelo jogo: a rua passa a ler daqui no M2.

const Dados := preload("res://mundo/dados_mundo.gd")
const Bioma := preload("res://rua/bioma.gd")

# valores provisorios (o GDD nao define); os da rua de hoje quando ja existiam
const LARGURA_FOSSO := 2           ## colunas x = 0 e 1 (como a rua)
const BORDA_MAR := 3               ## casas de mar em volta, quando pedido (mundo grande)
const CAMINHO_RETO := 6            ## casas retas e largas logo depois da ponte
const DESVIO_CAMINHO_MIN := 6      ## casas: quanto o caminho pode subir/descer (rua: 6)
const FRACAO_DESVIO := 0.125       ## no mundo grande o desvio cresce: 1/8 do lado
const FREQUENCIA_CAMINHO := 0.06   ## curvas do caminho (ruido)
const LAGOAS_POR_PEDACO := 1.0 / 3.0  ## rua de hoje: 3 lagoas em 9 pedacos
const LONGE_DO_CAMINHO := 2        ## casas entre lagoa e caminho
const DENSIDADE_ARVORES := 70.0 / 2304.0  ## rua de hoje: 70 arvores em 48x48
const DENSIDADE_PEDRAS := 25.0 / 2304.0
const LIVRE_PERTO_DA_PONTE := 4    ## casas sem objeto em volta da chegada
const TENTATIVAS_POR_OBJETO := 60
const TENTATIVAS_POR_LAGOA := 70
# etapas do sorteio
const ETAPA_LAGOAS := 1
const ETAPA_OBJETOS := 2
const ETAPA_CAMINHO := 3


## Gera o mundo de lado_pedacos x lado_pedacos pedacos (16 casas cada). borda_mar: mar em
## volta (menos no lado do fosso). protegida: area da base. Nenhuma etapa mexe nela (mar,
## caminho, lagoas, arvores, pedras e a conferencia): fica terra limpa para a base.
## linha_ponte: linha da ponte (-1 = o meio; a rua maior do APK de teste usa a da rua normal).
static func gerar(semente: int, lado_pedacos: int, borda_mar := false, protegida := Rect2i(),
		linha_ponte := -1) -> RefCounted:
	var lado := lado_pedacos * Dados.LADO_PEDACO
	var d: RefCounted = Dados.new(semente, lado)
	d.protegida = protegida
	var linha := lado / 2 if linha_ponte < 0 else linha_ponte
	var ponte: Array[Vector2i] = [Vector2i(0, linha), Vector2i(1, linha), Vector2i(0, linha + 1), Vector2i(1, linha + 1)]
	d.casas_ponte = ponte
	d.chegada = Vector2i(LARGURA_FOSSO, linha)
	d.origem_corrupcao = Vector2i(LARGURA_FOSSO - 1, linha)
	var mar := BORDA_MAR if borda_mar else 0
	for y in lado:
		for x in lado:
			var t := Dados.TERRA
			if x < LARGURA_FOSSO:
				t = Dados.FOSSO
			elif mar > 0 and (y < mar or y >= lado - mar or x >= lado - mar) and not protegida.has_point(Vector2i(x, y)):
				t = Dados.AGUA
			d.chao[y * lado + x] = t
	_tracar_caminho(d, mar)
	_lagoas(d, lado_pedacos)
	var bioma := Bioma.new(semente)
	for y in lado:
		for x in lado:
			d.nivel[y * lado + x] = bioma.nivel(Vector2i(x, y), d.origem_corrupcao)
	var rng := _sorteio(semente, ETAPA_OBJETOS)
	_espalhar(d, rng, Dados.ARVORE, roundi(DENSIDADE_ARVORES * lado * lado))
	_espalhar(d, rng, Dados.PEDRA, roundi(DENSIDADE_PEDRAS * lado * lado))
	fechar_areas(d)
	return d


## Sorteio proprio de uma etapa (o mesmo em qualquer aparelho).
static func _sorteio(semente: int, etapa: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([semente, etapa])
	return rng


## Desvio maximo do caminho (casas) num mundo de "lado" casas.
static func desvio_caminho(lado: int) -> int:
	return maxi(DESVIO_CAMINHO_MIN, int(lado * FRACAO_DESVIO))


## Caminho da chegada da ponte ate a ultima coluna de terra: reto e largo no comeco, depois
## segue um ruido suave. Sobe ou desce no maximo 1 casa por coluna, com o degrau marcado
## nas duas linhas (sempre ligado de lado, nunca so na diagonal).
static func _tracar_caminho(d: RefCounted, mar: int) -> void:
	var lado: int = d.tamanho
	var linha: int = d.chegada.y
	var desvio := desvio_caminho(lado)
	var y_min := maxi(linha - desvio, mar + 1)
	var y_max := mini(linha + desvio, lado - mar - 2)
	var ruido := FastNoiseLite.new()
	ruido.seed = hash([d.semente, ETAPA_CAMINHO])
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = FREQUENCIA_CAMINHO
	var y := linha
	for x in range(LARGURA_FOSSO, lado - mar):
		if x - LARGURA_FOSSO < CAMINHO_RETO:
			_marcar_caminho(d, Vector2i(x, linha))
			_marcar_caminho(d, Vector2i(x, linha + 1))
			continue
		var alvo := clampi(linha + roundi(ruido.get_noise_1d(x) * desvio), y_min, y_max)
		var novo := clampi(alvo, y - 1, y + 1)
		_marcar_caminho(d, Vector2i(x, y))
		y = novo
		_marcar_caminho(d, Vector2i(x, y))


## Marca a casa como caminho, menos dentro da area da base (a base faz a propria entrada).
static func _marcar_caminho(d: RefCounted, c: Vector2i) -> void:
	if not d.protegida.has_point(c):
		d.chao[d.indice(c)] = Dados.CAMINHO


static func _perto_do_caminho(d: RefCounted, casa: Vector2i, raio: int) -> bool:
	for dy in range(-raio, raio + 1):
		for dx in range(-raio, raio + 1):
			if d.chao_em(casa + Vector2i(dx, dy)) == Dados.CAMINHO:
				return true
	return false


## Lagoas: elipses pequenas na terra, longe do caminho e da ponte (regra da rua de hoje).
static func _lagoas(d: RefCounted, lado_pedacos: int) -> void:
	var rng := _sorteio(d.semente, ETAPA_LAGOAS)
	var lado: int = d.tamanho
	var qtd := maxi(1, roundi(LAGOAS_POR_PEDACO * lado_pedacos * lado_pedacos))
	var feitas := 0
	var tentativas := 0
	while feitas < qtd and tentativas < qtd * TENTATIVAS_POR_LAGOA:
		tentativas += 1
		var c := Vector2i(rng.randi_range(8, lado - 4), rng.randi_range(3, lado - 4))
		var rx := rng.randf_range(1.5, 3.0)
		var ry := rng.randf_range(1.2, 2.5)
		var casas: Array[Vector2i] = []
		var ok := true
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if pow(dx / rx, 2) + pow(dy / ry, 2) > 1.0:
					continue
				var casa := c + Vector2i(dx, dy)
				if not d.dentro(casa) or d.chao_em(casa) != Dados.TERRA or _perto_do_caminho(d, casa, LONGE_DO_CAMINHO) \
						or d.protegida.has_point(casa):
					ok = false
				casas.append(casa)
		if ok:
			for casa in casas:
				d.chao[d.indice(casa)] = Dados.AGUA
			feitas += 1


## Espalha qtd objetos na terra (fora do caminho e da agua), longe da chegada da ponte e
## sem encostar em outro objeto (nem na diagonal): objetos sozinhos nunca fecham passagem.
static func _espalhar(d: RefCounted, rng: RandomNumberGenerator, tipo: int, qtd: int) -> void:
	var lado: int = d.tamanho
	var feitos := 0
	var tentativas := 0
	while feitos < qtd and tentativas < qtd * TENTATIVAS_POR_OBJETO:
		tentativas += 1
		var casa := Vector2i(rng.randi_range(LARGURA_FOSSO, lado - 1), rng.randi_range(0, lado - 1))
		if d.chao_em(casa) != Dados.TERRA or d.objeto_em(casa) != Dados.NADA or _tem_vizinho(d, casa) \
				or d.protegida.has_point(casa) \
				or Vector2(casa).distance_to(Vector2(d.chegada)) <= LIVRE_PERTO_DA_PONTE:
			continue
		d.objeto[d.indice(casa)] = tipo
		feitos += 1


static func _tem_vizinho(d: RefCounted, casa: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dy != 0) and d.objeto_em(casa + Vector2i(dx, dy)) != Dados.NADA:
				return true
	return false


## Casas andaveis que se ligam a chegada da ponte (andando de lado, nunca so na diagonal).
static func alcancaveis(d: RefCounted) -> Dictionary:
	var vistas := {}
	if not d.andavel(d.chegada):
		return vistas
	var fila: Array[Vector2i] = [d.chegada]
	vistas[d.chegada] = true
	var lados: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not fila.is_empty():
		var c: Vector2i = fila.pop_back()
		for l in lados:
			var v: Vector2i = c + l
			if not vistas.has(v) and d.andavel(v):
				vistas[v] = true
				fila.append(v)
	return vistas


## Conferencia do "redondo": terra que nao se liga a ponte (area fechada por agua) vira
## agua, com o objeto que tiver. Objeto encostado numa casa alcancavel fica (e so obstaculo).
## A area protegida (a base) nunca muda. Devolve quantas casas mudaram (tambem em d.consertos).
static func fechar_areas(d: RefCounted) -> int:
	var vistas := alcancaveis(d)
	var lado: int = d.tamanho
	var lados: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var mudou := 0
	for y in lado:
		for x in lado:
			var c := Vector2i(x, y)
			if not d.em_terra(c) or vistas.has(c) or d.protegida.has_point(c):
				continue
			var encosta := false
			if d.objeto_em(c) != Dados.NADA:
				for l in lados:
					if vistas.has(c + l):
						encosta = true
			if encosta:
				continue
			d.chao[d.indice(c)] = Dados.AGUA
			d.objeto[d.indice(c)] = Dados.NADA
			mudou += 1
	d.consertos += mudou
	return mudou
