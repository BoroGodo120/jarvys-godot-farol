extends Node2D

var game_state = "MENU"
var player_pos = Vector2(100, 4 50)
var player_vel = Vector2(0, 0)
var is_grounded = false
var lives = 3
var score = 0
var current_level = 1
var camera_x = 0.0
var active_touches = {}
var inv_timer = 0.0
var pause_menu = false

var levels_data = {
	1: {
		"platforms": [Rect2(0, 600, 2500, 120), Rect2(300, 480, 220, 25), Rect2(650, 380, 220, 25), Rect2(1000, 280, 250, 25), Rect2(1400, 420, 200, 25), Rect2(1800, 320, 300, 25)],
		"coins": [Vector2(350, 430), Vector2(700, 330), Vector2(1050, 230), Vector2(1450, 370), Vector2(1900, 270), Vector2(2100, 520)],
		"enemies": [{"pos": Vector2(400, 560), "dir": 1, "min_x": 300, "max_x": 500}, {"pos": Vector2(1100, 240), "dir": -1, "min_x": 1000, "max_x": 1250}],
		"farol": Vector2(2300, 450)
	},
	2: {
		"platforms": [Rect2(0, 600, 3000, 120), Rect2(250, 500, 180, 25), Rect2(500, 380, 180, 25), Rect2(800, 280, 180, 25), Rect2(1150, 420, 200, 25), Rect2(1500, 320, 200, 25), Rect2(1900, 450, 200, 25), Rect2(2300, 300, 250, 25)],
		"coins": [Vector2(300, 450), Vector2(550, 330), Vector2(850, 230), Vector2(1200, 370), Vector2(1550, 270), Vector2(2000, 400), Vector2(2400, 250)],
		"enemies": [{"pos": Vector2(550, 350), "dir": 1, "min_x": 500, "max_x": 680}, {"pos": Vector2(1200, 380), "dir": -1, "min_x": 1150, "max_x": 1350}, {"pos": Vector2(1950, 410), "dir": 1, "min_x": 1900, "max_x": 2100}],
		"farol": Vector2(2800, 450)
	},
	3: {
		"platforms": [Rect2(0, 600, 3500, 120), Rect2(200, 500, 150, 25), Rect2(450, 400, 150, 25), Rect2(750, 300, 150, 25), Rect2(1050, 420, 180, 25), Rect2(1400, 320, 180, 25), Rect2(1750, 450, 180, 25), Rect2(2100, 350, 180, 25), Rect2(2500, 250, 200, 25)],
		"coins": [Vector2(250, 450), Vector2(500, 350), Vector2(800, 250), Vector2(1100, 370), Vector2(1450, 270), Vector2(1800, 400), Vector2(2150, 300), Vector2(2600, 200)],
		"enemies": [{"pos": Vector2(480, 370), "dir": 1, "min_x": 450, "max_x": 600}, {"pos": Vector2(1080, 390), "dir": -1, "min_x": 1050, "max_x": 1230}, {"pos": Vector2(1800, 420), "dir": 1, "min_x": 1750, "max_x": 1930}, {"pos": Vector2(2550, 220), "dir": -1, "min_x": 2500, "max_x": 2700}],
		"farol": Vector2(3300, 450)
	}
}

var particles = []
var audio_player: AudioStreamPlayer = null
var save_file_path = "user://farol_save.cfg"
var high_score = 0

func _ready():
	set_process(true)
	set_process_input(true)
	load_game()
	audio_player = AudioStreamPlayer.new()
	add_child(audio_player)
	for i in range(20):
		particles.append({"pos": Vector2(randf()*1280, randf()*720), "vel": Vector2(randf_range(-20, 20), randf_range(-10, 10)), "life": randf_range(1.0, 3.0), "color": Color(0.8, 0.9, 1.0, 0.6)})

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			active_touches[event.index] = event.position
			handle_touch_press(event.position)
		else:
			active_touches.erase(event.index)
	elif event is InputEventMouseButton and event.pressed:
		handle_touch_press(event.position)

func handle_touch_press(pos: Vector2):
	if game_state == "MENU":
		if Rect2(440, 320, 400, 80).has_point(pos):
			start_game()
		elif Rect2(440, 440, 400, 80).has_point(pos):
			game_state = "TUTORIAL"
	elif game_state == "TUTORIAL":
		if Rect2(440, 600, 400, 60).has_point(pos):
			game_state = "MENU"
	elif game_state == "GAMEOVER" or game_state == "VICTORY":
		if Rect2(440, 520, 400, 60).has_point(pos):
			game_state = "MENU"
	elif game_state == "PLAY":
		if Rect2(1180, 20, 80, 60).has_point(pos):
			pause_menu = !pause_menu
		elif pause_menu:
			if Rect2(440, 400, 400, 60).has_point(pos):
				pause_menu = false
				game_state = "MENU"

func start_game():
	game_state = "PLAY"
	level = 1
	lives = 3
	score = 0
	load_level(level)

func load_level(lvl: int):
	current_level = lvl
	player_pos = Vector2(100, 450)
	player_vel = Vector2(0, 0)
	is_grounded = false
	inv_timer = 2.0
	pause_menu = false

func _process(delta):
	update_particles(delta)
	if game_state == "PLAY" and not pause_menu:
		update_game(delta)
	queue_redraw()

func update_particles(delta):
	for p in particles:
		p.pos += p.vel * delta
		p.life -= delta
		if p.life <= 0:
			p.pos = Vector2(camera_x + randf()*1280, randf()*720)
			p.life = randf_range(1.0, 3.0)

func update_game(delta):
	if inv_timer > 0:
		inv_timer -= delta
	
	var move_dir = 0
	var jump_pressed = false
	
	for t_pos in active_touches.values():
		if t_pos.x < 180 and t_pos.y > 520: move_dir = -1
		elif t_pos.x >= 180 and t_pos.x < 360 and t_pos.y > 520: move_dir = 1
		elif t_pos.x > 1000 and t_pos.y > 520: jump_pressed = true
	
	if Input.is_action_pressed("ui_left"): move_dir = -1
	if Input.is_action_pressed("ui_right"): move_dir = 1
	if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_up"): jump_pressed = true
	
	player_vel.x = move_dir * 320.0
	player_vel.y += 1100.0 * delta
	
	player_pos += player_vel * delta
	
is_grounded = false
var lvl_data = levels_data[current_level]
for p in lvl_data["platforms"]:
	var p_rect = Rect2(p.position, p.size)
	var player_rect = Rect2(player_pos.x - 20, player_pos.y - 40, 40, 40)
	if player_rect.intersects(p_rect):
		if player_vel.y > 0 and player_pos.y - 40 <= p.position.y + 15:
			player_pos.y = p.position.y
			player_vel.y = 0
			is_grounded = true
			break
	
	if jump_pressed and is_grounded:
		player_vel.y = -550.0
		is_grounded = false
		play_sound(440, 0.1)
	
	for i in range(lvl_data["coins"].size() - 1, -1, -1):
		var c = lvl_data["coins"][i]
		if player_pos.distance_to(c) < 35:
			lvl_data["coins"].remove_at(i)
			score += 100
			play_sound(880, 0.15)
	
	for en in lvl_data["enemies"]:
		en["pos"].x += en["dir"] * 80.0 * delta
		if en["pos"].x < en["min_x"] or en["pos"].x > en["max_x"]:
			en["dir"] *= -1
		
		var en_rect = Rect2(en["pos"].x - 20, en["pos"].y - 30, 40, 30)
		var p_rect2 = Rect2(player_pos.x - 20, player_pos.y - 40, 40, 40)
		if p_rect2.intersects(en_rect) and inv_timer <= 0:
			lives -= 1
			inv_timer = 2.0
			play_sound(220, 0.3)
			if lives <= 0:
				game_state = "GAMEOVER"
				check_high_score()
	
	if player_pos.y > 750:
		livers_lost_fall()
	
	if player_pos.distance_to(lvl_data["farol"]) < 50:
		if current_level < 3:
			current_level += 1
			load_level(current_level)
		else:
			game_state = "VICTORY"
			check_high_score()
	
	camera_x = lerp(camera_x, player_pos.x - 640.0, 0.1)
	camera_x = clamp(camera_x, 0.0, float(lvl_data["platforms"][0].size.x - 1280))

func livers_lost_fall():
	lives -= 1
	play_sound(150, 0.4)
	if lives <= 0:
		game_state = "GAMEOVER"
		check_high_score()
	else:
		player_pos = Vector2(100, 450)
		player_vel = Vector2(0, 0)
		inv_timer = 2.0

func play_sound(freq: float, duration: float):
	if not audio_player:
		return
	var sample_rate = 22050
	var frames = int(sample_rate * duration)
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	var data = PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t = float(i) / sample_rate
		var val = int(sin(t * freq * TAU) * 16383 * exp(-3.0 * (t / duration)))
		data.encode_s16(i * 2, val)
	wav.data = data
	audio_player.stream = wav
	audio_player.play()

func check_high_score():
	if score > high_score:
		high_score = score
		save_game()

func save_game():
	var cfg = ConfigFile.new()
	cfg.set_value("game", "high_score", high_score)
	cfg.save(save_file_path)

func load_game():
	var cfg = ConfigFile.new()
	if cfg.load(save_file_path) == OK:
		high_score = cfg.get_value("game", "high_score", 0)

func _draw():
	if game_state == "MENU":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.1, 0.2))
		for i in range(5):
			draw_circle(Vector2(200 + i*200, 150 + sin(i)*50), 30, Color(0.1, 0.2, 0.4, 0.5))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 250, 180), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color(1, 1, 1))
		draw_rect(Rect2(440, 320, 400, 80), Color(0.15, 0.5, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 70, 370), "JOGAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 32, Color(1, 1, 1))
		draw_rect(Rect2(440, 440, 400, 80), Color(0.2, 0.3, 0.6))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 110, 490), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 32, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 130, 620), "RECORDE: " + str(high_score), HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(1, 0.9, 0.2))
	elif game_state == "TUTORIAL":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.1, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 200, 100), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 40, Color(1, 1, 1))
		var instructions = [
			"- Use os botoes < e > na esquerda para mover o marinheiro.",
			"- Use o botao PULO na direita para saltar plataformas.",
			"- Colete as moedas douradas para aumentar sua pontuacao.",
			"- Desvie dos monstros marinhos nas plataformas.",
			"- Alcance o Farol no fim de cada fase para avancar."
		]
		for idx in range(instructions.size()):
			draw_string(ThemeDB.fallback_font, Vector2(200, 220 + idx * 60), instructions[idx], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.9, 0.9))
		draw_rect(Rect2(440, 600, 400, 60), Color(0.5, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 60, 640), "VOLTAR", HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color(1, 1, 1))
	elif game_state == "PLAY":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.2, 0.35))
		for p in particles:
			draw_circle(p.pos - Vector2(camera_x * 0.5, 0), 2, p.color)
		
		var offset = Vector2(-camera_x, 0)
		var lvl_data = levels_data[current_level]
		
		for p in lvl_data["platforms"]:
			draw_rect(Rect2(p.position + offset, p.size), Color(0.25, 0.3, 0.4))
			draw_rect(Rect2(p.position.x + offset.x, p.position.y + offset.y, p.size.x, 8), Color(0.35, 0.6, 0.3))
		
		for c in lvl_data["coins"]:
			draw_circle(c + offset, 12, Color(1.0, 0.8, 0.1))
			draw_circle(c + offset, 6, Color(1.0, 1.0, 0.5))
		
		for en in lvl_data["enemies"]:
			draw_rect(Rect2(en["pos"].x + offset.x - 20, en["pos"].y + offset.y - 30, 40, 30), Color(0.8, 0.2, 0.2))
			draw_circle(Vector2(en["pos"].x + offset.x - 8, en["pos"].y + offset.y - 20), 4, Color(1, 1, 1))
			draw_circle(Vector2(en["pos"].x + offset.x + 8, en["pos"].y + offset.y - 20), 4, Color(1, 1, 1))
		
		var f_pos = lvl_data["farol"] + offset
		draw_rect(Rect2(f_pos.x - 25, f_pos.y - 120, 50, 120), Color(0.9, 0.9, 0.9))
		for stripe in range(4):
			draw_rect(Rect2(f_pos.x - 25, f_pos.y - 120 + stripe * 30, 50, 15), Color(0.8, 0.1, 0.1))
		draw_circle(Vector2(f_pos.x, f_pos.y - 130), 20, Color(1, 1, 0.2))
		
		var p_col = Color(0.2, 0.6, 0.9) if inv_timer <= 0 else Color(1, 1, 1, 0.5)
		draw_rect(Rect2(player_pos.x + offset.x - 20, player_pos.y + offset.y - 40, 40, 40), p_col)
		draw_circle(Vector2(player_pos.x + offset.x, player_pos.y + offset.y - 50), 12, Color(0.9, 0.8, 0.7))
		
		draw_rect(Rect2(0, 0, 1280, 80), Color(0, 0, 0, 0.5))
		draw_string(ThemeDB.fallback_font, Vector2(30, 50), "FASE: " + str(current_level), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(220, 50), "VIDAS: " + str(lives), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.3, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(420, 50), "PONTOS: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.9, 0.2))
		
		draw_rect(Rect2(1180, 20, 80, 50), Color(0.3, 0.3, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(1205, 52), "||", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(1, 1, 1))
		
		draw_rect(Rect2(20, 620, 140, 80), Color(0.2, 0.2, 0.2, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(70, 670), "<", HORIZONTAL_ALIGNMENT_CENTER, -1, 36, Color(1, 1, 1))
		draw_rect(Rect2(180, 620, 140, 80), Color(0.2, 0.2, 0.2, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(230, 670), ">", HORIZONTAL_ALIGNMENT_CENTER, -1, 36, Color(1, 1, 1))
		draw_rect(Rect2(1100, 620, 160, 80), Color(0.2, 0.5, 0.2, 0.7))
		draw_string(ThemeDB.fallback_font, Vector2(1140, 670), "PULO", HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color(1, 1, 1))
		
		if pause_menu:
			draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
			draw_string(ThemeDB.fallback_font, Vector2(640 - 100, 260), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_CENTER, -1, 36, Color(1, 1, 1))
			draw_rect(Rect2(440, 400, 400, 60), Color(0.6, 0.2, 0.2))
			draw_string(ThemeDB.fallback_font, Vector2(640 - 90, 440), "SAIR AO MENU", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(1, 1, 1))
	elif game_state == "GAMEOVER":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.2, 0.05, 0.05))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 180, 250), "FIM DE JOGO", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color(1, 0.2, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 120, 330), "PONTUACAO: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color(1, 1, 1))
		draw_rect(Rect2(440, 520, 400, 60), Color(0.3, 0.3, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 90, 560), "MENU PRINCIPAL", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(1, 1, 1))
	elif game_state == "VICTORY":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.2, 0.1))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 220, 250), "VOCE VENCEU!", HORIZONTAL_ALIGNMENT_CENTER, -1, 48, Color(0.2, 1, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 140, 330), "PONTUACAO FINAL: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color(1, 1, 1))
		draw_rect(Rect2(440, 520, 400, 60), Color(0.3, 0.3, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(640 - 90, 560), "MENU PRINCIPAL", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(1, 1, 1))
