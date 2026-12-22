extends RefCounted
## Regras do nome do heroi (decisao do Allan, 21/12/2026): de 2 a 12 caracteres, so letras
## (com acento), espaco e hifen. Funcoes puras: a tela de nome, o Jogo e o Save usam as mesmas.

const MINIMO := 2
const MAXIMO := 12
const LETRAS_MINIMAS := 2   ## "-" ou " a" nao sao nome: precisa de pelo menos 2 letras


## true se o caractere pode entrar no nome: letra (com ou sem acento), espaco ou hifen.
static func permitido(c: String) -> bool:
	return c == " " or c == "-" or eh_letra(c)


## Letra de qualquer alfabeto com maiuscula e minuscula (a, A, é, Ç...). Numero e simbolo nao.
static func eh_letra(c: String) -> bool:
	return c.length() == 1 and c.to_upper() != c.to_lower()


## O que a pessoa digitou, sem o que nao vale (numero, simbolo, emoji) e cortado em MAXIMO.
static func filtrar(texto: String) -> String:
	var saida := ""
	for c in texto:
		if permitido(c):
			saida += c
	return saida.substr(0, MAXIMO)


## Nome como vai ser guardado: sem espaco nas pontas.
static func limpo(texto: String) -> String:
	return texto.strip_edges()


## true se o nome serve: de 2 a 12 caracteres (sem os espacos das pontas), so letras,
## espaco e hifen, e pelo menos 2 letras (so espacos ou so hifens nao).
static func valido(texto: String) -> bool:
	var n := limpo(texto)
	if n.length() < MINIMO or n.length() > MAXIMO:
		return false
	var letras := 0
	for c in n:
		if not permitido(c):
			return false
		if eh_letra(c):
			letras += 1
	return letras >= LETRAS_MINIMAS
