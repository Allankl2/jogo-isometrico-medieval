extends RefCounted
## Lote L1: o que o senhor da floresta diz, por dia do guia e por estado (Jogo.estado_senhor()).
## Ele aponta a vila a leste (para a direita na tela), sem mapa (GDD rev 287).
## Texto provisorio: o GDD decide o que ele faz, nao as frases. Trocar aqui quando o Allan mandar.

## Dia 1, 2 e 3 do guia (o 3 vale tambem se passar dele).
const GUIANDO := [
	["Acordou! Te achei caído no meio da floresta.",
		"Fique perto da fogueira. Ela é do meu acampamento.",
		"A vila mais perto fica a leste. Vá para a direita, para o lado onde o sol nasce.",
		"Não tenho mapa. É só seguir sempre para o leste."],
	["A vila a leste se chama Ermo da Fumaça. Dá para ver a fumaça de longe.",
		"Lá você troca o que caçar por ouro.",
		"Quando achar um bom lugar, longe do Ermo, funde a sua vila."],
	["Amanhã eu sigo o meu caminho.",
		"Antes de ir, vou te deixar o meu machado velho.",
		"Lembre: a vila fica a leste."],
]
const DESPEDIDA := ["Tome o meu machado velho. Com ele você corta árvore.",
	"Adeus! Siga sempre para o leste."]
const PARTINDO := ["Os três dias acabaram. Preciso seguir o meu caminho.",
	"Vou deixar o meu machado aqui, com um bilhete."]
## O bilhete que ele deixa quando vai embora sem entregar o machado (lote L1b: o heroi estava longe
## no fim dos 3 dias; ler da o machado velho).
const BILHETE := "Bilhete do senhor:\nOs três dias acabaram e eu segui o meu caminho. Deixei o meu machado velho para você.\nA vila a leste é o Ermo da Fumaça."
const GANHOU_MACHADO := "+ Machado velho"


## As falas do senhor no estado "estado", no dia "dia_guia" do guia (1, 2, 3...). [] se ele nao fala.
static func falas(estado: String, dia_guia: int) -> Array:
	match estado:
		"guiando":
			return GUIANDO[clampi(dia_guia, 1, GUIANDO.size()) - 1]
		"despedida":
			return DESPEDIDA
		"partindo":
			return PARTINDO
	return []
