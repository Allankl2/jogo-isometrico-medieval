extends RefCounted
## Direcoes do heroi: as 4 retas da tela (etapa 2, visao de cima). Enquanto o heroi ainda
## usa a arte isometrica (ate o lote 4), cada direcao reta mostra a diagonal que anda no
## mesmo eixo do mapa: direita = +x (sudeste), baixo = +y (sudoeste), cima = -y (nordeste),
## esquerda = -x (noroeste). O save v7 e convertido por essa mesma tabela.

const DIRECOES := ["direita", "baixo", "cima", "esquerda"]
const PADRAO := "baixo"  ## direcao desconhecida (save estragado ou de fora)
## Folga na diagonal: so troca de direcao quando um eixo passa o outro em mais de 25%
## (perto dos 45 graus fica a direcao que ja era, sem ficar trocando). Provisorio.
const FOLGA := 0.25

## Nome da arte isometrica de cada direcao reta.
const ARTE := {"direita": "sudeste", "baixo": "sudoeste", "cima": "nordeste", "esquerda": "noroeste"}

## Direcao reta de cada nome antigo (isometrico).
const DE_ISO := {"sudeste": "direita", "sudoeste": "baixo", "nordeste": "cima", "noroeste": "esquerda"}


## Nome da arte (sufixo da animacao e do rastro) para a direcao reta d.
static func arte(d: String) -> String:
	return ARTE.get(d, ARTE[PADRAO])


## Direcao reta de um nome antigo ou novo; desconhecido vira PADRAO.
static func de_nome(nome: String) -> String:
	if nome in DIRECOES:
		return nome
	return DE_ISO.get(nome, PADRAO)


## Direcao reta de um movimento v na tela (pixels), com a folga na diagonal: perto dos 45
## graus fica a atual, se ela for um dos dois lados possiveis. v zero: fica a atual.
static func reta_de(v: Vector2, atual: String) -> String:
	if v == Vector2.ZERO:
		return de_nome(atual)
	var horizontal := "direita" if v.x > 0.0 else "esquerda"
	var vertical := "baixo" if v.y > 0.0 else "cima"
	if absf(v.x) > absf(v.y) * (1.0 + FOLGA):
		return horizontal
	if absf(v.y) > absf(v.x) * (1.0 + FOLGA):
		return vertical
	if atual == horizontal or atual == vertical:
		return atual
	return horizontal if absf(v.x) >= absf(v.y) else vertical
