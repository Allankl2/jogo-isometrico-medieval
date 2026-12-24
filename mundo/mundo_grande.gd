extends RefCounted
## Gerador do mundo grande (lote M5b do mundo grande): 192x192 casas (12x12 pedacos de 16x16),
## sem fosso e sem ponte, com mar nos 4 lados. So dados (mundo/dados_mundo.gd), sem nenhum
## no; o jogo ainda nao usa (fica atras da chave Jogo.MUNDO_GRANDE, desligada).
## Mesma semente = mesmo mundo, em qualquer aparelho: cada etapa tem o proprio sorteio.
##
## Ordem: mar > centro seco (sorteado) > caminho > lagoas (nunca perto do centro) > nivel de
## corrupcao a partir do centro > arvores e pedras > "redondo" (tudo ligado ao centro) >
## nascimento do heroi (sorteado na faixa seca) > arvores e pedras garantidas perto dele.
##
## Garantias, por construcao:
## - ate RAIO_LIMPO casas do centro e sempre terra limpa (nivel 0); corrupcao forte (nivel 2)
##   nunca antes de RAIO_FORTE e sempre depois de RAIO_FORTE + IRREGULAR_FORTE (70); no meio,
##   transicao (nivel 1), com a borda irregular;
## - nenhuma lagoa a ate RAIO_SEM_LAGOA casas do centro (em x e em y): a fundacao no centro
##   (26x26) sempre serve, e o heroi, que nasce perto, sempre chega la andando;
## - o heroi nasce numa casa andavel da faixa seca, a ate RAIO_NASCIMENTO casas do centro;
## - MIN_ARVORES_PERTO arvores e MIN_PEDRAS_PERTO pedras a ate RAIO_RECURSOS do nascimento.
## Arvores e pedras nunca encostam uma na outra (nem na diagonal) e, dentro da area sem
## lagoa, nunca fecham passagem.

const Dados := preload("res://mundo/dados_mundo.gd")
const Gerador := preload("res://mundo/gerador_mundo.gd")

# valores provisorios (o GDD nao define; corrupcao: decisao D1 do plano, 24/12)
const PEDACOS_DE_LADO := 12        ## 12 x 16 = 192 casas de lado
const BORDA_MAR := 3               ## casas de mar em volta, nos 4 lados
const DESVIO_CENTRO := 24          ## o centro seco cai ate 24 casas do meio do mundo (x e y)
const RAIO_LIMPO := 20.0           ## ate aqui do centro: sempre terra limpa (nivel 0)
const RAIO_FORTE := 64.0           ## antes daqui: nunca corrupcao forte (nivel 2)
const IRREGULAR_LIMPO := 4.0       ## a borda do limpo vai de 20 a 24 casas, pelo ruido
const IRREGULAR_FORTE := 6.0       ## a borda do forte vai de 64 a 70 casas, pelo ruido
const FREQUENCIA_RUIDO := 0.08     ## manchas de umas 12 casas na borda da corrupcao
const RAIO_SEM_LAGOA := 30         ## sem lagoa ate 30 casas do centro (em x e em y)
const RAIO_NASCIMENTO := 14        ## o heroi nasce ate 14 casas do centro (na faixa seca)
const LIVRE_NASCIMENTO := 1        ## casas sem objeto em volta do nascimento
const TENTATIVAS_NASCIMENTO := 200
const RAIO_RECURSOS := 12          ## casas do nascimento onde as arvores e pedras sao garantidas
const MIN_ARVORES_PERTO := 6
const MIN_PEDRAS_PERTO := 3
const TENTATIVAS_RECURSO := 400
const DESVIO_CAMINHO := 24         ## o caminho sobe ou desce ate 24 casas da linha do centro
const FREQUENCIA_CAMINHO := 0.04
# etapas do sorteio (as do gerador da rua vao de 1 a 3)
const ETAPA_CENTRO := 11
const ETAPA_CAMINHO := 12
const ETAPA_CORRUPCAO := 13
const ETAPA_NASCIMENTO := 14
const ETAPA_RECURSOS := 15


## Gera o mundo grande da semente. O centro seco fica em d.origem_corrupcao (tambem
## d.chegada, de onde sai o "redondo") e o nascimento do heroi em d.nascimento.
static func gerar(semente: int) -> RefCounted:
	var lado := PEDACOS_DE_LADO * Dados.LADO_PEDACO
	var d: RefCounted = Dados.new(semente, lado)
	d.borda_mar = BORDA_MAR
	for y in lado:
		for x in lado:
			d.chao[y * lado + x] = Dados.AGUA if no_mar(Vector2i(x, y), lado) else Dados.TERRA
	var centro := centro_seco(semente, lado)
	d.origem_corrupcao = centro
	d.chegada = centro
	_tracar_caminho(d)
	# lagoas: as do gerador da rua, com a area perto do centro protegida so nesta etapa
	d.protegida = area_sem_lagoa(centro)
	Gerador._lagoas(d, PEDACOS_DE_LADO)
	d.protegida = Rect2i()
	_corrupcao(d)
	var rng := Gerador._sorteio(semente, Gerador.ETAPA_OBJETOS)
	Gerador._espalhar(d, rng, Dados.ARVORE, roundi(Gerador.DENSIDADE_ARVORES * lado * lado))
	Gerador._espalhar(d, rng, Dados.PEDRA, roundi(Gerador.DENSIDADE_PEDRAS * lado * lado))
	Gerador.fechar_areas(d)
	d.nascimento = sortear_nascimento(d)
	var rr := Gerador._sorteio(semente, ETAPA_RECURSOS)
	garantir_perto(d, rr, Dados.ARVORE, MIN_ARVORES_PERTO)
	garantir_perto(d, rr, Dados.PEDRA, MIN_PEDRAS_PERTO)
	return d


## true se a casa e do mar da borda (as BORDA_MAR casas de fora, nos 4 lados).
static func no_mar(casa: Vector2i, lado: int) -> bool:
	return casa.x < BORDA_MAR or casa.y < BORDA_MAR or casa.x >= lado - BORDA_MAR or casa.y >= lado - BORDA_MAR


## Centro seco da semente: perto do meio do mundo, ate DESVIO_CENTRO casas em x e em y.
static func centro_seco(semente: int, lado: int) -> Vector2i:
	var rng := Gerador._sorteio(semente, ETAPA_CENTRO)
	var meio := lado / 2
	return Vector2i(meio + rng.randi_range(-DESVIO_CENTRO, DESVIO_CENTRO),
		meio + rng.randi_range(-DESVIO_CENTRO, DESVIO_CENTRO))


## Quadrado em volta do centro onde nao nasce lagoa.
static func area_sem_lagoa(centro: Vector2i) -> Rect2i:
	return Rect2i(centro - Vector2i.ONE * RAIO_SEM_LAGOA, Vector2i.ONE * (2 * RAIO_SEM_LAGOA + 1))


## Regra pura da corrupcao. distancia: casas ate o centro seco; ruido: 0 a 1 (so empurra as
## bordas para fora: ate RAIO_LIMPO e sempre 0, antes de RAIO_FORTE nunca e 2).
static func nivel_corrupcao(distancia: float, ruido: float) -> int:
	if distancia <= RAIO_LIMPO + ruido * IRREGULAR_LIMPO:
		return 0
	if distancia < RAIO_FORTE + ruido * IRREGULAR_FORTE:
		return 1
	return 2


static func _corrupcao(d: RefCounted) -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = hash([d.semente, ETAPA_CORRUPCAO])
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = FREQUENCIA_RUIDO
	var lado: int = d.tamanho
	var centro := Vector2(d.origem_corrupcao)
	for y in lado:
		for x in lado:
			var n := clampf((ruido.get_noise_2d(x, y) + 1.0) / 2.0, 0.0, 1.0)
			d.nivel[y * lado + x] = nivel_corrupcao(Vector2(x, y).distance_to(centro), n)


## Caminho de mar a mar (oeste para leste), seguindo um ruido suave em volta da linha do
## centro. Sobe ou desce no maximo 1 casa por coluna, com o degrau nas duas linhas.
static func _tracar_caminho(d: RefCounted) -> void:
	var lado: int = d.tamanho
	var linha: int = d.origem_corrupcao.y
	var y_min := maxi(linha - DESVIO_CAMINHO, BORDA_MAR + 1)
	var y_max := mini(linha + DESVIO_CAMINHO, lado - BORDA_MAR - 2)
	var ruido := FastNoiseLite.new()
	ruido.seed = hash([d.semente, ETAPA_CAMINHO])
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = FREQUENCIA_CAMINHO
	var y := clampi(linha + roundi(ruido.get_noise_1d(BORDA_MAR) * DESVIO_CAMINHO), y_min, y_max)
	for x in range(BORDA_MAR, lado - BORDA_MAR):
		var alvo := clampi(linha + roundi(ruido.get_noise_1d(x) * DESVIO_CAMINHO), y_min, y_max)
		var novo := clampi(alvo, y - 1, y + 1)
		d.chao[d.indice(Vector2i(x, y))] = Dados.CAMINHO
		y = novo
		d.chao[d.indice(Vector2i(x, y))] = Dados.CAMINHO


## Casa sorteada para o heroi nascer: andavel, na faixa seca (nivel 0), a ate
## RAIO_NASCIMENTO do centro e sem objeto em volta. Sem sorte, o proprio centro.
static func sortear_nascimento(d: RefCounted) -> Vector2i:
	var rng := Gerador._sorteio(d.semente, ETAPA_NASCIMENTO)
	var centro: Vector2i = d.origem_corrupcao
	for i in TENTATIVAS_NASCIMENTO:
		var c := centro + Vector2i(rng.randi_range(-RAIO_NASCIMENTO, RAIO_NASCIMENTO),
			rng.randi_range(-RAIO_NASCIMENTO, RAIO_NASCIMENTO))
		if Vector2(c).distance_to(Vector2(centro)) <= RAIO_NASCIMENTO and d.andavel(c) \
				and d.nivel_em(c) == 0 and not _objeto_perto(d, c, LIVRE_NASCIMENTO):
			return c
	return centro


static func _objeto_perto(d: RefCounted, casa: Vector2i, raio: int) -> bool:
	for dy in range(-raio, raio + 1):
		for dx in range(-raio, raio + 1):
			if d.objeto_em(casa + Vector2i(dx, dy)) != Dados.NADA:
				return true
	return false


## Quantos objetos "tipo" ha a ate RAIO_RECURSOS casas do nascimento.
static func contar_perto(d: RefCounted, tipo: int) -> int:
	var qtd := 0
	for dy in range(-RAIO_RECURSOS, RAIO_RECURSOS + 1):
		for dx in range(-RAIO_RECURSOS, RAIO_RECURSOS + 1):
			var c: Vector2i = d.nascimento + Vector2i(dx, dy)
			if d.objeto_em(c) == tipo and Vector2(c).distance_to(Vector2(d.nascimento)) <= RAIO_RECURSOS:
				qtd += 1
	return qtd


## Poe objetos "tipo" perto do nascimento ate ter "minimo": na terra, sem encostar em outro
## objeto, longe do nascimento (LIVRE_NASCIMENTO) e dentro da area sem lagoa, onde um objeto
## sozinho nunca fecha passagem. Devolve quantos pos.
static func garantir_perto(d: RefCounted, rng: RandomNumberGenerator, tipo: int, minimo: int) -> int:
	var faltam := minimo - contar_perto(d, tipo)
	var postos := 0
	var sem_lagoa := area_sem_lagoa(d.origem_corrupcao).grow(-1)
	var tentativas := 0
	while postos < faltam and tentativas < TENTATIVAS_RECURSO:
		tentativas += 1
		var c: Vector2i = d.nascimento + Vector2i(rng.randi_range(-RAIO_RECURSOS, RAIO_RECURSOS),
			rng.randi_range(-RAIO_RECURSOS, RAIO_RECURSOS))
		if Vector2(c).distance_to(Vector2(d.nascimento)) > RAIO_RECURSOS or not sem_lagoa.has_point(c) \
				or d.chao_em(c) != Dados.TERRA or d.objeto_em(c) != Dados.NADA or Gerador._tem_vizinho(d, c) \
				or (absi(c.x - d.nascimento.x) <= LIVRE_NASCIMENTO and absi(c.y - d.nascimento.y) <= LIVRE_NASCIMENTO):
			continue
		d.objeto[d.indice(c)] = tipo
		postos += 1
	return postos
