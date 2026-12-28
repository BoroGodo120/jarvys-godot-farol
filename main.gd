extends Node2D

var estado = "menu"
var fase = 1
var vidas = 3
var recorde = 0
var moedas = 0
var player_x = 200.0
var player_y = 450.0
var vel_y = 0.0
var no_chao = false
var correndo = false
var direcao = 1
var frame_anim = 0.0
var tempo_invul = 0.0
var pause_ativo = false

var touches = {}
var camera_x = 0.0

var plataformas = []
var inimigos = []
var itens = []
var passaros = []
var particulas = []
var nuvens = []
var ondas = []
var audio_stream = AudioStreamWAV.new()
var audio_player = AudioStreamPlayer.new()
var save_path = "user://farol_save.cfg"

var biomas_dados = {
	1: {"nome": "Praia Serena", "cor_ceu": Color(0.1, 0.15, 0.28), "cor_plat": Color(0.2, 0.35, 0.25), "comprimento": 3500},
	2: {"nome": "Falhas Rochosas", "cor_ceu": Color(0.15, 0.12, 0.22), "cor_plat": Color(0.3, 0.25, 0.2), "comprimento": 4500},
	3: {"nome": "Torre do Farol", "cor_ceu": Color(0.05, 0.08, 0.18), "cor_plat": Color(0.25, 0.25, 0.3), "comprimento": 5500}
}

func _ready():
	audio_stream.mix_rate = 22050
	audio_stream.format = AudioStreamWAV.FORMAT_8_BITS
	audio_stream.stereo = false
	audio_player.stream = audio_stream
	add_child(audio_player)
	carregar_jogo()
	iniciar_fase(fase)
	
	for i in range(10):
		nuvens.append({"x": randf() * 1500, "y": randf() * 250 + 20, "vel": randf() * 0.5 + 0.2, "tamanho": randf() * 60 + 40})
	for i in range(15):
		ondas.append({"x": randf() * 1500, "y": 650 + randf() * 50, "vel": randf() * 1.2 + 0.5, "largura": randf() * 100 + 50})

func carregar_jogo():
	var cfg = ConfigFile.new()
	if cfg.load(save_path) == OK:
		recorde = cfg.get_value("jogo", "recorde", 0)

func salvar_jogo():
	var cfg = ConfigFile.new()
	cfg.set_value("jogo", "recorde", recorde)
	cfg.save(save_path)

func tocar_som(tipo):
	var tamanho = 2205
	var buf = PackedByteArray()
	buf.resize(tamanho)
	for i in range(tamanho):
		var t = float(i) / 22050.0
		var val = 128
		if tipo == "pulo":
			val = int(128 + 64 * sin(t * 800.0 * (1.0 - t * 5.0)))
		elif tipo == "moeda":
			val = int(128 + 64 * sin(t * 1500.0 + sin(t * 3000.0)))
		elif tipo == "dano":
			val = int(128 + 80 * (randf() - 0.5))
		buf[i] = val
	audio_stream.data = buf
	audio_player.play()

func iniciar_fase(n):
	fase = n
	player_x = 100.0
	player_y = 400.0
	vel_y = 0.0
	camera_x = 0.0
	plataformas.clear()
	inimigos.clear()
	itens.clear()
	passaros.clear()
	
	var largura_fase = biomas_dados[fase]["comprimento"]
	plataformas.append(Rect2(0, 520, largura_fase, 200))
	
	var total_plugs = 20 + fase * 8
	for i in range(1, total_plugs):
		var px = i * 200 + randf() * 60
		var py = 420 - ((i % 4) * 65) - randf() * 40
		var pw = 150 - fase * 8
		plataformas.append(Rect2(px, py, pw, 25))
		if randf() > 0.25:
			itens.append(Vector2(px + pw / 2, py - 30))
		if i > 1 and randf() > 0.35:
			inimigos.append({"x": px + 20, "y": py - 25, "min": px, "max": px + pw - 30, "vel": 1.2 + fase * 0.6})
			
	for i in range(8):
		passaros.append({"x": randf() * largura_fase, "y": randf() * 220 + 40, "vel": randf() * 2.2 + 1.2})

func _process(delta):
	var largura_viewport = 1280.0
	
	if tempo_invul > 0:
		tempo_invul -= delta
		
	for n in nuvens:
		n["x"] -= n["vel"]
		if n["x"] < -200:
			n["x"] = 1500
			n["y"] = randf() * 250 + 20
			
	for o in ondas:
		o["x"] -= o["vel"]
		if o["x"] < -150:
			o["x"] = 1500
			o["y"] = 650 + randf() * 50

	if estado == "menu" or estado == "tutorial" or estado == "vitoria" or estado == "gameover":
		gerenciar_particulas(delta)
		queue_redraw()
		return
		
	if pause_ativo:
		queue_redraw()
		return
		
	var mover_esq = false
	var mover_dir = false
	var acao_pular = false
	
	for id in touches:
		var pos = touches[id]
		if pos.y > 580:
			if pos.x < 180:
				mover_esq = true
			elif pos.x < 360:
				mover_dir = true
			elif pos.x > 1100:
				acao_pular = true
			
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		mover_esq = true
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		mover_dir = true
	if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP):
		acao_pular = true
		
	var vel_x = 0.0
	if mover_esq:
		vel_x = -340.0
		direcao = -1
		correndo = true
	elif mover_dir:
		vel_x = 340.0
		direcao = 1
		correndo = true
	else:
		correndo = false
		
	player_x += vel_x * delta
	if player_x < 20:
		player_x = 20
		
	vel_y += 1150.0 * delta
	player_y += vel_y * delta
	
	no_chao = false
	var rect_player = Rect2(player_x - 16, player_y - 32, 32, 64)
	
	for plat in plataformas:
		if rect_player.intersects(plat) and vel_y > 0:
			if player_y - vel_y * delta <= plat.position.y:
				player_y = plat.position.y
				vel_y = 0.0
				no_chao = true
				break
				
	if acao_pular and no_chao:
		vel_y = -580.0
		no_chao = false
		tocar_som("pulo")
		for i in range(10):
			particulas.append({"x": player_x, "y": player_y, "vx": (randf() - 0.5) * 160, "vy": randf() * -120, "vida": 0.6, "cor": Color(0.9, 0.9, 1.0)})
			
	for item in itens:
		if not item.has("coletado") and Vector2(player_x, player_y - 20).distance_to(item) < 32:
			item["coletado"] = true
			moedas += 1
			tocar_som("moeda")
			if moedas > recorde:
				recorde = moedas
				salvar_jogo()
				for i in range(14):
					particulas.append({"x": item.x, "y": item.y, "vx": (randf() - 0.5) * 220, "vy": (randf() - 0.5) * 220, "vida": 0.7, "cor": Color(1, 0.85, 0.1)})
					
	for en in inimigos:
		en["x"] += en["vel"] * delta * 60
		if en["x"] < en["min"] or en["x"] > en["max"]:
			en["vel"] *= -1
			
		if tempo_invul <= 0 and Vector2(player_x, player_y - 20).distance_to(Vector2(en["x"], en["y"])) < 28:
			vidas -= 1
			tempo_invul = 1.6
			tocar_som("dano")
			vel_y = -380.0
			if vidas <= 0:
				estado = "gameover"
				
	for p in passaros:
		p["x"] -= p["vel"]
		if p["x"] < -100:
			p["x"] = biomas_dados[fase]["comprimento"] + 400 + randf() * 600
			p["y"] = randf() * 220 + 40
			
	var largura_fase_atual = biomas_dados[fase]["comprimento"]
	if player_x > largura_fase_atual - 100:
		if fase < 3:
			fase += 1
			iniciar_fase(fase)
		else:
			estado = "vitoria"
			
	if player_y > 800:
		vidas -= 1
		tempo_invul = 1.6
		tocar_som("dano")
		if vidas <= 0:
			estado = "gameover"
		else:
			player_x = 100.0
			player_y = 300.0
			vel_y = 0.0
			
	camera_x = player_x - 320.0
	if camera_x < 0:
		camera_x = 0
	if camera_x > largura_fase_atual - largura_viewport:
		camera_x = largura_fase_atual - largura_viewport
		
	if correndo:
		frame_anim += delta * 14
	else:
		frame_anim = 0.0
		
	gerenciar_particulas(delta)
	queue_redraw()

func gerenciar_particulas(delta):
	var nova_lista = []
	for p in particulas:
		p["x"] += p["vx"] * delta
		p["y"] += p["vy"] * delta
		p["vy"] += 450.0 * delta
		p["vida"] -= delta
		if p["vida"] > 0:
			nova_lista.append(p)
	particulas = nova_lista

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
			tratar_clique_ui(event.position)
		else:
			touches.erase(event.index)
	elif event is InputEventScreenDrag:
		if touches.has(event.index):
			touches[event.index] = event.position
	elif event is InputEventMouseButton:
		if event.pressed:
			var pos = event.position
			touches[99] = pos
			tratar_clique_ui(pos)
		else:
			touches.erase(99)
	elif event is InputEventMouseMotion and touches.has(99):
		touches[99] = event.position

func tratar_clique_ui(pos):
	if estado == "menu":
		if Rect2(440, 320, 400, 70).has_point(pos):
			vidas = 3
			moedas = 0
			iniciar_fase(1)
			estado = "jogando"
		elif Rect2(440, 420, 400, 70).has_point(pos):
			estado = "tutorial"
	elif estado == "tutorial":
		if Rect2(440, 560, 400, 60).has_point(pos):
			estado = "menu"
	elif estado == "gameover" or estado == "vitoria":
		if Rect2(440, 520, 400, 70).has_point(pos):
			vidas = 3
			moedas = 0
			iniciar_fase(1)
			estado = "jogando"
	elif estado == "jogando":
		if Rect2(1200, 15, 60, 60).has_point(pos):
			pause_ativo = not pause_ativo
		elif pause_ativo:
			if Rect2(440, 320, 400, 60).has_point(pos):
				pause_ativo = false
			elif Rect2(440, 410, 400, 60).has_point(pos):
				pause_ativo = false
				estado = "menu"

func _draw():
	var cor_ceu = biomas_dados[fase]["cor_ceu"] if estado == "jogando" else Color(0.08, 0.12, 0.22)
	draw_rect(Rect2(0, 0, 1280, 720), cor_ceu)
	
	for n in nuvens:
		draw_circle(Vector2(n["x"], n["y"]), n["tamanho"], Color(1, 1, 1, 0.15))
		
	for p in passaros:
		var px = p["x"] - camera_x * 0.3
		var py = p["y"]
		draw_circle(Vector2(px, py), 4, Color(0.9, 0.95, 1.0, 0.7))
		
	if estado == "menu":
		draw_string(ThemeDB.fallback_font, Vector2(360, 180), "FAROL DAS MARES", HORIZONTAL_ALIGNMENT_CENTER, 560, 64, Color(0.95, 0.85, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(360, 240), "Aventura Costeira no Arquipelago", HORIZONTAL_ALIGNMENT_CENTER, 560, 24, Color(0.7, 0.8, 0.9))
		
		draw_rect(Rect2(440, 320, 400, 70), Color(0.15, 0.45, 0.75), true)
		draw_rect(Rect2(440, 320, 400, 70), Color(0.9, 0.9, 1.0), false, 3)
		draw_string(ThemeDB.fallback_font, Vector2(440, 365), "JOGAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color(1, 1, 1))
		
		draw_rect(Rect2(440, 420, 400, 70), Color(0.2, 0.25, 0.35), true)
		draw_rect(Rect2(440, 420, 400, 70), Color(0.7, 0.7, 0.8), false, 3)
		draw_string(ThemeDB.fallback_font, Vector2(440, 465), "COMO JOGAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color(1, 1, 1))
		return
		
	if estado == "tutorial":
		draw_rect(Rect2(200, 100, 880, 540), Color(0.12, 0.18, 0.3), true)
		draw_rect(Rect2(200, 100, 880, 540), Color(0.4, 0.6, 0.8), false, 4)
		draw_string(ThemeDB.fallback_font, Vector2(240, 160), "COMO JOGAR", HORIZONTAL_ALIGNMENT_LEFT, 800, 38, Color(0.95, 0.85, 0.3))
		draw_string(ThemeDB.fallback_font, Vector2(240, 230), "- Use os botoes na tela para Mover (Esq/Dir) e Pular com precisao.", HORIZONTAL_ALIGNMENT_LEFT, 800, 24, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(240, 270), "- Colete as moedas douradas para aumentar seu recorde.", HORIZONTAL_ALIGNMENT_LEFT, 800, 24, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(240, 310), "- Desvie dos perigos vermelhos e monstros marinhos.", HORIZONTAL_ALIGNMENT_LEFT, 800, 24, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(240, 350), "- Avance pelas 3 fases ate o topo do Grande Farol!", HORIZONTAL_ALIGNMENT_LEFT, 800, 24, Color(1, 1, 1))
		
		draw_rect(Rect2(440, 560, 400, 60), Color(0.15, 0.45, 0.75), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 600), "VOLTAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, Color(1, 1, 1))
		return

	var fx = camera_x
	var cor_p = biomas_dados[fase]["cor_plat"]
	
	for plat in plataformas:
		var r = Rect2(plat.position.x - fx, plat.position.y, plat.size.x, plat.size.y)
		draw_rect(r, cor_p, true)
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 8), Color(0.4, 0.7, 0.5), true)
		
	for item in itens:
		if not item.has("coletado"):
			var ix = item.x - fx
			var iy = item.y
			draw_circle(Vector2(ix, iy), 13, Color(1, 0.85, 0.2))
			draw_circle(Vector2(ix, iy), 9, Color(1, 1, 0.6))
			
	for en in inimigos:
		var ex = en["x"] - fx
		var ey = en["y"]
		draw_rect(Rect2(ex - 16, ey - 22, 32, 44), Color(0.85, 0.25, 0.25), true)
		draw_circle(Vector2(ex, ey - 16), 11, Color(0.95, 0.45, 0.45))
		
	var px = player_x - fx
	var py = player_y
	var cor_boneco = Color(0.2, 0.6, 0.95) if tempo_invul <= 0 else Color(1, 0.4, 0.4)
	
	draw_circle(Vector2(px, py - 46), 11, cor_boneco)
	raw_rect_safe(Rect2(px - 11, py - 36, 22, 28), cor_boneco)
	
	var offset_perna1 = sin(frame_anim) * 9 if correndo else 0
	var offset_perna2 = -sin(frame_anim) * 9 if correndo else 0
	draw_line(Vector2(px - 5, py - 8), Vector2(px - 5 + offset_perna1, py), cor_boneco, 4)
	draw_line(Vector2(px + 5, py - 8), Vector2(px + 5 + offset_perna2, py), cor_boneco, 4)
	
	for p in particulas:
		draw_circle(Vector2(p["x"] - fx, p["y"]), 3.5, p["cor"])
		
	for o in ondas:
		draw_arc(Vector2(o["x"], o["y"]), o["largura"], 0, 3.14, 8, Color(0.3, 0.6, 0.8, 0.5), 3)
		
	draw_rect(Rect2(0, 0, 1280, 75), Color(0.05, 0.08, 0.15, 0.9), true)
	formatar_hud_texto(fase, vidas, moedas, recorde)
	
	draw_rect(Rect2(1200, 15, 60, 45), Color(0.25, 0.35, 0.5), true)
	draw_string(ThemeDB.fallback_font, Vector2(1205, 45), "||", HORIZONTAL_ALIGNMENT_CENTER, 50, 24, Color(1, 1, 1))
	
	draw_rect(Rect2(20, 620, 120, 80), Color(0.2, 0.3, 0.4, 0.7), true)
	draw_string(ThemeDB.fallback_font, Vector2(20, 670), "< ESQ", HORIZONTAL_ALIGNMENT_CENTER, 120, 24, Color(1, 1, 1))
	
	draw_rect(Rect2(160, 620, 120, 80), Color(0.2, 0.3, 0.4, 0.7), true)
	draw_string(ThemeDB.fallback_font, Vector2(160, 670), "DIR >", HORIZONTAL_ALIGNMENT_CENTER, 120, 24, Color(1, 1, 1))
	
	draw_rect(Rect2(1140, 620, 120, 80), Color(0.2, 0.4, 0.6, 0.8), true)
	draw_string(ThemeDB.fallback_font, Vector2(1140, 670), "PULAR", HORIZONTAL_ALIGNMENT_CENTER, 120, 24, Color(1, 1, 1))
	
	if pause_ativo:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.65), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 240), "JOGO PAUSADO", HORIZONTAL_ALIGNMENT_CENTER, 400, 40, Color(1, 1, 1))
		
		draw_rect(Rect2(440, 320, 400, 60), Color(0.15, 0.45, 0.75), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 360), "RETOMAR", HORIZONTAL_ALIGNMENT_CENTER, 400, 26, Color(1, 1, 1))
		
		draw_rect(Rect2(440, 410, 400, 60), Color(0.4, 0.2, 0.2), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 450), "MENU PRINCIPAL", HORIZONTAL_ALIGNMENT_CENTER, 400, 26, Color(1, 1, 1))
		
	if estado == "gameover":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.22, 0.06, 0.06, 0.85), true)
		draw_string(ThemeDB.fallback_font, Vector2(340, 220), "FIM DE JOGO", HORIZONTAL_ALIGNMENT_CENTER, 600, 52, Color(1, 0.4, 0.4))
		draw_string(ThemeDB.fallback_font, Vector2(340, 300), "Moedas Coletadas: " + str(moedas), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(1, 1, 1))
		
		draw_rect(Rect2(440, 520, 400, 70), Color(0.15, 0.45, 0.75), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 565), "JOGAR NOVAMENTE", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, Color(1, 1, 1))
		
	if estado == "vitoria":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.2, 0.35, 0.9), true)
		draw_string(ThemeDB.fallback_font, Vector2(340, 200), "FAROL ILUMINADO!", HORIZONTAL_ALIGNMENT_CENTER, 600, 52, Color(1, 0.85, 0.2))
		draw_string(ThemeDB.fallback_font, Vector2(340, 280), "Parabens! Voce iluminou o Grande Farol com sucesso.", HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(1, 1, 1))
		draw_string(ThemeDB.fallback_font, Vector2(340, 330), "Total de Moedas: " + str(moedas), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.8, 1, 0.8))
		
		draw_rect(Rect2(440, 520, 400, 70), Color(0.15, 0.45, 0.75), true)
		draw_string(ThemeDB.fallback_font, Vector2(440, 565), "JOGAR DE NOVO", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, Color(1, 1, 1))

func draw_rect_safe(rect: Rect2, cor: Color):
	draw_rect(rect, cor, true)

func formatar_hud_texto(f: int, v: int, m: int, r: int):
	draw_string(ThemeDB.fallback_font, Vector2(30, 45), "Fase: " + str(f) + "/3 (" + biomas_dados[f]["nome"] + ")", HORIZONTAL_ALIGNMENT_LEFT, 350, 24, Color(1, 1, 1))
	draw_string(ThemeDB.fallback_font, Vector2(380, 45), "Vidas: " + str(v), HORIZONTAL_ALIGNMENT_LEFT, 180, 24, Color(1, 0.4, 0.4))
	draw_string(ThemeDB.fallback_font, Vector2(560, 45), "Moedas: " + str(m), HORIZONTAL_ALIGNMENT_LEFT, 180, 24, Color(1, 0.9, 0.2))
	draw_string(ThemeDB.fallback_font, Vector2(740, 45), "Recorde: " + str(r), HORIZONTAL_ALIGNMENT_LEFT, 180, 24, Color(0.8, 0.9, 1))
