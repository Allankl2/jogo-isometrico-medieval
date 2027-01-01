extends RefCounted
## Lote L1 (senhor da floresta e machado): o que pode ir para a mochila do heroi
## (Jogo.inventario: id -> quantidade). So o que o lote precisa: o machado velho e a picareta.
## O crafting fica para depois (GDD rev 287, "Inventario simples").
## - ferramenta: o que ela deixa bater na natureza ("machado" derruba arvore, "picareta" quebra
##   pedra). Sem a ferramenta certa, bater nao rende nada (natureza/bater.gd).
## - vendivel e perde_no_desmaio: o machado velho nao se vende nem se perde, nem no desmaio (GDD).
##   Hoje nada vende nem tira item da mochila; quem fizer isso depois pergunta aqui.
## - unico: o heroi tem no maximo 1 (a mochila guarda 1 mesmo que ganhe de novo).
## A picareta ainda nao tem como ganhar: ela vem no proximo lote, vendida no Ermo da Fumaca.

const MACHADO_VELHO := "machado_velho"
const PICARETA := "picareta"
const FERRAMENTA_MACHADO := "machado"
const FERRAMENTA_PICARETA := "picareta"

const ITENS := {
	MACHADO_VELHO: {"nome": "Machado velho", "ferramenta": FERRAMENTA_MACHADO,
		"vendivel": false, "perde_no_desmaio": false, "unico": true,
		"icone": "res://assets/ui/icones/machado_velho_32.png"},
	PICARETA: {"nome": "Picareta", "ferramenta": FERRAMENTA_PICARETA,
		"vendivel": true, "perde_no_desmaio": false, "unico": true},
}

## Ferramenta que cada natureza pede para render (o nome vem de Jogo.RENDE_LIMPAR).
const FERRAMENTA_DA_NATUREZA := {"Árvore": FERRAMENTA_MACHADO, "Pedra": FERRAMENTA_PICARETA}


## Icone 32x32 do item para a mochila (null se nao tem: a picareta ainda nao tem arte).
static func icone(id: String) -> Texture2D:
	var caminho := String(ITENS.get(id, {}).get("icone", ""))
	return load(caminho) as Texture2D if caminho != "" else null


## true se "id" e um item conhecido.
static func existe(id: String) -> bool:
	return ITENS.has(id)


## Nome do item para a tela ("" se nao existe).
static func nome(id: String) -> String:
	return String(ITENS.get(id, {}).get("nome", ""))


## Ferramenta do item ("" se nao e ferramenta ou nao existe).
static func ferramenta(id: String) -> String:
	return String(ITENS.get(id, {}).get("ferramenta", ""))


## true se o item pode ser vendido (o machado velho nao pode).
static func pode_vender(id: String) -> bool:
	return bool(ITENS.get(id, {}).get("vendivel", false))


## true se o item pode sumir da mochila no desmaio (o machado velho nao).
static func perde_no_desmaio(id: String) -> bool:
	return bool(ITENS.get(id, {}).get("perde_no_desmaio", false))


## Maior quantidade que a mochila guarda do item (1 se e unico).
static func maximo(id: String) -> int:
	return 1 if bool(ITENS.get(id, {}).get("unico", false)) else 999999


## Ferramenta que a natureza "nome" ("Árvore" ou "Pedra") pede ("" se nenhuma).
static func ferramenta_para(nome_natureza: String) -> String:
	return String(FERRAMENTA_DA_NATUREZA.get(nome_natureza, ""))
