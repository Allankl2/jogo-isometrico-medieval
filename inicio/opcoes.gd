extends RefCounted
## Opcoes do jogador (tela inicial): volume da musica, volume dos efeitos e tela cheia (so
## no PC). Ficam num arquivo proprio (user://opcoes.cfg), fora do save da partida.
## Os volumes valem nos canais de audio "Musica" e "Efeitos" (criados aqui se faltarem);
## por enquanto o jogo ainda nao tem sons, entao so ficam prontos.

const CANAL_MUSICA := "Musica"
const CANAL_EFEITOS := "Efeitos"
const SECAO := "opcoes"
const PADRAO := {"musica": 0.8, "efeitos": 0.8, "tela_cheia": false}

static var caminho := "user://opcoes.cfg"   ## os testes trocam por um arquivo proprio


## Le o arquivo (ou o padrao). Volumes de 0 a 1.
static func carregar() -> Dictionary:
	var d: Dictionary = PADRAO.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(caminho) == OK:
		for k in PADRAO:
			d[k] = cfg.get_value(SECAO, k, PADRAO[k])
	d.musica = clampf(float(d.musica), 0.0, 1.0)
	d.efeitos = clampf(float(d.efeitos), 0.0, 1.0)
	d.tela_cheia = bool(d.tela_cheia)
	return d


static func salvar(d: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for k in PADRAO:
		cfg.set_value(SECAO, k, d.get(k, PADRAO[k]))
	cfg.save(caminho)


## Cria os canais de audio que faltarem (Musica e Efeitos, saindo no Master).
static func garantir_canais() -> void:
	for nome in [CANAL_MUSICA, CANAL_EFEITOS]:
		if AudioServer.get_bus_index(nome) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nome)
			AudioServer.set_bus_send(i, "Master")


## Aplica: volume dos canais e, no PC, tela cheia ou janela.
static func aplicar(d: Dictionary, eh_celular := OS.has_feature("mobile")) -> void:
	garantir_canais()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(CANAL_MUSICA), linear_to_db(maxf(d.musica, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(CANAL_EFEITOS), linear_to_db(maxf(d.efeitos, 0.0001)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(CANAL_MUSICA), d.musica <= 0.0)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(CANAL_EFEITOS), d.efeitos <= 0.0)
	if not eh_celular and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if d.tela_cheia
			else DisplayServer.WINDOW_MODE_WINDOWED)
