shader_type canvas_item;
// Lote D2 (dia e noite): o escuro da noite no mundo grande (noite/escuro.gd liga e passa os numeros).
// So multiplica o que ja esta desenhado (blend_mul): nao le a tela, entao custa pouco no celular.
// O meio da tela fica em (1 - borda) da forca e as bordas chegam na forca inteira; a luz do heroi
// (e, no D3, as luzes da vila) tira parte do escuro em volta dela, com a beirada suave.
render_mode blend_mul, unshaded;

uniform float forca = 0.0;              // 0 a 1: Jogo.escuro() (ou a noite forcada do medidor)
uniform float forca_maxima = 0.7;       // o escuro nunca passa disso
uniform float borda = 0.15;             // parte da forca que so as bordas da tela levam
uniform vec3 cor_noite : source_color = vec3(0.0, 0.12, 0.38);  // cor do escuro (azul-escuro)
uniform vec2 tamanho = vec2(1280.0, 720.0);  // tamanho da tela em px (coordenadas da camada)
uniform vec2 luz_heroi = vec2(-100000.0);    // centro da luz do heroi, em px da tela
uniform float raio_heroi = 0.0;              // raio da luz do heroi, em px da tela
uniform float miolo = 0.45;             // parte do raio com a luz cheia (dali para fora, esmaece)
uniform float luz_maxima = 0.85;        // quanto do escuro a luz tira no miolo
// Luzes da vila (D3): ate 12; com qtd_luzes = 0 (hoje) nenhuma conta.
uniform int qtd_luzes = 0;
uniform vec2 luzes[12];
uniform float raios[12];

float luz_em(vec2 p, vec2 centro, float raio) {
	if (raio <= 0.0) {
		return 0.0;
	}
	return 1.0 - smoothstep(raio * miolo, raio, distance(p, centro));
}

void fragment() {
	vec2 p = UV * tamanho;
	float vinheta = smoothstep(0.35, 1.0, length((UV - 0.5) * 2.0) / 1.41421356);
	float f = forca * forca_maxima * ((1.0 - borda) + borda * vinheta);
	float luz = luz_em(p, luz_heroi, raio_heroi);
	for (int i = 0; i < 12; i++) {
		if (i >= qtd_luzes) {
			break;
		}
		luz = max(luz, luz_em(p, luzes[i], raios[i]));
	}
	f *= 1.0 - luz * luz_maxima;
	COLOR = vec4(mix(vec3(1.0), cor_noite, f), 1.0);
}
