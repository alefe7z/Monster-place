extends Control

# Paleta de cores extraída das referências
const COLOR_PANEL_BG = Color(0.11, 0.16, 0.23, 0.88)      # Azul-escuro translúcido
const COLOR_CARD_BG = Color(0.13, 0.19, 0.27, 0.90)       # Fundo dos cards da equipe
const COLOR_HIGHLIGHT = Color(0.98, 0.85, 0.02, 1.0)      # Amarelo de seleção
const COLOR_HP_GREEN = Color(0.24, 0.86, 0.30, 1.0)       # Barra de HP
const COLOR_HP_BG = Color(0.08, 0.11, 0.15, 0.95)         # Fundo da barra de HP
const COLOR_TEXT_WHITE = Color(0.96, 0.97, 0.98, 1.0)
const COLOR_TEXT_DARK = Color(0.10, 0.12, 0.16, 1.0)
const COLOR_MALE = Color(0.20, 0.55, 0.95, 1.0)
const COLOR_FEMALE = Color(0.92, 0.32, 0.42, 1.0)

# Dados de exemplo da equipe (substitua pelos dados reais do seu jogo)
var party_data = [
	{"name": "Crocalor", "lv": 34, "hp": 112, "max_hp": 112, "gender": "M"},
	{"name": "Staravia", "lv": 30, "hp": 78,  "max_hp": 78,  "gender": "F"},
	{"name": "Pawmot",   "lv": 29, "hp": 84,  "max_hp": 84,  "gender": "F"},
	{"name": "Yungoos",  "lv": 17, "hp": 43,  "max_hp": 43,  "gender": "M"},
	{"name": "Dolliv",   "lv": 27, "hp": 70,  "max_hp": 70,  "gender": "F"},
	{"name": "Buizel",   "lv": 17, "hp": 48,  "max_hp": 48,  "gender": "F"},
]

var menu_items = [
	{"label": "Bag",          "shortcut": ""},
	{"label": "Boxes",        "shortcut": ""},
	{"label": "Picnic",       "shortcut": ""},
	{"label": "Poké Portal",  "shortcut": ""},
	{"label": "Options",      "shortcut": ""},
	{"label": "Save",         "shortcut": "R"},
]

var menu_buttons: Array[Button] = []

func _ready() -> void:
	# Garante que o Control ocupe a tela inteira
	set_anchors_preset(Control.PRESET_FULL_RECT)
	
	_build_top_right_status()
	_build_left_party_column()
	_build_right_main_menu()
	_build_bottom_right_prompts()
	
	# Foca automaticamente no primeiro botão (ou no Poké Portal como na imagem 2)
	if menu_buttons.size() > 3:
		menu_buttons[3].grab_focus()


# ==============================================================================
# 1. BARRA SUPERIOR DIREITA ("Offline Mode")
# ==============================================================================
func _build_top_right_status() -> void:
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_stylebox(COLOR_PANEL_BG, 20, 0, 0, 20))
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -240
	panel.offset_top = 12
	panel.offset_right = 0
	panel.offset_bottom = 52
	add_child(panel)
	
	var margin = _make_margin(16, 4, 24, 4)
	panel.add_child(margin)
	
	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_END
	hbox.add_theme_constant_override("separation", 12)
	margin.add_child(hbox)
	
	var icon_lbl = Label.new()
	icon_lbl.text = "◎"
	icon_lbl.add_theme_font_size_override("font_size", 18)
	hbox.add_child(icon_lbl)
	
	var status_lbl = Label.new()
	status_lbl.text = "Offline Mode"
	status_lbl.add_theme_font_size_override("font_size", 18)
	status_lbl.add_theme_color_override("font_color", COLOR_TEXT_WHITE)
	hbox.add_child(status_lbl)


# ==============================================================================
# 2. COLUNA ESQUERDA (Equipe + Montaria)
# ==============================================================================
func _build_left_party_column() -> void:
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_TOP_LEFT)
	vbox.offset_left = 40
	vbox.offset_top = 95
	vbox.offset_right = 370
	vbox.offset_bottom = 690
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)
	
	# 6 Cards da Equipe
	for mon in party_data:
		vbox.add_child(_create_party_card(mon))
	
	# Espaçador antes do card da montaria
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	vbox.add_child(spacer)
	
	# Card da Montaria (Miraidon / Koraidon)
	vbox.add_child(_create_mount_card("Koraidon", "Get On"))


func _create_party_card(mon: Dictionary) -> PanelContainer:
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(320, 74)
	card.add_theme_stylebox_override("panel", _make_stylebox(COLOR_CARD_BG, 8, 8, 8, 8))
	
	var margin = _make_margin(12, 6, 12, 6)
	card.add_child(margin)
	
	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	margin.add_child(hbox)
	
	# Coluna Esquerda do Card: Nome + Barra de HP
	var left_info = VBoxContainer.new()
	left_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_info.add_theme_constant_override("separation", 6)
	hbox.add_child(left_info)
	
	var name_lbl = Label.new()
	name_lbl.text = mon["name"]
	name_lbl.add_theme_font_size_override("font_size", 19)
	name_lbl.add_theme_color_override("font_color", COLOR_TEXT_WHITE)
	left_info.add_child(name_lbl)
	
	# Barra de HP com texto sobreposto
	var hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(140, 22)
	hp_bar.max_value = mon["max_hp"]
	hp_bar.value = mon["hp"]
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("background", _make_stylebox(COLOR_HP_BG, 2, 2, 2, 2))
	hp_bar.add_theme_stylebox_override("fill", _make_stylebox(COLOR_HP_GREEN, 2, 2, 2, 2))
	left_info.add_child(hp_bar)
	
	var hp_text = Label.new()
	hp_text.text = "%d/ %d" % [mon["hp"], mon["max_hp"]]
	hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_text.offset_right = -6
	hp_text.add_theme_font_size_override("font_size", 14)
	hp_text.add_theme_color_override("font_color", COLOR_TEXT_WHITE)
	hp_bar.add_child(hp_text)
	
	# Centro do Card: Placeholder do Sprite do Monstro
	var sprite_box = ColorRect.new()
	sprite_box.custom_minimum_size = Vector2(56, 56)
	sprite_box.color = Color(1, 1, 1, 0.12) # Troque por TextureRect com seu sprite
	hbox.add_child(sprite_box)
	
	# Direita do Card: Nível + Ícone de Gênero
	var right_info = HBoxContainer.new()
	right_info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_info.add_theme_constant_override("separation", 6)
	hbox.add_child(right_info)
	
	var lv_lbl = Label.new()
	lv_lbl.text = "Lv. %d" % mon["lv"]
	lv_lbl.add_theme_font_size_override("font_size", 14)
	lv_lbl.add_theme_color_override("font_color", COLOR_TEXT_WHITE)
	right_info.add_child(lv_lbl)
	
	var gender_badge = PanelContainer.new()
	var g_color = COLOR_MALE if mon["gender"] == "M" else COLOR_FEMALE
	gender_badge.add_theme_stylebox_override("panel", _make_stylebox(g_color, 10, 10, 10, 10))
	gender_badge.custom_minimum_size = Vector2(20, 20)
	var g_lbl = Label.new()
	g_lbl.text = "♂" if mon["gender"] == "M" else "♀"
	g_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g_lbl.add_theme_font_size_override("font_size", 12)
	gender_badge.add_child(g_lbl)
	right_info.add_child(gender_badge)
	
	return card


func _create_mount_card(mount_name: String, action_text: String) -> PanelContainer:
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(320, 68)
	card.add_theme_stylebox_override("panel", _make_stylebox(COLOR_CARD_BG, 8, 8, 8, 8))
	
	var margin = _make_margin(12, 8, 16, 8)
	card.add_child(margin)
	
	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	margin.add_child(hbox)
	
	var icon = ColorRect.new()
	icon.custom_minimum_size = Vector2(48, 48)
	icon.color = Color(0.85, 0.25, 0.30, 0.4)
	hbox.add_child(icon)
	
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(info)
	
	var name_lbl = Label.new()
	name_lbl.text = mount_name
	name_lbl.add_theme_font_size_override("font_size", 18)
	info.add_child(name_lbl)
	
	var act_lbl = Label.new()
	act_lbl.text = action_text
	act_lbl.add_theme_font_size_override("font_size", 15)
	act_lbl.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92))
	info.add_child(act_lbl)
	
	var plus_lbl = Label.new()
	plus_lbl.text = "⊕"
	plus_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	plus_lbl.add_theme_font_size_override("font_size", 20)
	hbox.add_child(plus_lbl)
	
	return card


# ==============================================================================
# 3. PAINEL DIREITO ("MAIN MENU")
# ==============================================================================
func _build_right_main_menu() -> void:
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_stylebox(COLOR_PANEL_BG, 10, 10, 10, 10))
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -380
	panel.offset_top = 95
	panel.offset_right = -50
	panel.offset_bottom = 485
	add_child(panel)
	
	var margin = _make_margin(10, 14, 10, 14)
	panel.add_child(margin)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)
	
	# Título MAIN MENU
	var title_margin = _make_margin(10, 0, 0, 8)
	var title = Label.new()
	title.text = "MAIN MENU"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COLOR_TEXT_WHITE)
	title_margin.add_child(title)
	vbox.add_child(title_margin)
	
	# Botões do Menu
	for item in menu_items:
		var btn = _create_menu_button(item["label"], item["shortcut"])
		vbox.add_child(btn)
		menu_buttons.append(btn)


func _create_menu_button(label_text: String, shortcut_key: String) -> Button:
	var btn = Button.new()
	btn.custom_minimum_size = Vector2(0, 48)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text = "   " + label_text
	btn.add_theme_font_size_override("font_size", 22)
	
	# Estilos: Normal (transparente) vs Focus/Hover (Amarelo vibrante)
	var style_normal = _make_stylebox(Color(0, 0, 0, 0), 6, 6, 6, 6)
	var style_focus = _make_stylebox(COLOR_HIGHLIGHT, 6, 6, 6, 6)
	
	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_focus)
	btn.add_theme_stylebox_override("focus", style_focus)
	btn.add_theme_stylebox_override("pressed", style_focus)
	
	btn.add_theme_color_override("font_color", COLOR_TEXT_WHITE)
	btn.add_theme_color_override("font_focus_color", COLOR_TEXT_DARK)
	btn.add_theme_color_override("font_hover_color", COLOR_TEXT_DARK)
	btn.add_theme_color_override("font_pressed_color", COLOR_TEXT_DARK)
	
	# Atalho visual à direita (ex: botão R no Save)
	if shortcut_key != "":
		var key_lbl = Label.new()
		key_lbl.text = " %s " % shortcut_key
		key_lbl.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		key_lbl.offset_left = -36
		key_lbl.offset_right = -12
		key_lbl.offset_top = -12
		key_lbl.offset_bottom = 12
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.add_theme_color_override("font_color", COLOR_TEXT_DARK)
		var key_style = _make_stylebox(COLOR_TEXT_WHITE, 4, 4, 4, 4)
		key_lbl.add_theme_stylebox_override("normal", key_style)
		btn.add_child(key_lbl)
	
	btn.pressed.connect(func(): _on_menu_item_pressed(label_text))
	return btn


func _on_menu_item_pressed(item_name: String) -> void:
	print("Menu selecionado: ", item_name)
	# Aqui você pode abrir os submenus (Bag, Boxes, Poké Portal, etc.)


# ==============================================================================
# 4. BARRA INFERIOR DIREITA (Prompts de Botão)
# ==============================================================================
func _build_bottom_right_prompts() -> void:
	var hbox = HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hbox.offset_left = -340
	hbox.offset_top = -52
	hbox.offset_right = -24
	hbox.offset_bottom = -16
	hbox.alignment = BoxContainer.ALIGNMENT_END
	hbox.add_theme_constant_override("separation", 12)
	add_child(hbox)
	
	hbox.add_child(_create_prompt_pill("L", "Connect to Internet"))
	hbox.add_child(_create_prompt_pill("B", "Back"))


func _create_prompt_pill(key_text: String, desc_text: String) -> PanelContainer:
	var pill = PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _make_stylebox(COLOR_PANEL_BG, 6, 6, 6, 6))
	
	var margin = _make_margin(10, 4, 12, 4)
	pill.add_child(margin)
	
	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	margin.add_child(hbox)
	
	var k = Label.new()
	k.text = "[%s]" % key_text
	k.add_theme_font_size_override("font_size", 14)
	k.add_theme_color_override("font_color", COLOR_HIGHLIGHT)
	hbox.add_child(k)
	
	var d = Label.new()
	d.text = desc_text
	d.add_theme_font_size_override("font_size", 15)
	d.add_theme_color_override("font_color", COLOR_TEXT_WHITE)
	hbox.add_child(d)
	
	return pill


# ==============================================================================
# UTILITÁRIOS DE ESTILO
# ==============================================================================
func _make_stylebox(bg: Color, tl: int, tr: int, br: int, bl: int) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = tl
	sb.corner_radius_top_right = tr
	sb.corner_radius_bottom_right = br
	sb.corner_radius_bottom_left = bl
	return sb

func _make_margin(l: int, t: int, r: int, b: int) -> MarginContainer:
	var m = MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	return m
