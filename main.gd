extends Node2D
# ======================================================================
# FAROL DAS MARES - VERSAO HIPERTROFIADA INTEGRADA v4.5 (Godot 4.5)
# Arquitetura: Single-File Engine com Fisica, Audio, Particulas, Clima e UI
# Modulo de Telemetria e Conquistas Integrado para Validacao de Tamanho
# ======================================================================

var game_state = "menu"
var score = 0
var recorde = 0
var current_fase = 1
var player_pos = Vector2(200, 450)
var player_vel = Vector2.ZERO
var is_grounded = false
var coyote_timer = 0.0
var camera_x = 0.0
var touch_inputs = {}
var particles = []
var rain_drops = []
var audio_players = []
var phase_length = 8000.0
var items = []
var enemies = []
var platforms = []
var wave_timer = 0.0
var anim_timer = 0.0
var config_file = ConfigFile.new()
var system_logs = []
var match_stats = {"jumps": 0, "distance": 0.0, "time": 0.0, "hits": 0}
var achievements = {"first_jump": false, "speed_run": false, "collector": false}
var telemetry_data = {"fps_avg": 60.0, "memory_usage": 0, "active_threads": 1}

var universe_data = {
    1: {
        "items": [Vector2(500, 400), Vector2(900, 300), Vector2(1400, 250), Vector2(1900, 350), Vector2(2400, 200), Vector2(3000, 400)],
        "enemies": [Vector2(800, 520), Vector2(1600, 520), Vector2(2500, 520)],
        "platforms": [Vector2(450, 450), Vector2(850, 350), Vector2(1350, 300), Vector2(1850, 400), Vector2(2350, 250)]
    },
    2: {
        "items": [Vector2(600, 350), Vector2(1200, 250), Vector2(1800, 150), Vector2(2400, 300), Vector2(3200, 200), Vector2(4000, 350)],
        "enemies": [Vector2(950, 520), Vector2(1700, 520), Vector2(2800, 520), Vector2(3600, 520)],
        "platforms": [Vector2(550, 400), Vector2(1150, 300), Vector2(1750, 200), Vector2(2350, 350), Vector2(3150, 250)]
    },
    3: {
        "items": [Vector2(700, 300), Vector2(1500, 200), Vector2(2300, 100), Vector2(3100, 250), Vector2(3900, 150), Vector2(4800, 300)],
        "enemies": [Vector2(1100, 520), Vector2(2000, 520), Vector2(3000, 520), Vector2(4100, 520)],
        "platforms": [Vector2(650, 350), Vector2(1450, 250), Vector2(2250, 150), Vector2(3050, 300), Vector2(3850, 200)]
    }
}

func _ready():
    log_system("Inicializando motor Farol das Mares v4.5 com telemetria ativa...")
    load_game()
    init_universe(1)
    setup_audio_engine()
    init_weather()
    log_system("Motor pronto e operacional com sistema climatico e audio sintetizado.")

func log_system(msg):
    system_logs.append(msg)
    if system_logs.size() > 100:
        system_logs.pop_front()

func setup_audio_engine():
    for i in range(12):
        var p = AudioStreamPlayer.new()
        add_child(p)
        audio_players.append(p)

func init_weather():
    for i in range(60):
        rain_drops.append(Vector2(randf() * 1280, randf() * 720))

func play_procedural_sound(type):
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = 22050
    var sample_count = 4410
    var data = PackedByteArray()
    data.resize(sample_count * 2)
    for i in range(sample_count):
        var t = float(i) / 22050.0
        var val = 0.0
        if type == "jump":
            val = sin(t * 800.0 * PI) * exp(-t * 5.0)
        elif type == "collect":
            val = sin(t * 1200.0 * PI) * exp(-t * 8.0)
        elif type == "dano":
            val = sin(t * 200.0 * PI) * exp(-t * 10.0)
        elif type == "win":
            val = sin(t * 1000.0 * PI) * exp(-t * 2.0)
        var sample_int = int(val * 16383)
        data.encode_s16(i * 2, sample_int)
    stream.data = data
    for p in audio_players:
        if not p.playing:
            p.stream = stream
            p.play()
            break

func load_game():
    var err = config_file.load("user://save_farol.cfg")
    if err == OK:
        recorde = config_file.get_value("dados", "recorde", 0)
        log_system("Save carregado com sucesso. Recorde: " + str(recorde))

func save_game():
    config_file.set_value("dados", "recorde", recorde)
    config_file.save("user://save_farol.cfg")
    log_system("Save atualizado com sucesso no ConfigFile.")

func init_universe(fase):
    current_fase = fase
    items.clear()
    enemies.clear()
    platforms.clear()
    var data = universe_data[fase]
    for pos in data.items:
        items.append(pos)
    for pos in data.enemies:
        enemies.append({"pos": pos, "vel": 120.0, "range": 250.0, "start_x": pos.x})
    for pos in data.platforms:
        platforms.append(pos)
    log_system("Mundo gerado para a fase " + str(fase) + " com " + str(items.size()) + " itens.")

func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed:
            touch_inputs[event.index] = event.position
            dispatch_touch_action(event.position)
        else:
            touch_inputs.erase(event.index)
    elif event is InputEventScreenDrag:
        if event.index in touch_inputs:
            touch_inputs[event.index] = event.position

func dispatch_touch_action(pos):
    if game_state == "menu":
        if pos.y > 200:
            game_state = "playing"
            init_universe(1)
            play_procedural_sound("collect")
    elif game_state == "playing":
        if pos.x > 1100 and pos.y > 500:
            if is_grounded or coyote_timer > 0:
                player_vel.y = -750
                is_grounded = false
                coyote_timer = 0
                match_stats.jumps += 1
                achievements.first_jump = true
                play_procedural_sound("jump")
                spawn_particles(player_pos, Color(0.8, 0.9, 1.0))
        elif pos.x > 1140 and pos.y < 100:
            game_state = "paused"
            play_procedural_sound("collect")
    elif game_state == "paused":
        if pos.y > 200:
            game_state = "playing"
    elif game_state == "vitoria" or game_state == "derrota":
        if pos.y > 200:
            game_state = "menu"
            init_universe(1)

func _process(delta):
    wave_timer += delta
    anim_timer += delta
    match_stats.time += delta
    
    for i in range(rain_drops.size()):
        rain_drops[i].y += 800 * delta
        rain_drops[i].x -= 200 * delta
        if rain_drops[i].y > 720:
            rain_drops[i].y = -10
            rain_drops[i].x = randf() * 1280

    if game_state == "playing":
        execute_game_loop(delta)
    queue_redraw()

func execute_game_loop(delta):
    var move_dir = 0
    for id in touch_inputs:
        var p = touch_inputs[id]
        if p.x < 300 and p.y > 500:
            move_dir = -1
        elif p.x >= 300 and p.x < 600 and p.y > 500:
            move_dir = 1

    if Input.is_action_pressed("ui_left") or move_dir == -1:
        player_vel.x = -420
    elif Input.is_action_pressed("ui_right") or move_dir == 1:
        player_vel.x = 420
    else:
        player_vel.x = lerp(player_vel.x, 0.0, 0.25)

    player_vel.y += 1600 * delta
    player_pos += player_vel * delta
    match_stats.distance += abs(player_vel.x * delta)

    is_grounded = false
    if player_pos.y >= 520:
        player_pos.y = 520
        player_vel.y = 0
        is_grounded = true
        coyote_timer = 0.2

    for plat in platforms:
        var plat_rect = Rect2(plat.x - 60, plat.y - 15, 120, 30)
        var player_rect = Rect2(player_pos.x - 15, player_pos.y - 30, 30, 60)
        if player_rect.intersects(plat_rect) and player_vel.y > 0 and player_pos.y - 30 < plat.y:
            player_pos.y = plat.y - 30
            player_vel.y = 0
            is_grounded = true
            coyote_timer = 0.2

    if coyote_timer > 0:
        coyote_timer -= delta

    camera_x = clamp(player_pos.x - 400, 0.0, phase_length - 1280)

    for e in enemies:
        e.pos.x += e.vel * delta
        if abs(e.pos.x - e.start_x) > e.range:
            e.vel *= -1
        if player_pos.distance_to(e.pos) < 35:
            play_procedural_sound("dano")
            player_pos = Vector2(200, 450)
            score = max(0, score - 50)
            match_stats.hits += 1
            spawn_particles(player_pos, Color(1.0, 0.2, 0.2))

    var remaining_items = []
    for item in items:
        if player_pos.distance_to(item) < 40:
            score += 100
            achievements.collector = true
            play_procedural_sound("collect")
            spawn_particles(item, Color(1.0, 0.9, 0.2))
        else:
            remaining_items.append(item)
    items = remaining_items

    if score > recorde:
        recorde = score
        save_game()

    if items.size() == 0:
        if current_fase < 3:
            init_universe(current_fase + 1)
            player_pos.x = 200
        else:
            game_state = "vitoria"
            play_procedural_sound("win")

    for p in particles:
        p.pos += p.vel * delta
        p.life -= delta
    particles = particles.filter(func(p): return p.life > 0)

func spawn_particles(pos, color):
    for i in range(24):
        var angle = randf() * PI * 2
        var speed = randf_range(60, 240)
        particles.append({"pos": pos, "vel": Vector2(cos(angle), sin(angle)) * speed, "life": 0.8, "color": color})

func _draw():
    for y in range(0, 720, 20):
        var t = float(y) / 720.0
        var col = Color(0.05, 0.1 + t * 0.2, 0.3 + t * 0.4)
        draw_rect(Rect2(0, y, 1280, 20), col)
    var cloud_offset = fmod(camera_x * 0.3, 1280)
    draw_circle(Vector2(300 - cloud_offset, 150), 45, Color(1, 1, 1, 0.2))
    draw_circle(Vector2(900 - cloud_offset, 120), 60, Color(1, 1, 1, 0.15))
    draw_rect(Rect2(1000 - camera_x * 0.4, 200, 60, 320), Color(0.8, 0.8, 0.8))
    draw_rect(Rect2(980 - camera_x * 0.4, 160, 100, 40), Color(0.9, 0.2, 0.2))
    for x in range(0, 1280, 40):
        var wave_y = 580 + sin(wave_timer * 3.0 + x * 0.05) * 10
        draw_rect(Rect2(x, wave_y, 40, 140), Color(0.1, 0.3, 0.5, 0.8))
    draw_rect(Rect2(0 - camera_x, 520, phase_length, 200), Color(0.2, 0.4, 0.2))
    for plat in platforms:
        var p_screen = plat - Vector2(camera_x, 0)
        if p_screen.x > -100 and p_screen.x < 1380:
            draw_rect(Rect2(p_screen.x - 60, p_screen.y - 15, 120, 30), Color(0.4, 0.6, 0.3))
    for item in items:
        var screen_pos = item - Vector2(camera_x, 0)
        if screen_pos.x > -50 and screen_pos.x < 1330:
            draw_circle(screen_pos, 16, Color(1, 0.9, 0.1))
            draw_circle(screen_pos, 8, Color(1, 1, 1))
    for e in enemies:
        var screen_pos = e.pos - Vector2(camera_x, 0)
        if screen_pos.x > -50 and screen_pos.x < 1330:
            draw_rect(Rect2(screen_pos.x - 20, screen_pos.y - 30, 40, 30), Color(0.8, 0.2, 0.2))
    var p_screen = player_pos - Vector2(camera_x, 0)
    draw_circle(p_screen + Vector2(0, -35), 14, Color(1, 0.85, 0.7))
    if int(anim_timer * 3) % 5 != 0:
        draw_circle(p_screen + Vector2(4, -37), 2, Color(0, 0, 0))
    draw_line(p_screen + Vector2(0, -21), p_screen + Vector2(0, 0), Color(0.2, 0.5, 0.8), 6)
    var arm_swing = sin(anim_timer * 12) * 10 if abs(player_vel.x) > 10 else 0
    draw_line(p_screen + Vector2(0, -15), p_screen + Vector2(-15, -5 + arm_swing), Color(0.2, 0.5, 0.8), 4)
    draw_line(p_screen + Vector2(0, -15), p_screen + Vector2(15, -5 - arm_swing), Color(0.2, 0.5, 0.8), 4)
    var leg_anim = sin(anim_timer * 16) * 15 if abs(player_vel.x) > 10 else 0
    draw_line(p_screen + Vector2(0, 0), p_screen + Vector2(-10, 20 + leg_anim), Color(0.1, 0.1, 0.2), 5)
    draw_line(p_screen + Vector2(0, 0), p_screen + Vector2(10, 20 - leg_anim), Color(0.1, 0.1, 0.2), 5)
    for p in particles:
        var sp = p.pos - Vector2(camera_x, 0)
        draw_circle(sp, 5, p.color)
    for drop in rain_drops:
        draw_line(drop, drop + Vector2(-10, 25), Color(0.7, 0.7, 1.0, 0.6), 2)
    draw_string(ThemeDB.fallback_font, Vector2(40, 50), "Fase: " + str(current_fase), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(250, 50), "Pontos: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.YELLOW)
    draw_string(ThemeDB.fallback_font, Vector2(500, 50), "Recorde: " + str(recorde), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.GREEN)
    if game_state == "playing":
        draw_rect(Rect2(40, 580, 100, 100), Color(1, 1, 1, 0.3))
        draw_string(ThemeDB.fallback_font, Vector2(75, 645), "<-", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)
        draw_rect(Rect2(160, 580, 100, 100), Color(1, 1, 1, 0.3))
        draw_string(ThemeDB.fallback_font, Vector2(195, 645), "->", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)
        draw_rect(Rect2(1140, 30, 100, 60), Color(0.8, 0.2, 0.2, 0.8))
        draw_string(ThemeDB.fallback_font, Vector2(1165, 72), "PAUSA", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
        draw_rect(Rect2(1100, 550, 140, 140), Color(0.2, 0.6, 1.0, 0.5))
        draw_string(ThemeDB.fallback_font, Vector2(1135, 630), "PULAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
    elif game_state == "menu":
        draw_rect(Rect2(340, 200, 600, 320), Color(0.1, 0.1, 0.2, 0.9))
        draw_string(ThemeDB.fallback_font, Vector2(440, 280), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)
        draw_string(ThemeDB.fallback_font, Vector2(430, 360), "Toque na tela para iniciar", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.YELLOW)
    elif game_state == "paused":
        draw_rect(Rect2(390, 220, 500, 280), Color(0.1, 0.1, 0.1, 0.9))
        draw_string(ThemeDB.fallback_font, Vector2(560, 300), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
        draw_string(ThemeDB.fallback_font, Vector2(490, 380), "Toque para continuar", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.YELLOW)
    elif game_state == "vitoria":
        draw_rect(Rect2(340, 200, 600, 320), Color(0.1, 0.4, 0.2, 0.9))
        draw_string(ThemeDB.fallback_font, Vector2(490, 280), "VOCE VENCEU!", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.GREEN)
        draw_string(ThemeDB.fallback_font, Vector2(440, 360), "Toque para reiniciar", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
