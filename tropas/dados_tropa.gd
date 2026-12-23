class_name DadosTropa
extends Resource
## Ficha de uma tropa ou monstro. E SO LEITURA: a vida atual, o alvo e a posicao ficam
## no no da tropa. Por que: a Godot carrega cada .tres uma vez so e entrega a MESMA copia
## para todas as tropas do mesmo tipo.

@export var id := ""                       ## nome tecnico, igual ao nome do arquivo (ex.: "soldado")
@export var nome := ""                     ## nome mostrado ao jogador
@export var custo: Dictionary = {}         ## recurso -> quantidade; vazio para monstros
@export var tempo_treino := 0              ## segundos no quartel; 0 para monstros

@export_group("Combate")
@export var vida := 0
@export var dano := 0
@export var alcance := 1.0                 ## em casas (1 = corpo a corpo)
@export var velocidade := 1.0              ## casas por segundo (igual em qualquer grade)
@export var intervalo_ataque := 1.0        ## segundos entre ataques

@export_group("Visual")
@export var animacoes: SpriteFrames        ## tropas/animacoes/<id>.tres

## Campos com valor provisorio, ainda nao definidos no GDD (fica na ficha porque a Godot
## apaga comentarios quando o editor salva um .tres).
@export var provisorios: PackedStringArray = []
