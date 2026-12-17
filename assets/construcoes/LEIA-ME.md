# Construções (desenhadas em código)

Copie as pastas `assets` e `tools` para dentro de `game/`.

| Arquivo | Tamanho | Ponto de apoio no chão (centro do pé) |
|---|---|---|
| castelo/castelo.png | 128x150 (2x2 tiles) | x 64, y 118 |
| quartel/quartel.png | 128x128 (2x2 tiles) | x 60, y 104 |
| serraria/serraria.png | 128x128 (2x2 tiles) | x 64, y 104 |
| torre_arqueiros/torre_arqueiros.png | 64x96 (1 tile) | x 32, y 84 |
| muro/muro_reto_a.png, muro_reto_b.png, muro_poste.png | 64x64 (1 tile) | x 32, y 48 |

Na Godot, use o ponto de apoio como `offset` do Sprite2D, para a construção pisar certinho no tile e a ordenação por profundidade (y_sort) funcionar.

Para gerar de novo: `python tools/construcoes.py` (castelo, quartel, serraria, muro) e `python tools/torre_arqueiros.py` (torre; precisa ajustar os caminhos dos tiles da prévia no fim do script).
