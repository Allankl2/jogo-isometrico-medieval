extends RefCounted
## Ajudante dos testes de antes do lote F2. Desde o F2 fundar poe a fogueira (o castelo e a
## torre vem depois, ao virar castelo). Os testes antigos conferem a vila com o castelo 1 e a
## torre prontos logo ao fundar; para eles o preparo liga Jogo.fundar_com_castelo, e o fundar
## faz o que fazia antes (pelo mesmo caminho do jogo: mapa, soltar presos, heroi ao lado da torre).
## Nada do que cada teste confere muda.


## Liga o fundar de antes do F2 no Jogo "j" (o de verdade ou uma copia).
static func ligar(j: Object) -> void:
	j.fundar_com_castelo = true


## Volta ao fundar do jogo (com a fogueira).
static func desligar(j: Object) -> void:
	j.fundar_com_castelo = false
