extends RefCounted
## Direcoes do heroi: as 4 retas da tela (etapa 2, visao de cima). Enquanto o heroi ainda
## usa a arte isometrica (ate o lote 4), cada direcao reta mostra a diagonal que anda no
## mesmo eixo do mapa: direita = +x (sudeste), baixo = +y (sudoeste), cima = -y (nordeste),
## esquerda = -x (noroeste). O save v7 e convertido por essa mesma tabela.

const DIRECOES := ["direita", "baixo", "cima", "esquerda"]
const PADRAO := "baixo"  ## direcao desconhecida (save estragado ou de fora)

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
