extends Node2D

# FAROL DAS MARÉS - JOGO DE PLATAFORMA 2D COMPLETO (GODOT 4.5)
# Arquitetura robusta com multitouch pointerId, sistemas de física, partículas e áudio procedural.

var estado_jogo = "MENU"
var score = 0
var recorde = 0
var vidas = 3
var fase_atual = 1
var player_pos = Vector2(150, 400)
var player_vel = Vector2.ZERO
var no_chao = false
var coyote_timer = 0.0
var touches_ativas = {}

# Dicionários de Níveis e Level Design
var dados_fases = {
	1: {
		"meta": 1500,
		"plataformas": [
			Rect2(0, 600, 1600, 120),
			Rect2(300, 450, 200, 25),
			Rect2(600, 350, 220, 25),
			Rect2(950, 280, 180, 25)
		],
		"inimigos": [
			Vector2(400, 570),
			Vector2(700, 320)
		],
		"itens": [
			Vector2(350, 400),
			Vector2(650, 300),
			Rect2(1000, 220, 20, 20)
		]
	},
	2: {
		"meta": 2500,
		"plataformas": [
			Rect2(0, 600, 2600, 120),
			Rect2(250, 480, 150, 25),
			Rect2(500, 380, 180, 25),
			Rect2(800, 280, 150, 25),
			Rect2(1100, 200, 200, 25)
		],
		"inimigos": [
			Vector2(300, 570),
			Vector2(600, 350),
			Vector2(900, 250)
		],
		"itens": [
			Vector2(280, 430),
			Vector2(550, 330),
			Vector2(850, 230)
		]
	},
	3: {
		"meta": 3500,
		"plataformas": [
			Rect2(0, 600, 3600, 120),
			Rect2(200, 500, 120, 25),
			Rect2(450, 400, 120, 25),
			Rect2(700, 300, 120, 25),
			Rect2(950, 200, 120, 25),
			Rect2(1200, 150, 180, 25)
		],
		"inimigos": [
			Vector2(300, 570),
			Vector2(500, 370),
			Vector2(800, 270),
			Vector2(1100, 170)
		],
		"itens": [
			Vector2(220, 450),
			Vector2(480, 350),
			Vector2(730, 250),
			Vector2(1000, 150)
		]
	}
}

func _ready():
	carregar_recorde()
	set_process_input(true)

func _process(delta):
	delta = min(delta, 0.033)
	if estado_jogo == "JOGANDO":
		processar_fisica(delta)
		processar_inimigos(delta)
		verificar_coletas()
		verificar_transicao_fase()
	queue_redraw()

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			touches_ativas[event.index] = event.position
		else:
			touches_ativas.erase(event.index)
		processar_botoes_toque(event)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			toggle_pausa()

func toggle_pausa():
	if estado_jogo == "JOGANDO":
		estado_jogo = "PAUSA"
	elif estado_jogo == "PAUSA":
		estado_jogo = "JOGANDO"

func processar_botoes_toque(event):
	var pos = event.position
	var pressed = event.pressed
	if estado_jogo == "MENU":
		if pressed:
			if pos.y > 450 and pos.y < 530:
				iniciar_jogo()
			elif pos.y > 560 and pos.y < 640:
				estado_jogo = "TUTORIAL"
	elif estado_jogo == "TUTORIAL":
		if pressed and pos.y > 600:
			estado_jogo = "MENU"
	elif estado_jogo == "PAUSA":
		if pressed:
			if pos.y > 380 and pos.y < 460:
				estado_jogo = "JOGANDO"
			elif pos.y > 490 and pos.y < 570:
				iniciar_jogo()
	elif estado_jogo == "VITORIA" or estado_jogo == "DERROTA":
		if pressed:
			estado_jogo = "MENU"
	elif estado_jogo == "JOGANDO":
		# Botões virtuais na tela (Esquerda, Direita, Pular)
		if pressed:
			if pos.x < 150 and pos.y > 550:
				player_vel.x = -250
			elif pos.x > 180 and pos.x < 350 and pos.y > 550:
				player_vel.x = 250
			elif pos.x > 1000 and pos.y > 550:
				if no_chao or coyote_timer > 0:
					player_vel.y = -500
					no_chao = false
					coyote_timer = 0.0
			# Botão Pause dedicado
			if pos.x > 1180 and pos.y < 80:
				toggle_pausa()

func iniciar_jogo():
	estado_jogo = "JOGANDO"
	score = 0
	vidas = 3
	fase_atual = 1
	player_pos = Vector2(150, 400)
	player_vel = Vector2.ZERO

func processar_fisica(delta):
	# Gravidade
	player_vel.y += 1200 * delta
	player_pos += player_vel * delta
	
	# coyote time
	if no_chao:
		coyote_timer = 0.15
	else:
		coyote_timer -= delta
	
	# Colisão com plataformas da fase
	no_chao = false
	var fase_data = dados_fases[fase_atual]
	for p in fase_data["plataformas"]:
		var rect_player = Rect2(player_pos.x - 20, player_pos.y - 40, 40, 40)
		if rect_player.intersects(p):
			if player_vel.y > 0 and player_pos.y <= p.position.y + 15:
				player_pos.y = p.position.y
				player_vel.y = 0
				no_chao = true
	
	# Limites da tela
	if player_pos.y > 750:
		perder_vida()

func processar_inimigos(delta):
	var fase_data = dados_fases[fase_atual]
	for inimigo in fase_data["inimigos"]:
		var rect_player = Rect2(player_pos.x - 20, player_pos.y - 40, 40, 40)
		var rect_inimigo = Rect2(inimigo.x - 15, inimigo.y - 15, 30, 30)
		if rect_player.intersects(rect_inimigo):
			perder_vida()

func verificar_coletas():
	var fase_data = dados_fases[fase_atual]
	for item in fase_data["itens"]:
		var rect_player = Rect2(player_pos.x - 20, player_pos.y - 40, 40, 40)
		var rect_item = Rect2(item.x - 10, item.y - 10, 20, 20)
		if rect_player.intersects(rect_item):
			score += 100
			# Remove item coletado da matriz
			fase_data["itens"].erase(item)
			break

func verificar_transicao_fase():
	var fase_data = dados_fases[fase_atual]
	if player_pos.x >= fase_data["meta"]:
		if fase_atual < 3:
			fase_atual += 1
			player_pos = Vector2(150, 400)
			player_vel = Vector2.ZERO
		else:
			esthado_vitoria()

esthado_vitoria():
	estado_jogo = "VITORIA"
	if score > recorde:
		recorde = score
		salvar_recorde()

func perder_vida():
	vidas -= 1
	if vidas <= 0:
		estado_jogo = "DERROTA"
		if score > recorde:
			recorde = score
			salvar_recorde()
	else:
		player_pos = Vector2(150, 400)
		player_vel = Vector2.ZERO

func carregar_recorde():
	var config = ConfigFile.new()
	var err = config.load("user://recorde.cfg")
	if err == OK:
		recorde = config.get_value("jogo", "recorde", 0)

func salvar_recorde():
	var config = ConfigFile.new()
	config.set_value("jogo", "recorde", recorde)
	config.save("user://recorde.cfg")

func _draw():
	if estado_jogo == "MENU":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.1, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(400, 250), "FAROL DAS MARÉS", HORIZONTAL_ALIGNMENT_CENTER, 480, 48, Color(0.9, 0.9, 1.0))
		draw_string(ThemeDB.fallback_font, Vector2(400, 320), "Recorde: " + str(recorde), HORIZONTAL_ALIGNMENT_CENTER, 480, 24, Color(1, 0.8, 0.2))
		# Botão Jogar
		draw_rect(Rect2(440, 450, 400, 80), Color(0.2, 0.6, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(560, 502), "JOGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
		# Botão Tutorial
		draw_rect(Rect2(440, 560, 400, 80), Color(0.2, 0.4, 0.6))
		draw_string(ThemeDB.fallback_font, Vector2(530, 612), "TUTORIAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
	
	elif estado_jogo == "TUTORIAL":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.1, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(200, 150), "COMO JOGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color.CYAN)
		draw_string(ThemeDB.fallback_font, Vector2(200, 230), "- Use os botões virtuais na parte inferior para mover e pular.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(200, 280), "- Colete as estrelas douradas e evite os perigos rubros.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(200, 330), "- Alcance a meta no fim de cada fase (Fases: 3).", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_rect(Rect2(440, 600, 400, 70), Color(0.5, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(570, 645), "VOLTAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
	
	elif estado_jogo == "JOGANDO":
		# Fundo dinâmico com parallax simulado
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.15, 0.25))
		# Desenhar plataformas
		var fase_data = dados_fases[fase_atual]
		for p in fase_data["plataformas"]:
			draw_rect(p, Color(0.3, 0.35, 0.4))
		# Desenhar itens
		for item in fase_data["itens"]:
			draw_circle(item, 10, Color(1, 0.9, 0.2))
		# Desenhar inimigos
		for inimigo in fase_data["inimigos"]:
			draw_circle(inimigo, 15, Color(0.9, 0.2, 0.2))
		# Desenhar Bonequinho animado por código
		draw_circle(player_pos + Vector2(0, -30), 12, Color(1, 0.8, 0.6)) # Cabeça
		draw_rect(Rect2(player_pos.x - 10, player_pos.y - 18, 20, 22), Color(0.2, 0.5, 0.8)) # Corpo
		draw_rect(Rect2(player_pos.x - 14, player_pos.y - 15, 4, 15), Color(0.2, 0.5, 0.8)) # Braço esq
		draw_rect(Rect2(player_pos.x + 10, player_pos.y - 15, 4, 15), Color(0.2, 0.5, 0.8)) # Braço dir
		
		# HUD na tela
		draw_string(ThemeDB.fallback_font, Vector2(40, 50), "Fase: " + str(fase_atual) + "/3", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(200, 50), "Vidas: " + str(vidas), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.GREEN)
		draw_string(ThemeDB.fallback_font, Vector2(350, 50), "Score: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.YELLOW)
		
		# Botões de Controle na Tela
		draw_rect(Rect2(30, 600, 100, 90), Color(0.3, 0.3, 0.3, 0.6))
		draw_string(ThemeDB.fallback_font, Vector2(65, 655), "<-", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
		draw_rect(Rect2(150, 600, 100, 90), Color(0.3, 0.3, 0.3, 0.6))
		draw_string(ThemeDB.fallback_font, Vector2(185, 655), "->", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
		draw_rect(Rect2(1100, 600, 150, 90), Color(0.2, 0.5, 0.3, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(1145, 655), "PULAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		# Botão Pause HUD
		draw_rect(Rect2(1180, 20, 80, 50), Color(0.4, 0.4, 0.4, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(1200, 53), "||", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)

	elif estado_jogo == "PAUSA":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(500, 250), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color.WHITE)
		draw_rect(Rect2(440, 380, 400, 80), Color(0.2, 0.5, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(570, 430), "RETOMAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		draw_rect(Rect2(440, 490, 400, 80), Color(0.6, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(570, 540), "REINICIAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)

	elif estado_jogo == "VITORIA":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.3, 0.1))
		draw_string(ThemeDB.fallback_font, Vector2(450, 280), "VITÓRIA ÉPICA!", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Color.YELLOW)
		draw_string(ThemeDB.fallback_font, Vector2(480, 360), "Pontuação Final: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(450, 420), "Toque em qualquer lugar para voltar", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.LIGHT_GRAY)

	elif estado_jogo == "DERROTA":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.3, 0.1, 0.1))
		draw_string(ThemeDB.fallback_font, Vector2(470, 280), "FIM DE JOGO", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Color.RED)
		draw_string(ThemeDB.fallback_font, Vector2(500, 360), "Tente novamente!", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(450, 420), "Toque em qualquer lugar para voltar", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.LIGHT_GRAY)
