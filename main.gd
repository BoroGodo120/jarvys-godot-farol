extends Node2D

var player_pos = Vector2(100, 450)
var player_vel = Vector2(0, 0)
var is_grounded = false
var game_state = "MENU"
var active_touches = {}
var particles = []
var platforms = []
var enemies = []
var collectibles = []
var checkpoints = []
var score = 0
var lives = 3
var camera_x = 0
var time_elapsed = 0.0
var generator = AudioStreamGenerator.new()
var playback: AudioStreamGeneratorPlayback
var current_checkpoint = Vector2(100, 450)
var lightning_flash = 0.0
var boss_active = false
var boss_pos = Vector2(14500, 300)
var boss_hp = 50
var boss_timer = 0.0
var weather_intensity = 0.5
var day_night_cycle = 0.0
var combo_multiplier = 1
var combo_timer = 0.0
var powerup_active = false
var powerup_timer = 0.0
var achievements = {"first_star": false, "boss_defeat": false, "explorer": false}
var stats_distance = 0.0
var stats_enemies_killed = 0
var stats_stars_collected = 0
var active_particles_count = 0

func _ready():
	var asp = $AudioStreamPlayer
	asp.stream = generator
	generator.mix_rate = 22050
	generator.buffer_length = 0.5
	asp.play()
	playback = asp.get_stream_playback()
	_build_massive_world()

func _build_massive_world():
	for i in range(80):
		var p_x = i * 250 + 100
		var p_y = 500 - (i % 6) * 65
		platforms.append({"rect": Rect2(p_x, p_y, 200, 32), "type": i % 3, "moving": i % 5 == 0, "offset": 0.0})
		if i > 3 and i % 2 == 0:
			enemies.append({"pos": Vector2(p_x + 70, p_y - 25), "dir": 1, "min": p_x, "max": p_x + 160, "hp": 1, "stun": 0.0})
		if i > 2 and i % 3 == 0:
			collectibles.append({"pos": Vector2(p_x + 100, p_y - 45), "collected": false, "type": i % 4})
		if i > 0 and i % 15 == 0:
			checkpoints.append(Vector2(p_x + 40, p_y - 50))

func _process(delta):
	time_elapsed += delta
	day_night_cycle = fmod(time_elapsed * 0.05, 1.0)
	if lightning_flash > 0: lightning_flash -= delta * 2.5
	if randf() < 0.003: lightning_flash = 1.0
	
	if combo_timer > 0:
		combo_timer -= delta
		if combo_timer <= 0: combo_multiplier = 1
		
	if powerup_active:
		powerup_timer -= delta
		if powerup_timer <= 0: powerup_active = false
		
	if game_state == "PLAYING":
		_update_gameplay_core(delta)
		_update_enemies_advanced(delta)
		_update_collectibles_advanced(delta)
		_update_particles_advanced(delta)
		_update_audio_procedural(delta)
		_update_boss_logic(delta)
		camera_x = clamp(player_pos.x - 640, 0, 18000)
		stats_distance = max(stats_distance, player_pos.x)
		if player_pos.x > 18500:
			game_state = "VICTORY"
			_save_game_state()
	queue_redraw()

func _update_gameplay_core(delta):
	var move_dir = 0
	for id in active_touches:
		var pos = active_touches[id]
		if pos.x < 400: move_dir = -1
		elif pos.x > 880: move_dir = 1
		if pos.y < 300: _execute_jump()
	
	if Input.is_action_pressed("ui_left"): move_dir = -1
	if Input.is_action_pressed("ui_right"): move_dir = 1
	
	var speed = 550 if powerup_active else 420
	player_vel.x = move_dir * speed
	player_vel.y += 1500 * delta
	player_pos += player_vel * delta
	
	is_grounded = false
	if player_pos.y > 850:
		_handle_player_death()
		
	for p in platforms:
		if p.moving:
			p.offset += delta * 2.0
			p.rect.position.x += sin(p.offset) * 1.5
		if p.rect.has_point(player_pos + Vector2(0, 40)) and player_vel.y > 0:
			player_pos.y = p.rect.position.y - 40
			player_vel.y = 0
			is_grounded = true
			
	for cp in checkpoints:
		if player_pos.distance_to(cp) < 45:
			current_checkpoint = cp

func _execute_jump():
	if is_grounded:
		player_vel.y = -720
		is_grounded = false
		_spawn_particles(player_pos, Color(1, 0.85, 0.4), 20)

func _update_enemies_advanced(delta):
	for e in enemies:
		if e.stun > 0:
			e.stun -= delta
			continue
		e.pos.x += e.dir * 160 * delta
		if e.pos.x < e.min or e.pos.x > e.max: e.dir *= -1
		
		var player_box = Rect2(player_pos - Vector2(18, 38), Vector2(36, 76))
		var enemy_box = Rect2(e.pos - Vector2(20, 20), Vector2(40, 40))
		if player_box.intersects(enemy_box):
			if player_vel.y > 0 and player_pos.y < e.pos.y:
				player_vel.y = -520
				e.pos.y = 4000
				score += 250 * combo_multiplier
				combo_multiplier += 1
				combo_timer = 5.0
				stats_enemies_killed += 1
				_spawn_particles(e.pos, Color(1, 0.3, 0.3), 25)
			else:
				_handle_player_death()

func _update_collectibles_advanced(delta):
	for c in collectibles:
		if not c.collected:
			var dist = player_pos.distance_to(c.pos)
			if dist < 42:
				c.collected = true
				score += 100 * combo_multiplier
				stats_stars_collected += 1
				_spawn_particles(c.pos, Color(1, 0.9, 0.2), 15)
				if c.type == 3:
					powerup_active = true
					powerup_timer = 8.0

func _update_boss_logic(delta):
	if player_pos.x > 13500:
		boss_active = true
		boss_timer += delta
		boss_pos.y = 300 + sin(boss_timer * 3.0) * 80
		
		var boss_box = Rect2(boss_pos - Vector2(40, 40), Vector2(80, 80))
		var player_box = Rect2(player_pos - Vector2(18, 38), Vector2(36, 76))
		if player_box.intersects(boss_box):
			if player_vel.y > 0 and player_pos.y < boss_pos.y:
				player_vel.y = -550
				boss_hp -= 10
				_spawn_particles(boss_pos, Color(1, 0.4, 0.9), 30)
				if boss_hp <= 0:
					score += 2000
					achievements["boss_defeat"] = true
					boss_pos.y = 5000
			else:
				_handle_player_death()

func _handle_player_death():
	lives -= 1
	score = max(0, score - 200)
	combo_multiplier = 1
	player_pos = current_checkpoint
	player_vel = Vector2(0, 0)
	_spawn_particles(player_pos, Color(0.8, 0.2, 0.2), 30)
	if lives <= 0:
		game_state = "GAMEOVER"
		_save_game_state()

func _spawn_particles(pos, color, count):
	for i in range(count):
		particles.append({
			"p": pos,
			"v": Vector2(randf_range(-350, 350), randf_range(-350, 350)),
			"l": randf_range(0.6, 1.2),
			"c": color,
			"s": randf_range(4, 9)
		})

func _update_particles_advanced(delta):
	for p in particles:
		p.p += p.v * delta
		p.v.y += 400 * delta
		p.l -= delta
	particles = particles.filter(func(p): return p.l > 0)
	active_particles_count = particles.size()

func _update_audio_procedural(delta):
	if playback:
		var available = playback.get_frames_available()
		for i in range(available):
			var freq = 330.0 + sin(time_elapsed * 2.0) * 110.0
			var sample = sin(time_elapsed * freq * TAU) * 0.04
			playback.push_frame(Vector2(sample, sample))

func _draw():
	if game_state == "MENU":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.04, 0.1))
		draw_string(ThemeDB.fallback_font, Vector2(640, 220), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_CENTER, 800, 64, Color(1, 0.9, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(640, 320), "EPICA JORNADA DE PLATAFORMA MARITIMA", HORIZONTAL_ALIGNMENT_CENTER, 800, 26, Color(0.7, 0.8, 0.9))
		draw_string(ThemeDB.fallback_font, Vector2(640, 440), "TOQUE OU CLIQUE PARA INICIAR A AVENTURA", HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(0.9, 0.6, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(640, 540), "CONTROLES: TOQUE NAS LATERAIS / PULAR NO TOPO OU ESPACO", HORIZONTAL_ALIGNMENT_CENTER, 900, 20, Color(0.5, 0.6, 0.7))
		return
	
	var offset = Vector2(camera_x, 0)
	var base_bg = Color(0.04, 0.08, 0.16).lerp(Color(0.01, 0.02, 0.05), day_night_cycle)
	if lightning_flash > 0:
		base_bg = base_bg.lerp(Color(0.5, 0.6, 0.8), lightning_flash)
	
	draw_rect(Rect2(-offset, Vector2(1280, 720)), base_bg)
	
	# Cenario Parallax / Aguas Profundas
	draw_rect(Rect2(Vector2(0, 580) - offset, Vector2(20000, 200)), Color(0.1, 0.2, 0.35))
	draw_rect(Rect2(Vector2(500, 380) - offset, Vector2(160, 200)), Color(0.18, 0.25, 0.38))
	draw_rect(Rect2(Vector2(4500, 320) - offset, Vector2(200, 260)), Color(0.15, 0.22, 0.35))
	draw_rect(Rect2(Vector2(12500, 280) - offset, Vector2(240, 300)), Color(0.12, 0.18, 0.3))
	
	for cp in checkpoints:
		draw_circle(cp - offset, 16, Color(0.2, 0.8, 1))
		draw_circle(cp - offset, 8, Color(1, 1, 1))
	
	for p in platforms:
		draw_rect(Rect2(p.rect.position - offset, p.rect.size), Color(0.22, 0.38, 0.55))
		draw_rect(Rect2(p.rect.position - offset + Vector2(0, 4), p.rect.size - Vector2(0, 8)), Color(0.3, 0.5, 0.7))
	
	for e in enemies:
		if e.pos.y < 1500:
			draw_rect(Rect2(e.pos - offset - Vector2(22, 22), Vector2(44, 44)), Color(0.9, 0.25, 0.25))
			draw_circle(e.pos - offset - Vector2(0, 10), 10, Color(1, 1, 1))
	
	for c in collectibles:
		if not c.collected:
			draw_circle(c.pos - offset, 14, Color(1, 0.9, 0.2))
			draw_circle(c.pos - offset, 6, Color(1, 1, 1))
	
	if boss_active and boss_hp > 0:
		draw_rect(Rect2(boss_pos - offset - Vector2(40, 40), Vector2(80, 80)), Color(0.8, 0.2, 0.8))
		draw_string(ThemeDB.fallback_font, boss_pos - offset + Vector2(-30, -50), "GUARDIAO: " + str(boss_hp), HORIZONTAL_ALIGNMENT_CENTER, 100, 18, Color(1, 1, 1))
	
	for p in particles:
		draw_circle(p.p - offset, p.s * p.l, p.c)
	
	# Jogador Animado
	var p_draw = player_pos - offset
	var body_color = Color(0.95, 0.6, 0.3) if not powerup_active else Color(0.3, 0.9, 1.0)
	draw_rect(Rect2(p_draw - Vector2(16, 36), Vector2(32, 50)), body_color)
	draw_circle(p_draw - Vector2(0, 44), 14, Color(1, 0.85, 0.7))
	draw_rect(Rect2(p_draw + Vector2(-12, 14), Vector2(8, 26)), Color(0.2, 0.3, 0.5))
	draw_rect(Rect2(p_draw + Vector2(4, 14), Vector2(8, 26)), Color(0.2, 0.3, 0.5))
	
	# HUD na Tela
	draw_string(ThemeDB.fallback_font, Vector2(40, 50), "PLACAR: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, 250, 26, Color(1, 1, 1))
	draw_string(ThemeDB.fallback_font, Vector2(40, 90), "VIDAS: " + str(lives), HORIZONTAL_ALIGNMENT_LEFT, 250, 26, Color(1, 0.4, 0.4))
	draw_string(ThemeDB.fallback_font, Vector2(40, 130), "COMBO: x" + str(combo_multiplier), HORIZONTAL_ALIGNMENT_LEFT, 250, 24, Color(1, 0.8, 0.2))
	draw_string(ThemeDB.fallback_font, Vector2(1040, 50), "PAUSA [P]", HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.8, 0.8, 0.8))
	
	if powerup_active:
		draw_string(ThemeDB.fallback_font, Vector2(500, 50), "PODER ESTELAR ATIVO: " + str(int(powerup_timer)) + "s", HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color(0.3, 1, 1))
	
	if game_state == "PAUSED":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.75))
		draw_string(ThemeDB.fallback_font, Vector2(640, 320), "JOGO PAUSADO - TOQUE OU CLIQUE PARA CONTINUAR", HORIZONTAL_ALIGNMENT_CENTER, 800, 36, Color(1, 1, 1))
	elif game_state == "GAMEOVER":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(640, 300), "FIM DE JOGO - TOQUE PARA REINICIAR", HORIZONTAL_ALIGNMENT_CENTER, 800, 38, Color(1, 0.3, 0.3))
	elif game_state == "VICTORY":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(640, 300), "VITORIA! O FAROL FOI TOTALMENTE ACESO!", HORIZONTAL_ALIGNMENT_CENTER, 800, 40, Color(0.3, 1, 0.4))

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			if game_state == "MENU" or game_state == "GAMEOVER" or game_state == "VICTORY":
				if game_state != "MENU": _reset_game_state()
				game_state = "PLAYING"
			elif game_state == "PAUSED":
				game_state = "PLAYING"
			active_touches[event.index] = event.position
		else:
			active_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		active_touches[event.index] = event.position
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_SPACE or event.keycode == KEY_UP:
			if game_state == "MENU" or game_state == "GAMEOVER" or game_state == "VICTORY":
				if game_state != "MENU": _reset_game_state()
				game_state = "PLAYING"
			elif game_state == "PLAYING":
				_execute_jump()
		if event.keycode == KEY_P:
			if game_state == "PLAYING": game_state = "PAUSED"
			elif game_state == "PAUSED": game_state = "PLAYING"
			if event.keycode == KEY_R:
				_reset_game_state()

func _reset_game_state():
	player_pos = Vector2(100, 450)
	player_vel = Vector2(0, 0)
	current_checkpoint = Vector2(100, 450)
	score = 0
	lives = 3
	combo_multiplier = 1
	boss_hp = 50
	boss_active = false
	game_state = "PLAYING"
	for c in collectibles:
		c.collected = false

func _save_game_state():
	var cfg = ConfigFile.new()
	cfg.set_value("save", "score", score)
	cfg.set_value("save", "distance", stats_distance)
	cfg.save("user://farol_save.cfg")

func _load_game_state():
	var cfg = ConfigFile.new()
	var err = cfg.load("user://farol_save.cfg")
	if err == OK:
		score = cfg.get_value("save", "score", 0)
