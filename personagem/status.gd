extends RefCounted
## Regras dos status do personagem, em funcoes puras (testaveis sem cena). O estado (os
## valores escolhidos) fica em Jogo.personagem. Decisoes do Allan (21/12/2026):
## 6 status, todos comecam em 1 e vao ate 6; 12 pontos (brasas) para distribuir, no maximo
## 5 em cada. Efeitos provisorios, por ponto acima de 1 (com tudo em 1 o heroi fica como era):
## Forca +6% de dano da espada; Vigor +6 de vida maxima; Agilidade +4% de velocidade e -4%
## de recarga do golpe. Inteligencia, Percepcao e Labia ainda nao fazem efeito.

const NOMES := ["forca", "vigor", "agilidade", "inteligencia", "percepcao", "labia"]
const MINIMO := 1
const MAXIMO := 6
const PONTOS := 12                     ## brasas para distribuir na criacao
const DANO_POR_PONTO := 0.06           ## Forca
const VIDA_POR_PONTO := 6              ## Vigor
const VELOCIDADE_POR_PONTO := 0.04     ## Agilidade
const RECARGA_POR_PONTO := 0.04        ## Agilidade (a recarga diminui)


## Status de um personagem novo: tudo em 1.
static func iniciais() -> Dictionary:
	var d := {}
	for n in NOMES:
		d[n] = MINIMO
	return d


## true se os status servem: os 6 nomes, cada um entre 1 e 6, e os 12 pontos usados
## (soma = 6 de base + 12). parcial = true aceita pontos sobrando (tela ainda em uso).
static func validos(s: Dictionary, parcial := false) -> bool:
	if s.size() != NOMES.size():
		return false
	var usados := 0
	for n in NOMES:
		var v = s.get(n)
		if not (v is int) or v < MINIMO or v > MAXIMO:
			return false
		usados += v - MINIMO
	return usados <= PONTOS if parcial else usados == PONTOS


## Quanto o dano da espada e multiplicado pela Forca (1,00 a 1,30).
static func multiplicador_dano(s: Dictionary) -> float:
	return 1.0 + DANO_POR_PONTO * (int(s.get("forca", MINIMO)) - MINIMO)


## Vida maxima do heroi com o Vigor (base 100: de 100 a 130).
static func vida_maxima(base: int, s: Dictionary) -> int:
	return base + VIDA_POR_PONTO * (int(s.get("vigor", MINIMO)) - MINIMO)


## Quanto a velocidade de andar e multiplicada pela Agilidade (1,00 a 1,20).
static func multiplicador_velocidade(s: Dictionary) -> float:
	return 1.0 + VELOCIDADE_POR_PONTO * (int(s.get("agilidade", MINIMO)) - MINIMO)


## Quanto a recarga do golpe e multiplicada pela Agilidade (1,00 a 0,80).
static func multiplicador_recarga(s: Dictionary) -> float:
	return 1.0 - RECARGA_POR_PONTO * (int(s.get("agilidade", MINIMO)) - MINIMO)
