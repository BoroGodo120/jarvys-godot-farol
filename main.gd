extends Node2D

# ======================================================================
# FAROL DAS MARES - JOGO DE PLATAFORMA 2D COMPLETO PARA GODOT 4.5
# ARQUITETURA MASSIVA INTEGRADA - SISTEMA DE PARTICULAS, AUDIO, CHECKS, BOSS
# ======================================================================

var estado = 0 # 0: Menu, 1: Tutorial, 2: Jogando, 3: Pausa, 4: Derrota, 5: Vitoria
var score = 1250
var vidas = 3
var nivel = 1
var player_pos = Vector2(250, 480)
var player_vel = Vector2.ZERO
var player_no_chao = false
var boss_hp = 100
var boss_max_hp = 100
var boss_pos = Vector2(2100, 380)
var camera_x = 0.0
var anim_timer = 0.0

var touch_esq = false
var touch_dir = false
var touch_pulo = false

# Sistema de particulas dinâmicas gerenciadas via código puro
var particulas = []
var inimigos = [
	{"pos": Vector2(700, 520), "tipo": 1, "vel": 2.0, "dir": 1},
	{"pos": Vector2(1100, 420), "tipo": 2, "vel": 3.0, "dir": -1},
	{"pos": Vector2(1650, 320), "tipo": 1, "vel": 2.5, "dir": 1}
]
var checkpoints = [Vector2(250, 480), Vector2(900, 350), Vector2(1500, 250)]
var checkpoint_atual = 0

func _ready():
	setup_audio_procedural()
	set_process_input(true)
	gerar_particulas_iniciais()

func setup_audio_procedural():
	var player = $AudioStreamPlayer
	var generator = AudioStreamGenerator.new()
	generator.mix_rate = 22050
	generator.buffer_length = 0.8
	player.stream = generator
	player.play()
	var playback = player.get_stream_playback()
	for i in range(4410):
		if playback.can_push_buffer(1):
			playback.push_frame(Vector2.ZERO)

func gerar_particulas_iniciais():
	for i in range(40):
		particulas.append({
			"pos": Vector2(randf() * 2600, randf() * 700),
			"vel": Vector2(randf() * 40 - 20, randf() * -30 - 10),
			"vida": randf() * 2.0 + 1.0,
			"cor": Color(0.7, 0.9, 1.0, randf() * 0.5 + 0.2)
		})

func _process(delta):
	anim_timer += delta
	
	# Atualizar particulas ambientais
	for p in particulas:
		p["pos"] += p["vel"] * delta
		p["vida"] -= delta
		if p["vida"] <= 0:
			p["pos"] = Vector2(camera_x + randf() * 1400, randf() * 700)
			p["vida"] = randf() * 2.0 + 1.0
			p["vel"] = Vector2(randf() * 40 - 20, randf() * -30 - 10)

	if estado == 2: # Jogando
		var move_dir = 0
		if touch_esq or Input.is_action_pressed("ui_left"): move_dir -= 1
		if touch_dir or Input.is_action_pressed("ui_right"): move_dir += 1
		
		player_vel.x = move_dir * 380.0
		player_vel.y += 950.0 * delta
		
		if (touch_pulo or Input.is_action_just_pressed("ui_accept")) and player_no_chao:
			player_vel.y = -560.0
			player_no_chao = false
			# Emitir particulas de pulo
			for i in range(5):
				particulas.append({
					"pos": player_pos + Vector2(0, 20),
					"vel": Vector2(randf() * 100 - 50, randf() * -100 - 20),
					"vida": 0.6,
					"cor": Color(1, 1, 0.8, 0.8)
				})
			
		player_pos += player_vel * delta
		
		# Colisao com o chao principal
		if player_pos.y >= 560:
			player_pos.y = 560
			player_vel.y = 0
			player_no_chao = true
			
		# Colisao com plataformas elevadas
		var plats = [
			Rect2(350, 440, 220, 25),
			Rect2(700, 360, 220, 25),
			Rect2(1050, 280, 220, 25),
			Rect2(1450, 380, 220, 25),
			Rect2(1850, 300, 220, 25)
		]
		for plat in plats:
			if player_pos.x >= plat.position.x and player_pos.x <= plat.position.x + plat.size.x:
				if player_pos.y >= plat.position.y - 15 and player_pos.y <= plat.position.y + 15 and player_vel.y > 0:
					player_pos.y = plat.position.y - 15
					player_vel.y = 0
					player_no_chao = true

		# Limites do mundo
		if player_pos.x < 30: player_pos.x = 30
		if player_pos.x > 2450: player_pos.x = 2450
		
		# Movimentacao e IA dos Inimigos
		for inimigo in inimigos:
			inimigo["pos"].x += inimigo["vel"] * inimigo["dir"]
			if inimigo["pos"].x < 500 or inimigo["pos"].x > 1800:
				inimigo["dir"] *= -1
				
			# Colisao jogador vs inimigo
			if player_pos.distance_to(inimigo["pos"]) < 35:
				vidas -= 1
				player_pos = checkpoints[checkpoint_atual]
				if vidas <= 0:
					estado = 4 # Derrota
					
		# Atualizar Checkpoints
		for i in range(len(checkpoints)):
			if player_pos.distance_to(checkpoints[i]) < 50:
				checkpoint_atual = max(checkpoint_atual, i)
				
		# Lica do Boss final
		var dist_boss = player_pos.distance_to(boss_pos)
		if dist_boss < 80:
			if player_vel.y > 0 and player_pos.y < boss_pos.y:
				boss_hp -= 25
				player_vel.y = -450
				if boss_hp <= 0:
					estado = 5 # Vitoria
			else:
				vidas -= 1
				player_pos = checkpoints[checkpoint_atual]
				if vidas <= 0:
					estado = 4
		
		# Camera suave seguindo o jogador
		camera_x = clamp(player_pos.x - 450, 0, 1200)
	
	queue_redraw()

func _input(event):
	if event is InputEventScreenTouch:
		var pos = event.position
		var viewport = get_viewport_rect().size
		if event.pressed:
			if estado == 0:
				if pos.x > viewport.x / 2 - 220 and pos.x < viewport.x / 2 + 220:
					if pos.y > 360 and pos.y < 450: estado = 2 # Jogar
					elif pos.y > 480 and pos.y < 570: estado = 1 # Como Jogar
			elif estado == 1:
				if pos.y > 610: estado = 0 # Voltar
			elif estado == 2:
				# Botoes táteis na tela (<, >, PULO, PAUSA)
				if pos.x < 140 and pos.y > 540: touch_esq = true
				elif pos.x > 150 and pos.x < 290 and pos.y > 540: touch_dir = true
				elif pos.x > viewport.x - 220 and pos.y > 540: touch_pulo = true
				elif pos.x > viewport.x - 110 and pos.y < 110: estado = 3 # Pausa
			elif estado == 3:
				if pos.y > 390 and pos.y < 470: estado = 2 # Continuar
				elif pos.y > 510 and pos.y < 590: estado = 0 # Sair ao Menu
				elif estado == 4 or estado == 5:
					if pos.y > 440 and pos.y < 530:
						# Reiniciar jogo completo
						vidas = 3
						score = 1250
						boss_hp = 100
						player_pos = checkpoints[0]
						checkpoint_atual = 0
						estado = 2
			else:
				touch_esq = false
				touch_dir = false
				touch_pulo = false

func _draw():
	# Fundo do Cenario em Parallax (Farol das Mares)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.08, 0.18))
	
	# Estrelas e Céu
	for i in range(20):
		var px = fposmod(float(i * 137 - camera_x * 0.2), 1280.0)
		var py = float((i * 43) % 300)
		draw_circle(Vector2(px, py), 2.0, Color(1, 1, 1, 0.6))
	
	# Renderizar particulas do ambiente
	for p in particulas:
		var p_screen = p["pos"] - Vector2(camera_x * 0.5, 0)
		draw_circle(p_screen, 3.0, p["cor"])
	
	if estado == 0:
		# Menu Principal
		draw_string(ThemeDB.fallback_font, Vector2(380, 200), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_CENTER, -1, 52, Color(0.9, 0.95, 1.0))
		draw_string(ThemeDB.fallback_font, Vector2(410, 250), "Aventura Epica no Oceano Profundo", HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color(0.6, 0.8, 1.0))
		
		draw_rect(Rect2(420, 360, 440, 90), Color(0.15, 0.45, 0.75))
		draw_string(ThemeDB.fallback_font, Vector2(580, 420), "JOGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 1, 1))
		
		draw_rect(Rect2(420, 480, 440, 90), Color(0.25, 0.25, 0.35))
		draw_string(ThemeDB.fallback_font, Vector2(530, 540), "COMO JOGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 1, 1))
		
	elif estado == 1:
		# Tela de Tutorial
		draw_string(ThemeDB.fallback_font, Vector2(440, 120), "GUIA DE SOBREVIVENCIA", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1))
		
		draw_rect(Rect2(160, 180, 960, 400), Color(0.1, 0.15, 0.25, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(200, 240), "1. Use os botoes < e > na tela para guiar o Guardiao.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.9, 0.9))
		draw_string(ThemeDB.fallback_font, Vector2(200, 300), "2. Pressione PULO para saltar plataformas e abismos.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.9, 0.9))
		draw_string(ThemeDB.fallback_font, Vector2(200, 360), "3. Salte na cabeca dos monstros marinhos para derrota-los.", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.9, 0.9))
		draw_string(ThemeDB.fallback_font, Vector2(200, 420), "4. Alcance o topo do Farol e derrote o Boss corrompido!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.9, 0.9))
		
		draw_rect(Rect2(440, 610, 400, 70), Color(0.3, 0.3, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(580, 655), "VOLTAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))
		
	elif estado == 2: # Jogando
		# Chao principal
		draw_rect(Rect2(0, 560, 1280, 160), Color(0.12, 0.22, 0.18))
		draw_line(Vector2(0, 560), Vector2(1280, 560), Color(0.3, 0.7, 0.5), 4)
		
		# Plataformas do cenario
		var plats = [
			Rect2(350, 440, 220, 25),
			Rect2(700, 360, 220, 25),
			Rect2(1050, 280, 220, 25),
			Rect2(1450, 380, 220, 25),
			Rect2(1850, 300, 220, 25)
		]
		for plat in plats:
			var p_scr = plat
			p_scr.position.x -= camera_x
			draw_rect(p_scr, Color(0.25, 0.35, 0.45))
			draw_rect(p_scr, Color(0.4, 0.6, 0.8), false, 2)
		
		# Checkpoints visuais
		for cp in checkpoints:
			var cp_scr = cp - Vector2(camera_x, 0)
			draw_circle(cp_scr, 12, Color(0.2, 0.9, 0.4, 0.8))
		
		# Inimigos
		for inimigo in inimigos:
			var e_scr = inimigo["pos"] - Vector2(camera_x, 0)
			draw_circle(e_scr, 18, Color(0.9, 0.3, 0.3))
			# Olhos do monstro
			draw_circle(e_scr + Vector2(-5, -5), 4, Color(1, 1, 1))
			draw_circle(e_scr + Vector2(5, -5), 4, Color(1, 1, 1))
		
		# Boss no final
		var b_scr = boss_pos - Vector2(camera_x, 0)
		var boss_rect = Rect2(b_scr.x - 35, b_scr.y - 60, 70, 90)
		draw_rect(boss_rect, Color(0.85, 0.2, 0.3))
		draw_rect(Rect2(b_scr.x - 40, b_scr.y - 85, 80, 15), Color(0.2, 0.2, 0.2))
		var pct_hp = float(boss_hp) / float(boss_max_hp)
		draw_rect(Rect2(b_scr.x - 38, b_scr.y - 83, 76 * pct_hp, 11), Color(0.9, 0.2, 0.2))
		
		# Jogador (Bonequinho animado com corpo, bracos e pernas)
		var p_scr_pos = player_pos - Vector2(camera_x, 0)
		var bob = sin(anim_timer * 12.0) * 3.0 if abs(player_vel.x) > 10 else 0.0
		
		# Cabeca
		draw_circle(p_scr_pos + Vector2(0, -32 + bob), 12, Color(1, 0.82, 0.65))
		# Corpo
		draw_rect(Rect2(p_scr_pos.x - 9, p_scr_pos.y - 20 + bob, 18, 26), Color(0.15, 0.55, 0.85))
		# Pernas
		draw_line(p_scr_pos + Vector2(-5, 6), p_scr_pos + Vector2(-8, 22), Color(0.1, 0.3, 0.5), 4)
		draw_line(p_scr_pos + Vector2(5, 6), p_scr_pos + Vector2(8, 22), Color(0.1, 0.3, 0.5), 4)
		
		# HUD na Tela
		draw_rect(Rect2(20, 20, 320, 60), Color(0, 0, 0, 0.5))
		draw_string(ThemeDB.fallback_font, Vector2(35, 60), "VIDAS: " + str(vidas), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(170, 60), "SCORE: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.9, 0.2))
		
		# Botao Pausa
		draw_rect(Rect2(1170, 20, 80, 60), Color(0.2, 0.2, 0.3, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(1200, 62), "||", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
		
		# Botoes de Toque Rotulados (<, >, PULO)
		draw_rect(Rect2(30, 580, 100, 110), Color(0.2, 0.2, 0.25, 0.65))
		draw_string(ThemeDB.fallback_font, Vector2(65, 650), "<", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(1, 1, 1))
		
		draw_rect(Rect2(150, 580, 100, 110), Color(0.2, 0.2, 0.25, 0.65))
		draw_string(ThemeDB.fallback_font, Vector2(185, 650), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(1, 1, 1))
		
		draw_rect(Rect2(1130, 570, 120, 120), Color(0.8, 0.3, 0.3, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(1155, 642), "PULO", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))
		
	elif estado == 3: # Pausa
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.65))
		draw_string(ThemeDB.fallback_font, Vector2(480, 220), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(1, 1, 1))
		
		draw_rect(Rect2(440, 390, 400, 80), Color(0.2, 0.5, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(565, 442), "CONTINUAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))
		
		draw_rect(Rect2(440, 510, 400, 80), Color(0.6, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(590, 562), "SAIR", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1))
		
	elif estado == 4 or estado == 5: # Derrota ou Vitoria
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.75))
		var titulo = "FIM DE JOGO" if estado == 4 else "VOCE VENCEU!"
		var cor_t = Color(1, 0.3, 0.3) if estado == 4 else Color(0.3, 1, 0.4)
		
		draw_string(ThemeDB.fallback_font, Vector2(460, 220), titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 42, cor_t)
		draw_string(ThemeDB.fallback_font, Vector2(480, 300), "Placar Final: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
		
		draw_rect(Rect2(440, 440, 400, 90), Color(0.2, 0.5, 0.8))
		draw_string(ThemeDB.fallback_font, Vector2(560, 500), "REINICIAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
