extends RefCounted
## Fonte do jogo (PixelifySans): as ligaduras ficam desligadas na importacao
## (opentype_features "liga": 0 no .import). Com elas ligadas, "fi", "fl" e "ff" viram uma
## letra so e o botao "Confirmar" aparece como "Conñrmar".

const CAMINHO := "res://assets/ui/fontes/PixelifySans.ttf"
## Pares que a fonte junta quando a ligadura esta ligada, e textos do jogo que os usam.
const TEXTOS := ["Confirmar", "fi", "fl", "ff", "ffi", "Fila cheia", "floresta", "ficou", "Filho de condenados"]
const TAMANHO := 16
## Arquivos que carregam a fonte direto (preload): todos tem de usar o mesmo .ttf.
const PASTAS := ["res://base/", "res://construcoes/", "res://inicio/", "res://personagem/", "res://ui/", "res://quartel/", "res://rua/"]

var r


func rodar(executor) -> void:
	r = executor
	var fonte: FontFile = load(CAMINHO)
	var p := _juntadas(fonte)
	r.checar("fonte do jogo sem ligaduras: Confirmar, fi, fl, ff e os textos do jogo com uma letra desenhada por letra",
		p.is_empty(), str(p))
	r.checar("fonte do jogo: a importacao desliga a ligadura (liga = 0)",
		int(fonte.opentype_feature_overrides.get("liga", -1)) == 0, str(fonte.opentype_feature_overrides))
	var tema: Theme = load("res://ui/tema.tres")
	r.checar("o tema usa a mesma fonte (sem ligaduras)",
		tema.default_font != null and tema.default_font.resource_path == CAMINHO, str(tema.default_font))
	p = _outras_fontes()
	r.checar("todo preload de fonte nos scripts do jogo e o PixelifySans.ttf (a correcao vale em todos)",
		p.is_empty(), str(p))
	# copia quebrada: a mesma fonte com a ligadura ligada de novo tem de reprovar
	var quebrada: FontFile = fonte.duplicate()
	quebrada.opentype_feature_overrides = {}
	p = _juntadas(quebrada)
	r.checar("copia quebrada (ligadura ligada) reprova: Confirmar sai com letras juntas",
		p.has("Confirmar") and p.has("fi"), str(p))


## Textos em que a fonte desenha menos letras do que o texto tem (letras juntadas).
func _juntadas(fonte: Font) -> Array:
	var ts := TextServerManager.get_primary_interface()
	var lista := []
	for txt: String in TEXTOS:
		var linha := TextLine.new()
		linha.add_string(txt, fonte, TAMANHO)
		if ts.shaped_text_get_glyph_count(linha.get_rid()) != txt.length():
			lista.append(txt)
	return lista


## Scripts do jogo que fazem preload de outra fonte (.ttf/.otf) que nao a do jogo.
func _outras_fontes() -> Array:
	var lista := []
	for pasta: String in PASTAS:
		for arq in DirAccess.get_files_at(pasta):
			if not arq.ends_with(".gd"):
				continue
			var texto := FileAccess.get_file_as_string(pasta + arq)
			for linha in texto.split("\n"):
				if (".ttf" in linha or ".otf" in linha) and not CAMINHO in linha:
					lista.append(pasta + arq)
	return lista
