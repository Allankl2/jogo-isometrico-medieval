extends RefCounted
## Copias quebradas dos mapas em camadas (lote M5f1; a base entrou no M5f2): a rua e o mundo
## grande herdam de combate/luta_no_mapa.gd, que herda de mundo/pedacos.gd, que herda da camada
## da vila (construcoes/mapa_vila.gd); a base herda direto da camada da vila. A troca vai no
## arquivo da cadeia onde o trecho esta (uma vez so na cadeia inteira); as camadas mudadas vao
## para user:// e as de cima passam a herdar delas. A folha (a rua, o mundo ou a base) volta
## como GDScript, para o teste por na cena com set_script, como antes.

const VILA := "res://construcoes/mapa_vila.gd"
const PEDACOS := "res://mundo/pedacos.gd"
const LUTA := "res://combate/luta_no_mapa.gd"
const BASE := "res://base/mapa_base.gd"
const CADEIA := {
	"res://rua/mapa_rua.gd": [VILA, PEDACOS, LUTA, "res://rua/mapa_rua.gd"],
	"res://mundo/mapa_mundo.gd": [VILA, PEDACOS, LUTA, "res://mundo/mapa_mundo.gd"],
	BASE: [VILA, BASE],
}

static var _contador := 0
static var _arquivos: Array[String] = []


## Copia da folha (rua, mundo ou base) com "de" trocado por "para" ("" = sem troca na cadeia) e
## as trocas_folha ([de, para], so no arquivo da folha). null se o trecho nao aparece exatamente
## uma vez ou se a copia nao compila.
static func copia(folha: String, de: String, para: String, trocas_folha: Array = []) -> GDScript:
	var trocas := [] if de == "" else [[de, para]]
	return _montar(folha, trocas, trocas_folha)


## Copia da folha com cada troca [de, para] feita no arquivo da cadeia onde "de" aparece (uma
## vez so na cadeia inteira). Serve para os testes antigos da base, que trocam varios trechos
## de uma vez (parte deles foi para a camada da vila no M5f2). null se algum trecho nao aparece
## exatamente uma vez ou se a copia nao compila.
static func copia_trocas(folha: String, trocas: Array) -> GDScript:
	return _montar(folha, trocas, [])


static func _montar(folha: String, trocas: Array, trocas_folha: Array) -> GDScript:
	var cadeia: Array = CADEIA[folha]
	var fontes: Array[String] = []
	for c in cadeia:
		fontes.append(FileAccess.get_file_as_string(c))
	var ultimo := cadeia.size() - 1
	var primeira := ultimo + 1  # camada mais baixa que mudou
	for t in trocas:
		var achou := -1
		var vezes := 0
		for i in cadeia.size():
			var n := fontes[i].count(t[0])
			vezes += n
			if n == 1:
				achou = i
		if vezes != 1:
			return null
		fontes[achou] = fontes[achou].replace(t[0], t[1])
		primeira = mini(primeira, achou)
	for t in trocas_folha:
		if fontes[ultimo].count(t[0]) != 1:
			return null
		fontes[ultimo] = fontes[ultimo].replace(t[0], t[1])
	var embaixo := ""  # copia em user:// da camada de baixo (vazio: a de verdade)
	for i in range(primeira, ultimo):
		var f := fontes[i]
		if embaixo != "":
			f = f.replace('extends "%s"' % cadeia[i - 1], 'extends "%s"' % embaixo)
		_contador += 1
		var arq := "user://teste_copia_mapa_%d.gd" % _contador
		var w := FileAccess.open(arq, FileAccess.WRITE)
		w.store_string(f)
		w.close()
		_arquivos.append(arq)
		embaixo = arq
	var fonte_folha := fontes[ultimo]
	if embaixo != "":
		var linha := 'extends "%s"' % cadeia[ultimo - 1]
		if fonte_folha.count(linha) != 1:
			return null
		fonte_folha = fonte_folha.replace(linha, 'extends "%s"' % embaixo)
	var s := GDScript.new()
	s.source_code = fonte_folha
	return s if s.reload() == OK else null


## Fonte de um arquivo da cadeia da folha que tem o trecho (o primeiro), ou "".
static func fonte_com(folha: String, trecho: String) -> String:
	for c in CADEIA[folha]:
		var f := FileAccess.get_file_as_string(c)
		if trecho in f:
			return f
	return ""


## Fonte da cadeia inteira da folha (as camadas juntas, da de baixo para a folha): para os
## testes que so conferem se um trecho existe no mapa.
static func fonte_toda(folha: String) -> String:
	var t := ""
	for c in CADEIA[folha]:
		t += FileAccess.get_file_as_string(c) + "\n"
	return t


## Apaga as copias gravadas em user://.
static func apagar() -> void:
	for a in _arquivos:
		DirAccess.remove_absolute(a)
	_arquivos.clear()
