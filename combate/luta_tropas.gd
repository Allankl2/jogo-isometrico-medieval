extends RefCounted
## Regras da luta das tropas (Etapa 3, lote T4), em funcoes puras (testaveis sem cena).
## Vida, dano, alcance, velocidade e intervalo vem da ficha da tropa (so leitura); aqui
## ficam os numeros que o GDD ainda nao define, todos provisorios.
## Distancias em casas, medidas no mapa (pos_mapa).

const VISAO := 6.0            ## casas: a tropa ve inimigos ate aqui (provisorio, decidido no plano do T4)
const RAIO_AREA_MAGO := 1.0   ## casas em volta do alvo que o golpe do mago tambem acerta (provisorio)
const TIPOS_AREA := ["mago"]  ## tropas cujo golpe acerta uma area em volta do alvo
## Quadro (0 a 2) da animacao "atacar" (3 quadros a 10 por segundo) em que o golpe sai:
## o quadro 2, como no goblin (provisorio: a arte nao marca o quadro do golpe).
const QUADRO_DANO := 1
const FOLGA_ALCANCE := 0.3    ## o golpe ainda pega se o alvo se afastou um pouco
const PARAR_NO_ALCANCE := 0.9 ## anda ate ficar a 90% do alcance (para nao ficar na borda)
## Maior tempo (s) de um quadro na luta: depois de Alt+Tab ou de um quadro lento, o tempo vem
## grande e a animacao andaria varias voltas de uma vez (golpes a mais). Provisorio.
const PASSO_MAXIMO := 0.1
const AFASTAR_OUTRAS := 0.6   ## casas: tropas nao ficam uma em cima da outra
const RAIO_PE := 0.25


## O inimigo vivo mais perto de pos, ate "visao" casas (null se nenhum).
static func mais_perto(pos: Vector2, inimigos: Array, visao := VISAO) -> Node:
	var melhor: Node = null
	var menor := visao
	for e in inimigos:
		if not is_instance_valid(e) or not e.esta_vivo():
			continue
		var d: float = pos.distance_to(e.pos_mapa)
		if d <= menor:
			menor = d
			melhor = e
	return melhor


## Inimigos vivos a ate "raio" casas do centro (o golpe em area do mago).
static func alvos_da_area(centro: Vector2, inimigos: Array, raio := RAIO_AREA_MAGO) -> Array:
	var lista := []
	for e in inimigos:
		if is_instance_valid(e) and e.esta_vivo() and centro.distance_to(e.pos_mapa) <= raio + 0.001:
			lista.append(e)
	return lista
