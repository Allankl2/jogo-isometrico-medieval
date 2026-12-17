extends Node
## Autoload "Jogo": estado global da partida (por enquanto, so os recursos).

signal recursos_mudaram

var recursos := {"ouro": 500, "madeira": 200, "pedra": 100, "comida": 50}


## true se ha recursos para pagar o custo inteiro. Ex.: tem({"ouro": 100, "madeira": 50})
func tem(custo: Dictionary) -> bool:
	for tipo in custo:
		if recursos.get(tipo, 0) < custo[tipo]:
			return false
	return true


## Desconta o custo se der para pagar tudo; senao nao muda nada e devolve false.
func gastar(custo: Dictionary) -> bool:
	if not tem(custo):
		return false
	for tipo in custo:
		recursos[tipo] -= custo[tipo]
	recursos_mudaram.emit()
	return true


## Soma (ou tira, com qtd negativa) sem nunca deixar o recurso abaixo de 0.
func adicionar(tipo: String, qtd: int) -> void:
	recursos[tipo] = maxi(0, recursos.get(tipo, 0) + qtd)
	recursos_mudaram.emit()
