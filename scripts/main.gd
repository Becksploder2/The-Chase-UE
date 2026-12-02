extends Control

# Native Godot foundation. Legacy Electron gameplay remains in src/ until ported.
const FORMATS = {
 "uk": {"title": "THE CHASE · UK", "host": "Bradley Walsh", "players": 4},
 "gsn": {"title": "THE CHASE · GSN", "host": "Brooke Burns", "players": 4},
 "abc": {"title": "THE CHASE · ABC", "host": "Sara Haines", "players": 3},
 "btc": {"title": "BEAT THE CHASERS", "host": "Bradley Walsh", "players": 1},
 "revival": {"title": "THE CHASE · US REVIVAL", "host": "Sara Haines", "players": 3}
}
const QUESTIONS = [
 ["What planet is known as the Red Planet?", ["Mars", "Venus", "Saturn", "Mercury"], 0],
 ["How many sides does a hexagon have?", ["Five", "Six", "Seven", "Eight"], 1],
 ["Which ocean borders California?", ["Atlantic", "Indian", "Pacific", "Arctic"], 2],
 ["What is the capital of France?", ["Berlin", "Madrid", "Paris", "Rome"], 2],
 ["What is 12 multiplied by 8?", ["86", "94", "96", "108"], 2],
 ["Which element has the chemical symbol O?", ["Gold", "Oxygen", "Osmium", "Iron"], 1],
 ["How many minutes are in one hour?", ["45", "50", "60", "90"], 2]
]
var mode := "uk"
var menu_selected_mode := "uk"
var menu_section := "PLAY"
var menu_table_layer: Control
var revival_studio := "hybrid"
var phase := "menu"
var stage: Control
var dialogue_panel: PanelContainer
var dialogue_text: Label
var dialogue_queue: Array[String] = []
var dialogue_generation := 0
var dialogue_playing := false

func _dialogue_sentences(message: String) -> Array[String]:
 var result: Array[String] = []
 var current := ""
 for i in range(message.length()):
  var ch := message.substr(i, 1)
  current += ch
  if ch in [".", "!", "?"] and (i == message.length() - 1 or message.substr(i + 1, 1) == " "):
   if not current.strip_edges().is_empty():
    result.append(current.strip_edges())
   current = ""
 if not current.strip_edges().is_empty():
  result.append(current.strip_edges())
 return result

func queue_dialogue(message: String) -> void:
 if dialogue_panel == null:
  return
 for sentence in _dialogue_sentences(message):
  dialogue_queue.append(sentence)
 if not dialogue_playing:
  _advance_dialogue()

func _advance_dialogue() -> void:
 if dialogue_queue.is_empty():
  dialogue_playing = false
  if is_instance_valid(dialogue_panel):
   dialogue_panel.visible = false
  return
 dialogue_playing = true
 dialogue_panel.visible = true
 dialogue_text.text = dialogue_queue.pop_front()
 dialogue_generation += 1
 var generation := dialogue_generation
 get_tree().create_timer(maxf(2.3, float(dialogue_text.text.length()) * 0.055)).timeout.connect(func():
  if generation == dialogue_generation and is_instance_valid(dialogue_panel):
   _advance_dialogue()
 )

func _reset_dialogue() -> void:
 dialogue_generation += 1
 dialogue_queue.clear()
 dialogue_playing = false
 if is_instance_valid(dialogue_panel):
  dialogue_panel.visible = false

func _setup_dialogue() -> void:
 dialogue_panel = PanelContainer.new()
 dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 dialogue_panel.offset_left = 150
 dialogue_panel.offset_right = -150
 dialogue_panel.offset_top = -102
 dialogue_panel.offset_bottom = -10
 dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
 dialogue_panel.add_theme_stylebox_override("panel", chase_metal_style("blue"))
 dialogue_panel.visible = false
 add_child(dialogue_panel)
 var margins := MarginContainer.new()
 for side in ["left", "right"]:
  margins.add_theme_constant_override("margin_" + side, 14)
 margins.add_theme_constant_override("margin_top", 7)
 margins.add_theme_constant_override("margin_bottom", 7)
 dialogue_panel.add_child(margins)
 dialogue_text = Label.new()
 dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 dialogue_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
 dialogue_text.add_theme_font_size_override("font_size", 18)
 dialogue_text.add_theme_color_override("font_color", Color.WHITE)
 margins.add_child(dialogue_text)

var overlay: VBoxContainer
var question_hud: Control
var clock: Timer
var question_index := 0
var cash_correct := 0
var cash_winnings := 0
var seconds_left := 60
var intro_step := 0
var head_player_step := 0
var head_chaser_step := 0
var head_question := 0
var last_chaser_result := ""
var surviving_contestants := 0
var current_contestant := 1
var contestant_names: Array = ["Contestant 1", "Contestant 2", "Contestant 3", "Contestant 4"]
var ai_partners_enabled := false
var ai_partner_accuracy := 0.72

func is_ai_contestant() -> bool:
 return ai_partners_enabled and mode != "btc" and current_contestant > 1

func ai_answer_index() -> int:
 var correct := int(current_question[2])
 if rng.randf() < ai_partner_accuracy:
  return correct
 var choices := current_question[1] as Array
 var wrong: Array = []
 for i in range(choices.size()):
  if i != correct:
   wrong.append(i)
 return int(wrong.pick_random()) if not wrong.is_empty() else correct

func schedule_ai_cash() -> void:
 var contestant := current_contestant
 var question := question_index
 get_tree().create_timer(2.0).timeout.connect(func():
  if phase == "cash" and current_contestant == contestant and question_index == question and is_ai_contestant():
   answer(ai_answer_index())
 )

func schedule_ai_head() -> void:
 var contestant := current_contestant
 var question := head_question
 get_tree().create_timer(2.5).timeout.connect(func():
  if phase == "head_to_head" and current_contestant == contestant and head_question == question and is_ai_contestant():
   answer_head(ai_answer_index())
 )

func schedule_ai_offer() -> void:
 var contestant := current_contestant
 get_tree().create_timer(2.0).timeout.connect(func():
  if phase == "regular_offers" and current_contestant == contestant and is_ai_contestant() and not normal_offers.is_empty():
   accept_regular_offer(normal_offers[mini(1, normal_offers.size() - 1)])
 )

var team_bank := 0
var selected_head_offer := 0
var all_caught_special := false
var team_members: Array = []
var final_team_score := 0
var final_chaser_score := 0
var final_stage := "team"
var final_buzzer := -1
var final_message := ""
var final_questions_asked := 0
var final_seconds_left := 120
var final_question_sets: Dictionary = {}
var final_team_set := ""
var final_chaser_set := ""
var final_set_positions: Dictionary = {"A": 0, "B": 0}
const FINAL_TEAM_QUESTIONS = 12
const FINAL_CHASER_QUESTIONS = 18

var btc_revealed := 0
var btc_offers: Array = []
var btc_selected_offer := {}
var btc_player_seconds := 60
var btc_chaser_seconds := 0
var btc_turn := "player"
var btc_buzzed_chaser := -1
var btc_battle_message := ""
var btc_battle_over := false
const BTC_CHASERS = ["Mark Labbett", "Anne Hegerty", "Shaun Wallace", "Paul Sinha", "Jenny Ryan"]

func btc_lineup() -> Array:
 var roster := BTC_CHASERS.duplicate()
 if btc_include_maverick and maverick_unlocked:
  roster.append("Maverick")
 return roster
var imported_tracks := {}
var music: AudioStreamPlayer
var file_dialog: FileDialog
var music_slot := "intro"
# Default profile for player-created Chasers. Official Chasers can override it.
const CUSTOM_CHASER_AI = {
 "knowledge": 85,
 "speed": 70,
 "offer_aggression": 65,
 "risk_taking": 45,
 "strongest_subject": "History",
 "offer_style": "Balanced",
 "high_offer_bias": 60,
 "low_offer_bias": 40,
 "btc_time_aggression": 55
}
var custom_chaser_ai: Dictionary = CUSTOM_CHASER_AI.duplicate(true)
const OFFICIAL_CHASERS = ["Mark Labbett", "Anne Hegerty", "Shaun Wallace", "Paul Sinha", "Jenny Ryan", "Darragh Ennis", "Brad Rutter", "James Holzhauer", "Ken Jennings", "Victoria Groce", "Brandon Blackwell", "Buzzy Cohen"]
const TOPICS = ["History", "Geography", "Science", "Sports", "Entertainment", "Literature", "Arts", "Politics", "General Knowledge"]
const CHASER_ROSTER_PATH = "user://chaser_profiles.json"
var chaser_profiles: Dictionary = {}
var active_chaser := "Mark Labbett"
var selected_host := ""
var chaser_revealed := false
var reveal_entrance_step := 0
var custom_chaser_details: Dictionary = {}
var custom_hosts: Dictionary = {}
var contestant_avatars: Dictionary = {}
const HOSTS_PATH = "user://custom_hosts.json"
const CONTESTANTS_PATH = "user://contestant_avatars.json"
const AVATAR_COLORS = {"Purple":"#9858d8","Red":"#d74755","Blue":"#427bd6","Green":"#4eae78","Gold":"#d6a94e","Black":"#303040"}

const CUSTOM_DETAILS_PATH = "user://custom_chaser_details.json"
var btc_include_maverick := false
var maverick_unlocked := false
const UNLOCKS_PATH = "user://chase_unlocks.json"

const CAST_NAMES = ["Bradley Walsh", "Brooke Burns", "Sara Haines", "Mark Labbett", "Anne Hegerty", "Shaun Wallace", "Paul Sinha", "Jenny Ryan", "Darragh Ennis", "Ken Jennings", "James Holzhauer", "Brad Rutter", "Victoria Groce", "Brandon Blackwell", "Buzzy Cohen"]
const CAST_NICKNAMES = {"Mark Labbett":"The Beast", "Anne Hegerty":"The Governess", "Shaun Wallace":"The Dark Destroyer", "Paul Sinha":"The Sinnerman", "Jenny Ryan":"The Vixen", "Darragh Ennis":"The Menace", "Ken Jennings":"The Professor", "James Holzhauer":"The High Roller", "Brad Rutter":"The Buzzsaw", "Victoria Groce":"The Queen", "Brandon Blackwell":"The Lightning Bolt", "Buzzy Cohen":"The Stunner"}
const CHASER_BACKGROUNDS = {
 "Mark Labbett":"A former mathematics and physical education teacher, known for his formidable quiz knowledge.",
 "Anne Hegerty":"A professional quizzer and former journalist, famous for her sharp wit and commanding presence.",
 "Shaun Wallace":"A barrister and former Mastermind champion, equally at home in a courtroom or a quiz.",
 "Paul Sinha":"A qualified doctor, comedian and experienced competitive quizzer.",
 "Jenny Ryan":"A professional quizzer and television personality with a long history in competitive quizzing.",
 "Darragh Ennis":"An Irish neuroscientist who first appeared on The Chase as a contestant.",
 "Ken Jennings":"A record-setting Jeopardy! champion and television quiz host.",
 "James Holzhauer":"A professional sports gambler and record-breaking Jeopardy! champion.",
 "Brad Rutter":"A highly successful Jeopardy! tournament champion.",
 "Victoria Groce":"A champion quizzer known for her international competitive trivia achievements.",
 "Brandon Blackwell":"A competitive quizzer known for success in major quiz competitions.",
 "Buzzy Cohen":"A Jeopardy! champion and Tournament of Champions winner."
}
const CAST_ATLAS_PATH = "res://assets/chase_cast_atlas.svg"
func avatar_options_ui(settings: Dictionary) -> void:
 for spec in [{"key":"color","title":"CLOTHING","values":["Purple","Red","Blue","Green","Gold","Black"]},{"key":"skin","title":"SKIN TONE","values":["Light","Medium","Tan","Dark"]},{"key":"hair","title":"HAIRSTYLE","values":["Short","Long","Bald","Curly"]},{"key":"hair_color","title":"HAIR COLOR","values":["Brown","Black","Blonde","Red","Gray"]},{"key":"glasses","title":"GLASSES","values":["No","Yes"]},{"key":"braces","title":"BRACES","values":["No","Yes"]},{"key":"gender","title":"GENDER","values":["Female","Male","Nonbinary"]}]:
  var field_row := HBoxContainer.new()
  field_row.add_theme_constant_override("separation", 16)
  var field_label := Label.new()
  field_label.text = str(spec["title"])
  field_label.custom_minimum_size = Vector2(180, 44)
  field_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  field_label.add_theme_color_override("font_color", Color("#d9edff"))
  field_row.add_child(field_label)
  var picker := OptionButton.new()
  picker.custom_minimum_size = Vector2(260, 48)
  picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
  picker.add_theme_stylebox_override("normal", chase_metal_style("blue"))
  picker.add_theme_stylebox_override("hover", chase_metal_style("blue"))
  picker.add_theme_stylebox_override("pressed", chase_metal_style("blue"))
  picker.add_theme_color_override("font_color", Color.WHITE)
  picker.add_theme_font_size_override("font_size", 20)
  for option in spec["values"]:
   picker.add_item(str(option))
  var index: int = spec["values"].find(str(settings.get(spec["key"], spec["values"][0])))
  picker.select(maxi(0,index))
  var field: String = str(spec["key"])
  picker.item_selected.connect(func(i: int): settings[field] = picker.get_item_text(i))
  field_row.add_child(picker)
  overlay.add_child(field_row)
 label("HEIGHT")
 var height_row := HBoxContainer.new()
 var height_value := Label.new()
 var height_inches := clampi(int(settings.get("height_inches", 66)), 54, 90)
 settings["height_inches"] = height_inches
 var height_slider := HSlider.new()
 height_slider.min_value = 54
 height_slider.max_value = 90
 height_slider.step = 1
 height_slider.value = height_inches
 height_slider.custom_minimum_size = Vector2(300, 35)
 height_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 height_value.text = "%d'%d\"  ·  %d cm" % [height_inches / 12, height_inches % 12, roundi(height_inches * 2.54)]
 height_slider.value_changed.connect(func(value: float):
  var inches := int(value)
  settings["height_inches"] = inches
  height_value.text = "%d'%d\"  ·  %d cm" % [inches / 12, inches % 12, roundi(inches * 2.54)]
 )
 height_row.add_child(height_slider)
 height_row.add_child(height_value)
 overlay.add_child(height_row)
 # Multi-select dropdown: one compact field instead of a long checklist.
 var piercings: Array = settings.get("piercings", []).duplicate()
 settings["piercings"] = piercings
 var piercings_row := HBoxContainer.new()
 piercings_row.add_theme_constant_override("separation", 16)
 var piercings_label := Label.new()
 piercings_label.text = "PIERCINGS"
 piercings_label.custom_minimum_size = Vector2(180, 44)
 piercings_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 piercings_label.add_theme_color_override("font_color", Color("#d9edff"))
 piercings_row.add_child(piercings_label)
 var piercings_picker := OptionButton.new()
 piercings_picker.custom_minimum_size = Vector2(260, 48)
 piercings_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 piercings_picker.add_theme_stylebox_override("normal", chase_metal_style("blue"))
 piercings_picker.add_theme_stylebox_override("hover", chase_metal_style("blue"))
 piercings_picker.add_theme_stylebox_override("pressed", chase_metal_style("blue"))
 piercings_picker.add_theme_color_override("font_color", Color.WHITE)
 piercings_picker.add_theme_font_size_override("font_size", 20)
 piercings_picker.add_item("NONE" if piercings.is_empty() else "%d SELECTED" % piercings.size())
 piercings_picker.set_item_disabled(0, true)
 var piercing_kinds := ["Left Ear Lobe","Right Ear Lobe","Left Ear Upper","Right Ear Upper","Helix","Forward Helix","Tragus","Anti-Tragus","Conch","Daith","Rook","Industrial","Snug","Orbital","Nostril Left","Nostril Right","Septum","Bridge","Eyebrow Left","Eyebrow Right","Vertical Labret","Labret","Monroe","Madonna","Medusa","Ashley","Snake Bites","Spider Bites","Angel Bites","Dahlia","Smiley","Tongue","Cheek Left","Cheek Right","Dermal"]
 for kind in piercing_kinds:
  piercings_picker.add_item(kind)
  piercings_picker.set_item_as_checkable(piercings_picker.item_count - 1, true)
  piercings_picker.set_item_checked(piercings_picker.item_count - 1, piercings.has(kind))
 piercings_picker.get_popup().hide_on_checkable_item_selection = false
 piercings_picker.get_popup().hide_on_item_selection = false
 piercings_picker.get_popup().index_pressed.connect(func(index: int):
  if index <= 0:
   return
  var kind: String = piercing_kinds[index - 1]
  if piercings.has(kind):
   piercings.erase(kind)
  else:
   piercings.append(kind)
  piercings_picker.set_item_checked(index, piercings.has(kind))
  piercings_picker.set_item_text(0, "NONE" if piercings.is_empty() else "%d SELECTED" % piercings.size())
 )
 piercings_row.add_child(piercings_picker)
 overlay.add_child(piercings_row)

func generated_avatar(details: Dictionary, size: int) -> TextureRect:
 var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
 img.fill(Color.TRANSPARENT)
 var skin_colors := {"Light":"#f4c9a7","Medium":"#d9a077","Tan":"#ac704b","Dark":"#68402f"}
 var hair_colors := {"Brown":"#573a2b","Black":"#1b1a25","Blonde":"#e4bc64","Red":"#ad482c","Gray":"#9ca3ac"}
 var skin := Color(str(skin_colors.get(str(details.get("skin","Medium")),"#d9a077")))
 var hair := Color(str(hair_colors.get(str(details.get("hair_color","Brown")),"#573a2b")))
 var outfit := Color(str(AVATAR_COLORS.get(str(details.get("color","Blue")),"#427bd6")))
 img.fill_rect(Rect2i(10,43,44,21),outfit)
 img.fill_rect(Rect2i(24,34,16,13),skin)
 img.fill_rect(Rect2i(18,12,28,29),skin)
 var style := str(details.get("hair","Short"))
 if style != "Bald":
  img.fill_rect(Rect2i(17,7,30,10),hair)
  if style == "Long":
   img.fill_rect(Rect2i(14,14,6,30),hair)
   img.fill_rect(Rect2i(44,14,6,30),hair)
  elif style == "Curly":
   for x in range(16,48,7):
    img.fill_rect(Rect2i(x,5 + (x % 3),7,9),hair)
 img.fill_rect(Rect2i(24,26,4,3),Color("#242434"))
 img.fill_rect(Rect2i(36,26,4,3),Color("#242434"))
 if str(details.get("gender","Female")) == "Male":
  img.fill_rect(Rect2i(7,44,10,20),outfit)
  img.fill_rect(Rect2i(47,44,10,20),outfit)
 elif str(details.get("gender","Female")) == "Nonbinary":
  img.fill_rect(Rect2i(8,48,10,16),outfit)
  img.fill_rect(Rect2i(46,48,10,16),outfit)
 img.fill_rect(Rect2i(29,35,7,2),Color("#854e4d"))
 if str(details.get("braces","No")) == "Yes":
  img.fill_rect(Rect2i(28,34,9,4),Color("#f3f3f4"))
  for bx in [29,32,35]:
   img.fill_rect(Rect2i(bx,34,1,4),Color("#8794a4"))
 if str(details.get("glasses","No")) == "Yes":
  img.fill_rect(Rect2i(21,23,11,9),Color("#1b2638"))
  img.fill_rect(Rect2i(33,23,11,9),Color("#1b2638"))
  img.fill_rect(Rect2i(24,25,5,5),skin)
  img.fill_rect(Rect2i(36,25,5,5),skin)
  img.fill_rect(Rect2i(31,25,3,2),Color("#1b2638"))
 var piercings: Array = details.get("piercings", [])
 var metal := Color("#e3e8f2")
 var positions := {
  "Left Ear Lobe":Vector2i(16,31),"Right Ear Lobe":Vector2i(46,31),
  "Left Ear Upper":Vector2i(16,20),"Right Ear Upper":Vector2i(46,20),
  "Helix":Vector2i(16,16),"Forward Helix":Vector2i(20,15),
  "Tragus":Vector2i(18,27),"Anti-Tragus":Vector2i(18,32),
  "Conch":Vector2i(17,25),"Daith":Vector2i(18,23),
  "Rook":Vector2i(18,18),"Industrial":Vector2i(16,13),
  "Snug":Vector2i(17,29),"Orbital":Vector2i(47,24),
  "Nostril Left":Vector2i(29,31),"Nostril Right":Vector2i(35,31),
  "Septum":Vector2i(32,33),"Bridge":Vector2i(32,27),
  "Eyebrow Left":Vector2i(25,21),"Eyebrow Right":Vector2i(39,21),
  "Vertical Labret":Vector2i(32,39),"Labret":Vector2i(32,38),
  "Monroe":Vector2i(27,34),"Madonna":Vector2i(38,34),
  "Medusa":Vector2i(32,34),"Ashley":Vector2i(32,36),
  "Snake Bites":Vector2i(28,38),"Spider Bites":Vector2i(27,38),
  "Angel Bites":Vector2i(28,34),"Dahlia":Vector2i(26,36),
  "Smiley":Vector2i(32,35),"Tongue":Vector2i(32,37),
  "Cheek Left":Vector2i(22,35),"Cheek Right":Vector2i(42,35),
  "Dermal":Vector2i(40,39)
 }
 for kind in piercings:
  if positions.has(str(kind)):
   var p: Vector2i = positions[str(kind)]
   img.fill_rect(Rect2i(p.x,p.y,2,2),metal)
   if str(kind) == "Snake Bites" or str(kind) == "Angel Bites":
    img.fill_rect(Rect2i(36,p.y,2,2),metal)
   elif str(kind) == "Spider Bites":
    img.fill_rect(Rect2i(30,p.y,2,2),metal)
   elif str(kind) == "Dahlia":
    img.fill_rect(Rect2i(38,p.y,2,2),metal)
 var portrait := TextureRect.new()
 portrait.texture = ImageTexture.create_from_image(img)
 portrait.custom_minimum_size = Vector2(size,size)
 portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 return portrait

func cast_portrait(name: String, size: int = 96) -> TextureRect:
 var portrait := TextureRect.new()
 var index := CAST_NAMES.find(name)
 if custom_hosts.has(name):
  return generated_avatar(custom_hosts[name], size)
 if custom_chaser_details.has(name):
  return generated_avatar(custom_chaser_details[name], size)
 if contestant_avatars.has(name):
  return generated_avatar(contestant_avatars[name], size)
 # Use portable pixel-art portraits; Godot exports cannot load SVG as Texture2D at runtime.
 var drawing := Image.create(64, 64, false, Image.FORMAT_RGBA8)
 drawing.fill(Color.TRANSPARENT)
 var ink := Color("#101020") if name == "Maverick" else Color(str({"Purple":"#9858d8", "Red":"#d74755", "Blue":"#427bd6", "Green":"#4eae78", "Gold":"#d6a94e", "Black":"#303040"}.get(str(custom_chaser_details.get(name, {}).get("color", "Purple")), "#9858d8")))
 drawing.fill_rect(Rect2i(19, 7, 26, 28), ink)
 drawing.fill_rect(Rect2i(11, 33, 42, 29), ink)
 if name == "Shaun Wallace":
  var frames := Color("#c9d7ed")
  drawing.fill_rect(Rect2i(17, 21, 13, 3), frames)
  drawing.fill_rect(Rect2i(34, 21, 13, 3), frames)
  drawing.fill_rect(Rect2i(29, 22, 6, 2), frames)
  drawing.fill_rect(Rect2i(17, 24, 2, 7), frames)
  drawing.fill_rect(Rect2i(45, 24, 2, 7), frames)
 if name == "Jenny Ryan":
  # Distinctive upswept cat-eye frames with a light bridge.
  var glasses := Color("#f3d9ff")
  drawing.fill_rect(Rect2i(18, 21, 12, 4), glasses)
  drawing.fill_rect(Rect2i(34, 21, 12, 4), glasses)
  drawing.fill_rect(Rect2i(29, 22, 6, 2), glasses)
  drawing.fill_rect(Rect2i(16, 17, 5, 7), glasses)
  drawing.fill_rect(Rect2i(44, 17, 5, 7), glasses)
 if name == "Maverick":
  drawing.fill_rect(Rect2i(29, 18, 6, 15), Color("#eeeeff"))
  drawing.fill_rect(Rect2i(29, 37, 6, 6), Color("#eeeeff"))
 portrait.texture = ImageTexture.create_from_image(drawing)
 portrait.custom_minimum_size = Vector2(size, size)
 portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 return portrait

func cast_card(name: String, can_select: bool = false) -> void:
 var line := HBoxContainer.new()
 line.alignment = BoxContainer.ALIGNMENT_CENTER
 line.add_child(cast_portrait(name, 58))
 var caption := Label.new()
 caption.text = name + (" · " + str(CAST_NICKNAMES[name]) if CAST_NICKNAMES.has(name) else " · " + str(custom_chaser_details.get(name, {}).get("nickname", "HOST")))
 caption.custom_minimum_size = Vector2(260, 0)
 line.add_child(caption)
 if can_select:
  var pick := Button.new()
  pick.text = "SELECT" if active_chaser != name else "SELECTED"
  pick.pressed.connect(func():
   active_chaser = name
   select_mode(mode)
  )
  line.add_child(pick)
 overlay.add_child(line)

func eligible_chasers() -> Array:
 var roster: Array = []
 if mode == "gsn":
  roster = ["Mark Labbett"]
 elif mode == "abc":
  roster = ["Ken Jennings", "James Holzhauer", "Brad Rutter", "Victoria Groce", "Brandon Blackwell", "Buzzy Cohen", "Mark Labbett"]
 else:
  roster = ["Mark Labbett", "Anne Hegerty", "Shaun Wallace", "Paul Sinha", "Jenny Ryan", "Darragh Ennis"]
 if maverick_unlocked:
  roster.append("Maverick")
 roster.append_array(custom_chaser_details.keys())
 return roster

func choose_chaser_screen() -> void:
 phase = "choose_chaser"
 clear_ui()
 draw_studio()
 heading("CHOOSE YOUR CHASER")
 var scroller := ScrollContainer.new()
 scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
 var list := VBoxContainer.new()
 scroller.add_child(list)
 for name in eligible_chasers():
  var chosen: String = name
  var line := HBoxContainer.new()
  line.add_child(cast_portrait(chosen, 64))
  var pick := Button.new()
  pick.text = chosen + " · " + str(CAST_NICKNAMES.get(chosen, custom_chaser_details.get(chosen, {}).get("nickname", "CHASER")))
  pick.pressed.connect(func():
   active_chaser = chosen
   select_mode(mode)
  )
  line.add_child(pick)
  list.add_child(line)
 overlay.add_child(scroller)
 action("BACK TO SETUP", func(): select_mode(mode))

func profile_for(name: String) -> Dictionary:
 return chaser_profiles.get(name, CUSTOM_CHASER_AI)

func load_roster_profiles() -> void:
 for name in OFFICIAL_CHASERS:
  chaser_profiles[name] = CUSTOM_CHASER_AI.duplicate(true)
 var first_custom: Dictionary = CUSTOM_CHASER_AI.duplicate(true)
 first_custom["strongest_subject"] = "Sports"
 chaser_profiles["Custom Chaser"] = first_custom
 if FileAccess.file_exists(CHASER_ROSTER_PATH):
  var file := FileAccess.open(CHASER_ROSTER_PATH, FileAccess.READ)
  if file != null:
   var data = JSON.parse_string(file.get_as_text())
   if data is Dictionary:
    for name in data:
     if data[name] is Dictionary:
      var p: Dictionary = CUSTOM_CHASER_AI.duplicate(true)
      p.merge(data[name], true)
      chaser_profiles[str(name)] = p

func save_roster_profiles() -> void:
 var file := FileAccess.open(CHASER_ROSTER_PATH, FileAccess.WRITE)
 if file != null:
  file.store_string(JSON.stringify(chaser_profiles))

func load_unlocks() -> void:
 if not FileAccess.file_exists(UNLOCKS_PATH):
  return
 var file := FileAccess.open(UNLOCKS_PATH, FileAccess.READ)
 if file == null:
  return
 var data = JSON.parse_string(file.get_as_text())
 if data is Dictionary:
  maverick_unlocked = bool(data.get("maverick_unlocked", false))

func save_unlocks() -> void:
 var file := FileAccess.open(UNLOCKS_PATH, FileAccess.WRITE)
 if file != null:
  file.store_string(JSON.stringify({"maverick_unlocked": maverick_unlocked}))

func unlock_maverick_if_earned() -> bool:
 if active_chaser != "Mark Labbett" or maverick_unlocked:
  return false
 maverick_unlocked = true
 save_unlocks()
 return true

func save_custom_chaser_details() -> void:
 var file := FileAccess.open(CUSTOM_DETAILS_PATH, FileAccess.WRITE)
 if file != null:
  file.store_string(JSON.stringify(custom_chaser_details))

func load_custom_chaser_details() -> void:
 if not FileAccess.file_exists(CUSTOM_DETAILS_PATH):
  return
 var file := FileAccess.open(CUSTOM_DETAILS_PATH, FileAccess.READ)
 if file == null:
  return
 var data = JSON.parse_string(file.get_as_text())
 if data is Dictionary:
  custom_chaser_details = data

func show_create_chaser() -> void:
 if not maverick_unlocked:
  select_mode(mode)
  return
 phase = "create_chaser"
 clear_ui()
 draw_studio()
 heading("CREATE A CHASER")
 label("Create a local character. Your creations are not included in public builds.")
 var name_field := LineEdit.new()
 name_field.placeholder_text = "Chaser name"
 name_field.max_length = 40
 overlay.add_child(name_field)
 var nickname_field := LineEdit.new()
 nickname_field.placeholder_text = "Chaser nickname"
 nickname_field.max_length = 40
 overlay.add_child(nickname_field)
 label("CHASER BIOGRAPHY / BACKGROUND")
 var bio_field := TextEdit.new()
 bio_field.placeholder_text = "Write your Chaser's background, occupation, achievements, and personality."
 bio_field.custom_minimum_size = Vector2(0, 125)
 overlay.add_child(bio_field)
 var avatar_details: Dictionary = {"color":"Purple","skin":"Medium","hair":"Short","hair_color":"Brown","glasses":"No"}
 avatar_options_ui(avatar_details)
 var save_button := Button.new()
 save_button.text = "SAVE CHASER"
 style_menu_button(save_button)
 save_button.add_theme_font_size_override("font_size", 23)
 overlay.add_child(save_button)
 save_button.pressed.connect(func():
  var name := name_field.text.strip_edges()
  if name.is_empty() or name == "Maverick" or OFFICIAL_CHASERS.has(name):
   label("Choose a unique name that is not an official Chaser or Maverick.")
   return
  if custom_chaser_details.has(name):
   label("That name already exists. Choose a different name.")
   return
  var details := avatar_details.duplicate(true)
  details["nickname"] = nickname_field.text.strip_edges()
  details["bio"] = bio_field.text.strip_edges()
  custom_chaser_details[name] = details
  chaser_profiles[name] = CUSTOM_CHASER_AI.duplicate(true)
  save_custom_chaser_details()
  save_roster_profiles()
  active_chaser = name
  show_chaser_ai_options()
 )
 action("BACK TO SETUP", func(): select_mode(mode))

func chaser_roster_screen() -> void:
 phase = "chaser_roster"
 clear_ui()
 draw_studio()
 heading("CHASER AI PROFILES")
 for name in chaser_profiles:
  var selected: String = name
  action(selected, func():
   active_chaser = selected
   show_chaser_ai_options()
  )
 action("BACK", func(): select_mode(mode))

func update_chaser_setting(key: String, value: Variant) -> void:
 var p: Dictionary = profile_for(active_chaser)
 p[key] = value
 chaser_profiles[active_chaser] = p
 save_roster_profiles()


func chaser_correct_probability(category: String, profile: Dictionary = {}, round_name: String = "head_to_head") -> float:
 var p: Dictionary = profile_for(active_chaser) if profile.is_empty() else profile
 var knowledge := clampf(float(p.get("knowledge", 85)), 0.0, 100.0)
 # Elite Chasers are highly accurate, but never perfect.
 var chance := 0.57 + (knowledge / 100.0) * 0.39
 if category.to_lower() == str(p.get("strongest_subject", "History")).to_lower():
  chance += 0.025
 match round_name:
  "final_chase":
   chance -= 0.035
  "btc":
   chance -= 0.05
 return clampf(chance, 0.50, 0.965)

func chaser_answers_correctly(category: String, profile: Dictionary = {}, round_name: String = "head_to_head") -> bool:
 return rng.randf() < chaser_correct_probability(category, profile, round_name)

func chaser_answer_delay(profile: Dictionary = {}) -> float:
 var p: Dictionary = custom_chaser_ai if profile.is_empty() else profile
 var speed := clampf(float(p.get("speed", 70)), 0.0, 100.0)
 return lerpf(5.0, 0.8, speed / 100.0) + rng.randf_range(-0.25, 0.25)

func chaser_offer_multiplier(profile: Dictionary = {}) -> float:
 var p: Dictionary = custom_chaser_ai if profile.is_empty() else profile
 var aggression := clampf(float(p.get("offer_aggression", 65)), 0.0, 100.0) / 100.0
 var risk := clampf(float(p.get("risk_taking", 45)), 0.0, 100.0) / 100.0
 return 0.75 + aggression * 0.65 + risk * 0.25

const OFFER_STYLES = ["Balanced", "Aggressive", "Conservative", "Unpredictable"]
const CHASER_PROFILE_PATH = "user://custom_chaser_ai.json"
var normal_offers: Array = []

func load_chaser_profile() -> void:
 if not FileAccess.file_exists(CHASER_PROFILE_PATH):
  return
 var file := FileAccess.open(CHASER_PROFILE_PATH, FileAccess.READ)
 if file == null:
  return
 var data = JSON.parse_string(file.get_as_text())
 if data is Dictionary:
  for key in CUSTOM_CHASER_AI:
   if data.has(key):
    profile_for(active_chaser)[key] = data[key]

func save_chaser_profile() -> void:
 var file := FileAccess.open(CHASER_PROFILE_PATH, FileAccess.WRITE)
 if file != null:
  file.store_string(JSON.stringify(custom_chaser_ai))

func offer_factor() -> float:
 var style := str(profile_for(active_chaser).get("offer_style", "Balanced"))
 var factor := chaser_offer_multiplier(profile_for(active_chaser))
 match style:
  "Aggressive":
   factor *= 1.35
  "Conservative":
   factor *= 0.8
  "Unpredictable":
   factor *= rng.randf_range(0.65, 1.45)
 return factor

func offer_round(value: float) -> int:
 return maxi(1000, int(round(value / 1000.0)) * 1000)

func generate_regular_offers() -> Array:
 var base := maxi(cash_winnings, cash_value())
 var high_bias := float(profile_for(active_chaser).get("high_offer_bias", 60)) / 100.0
 var low_bias := float(profile_for(active_chaser).get("low_offer_bias", 40)) / 100.0
 var high := offer_round(base * (1.5 + high_bias * 3.0) * offer_factor())
 var low := offer_round(base * (0.1 + (1.0 - low_bias) * 0.35))
 low = mini(low, maxi(1000, base - 1000))
 high = maxi(high, base + 1000)
 return [
  {"name": "HIGH", "amount": high, "start": 1},
  {"name": "CASH BUILDER", "amount": cash_winnings, "start": 2},
  {"name": "LOW", "amount": low, "start": 3}
 ]

func chaser_high_offer_line(amount: int) -> String:
 var currency := "dollars" if mode in ["gsn", "abc", "revival"] else "pounds"
 if active_chaser == "Shaun Wallace":
  # Shaun's distinctive delivery: the thousands figure, a pause, then the full amount.
  var short_amount := str(amount / 1000) if amount >= 1000 and amount % 1000 == 0 else str(amount)
  return "%s. %d %s." % [short_amount, amount, currency]
 return "%s: The high offer is %s." % [active_chaser, format_cash(amount)]

func show_regular_offers() -> void:
 phase = "regular_offers"
 normal_offers = generate_regular_offers()
 clear_ui()
 draw_studio()
 heading("THE CHASER MAKES THEIR OFFERS")
 label("SELECT YOUR OFFER DIRECTLY ON THE CHASE TABLE")
 if not normal_offers.is_empty():
  label(chaser_high_offer_line(int(normal_offers[0]["amount"])))
 for offer in normal_offers:
  var choice: Dictionary = offer
  var button := Button.new()
  button.text = "%s   %s   ·   %d STEPS TO SAFETY" % [str(choice["name"]).to_upper(), format_cash(choice["amount"]), 6 - int(choice["start"])]
  button.custom_minimum_size = Vector2(460, 62)
  button.add_theme_font_size_override("font_size", 23)
  button.pressed.connect(func(): accept_regular_offer(choice))
  overlay.add_child(button)
 if is_ai_contestant():
  label("AI PARTNER IS CHOOSING AN OFFER...")
  schedule_ai_offer()

func accept_regular_offer(offer: Dictionary) -> void:
 selected_head_offer = int(offer["amount"])
 head_player_step = int(offer["start"])
 begin_head_to_head()

func ai_option(title: String, key: String, options: Array) -> void:
 var row := HBoxContainer.new()
 var title_label := Label.new()
 title_label.text = title
 title_label.custom_minimum_size = Vector2(260, 0)
 row.add_child(title_label)
 var selector := OptionButton.new()
 for option in options:
  selector.add_item(str(option))
  if str(option) == str(profile_for(active_chaser).get(key, "")):
   selector.select(selector.item_count - 1)
 selector.item_selected.connect(func(index: int):
  update_chaser_setting(key, options[index])
 )
 selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 row.add_child(selector)
 overlay.add_child(row)

func show_chaser_ai_options() -> void:
 phase = "chaser_ai_options"
 clear_ui()
 draw_studio()
 heading(active_chaser.to_upper() + " · CHASER AI")
 label("CHOOSE A SPECIALTY AND ADJUST THE AI PROFILE")
 ai_option("Strongest subject", "strongest_subject", TOPICS)
 ai_option("Offer style", "offer_style", OFFER_STYLES)
 for setting in ["knowledge", "speed", "offer_aggression", "risk_taking", "high_offer_bias", "low_offer_bias", "btc_time_aggression"]:
  var key: String = setting
  var row := HBoxContainer.new()
  var caption := Label.new()
  caption.text = key.replace("_", " ").capitalize()
  caption.custom_minimum_size = Vector2(260, 0)
  row.add_child(caption)
  var slider := HSlider.new()
  slider.min_value = 0
  slider.max_value = 100
  slider.step = 5
  slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
  slider.value = float(profile_for(active_chaser).get(key, 50))
  slider.value_changed.connect(func(value: float):
   update_chaser_setting(key, int(value))
  )
  row.add_child(slider)
  overlay.add_child(row)
 action("SAVE PROFILE AND RETURN", func():
  save_roster_profiles()
  chaser_roster_screen()
 )
 action("RETURN TO GAME SETUP", func(): select_mode(mode))

var rng := RandomNumberGenerator.new()
const QUESTION_HISTORY_PATH = "user://chase_question_history.json"
var seen_questions: Dictionary = {}
var session_questions: Dictionary = {}
var current_question: Array = []
var question_warning := ""
var question_bank: Array = []
var question_categories: Dictionary = {}

func load_question_bank() -> void:
 question_bank.clear()
 question_categories.clear()
 var registered: Dictionary = {}
 for sample in QUESTIONS:
  var sample_key := question_key(sample)
  if not registered.has(sample_key):
   question_bank.append(sample)
   registered[sample_key] = true
 var file := FileAccess.open("res://data/questions.json", FileAccess.READ)
 if file == null:
  return
 var data = JSON.parse_string(file.get_as_text())
 if not data is Dictionary:
  return
 for item in data.get("questions", []):
  if not item is Dictionary:
   continue
  var opts = item.get("options", [])
  if not opts is Array or opts.size() != 4:
   continue
  var q: Array = [str(item.get("question", "")), opts, int(item.get("answer", 0))]
  if q[0] == "" or q[2] < 0 or q[2] > 3:
   continue
  var key := question_key(q)
  if not registered.has(key):
   question_bank.append(q)
   registered[key] = true
   question_categories[key] = str(item.get("category", "General Knowledge"))

func current_question_category() -> String:
 return str(question_categories.get(question_key(current_question), "General Knowledge"))

func question_key(q: Array) -> String:
 return str(q[0]).strip_edges().to_lower().sha256_text()

func load_question_history() -> void:
 seen_questions.clear()
 if not FileAccess.file_exists(QUESTION_HISTORY_PATH):
  return
 var file := FileAccess.open(QUESTION_HISTORY_PATH, FileAccess.READ)
 if file == null:
  return
 var parsed = JSON.parse_string(file.get_as_text())
 if parsed is Dictionary:
  for key in parsed.get("seen", []):
   seen_questions[str(key)] = true

func save_question_history() -> void:
 var file := FileAccess.open(QUESTION_HISTORY_PATH, FileAccess.WRITE)
 if file != null:
  file.store_string(JSON.stringify({"seen": seen_questions.keys()}))

func next_unique_question() -> Array:
 var pools: Dictionary = {}
 for q in question_bank:
  var key := question_key(q)
  if session_questions.has(key) or seen_questions.has(key):
   continue
  var category := str(question_categories.get(key, "General Knowledge"))
  if not pools.has(category):
   pools[category] = []
  pools[category].append(q)
 if pools.is_empty():
  question_warning = "NO UNUSED QUESTIONS REMAIN. ADD MORE TRIVIA TO CONTINUE."
  return []
 question_warning = ""
 # Select a category before selecting a question, so a large arithmetic
 # category cannot drown out the other subjects.
 var categories: Array = pools.keys()
 var category: String = str(categories[rng.randi_range(0, categories.size() - 1)])
 var choices: Array = pools[category]
 var q: Array = choices[rng.randi_range(0, choices.size() - 1)]
 var key := question_key(q)
 session_questions[key] = true
 seen_questions[key] = true
 save_question_history()
 return q

func prepare_question() -> bool:
 current_question = next_unique_question()
 return not current_question.is_empty()

func show_question_exhausted() -> void:
 clock.stop()
 music.stop()
 phase = "questions_exhausted"
 clear_ui()
 draw_studio()
 heading("QUESTION BANK EXHAUSTED")
 label("No unused questions remain in this game.")
 action("BACK TO MENU", show_menu)


# Original chiptune menu music, synthesized in memory (not a transcription of TV music).
var menu_theme_player: AudioStreamPlayer
var menu_theme_audio: AudioStream
const MENU_MUSIC_PATH = "user://chase_menu_theme.mp3"

func menu_note_frequency(semitone: int) -> float:
 return 440.0 * pow(2.0, float(semitone - 69) / 12.0)

func build_menu_theme() -> AudioStreamWAV:
 var rate := 22050
 var bpm := 138.0
 var beat := 60.0 / bpm
 var steps := 64
 var step_seconds := beat / 2.0
 var total_samples := int(float(steps) * step_seconds * float(rate))
 var melody := [76, -1, 79, 81, 83, 81, 79, -1, 74, -1, 76, 79, 81, 79, 76, -1,
  72, -1, 76, 79, 80, 79, 76, -1, 71, -1, 74, 76, 79, 76, 74, -1,
  76, -1, 79, 83, 84, 83, 79, -1, 74, -1, 77, 81, 83, 81, 77, -1,
  72, 74, 76, 79, 81, 79, 76, 74, 71, -1, 74, 76, 72, -1, -1, -1]
 var bass := [40, 40, 43, 40, 38, 38, 43, 38, 36, 36, 43, 36, 38, 38, 43, 38]
 var bytes := PackedByteArray()
 bytes.resize(total_samples * 2)
 for sample_index in range(total_samples):
  var time := float(sample_index) / float(rate)
  var step_index := int(time / step_seconds)
  var local_time := fmod(time, step_seconds)
  var pulse := 0.0
  var pitch: int = melody[step_index % melody.size()]
  if pitch >= 0:
   var freq := menu_note_frequency(pitch)
   var square := 1.0 if fmod(time * freq, 1.0) < 0.5 else -1.0
   pulse += square * 0.19 * maxf(0.0, 1.0 - local_time / step_seconds)
  var bass_pitch: int = bass[(step_index / 4) % bass.size()]
  var bass_freq := menu_note_frequency(bass_pitch)
  pulse += (1.0 if fmod(time * bass_freq, 1.0) < 0.5 else -1.0) * 0.10
  if step_index % 4 == 0 and local_time < 0.11:
   pulse += sin(6.2831853 * (95.0 - local_time * 400.0) * local_time) * 0.20 * (1.0 - local_time / 0.11)
  if step_index % 2 == 1 and local_time < 0.055:
   var noise := fmod(sin(float(sample_index) * 12.9898) * 43758.5453, 1.0)
   pulse += (noise * 2.0 - 1.0) * 0.055 * (1.0 - local_time / 0.055)
  var pcm := int(clampf(pulse, -0.95, 0.95) * 32767.0)
  if pcm < 0:
   pcm += 65536
  bytes[sample_index * 2] = pcm & 255
  bytes[sample_index * 2 + 1] = (pcm >> 8) & 255
 var result := AudioStreamWAV.new()
 result.format = AudioStreamWAV.FORMAT_16_BITS
 result.mix_rate = rate
 result.stereo = false
 result.data = bytes
 result.loop_mode = AudioStreamWAV.LOOP_FORWARD
 result.loop_begin = 0
 result.loop_end = total_samples
 return result

func start_menu_theme() -> void:
 if imported_tracks.has("uk:preshow"):
  var preshow: AudioStream = imported_tracks["uk:preshow"]
  if menu_theme_player.stream != preshow:
   menu_theme_player.stop()
   menu_theme_player.stream = preshow
 elif FileAccess.file_exists(MENU_MUSIC_PATH) and not menu_theme_player.stream is AudioStreamMP3:
  var imported := AudioStreamMP3.load_from_file(MENU_MUSIC_PATH)
  if imported != null:
   imported.loop = true
   menu_theme_player.stream = imported
 if menu_theme_player != null and not menu_theme_player.playing:
  menu_theme_player.play()

func stop_menu_theme() -> void:
 if menu_theme_player != null:
  menu_theme_player.stop()

func _ready() -> void:
 # Build the menu first; nonessential profile and audio setup follows.
 stage = Control.new()
 stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(stage)
 var ui_scroll := ScrollContainer.new()
 ui_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 ui_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
 add_child(ui_scroll)
 overlay = VBoxContainer.new()
 overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 overlay.add_theme_constant_override("separation", 12)
 ui_scroll.add_child(overlay)
 menu_table_layer = Control.new()
 menu_table_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 menu_table_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(menu_table_layer)
 question_hud = Control.new()
 question_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 question_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(question_hud)
 _setup_dialogue()
 clock = Timer.new()
 clock.wait_time = 1.0
 clock.timeout.connect(_on_tick)
 add_child(clock)
 music = AudioStreamPlayer.new()
 add_child(music)
 # Audio is initialized after the first menu frame.
 if FileAccess.file_exists(MENU_MUSIC_PATH):
  var saved_track := AudioStreamMP3.load_from_file(MENU_MUSIC_PATH)
  if saved_track != null:
   saved_track.loop = true
   menu_theme_audio = saved_track
 menu_theme_player = AudioStreamPlayer.new()
 menu_theme_player.stream = null
 menu_theme_player.bus = "ChaseRetroMusic"
 menu_theme_player.volume_db = -10.0
 add_child(menu_theme_player)
 file_dialog = FileDialog.new()
 file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
 file_dialog.access = FileDialog.ACCESS_FILESYSTEM
 file_dialog.filters = PackedStringArray(["*.ogg, *.mp3, *.wav ; Audio"])
 file_dialog.file_selected.connect(_on_music_file)
 add_child(file_dialog)
 show_menu()
 call_deferred("_initialize_game_data")

func _initialize_game_data() -> void:
 load_custom_chaser_details()
 load_avatar_data()
 load_unlocks()
 rng.randomize()
 load_question_bank()
 load_question_history()
 load_chaser_profile()
 load_roster_profiles()
 setup_retro_audio()
 restore_music_imports()
 load_personal_music_pack()
 menu_theme_audio = build_menu_theme()
 menu_theme_player.stream = menu_theme_audio
 start_menu_theme()

func clear_ui() -> void:
 _reset_dialogue()
 if is_instance_valid(menu_table_layer):
  for child in menu_table_layer.get_children():
   child.queue_free()
 for child in question_hud.get_children():
  child.queue_free()
 for child in overlay.get_children():
  child.queue_free()
 for child in stage.get_children():
  stage.remove_child(child)
  child.queue_free()
 live_view = null
 live_studio = null
 live_format = ""

func heading(t: String) -> void:
 var l := Label.new()
 l.text = t
 l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size", 34)
 l.add_theme_color_override("font_color", Color("#fff0bb"))
 l.add_theme_color_override("font_shadow_color", Color("#020611"))
 l.add_theme_constant_override("shadow_offset_x", 3)
 l.add_theme_constant_override("shadow_offset_y", 3)
 overlay.add_child(l)

func label(t: String) -> void:
 if t.contains(": ") and not phase in ["menu", "cash", "head_to_head", "final_chase", "btc_battle"]:
  queue_dialogue(t)
  return
 # Metallic blue broadcast-style text plate, matching the timer panels.
 var plate := PanelContainer.new()
 plate.custom_minimum_size = Vector2(0, 60)
 plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
 plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 plate.add_theme_stylebox_override("panel", chase_metal_style("blue"))
 var padding := MarginContainer.new()
 padding.add_theme_constant_override("margin_left", 18)
 padding.add_theme_constant_override("margin_right", 18)
 padding.add_theme_constant_override("margin_top", 9)
 padding.add_theme_constant_override("margin_bottom", 9)
 plate.add_child(padding)
 var l := Label.new()
 l.text = t
 l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size", 24)
 l.add_theme_color_override("font_color", Color.WHITE)
 l.add_theme_color_override("font_shadow_color", Color("#020611"))
 l.add_theme_constant_override("shadow_offset_x", 2)
 l.add_theme_constant_override("shadow_offset_y", 2)
 l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 l.size_flags_vertical = Control.SIZE_EXPAND_FILL
 padding.add_child(l)
 overlay.add_child(plate)

func style_menu_button(b: Button) -> void:
 b.custom_minimum_size = Vector2(0, 68)
 b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 b.add_theme_font_size_override("font_size", 23)
 b.add_theme_stylebox_override("normal", chase_metal_style("blue"))
 b.add_theme_stylebox_override("hover", chase_metal_style("blue"))
 b.add_theme_stylebox_override("pressed", chase_metal_style("blue"))
 b.add_theme_color_override("font_color", Color.WHITE)
 b.add_theme_color_override("font_hover_color", Color.WHITE)
 b.add_theme_color_override("font_pressed_color", Color.WHITE)
 b.add_theme_color_override("font_shadow_color", Color("#020611"))
 b.add_theme_constant_override("shadow_offset_x", 2)
 b.add_theme_constant_override("shadow_offset_y", 2)
 b.clip_text = false
 b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func action(t: String, callback: Callable) -> void:
 var b := Button.new()
 b.text = t
 style_menu_button(b)
 b.pressed.connect(callback)
 overlay.add_child(b)

func chase_metal_style(kind: String) -> StyleBoxTexture:
 var red := kind == "wrong"
 var gradient := Gradient.new()
 gradient.set_color(0, Color("#430b16") if red else Color("#06234f"))
 gradient.add_point(0.17, Color("#b12d43") if red else Color("#267bd4"))
 gradient.add_point(0.34, Color("#ef7281") if red else Color("#78c9ff"))
 gradient.add_point(0.46, Color("#a42037") if red else Color("#1464b6"))
 gradient.add_point(0.77, Color("#6a1023") if red else Color("#0a367d"))
 gradient.set_color(gradient.get_point_count() - 1, Color("#320815") if red else Color("#031b47"))
 var texture := GradientTexture2D.new()
 texture.gradient = gradient
 texture.fill_from = Vector2(0.5, 0)
 texture.fill_to = Vector2(0.5, 1)
 var style := StyleBoxTexture.new()
 style.texture = texture
 return style

func chase_question_bar(prompt_text: String) -> void:
 var bar := PanelContainer.new()
 bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
 bar.anchor_top = 1.0
 bar.anchor_bottom = 1.0
 bar.offset_left = 130
 bar.offset_right = -130
 bar.offset_top = -104
 bar.offset_bottom = -26
 bar.add_theme_stylebox_override("panel", chase_metal_style("blue"))
 var text_label := Label.new()
 text_label.text = prompt_text
 text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 text_label.add_theme_font_size_override("font_size", 27)
 text_label.add_theme_color_override("font_color", Color.WHITE)
 bar.add_child(text_label)
 question_hud.add_child(bar)

func lower_third_question(question: Array, callback: Callable, reveal_correct: bool = false, selected_index: int = -1) -> void:
 # Millionaire-style lower third: question on its own upper bar, A/B and C/D below.
 var panel := PanelContainer.new()
 panel.anchor_left = 0.5
 panel.anchor_right = 0.5
 panel.anchor_top = 1.0
 panel.anchor_bottom = 1.0
 panel.offset_left = -510
 panel.offset_right = 510
 panel.offset_top = -196
 panel.offset_bottom = -12
 panel.add_theme_stylebox_override("panel", chase_metal_style("blue"))
 panel.mouse_filter = Control.MOUSE_FILTER_PASS
 var contents := VBoxContainer.new()
 contents.add_theme_constant_override("separation", 4)
 panel.add_child(contents)
 var question_bar := PanelContainer.new()
 question_bar.custom_minimum_size = Vector2(0, 62)
 question_bar.add_theme_stylebox_override("panel", chase_metal_style("blue"))
 contents.add_child(question_bar)
 var question_padding := MarginContainer.new()
 question_padding.add_theme_constant_override("margin_left", 18)
 question_padding.add_theme_constant_override("margin_right", 18)
 question_padding.add_theme_constant_override("margin_top", 5)
 question_padding.add_theme_constant_override("margin_bottom", 5)
 question_bar.add_child(question_padding)
 var prompt := Label.new()
 prompt.text = str(question[0])
 prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 prompt.custom_minimum_size = Vector2(0, 44)
 prompt.add_theme_font_size_override("font_size", 23)
 prompt.add_theme_color_override("font_color", Color.WHITE)
 question_padding.add_child(prompt)
 var answer_grid := GridContainer.new()
 answer_grid.columns = 2
 answer_grid.add_theme_constant_override("h_separation", 5)
 answer_grid.add_theme_constant_override("v_separation", 5)
 answer_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 contents.add_child(answer_grid)
 for i in range(4):
  var answer_index: int = i
  var choice := Button.new()
  choice.text = "%s  %s" % [char(65 + i), str(question[1][i])]
  choice.custom_minimum_size = Vector2(0, 46)
  choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
  choice.tooltip_text = str(question[1][i])
  choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
  choice.add_theme_font_size_override("font_size", 19)
  var wrong: bool = reveal_correct and i == selected_index and i != int(question[2])
  var tile := chase_metal_style("wrong" if wrong else "blue")
  for state in ["normal", "hover", "pressed", "disabled"]:
   choice.add_theme_stylebox_override(state, tile)
  for color_state in ["font_color", "font_disabled_color", "font_hover_color", "font_pressed_color"]:
   choice.add_theme_color_override(color_state, Color.WHITE)
  choice.disabled = reveal_correct
  if not reveal_correct:
   choice.pressed.connect(func(): callback.call(answer_index))
  answer_grid.add_child(choice)
 question_hud.add_child(panel)

func show_3d_studio_preview() -> void:
 phase = "studio_3d_preview"
 clear_ui()
 draw_studio()
 heading("UK CHASE · 2.5D STUDIO PROTOTYPE")
 label("EARLY 3D SET TEST · NOT THE FINAL BROADCAST RECREATION")
 action("BACK TO MAIN MENU", show_menu)

func show_menu() -> void:
 phase = "menu"
 clock.stop()
 music.stop()
 clear_ui()
 # Each format has its own studio backdrop, as in Simscraft's tabbed layout.
 var previous_mode := mode
 mode = "uk" if menu_selected_mode == "creator" else menu_selected_mode
 draw_studio()
 mode = previous_mode
 start_menu_theme()
 heading("THE CHASE · 8-BIT ULTIMATE EDITION")
 var tabs := HBoxContainer.new()
 tabs.add_theme_constant_override("separation", 7)
 tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 overlay.add_child(tabs)
 for format_id in ["uk", "gsn", "abc", "btc", "revival", "creator"]:
  var selected_id: String = format_id
  var tab := Button.new()
  tab.text = {"uk":"UK","gsn":"GSN USA","abc":"ABC USA","btc":"BEAT THE CHASERS","revival":"CHASE REVIVAL","creator":"CREATE A CHASER"}[format_id]
  tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
  tab.custom_minimum_size = Vector2(120, 58)
  tab.add_theme_font_size_override("font_size", 20)
  var locked: bool = (format_id == "creator" or format_id == "revival") and not maverick_unlocked
  var selected: bool = format_id == menu_selected_mode
  # Metallic gradient fills the background BEHIND the white tab text.
  var gradient := Gradient.new()
  gradient.set_color(0, Color("#430b16") if locked else Color("#06234f"))
  gradient.add_point(0.17, Color("#b12d43") if locked else Color("#267bd4"))
  gradient.add_point(0.34, Color("#ef7281") if locked else Color("#78c9ff"))
  gradient.add_point(0.46, Color("#a42037") if locked else Color("#1464b6"))
  gradient.add_point(0.77, Color("#6a1023") if locked else Color("#0a367d"))
  gradient.set_color(gradient.get_point_count() - 1, Color("#320815") if locked else Color("#031b47"))
  var texture := GradientTexture2D.new()
  texture.gradient = gradient
  texture.fill_from = Vector2(0.5, 0)
  texture.fill_to = Vector2(0.5, 1)
  var tab_style := StyleBoxTexture.new()
  tab_style.texture = texture
  tab_style.texture_margin_left = 0
  tab_style.texture_margin_right = 0
  tab_style.texture_margin_top = 0
  tab_style.texture_margin_bottom = 0
  tab.add_theme_stylebox_override("normal", tab_style)
  tab.add_theme_stylebox_override("hover", tab_style)
  tab.add_theme_stylebox_override("pressed", tab_style)
  tab.add_theme_stylebox_override("disabled", tab_style)
  tab.add_theme_color_override("font_color", Color.WHITE)
  tab.add_theme_color_override("font_hover_color", Color.WHITE)
  tab.add_theme_color_override("font_pressed_color", Color.WHITE)
  tab.add_theme_color_override("font_disabled_color", Color("#fff1f1") if locked else Color.WHITE)
  tab.add_theme_color_override("font_shadow_color", Color("#030915"))
  tab.add_theme_constant_override("shadow_offset_x", 2)
  tab.add_theme_constant_override("shadow_offset_y", 2)
  # Bright border and a soft outer glow emphasize the currently selected tab.
  var glow := StyleBoxFlat.new()
  glow.bg_color = Color.TRANSPARENT
  glow.border_color = Color("#ff8795") if locked else Color("#b6eaff") if selected else Color("#5fa8ee")
  glow.set_border_width_all(3 if selected or locked else 2)
  glow.set_expand_margin_all(3 if selected else 1)
  glow.shadow_color = Color("#ec284c", 0.70) if locked else Color("#44a9ff", 0.78 if selected else 0.32)
  glow.shadow_size = 9 if selected or locked else 4
  # Overlay border using a non-interactive full-rect panel.
  var rim := Panel.new()
  rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
  rim.add_theme_stylebox_override("panel", glow)
  tab.add_child(rim)
  if locked:
   tab.disabled = true
   tab.text = ("CHASE REVIVAL" if format_id == "revival" else "CREATE A CHASER") + " · LOCKED"
   tab.tooltip_text = "Defeat The Beast in the Final Chase to unlock."
  tab.pressed.connect(func():
   menu_selected_mode = selected_id
   show_menu()
  )
  tabs.add_child(tab)
 if menu_selected_mode == "creator":
  if maverick_unlocked:
   show_create_chaser()
  else:
   heading("CREATE A CHASER · LOCKED")
   label("DEFEAT THE BEAST IN THE FINAL CHASE TO UNLOCK")
  return
 # Secondary controls are back in a dedicated, compact tab row.
 var section_tabs := HBoxContainer.new()
 section_tabs.add_theme_constant_override("separation", 5)
 section_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 overlay.add_child(section_tabs)
 for section_name in ["PLAY", "HOSTS", "CREATE HOST", "TEAM MEMBERS", "STUDIO", "AUDIO", "CREDITS"]:
  var chosen: String = section_name
  var button := Button.new()
  button.text = chosen
  button.custom_minimum_size = Vector2(0, 42)
  button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
  button.add_theme_font_size_override("font_size", 16)
  button.add_theme_stylebox_override("normal", chase_metal_style("blue"))
  button.add_theme_stylebox_override("hover", chase_metal_style("blue"))
  button.add_theme_stylebox_override("pressed", chase_metal_style("blue"))
  button.add_theme_color_override("font_color", Color("#fff2a3") if chosen == menu_section else Color.WHITE)
  button.pressed.connect(func():
   menu_section = chosen
   show_menu()
  )
  section_tabs.add_child(button)
 var format_info: Dictionary = FORMATS[menu_selected_mode]
 match menu_section:
  "PLAY":
   heading(str(format_info["title"]))
   # Show format details in a small plaque at the foot of the Chase table.
   var details := "STUDIO: " + str({"uk":"UK CLASSIC","gsn":"GSN USA","abc":"ABC USA","btc":"BEAT THE CHASERS","revival":"CHASE REVIVAL"}[menu_selected_mode])
   details += "    •    CONTESTANTS: %d    •    HOST: %s" % [int(format_info["players"]), str(format_info["host"])]
   var info_plate := PanelContainer.new()
   info_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
   info_plate.position = Vector2(278, 592)
   info_plate.size = Vector2(724, 46)
   info_plate.add_theme_stylebox_override("panel", chase_metal_style("blue"))
   var info_text := Label.new()
   info_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
   info_text.text = details
   info_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
   info_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
   info_text.add_theme_font_size_override("font_size", 17)
   info_text.add_theme_color_override("font_color", Color.WHITE)
   info_plate.add_child(info_text)
   menu_table_layer.add_child(info_plate)
   action("PLAY " + str(format_info["title"]), _launch_selected_menu_mode)
  "HOSTS":
   heading("HOST SELECTION")
   action("CHOOSE HOST", show_host_select)
  "CREATE HOST":
   heading("HOST CREATOR")
   action("OPEN CREATE HOST", show_create_host)
  "TEAM MEMBERS":
   heading("CONTESTANT CREATOR")
   action("CREATE / EDIT TEAM MEMBERS", show_contestant_names)
  "STUDIO":
   heading("3D STUDIO")
   action("OPEN 3D STUDIO PREVIEW", open_3d_studio_preview)
   action("UK STUDIO TEST", show_3d_studio_preview)
  "AUDIO":
   heading("MUSIC AND AUDIO")
   action("MUSIC SOUND: " + ("8-BIT-STYLE LO-FI" if retro_audio_enabled else "ORIGINAL AUDIO") + " · TOGGLE", func():
    retro_audio_enabled = not retro_audio_enabled
    AudioServer.set_bus_effect_enabled(retro_audio_bus, 0, retro_audio_enabled)
    show_menu()
   )
   action("IMPORT MAIN MENU MUSIC (MP3)", func(): import_music("menu-theme"))
  "CREDITS":
   heading("CREDITS")
   action("VIEW CREDITS", show_credits)
 # The studio stays visible behind the tabbed navigation.

func _launch_selected_menu_mode() -> void:
 # Resolve the active format explicitly, avoiding conditional-expression
 # callbacks that can silently fail or launch the wrong mode.
 var chosen := menu_selected_mode
 if chosen == "revival":
  show_revival_studio_select()
 elif FORMATS.has(chosen):
  select_mode(chosen)
 else:
  push_warning("Cannot launch unknown Chase format: " + chosen)
  menu_selected_mode = "uk"
  show_menu()

func show_credits() -> void:
 phase = "credits"
 clear_ui()
 draw_studio()
 heading("THE CHASE · 8-BIT ULTIMATE EDITION")
 heading("CREDITS")
 label("GAME PACKAGE CREATOR")
 label("X-Factor Gaming / Wolfpack Studios")
 label("ORIGINAL TELEVISION FORMAT")
 label("The Chase · Created by the original television production team")
 label("ITV · Original UK broadcaster")
 label("GSN · United States television adaptation")
 label("ABC · United States television adaptation")
 label("ORIGINAL TELEVISION MUSIC")
 label("Paul Farrer")
 label("GAME TESTING")
 label("Danny Louis")
 heading("CURRENT GAME CAST")
 label("HOST AVATAR")
 cast_card(current_host())
 label("CHASER AVATARS")
 var credited_chasers: Array = []
 if mode == "btc":
  credited_chasers = btc_lineup()
 else:
  credited_chasers = [active_chaser] if chaser_revealed else OFFICIAL_CHASERS.duplicate()
 for name in credited_chasers:
  cast_card(str(name))
 label("Chaser roster reflects the current format and enabled or unlocked characters.")
 label("Unofficial fan project. Not affiliated with or endorsed by ITV, GSN, ABC, or the named performers.")
 action("BACK TO MAIN MENU", show_menu)

func current_host() -> String:
 return selected_host if not selected_host.is_empty() else str(FORMATS[mode]["host"])

func save_avatar_data() -> void:
 var host_file := FileAccess.open(HOSTS_PATH, FileAccess.WRITE)
 if host_file != null:
  host_file.store_string(JSON.stringify(custom_hosts))
 var contestant_file := FileAccess.open(CONTESTANTS_PATH, FileAccess.WRITE)
 if contestant_file != null:
  contestant_file.store_string(JSON.stringify(contestant_avatars))

func load_avatar_data() -> void:
 for entry in [{"path":HOSTS_PATH,"host":true},{"path":CONTESTANTS_PATH,"host":false}]:
  if FileAccess.file_exists(str(entry["path"])):
   var file := FileAccess.open(str(entry["path"]),FileAccess.READ)
   if file != null:
    var parsed = JSON.parse_string(file.get_as_text())
    if parsed is Dictionary:
     if entry["host"]:
      custom_hosts = parsed
     else:
      contestant_avatars = parsed

func show_create_host() -> void:
 phase = "create_host"
 clear_ui()
 draw_studio()
 heading("CREATE A HOST")
 var name_field := LineEdit.new()
 name_field.placeholder_text = "Host name"
 name_field.max_length = 40
 overlay.add_child(name_field)
 var details: Dictionary = {"color":"Blue","skin":"Medium","hair":"Short","hair_color":"Brown","glasses":"No"}
 avatar_options_ui(details)
 label("HOST HUMOUR STYLE")
 var roast_style := OptionButton.new()
 for option in ["Playful","Dry","Cheeky","Savage","Gentle"]:
  roast_style.add_item(option)
 roast_style.item_selected.connect(func(index: int): details["roast_style"] = roast_style.get_item_text(index))
 details["roast_style"] = "Playful"
 overlay.add_child(roast_style)
 action("SAVE HOST AND SELECT", func():
  var name := name_field.text.strip_edges()
  if name.is_empty() or CAST_NAMES.has(name) or custom_hosts.has(name):
   label("Enter a unique host name.")
   return
  custom_hosts[name] = details.duplicate(true)
  save_avatar_data()
  selected_host = name
  select_mode(mode)
 )
 action("BACK TO HOST SELECT",show_host_select)

func show_host_select() -> void:
 phase = "host_select"
 clear_ui()
 draw_studio()
 heading("HOST SELECT")
 label("CURRENT HOST: " + current_host())
 for host_name in ["Bradley Walsh", "Brooke Burns", "Sara Haines"] + custom_hosts.keys():
  var host_choice: String = host_name
  cast_card(host_choice)
  action("SELECT " + host_choice.to_upper(), func():
   selected_host = host_choice
   select_mode(mode)
  )
 action("CREATE A HOST", show_create_host)
 action("BACK TO MAIN MENU", show_menu)
 action("RETURN TO GAME SETUP", func(): select_mode(mode))

func contestant_name(index: int) -> String:
 if index >= 0 and index < contestant_names.size():
  var name := str(contestant_names[index]).strip_edges()
  if not name.is_empty():
   return name
 return "Contestant %d" % (index + 1)

var contestant_creator_index := 0
var contestant_creator_drafts: Array = []

func show_contestant_names() -> void:
 contestant_creator_index = 0
 contestant_creator_drafts.clear()
 var count := 1 if mode == "btc" else int(FORMATS[mode]["players"])
 for i in range(count):
  contestant_creator_drafts.append({"name": contestant_name(i), "details": contestant_avatars.get(contestant_name(i), {"color":"Blue","skin":"Medium","hair":"Short","hair_color":"Brown","glasses":"No"}).duplicate(true)})
 show_contestant_creator_step()

func show_contestant_creator_step() -> void:
 phase = "contestant_names"
 clear_ui()
 draw_studio()
 var count := contestant_creator_drafts.size()
 var index := contestant_creator_index
 heading("CREATE CONTESTANT %d OF %d" % [index + 1, count])
 label("BEAT THE CHASERS · SOLO CONTESTANT" if mode == "btc" else "CUSTOMIZE ONE CONTESTANT AT A TIME")
 label("● ".repeat(index + 1) + "○ ".repeat(count - index - 1))
 var draft: Dictionary = contestant_creator_drafts[index]
 var name_field := LineEdit.new()
 name_field.placeholder_text = "Contestant %d" % (index + 1)
 name_field.text = str(draft["name"])
 name_field.max_length = 32
 name_field.custom_minimum_size = Vector2(0, 54)
 overlay.add_child(name_field)
 var details: Dictionary = draft["details"]
 avatar_options_ui(details)
 if index > 0:
  action("← PREVIOUS CONTESTANT", func():
   draft["name"] = name_field.text.strip_edges()
   contestant_creator_index -= 1
   show_contestant_creator_step()
  )
 var next_button := Button.new()
 next_button.text = "NEXT  ➜" if index < count - 1 else "SAVE CONTESTANT" if count == 1 else "SAVE TEAM"
 next_button.custom_minimum_size = Vector2(0, 72)
 next_button.add_theme_font_size_override("font_size", 29)
 var green := StyleBoxFlat.new()
 green.bg_color = Color("#129b42")
 green.border_color = Color("#d5ffdb")
 green.set_border_width_all(4)
 green.set_corner_radius_all(8)
 green.shadow_color = Color("#063b21")
 green.shadow_size = 6
 next_button.add_theme_stylebox_override("normal", green)
 next_button.add_theme_stylebox_override("hover", green)
 next_button.add_theme_color_override("font_color", Color.WHITE)
 overlay.add_child(next_button)
 next_button.pressed.connect(func():
  var entered := name_field.text.strip_edges()
  draft["name"] = entered if not entered.is_empty() else "Contestant %d" % (index + 1)
  if index < count - 1:
   contestant_creator_index += 1
   show_contestant_creator_step()
  else:
   for i in range(count):
    var entry: Dictionary = contestant_creator_drafts[i]
    contestant_names[i] = str(entry["name"])
    contestant_avatars[contestant_names[i]] = entry["details"].duplicate(true)
   save_avatar_data()
   select_mode(mode)
 )
 action("BACK TO SETUP", func(): select_mode(mode))

func show_revival_studio_select() -> void:
 if not maverick_unlocked:
  show_menu()
  return
 phase = "revival_studio_select"
 clear_ui()
 heading("US REVIVAL · CHOOSE YOUR STUDIO")
 label("ABC STAKES · THREE CONTESTANTS · ALL CHASERS")
 label("The studio changes the look, not the rules or question pool.")
 for studio_id in ["hybrid", "uk", "gsn", "abc", "btc"]:
  var chosen: String = str(studio_id)
  var studio_name: String = {"hybrid":"UK + US HYBRID","uk":"UK CLASSIC","gsn":"GSN","abc":"ABC","btc":"BEAT THE CHASERS SET · THE CHASE UK BRANDING"}[studio_id]
  action(studio_name, func():
   revival_studio = chosen
   select_mode("revival")
  )
 action("BACK TO MAIN MENU",show_menu)

func studio_mode() -> String:
 return revival_studio if mode == "revival" else mode

func select_mode(id: String) -> void:
 if id == "revival" and not maverick_unlocked:
  show_menu()
  return
 stop_menu_theme()
 mode = id
 if selected_host.is_empty():
  selected_host = str(FORMATS[mode]["host"])
 phase = "setup"
 clear_ui()
 draw_studio()
 heading(FORMATS[mode]["title"])
 if mode == "revival":
  label("STUDIO: " + revival_studio.to_upper() + " · ABC RULES AND PRIZES")
  action("CHANGE STUDIO",show_revival_studio_select)
 cast_card(current_host())
 action("HOST SELECT · " + current_host().to_upper(), show_host_select)
 action("CREDITS", show_credits)
 action("NAME CONTESTANTS", show_contestant_names)
 if mode != "btc":
  action("TEAM PLAY: " + ("YOU + AI PARTNERS" if ai_partners_enabled else "MANUAL TEAM") + " · TOGGLE", func():
   ai_partners_enabled = not ai_partners_enabled
   select_mode(mode)
  )
  label("AI PARTNERS CONTROL CONTESTANTS 2–%d AND ANSWER THEIR OWN ROUNDS." % int(FORMATS[mode]["players"]) if ai_partners_enabled else "MANUAL TEAM: YOU CONTROL EVERY CONTESTANT.")
 label("PLAYERS: " + ", ".join(contestant_names.slice(0, 1 if mode == "btc" else int(FORMATS[mode]["players"]))))
 label("CHASER RANDOMLY ASSIGNED · REVEALED AFTER CASH BUILDER")
 action("START THE SHOW", start_intro)
 action("CHASER AI PROFILES AND BEST SUBJECT", chaser_roster_screen)
 if maverick_unlocked:
  action("CREATE A CHASER", show_create_chaser)
 else:
  label("CREATE A CHASER · LOCKED · DEFEAT THE BEAST IN THE FINAL CHASE")
 action("MUSIC SOUND: " + ("8-BIT-STYLE LO-FI" if retro_audio_enabled else "ORIGINAL AUDIO") + " · TOGGLE", toggle_retro_audio)
 action("IMPORT OPENING MUSIC", func(): import_music("intro"))
 action("IMPORT HERE COMES THE CHASER CUE", func(): import_music("chaser-entrance"))
 action("IMPORT CASH BUILDER MUSIC", func(): import_music("cash"))
 action("IMPORT FINAL CHASE MUSIC", func(): import_music("final"))
 if mode == "btc":
  if maverick_unlocked:
   action("MAVERICK: " + ("SHADOW CHASER ENABLED" if btc_include_maverick else "NOT PLAYING"), func():
    btc_include_maverick = not btc_include_maverick
    select_mode(mode)
   )
  else:
   label("MAVERICK LOCKED · DEFEAT THE BEAST IN ANY FINAL CHASE TO UNLOCK.")
  action("IMPORT BTC BATTLE MUSIC", func(): import_music("btc-battle"))
 action("BACK", show_menu)

var chaser_shuffle_bags: Dictionary = {}
var last_random_chasers: Dictionary = {}

func start_intro() -> void:
 var candidates := eligible_chasers()
 if not candidates.is_empty():
  var bag: Array = chaser_shuffle_bags.get(mode, [])
  bag = bag.filter(func(name): return candidates.has(name))
  if bag.is_empty():
   bag = candidates.duplicate()
   bag.shuffle()
   if bag.size() > 1 and bag.back() == last_random_chasers.get(mode, ""):
    var first: Variant = bag[0]
    bag[0] = bag.back()
    bag[bag.size() - 1] = first
  active_chaser = str(bag.pop_back())
  chaser_shuffle_bags[mode] = bag
  last_random_chasers[mode] = active_chaser
 chaser_revealed = false
 current_contestant = 1
 surviving_contestants = 0
 team_bank = 0
 all_caught_special = false
 team_members.clear()
 phase = "intro"
 session_questions.clear()
 intro_step = 0
 show_intro()

func chaser_led_intro(name: String) -> void:
 # Animated in-engine pixel portrait on the table's LED display.
 var screen := PanelContainer.new()
 screen.position = Vector2(456, 244)
 screen.custom_minimum_size = Vector2(368, 208)
 screen.size = Vector2(368, 208)
 screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
 var frame := StyleBoxFlat.new()
 frame.bg_color = Color("#071329")
 frame.border_color = Color("#65c5ff")
 frame.set_border_width_all(5)
 frame.set_corner_radius_all(7)
 frame.shadow_color = Color("#49aaff", 0.6)
 frame.shadow_size = 12
 screen.add_theme_stylebox_override("panel", frame)
 stage.add_child(screen)
 var silhouette := cast_portrait(name, 158)
 silhouette.position = Vector2(105, 8)
 silhouette.modulate = Color("#010713")
 screen.add_child(silhouette)
 var title := Label.new()
 title.text = "MYSTERY CHASER" if name == "Maverick" else name.to_upper()
 title.position = Vector2(10, 171)
 title.size = Vector2(338, 27)
 title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 title.add_theme_font_size_override("font_size", 20)
 title.add_theme_color_override("font_color", Color("#bceaff"))
 screen.add_child(title)
 var reveal := create_tween()
 reveal.tween_interval(0.65)
 reveal.tween_property(silhouette, "modulate", Color.WHITE, 0.85).set_trans(Tween.TRANS_SINE)
 reveal.tween_property(silhouette, "position:x", 118.0, 0.20)
 reveal.tween_property(silhouette, "position:x", 94.0, 0.20)
 reveal.tween_property(silhouette, "position:x", 105.0, 0.20)
 reveal.tween_property(silhouette, "scale", Vector2(1.08, 1.08), 0.22)
 reveal.tween_property(silhouette, "scale", Vector2.ONE, 0.22)

func btc_spotlight_lineup(focused_index: int) -> void:
 var lineup := btc_lineup()
 var strip := HBoxContainer.new()
 strip.alignment = BoxContainer.ALIGNMENT_CENTER
 strip.add_theme_constant_override("separation", 12)
 for i in range(lineup.size()):
  var name := str(lineup[i])
  var panel := PanelContainer.new()
  var style := StyleBoxFlat.new()
  var focused := i == focused_index
  style.bg_color = Color("#39465d") if focused else Color("#080c1b")
  style.border_color = Color("#fff3b0") if focused else Color("#1a2437")
  style.set_border_width_all(4 if focused else 1)
  style.set_corner_radius_all(8)
  panel.add_theme_stylebox_override("panel", style)
  var stack := VBoxContainer.new()
  stack.add_child(cast_portrait(name, 100))
  var tag := Label.new()
  tag.text = name
  tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  tag.add_theme_color_override("font_color", Color.WHITE if focused else Color("#59667d"))
  stack.add_child(tag)
  panel.add_child(stack)
  panel.modulate = Color.WHITE if focused else Color(0.38, 0.38, 0.48)
  strip.add_child(panel)
 overlay.add_child(strip)
 label("SPOTLIGHT ON: " + str(lineup[focused_index]) if focused_index >= 0 and focused_index < lineup.size() else "STUDIO LIGHTS UP")

func btc_chaser_portrait_row(count: int = -1) -> void:
 # Reuse the exact same pixel portrait renderer as The Chase.
 var roster := btc_lineup()
 var visible_count := roster.size() if count < 0 else mini(count, roster.size())
 var row := HBoxContainer.new()
 row.alignment = BoxContainer.ALIGNMENT_CENTER
 row.add_theme_constant_override("separation", 10)
 for i in range(visible_count):
  var name: String = str(roster[i])
  var panel := VBoxContainer.new()
  panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
  var portrait := cast_portrait(name, 92)
  portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
  panel.add_child(portrait)
  var caption := Label.new()
  caption.text = name
  caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
  caption.add_theme_font_size_override("font_size", 16)
  caption.add_theme_color_override("font_color", Color.WHITE)
  panel.add_child(caption)
  row.add_child(panel)
 overlay.add_child(row)

func btc_opening_visual() -> void:
 # Original in-engine pixel-art opening. Adapts to the active Chaser lineup.
 var banner := Label.new()
 banner.text = "BEAT THE CHASERS"
 banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 banner.add_theme_font_size_override("font_size", 34)
 banner.add_theme_color_override("font_color", Color("#f9df91"))
 overlay.add_child(banner)
 var lineup := HBoxContainer.new()
 lineup.alignment = BoxContainer.ALIGNMENT_CENTER
 for i in range(btc_lineup().size()):
  var chaser_name: String = btc_lineup()[i]
  var stack := VBoxContainer.new()
  var portrait := cast_portrait(chaser_name, 100)
  stack.add_child(portrait)
  var tag := Label.new()
  tag.text = chaser_name.split(" ")[0].to_upper()
  tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  tag.add_theme_font_size_override("font_size", 13)
  stack.add_child(tag)
  lineup.add_child(stack)
 overlay.add_child(lineup)

func btc_chaser_introduction(name: String) -> String:
 var nickname := str(CAST_NICKNAMES.get(name, custom_chaser_details.get(name, {}).get("nickname", "the challenger")))
 var bio := str(CHASER_BACKGROUNDS.get(name, custom_chaser_details.get(name, {}).get("bio", ""))).strip_edges()
 if bio.is_empty():
  bio = "A determined quizzer with a passion for general knowledge."
 var introductions := [
  "%s Please welcome %s — %s!" % [bio, name, nickname],
  "Here comes %s, %s! %s" % [name, nickname, bio],
  "Facing our contestant tonight: %s, %s. %s" % [name, nickname, bio]
 ]
 return introductions[rng.randi_range(0, introductions.size() - 1)]

func show_intro() -> void:
 clear_ui()
 draw_studio()
 heading(FORMATS[mode]["title"])
 if mode == "btc":
  if intro_step == 0:
   label("THE C'S ARE SPINNING · 8-BIT OPENING")
   btc_opening_visual()
  elif intro_step == 1:
   label("PLEASE WELCOME " + current_host().to_upper())
   cast_card(current_host())
  elif intro_step == 2:
   label("CONTESTANT ENTRANCE")
  else:
   var lineup := btc_lineup()
   var chaser_index := intro_step - 3
   if chaser_index < lineup.size():
    var name := str(lineup[chaser_index])
    heading("CHASER %d OF %d" % [chaser_index + 1, lineup.size()])
    cast_card(current_host())
    btc_spotlight_lineup(chaser_index)
    label("%s: %s" % [current_host(), btc_chaser_introduction(name)])
    label("The Chaser takes their place on the stage.")
   else:
    heading("THE CHASERS ARE READY!")
    btc_opening_visual()
    label("%s: Five formidable minds. One contestant. Can you beat the Chasers?" % current_host())
 else:
  label("WELCOME TO THE CHASE")
  cast_card(current_host())
  var contestants_word := "three" if mode == "abc" or mode == "revival" else "four"
  var currency_word := "pounds" if mode == "uk" else "dollars"
  var spiel := "These %s people have never met. Can they work as a team and take away thousands of %s? The Chase is On!" % [contestants_word, currency_word]
  match current_host():
   "Brooke Burns":
    spiel = "Welcome to The Chase! Tonight, %s contestants will face one of the toughest quiz minds in the world. Can they build a fortune and outrun the Chaser? Let's find out!" % contestants_word
   "Sara Haines":
    spiel = "Welcome to The Chase! Our %s contestants are teaming up for a chance to win big. Standing between them and the money is a formidable Chaser. Can they beat the odds? The chase is on!" % contestants_word
  label("%s: %s" % [current_host(), spiel])
 if intro_step == 0:
  play_track("intro")
 action("NEXT", next_intro)
 action("SKIP TO CASH BUILDER", begin_cash)

func next_intro() -> void:
 intro_step += 1
 if intro_step >= (4 + btc_lineup().size() if mode == "btc" else 1):
  begin_cash()
 else:
  show_intro()


func reveal_chaser() -> void:
 # The host leads the reveal before the randomly selected Chaser appears.
 reveal_entrance_step = 0
 phase = "chaser_entrance"
 if current_contestant > 1 and chaser_revealed:
  show_chaser_return()
  return
 play_track("chaser-entrance")
 show_chaser_entrance()

func show_chaser_return() -> void:
 phase = "chaser_return"
 clear_ui()
 draw_studio()
 heading("BRING BACK THE CHASER!")
 label("%s: Bring back the Chaser!" % current_host())
 cast_card(active_chaser)
 label("%s returns to face contestant %d." % [active_chaser, current_contestant])
 action("CONTINUE TO OFFERS", show_regular_offers)

func host_roast_style() -> String:
 if custom_hosts.has(current_host()):
  return str(custom_hosts[current_host()].get("roast_style", "Playful"))
 if current_host() == "Brooke Burns":
  return "Dry"
 if current_host() == "Sara Haines":
  return "Cheeky"
 return "Playful"

func chaser_host_roast(name: String) -> String:
 var roasts := {
  "Mark Labbett":["He's a former maths teacher, which explains why nobody wanted to sit next to him at school.","The Beast is here. Don't worry, we've already fed him."],
  "Anne Hegerty":["The Governess has arrived. Even the studio lights are standing up straight.","She marks everyone's homework, whether they've done any or not."],
  "Shaun Wallace":["The Dark Destroyer is here. He's a barrister, so expect a very long argument.","He's won Mastermind, but we're still waiting for him to master smiling."],
  "Paul Sinha":["He's a doctor and a comedian. Let's hope his diagnosis is funnier than his jokes.","The Sinnerman is here, and he's brought a prescription for trouble."],
  "Jenny Ryan":["The Vixen has arrived. She's got the answers and apparently all the hair spray.","She's here to take your money, not your compliments."],
  "Darragh Ennis":["He's a neuroscientist, so perhaps he can explain what's going on inside the Chasers' heads.","The Menace is here. At least that's what he keeps telling us."],
  "Ken Jennings":["He's answered more trivia questions than most people have heard. He still has to put up with me.","The Professor is here. Class dismissed? Not just yet."],
  "James Holzhauer":["He's a professional gambler. His biggest gamble today was agreeing to appear with me.","He likes big wagers, but I wouldn't bet on his sense of humour."],
  "Brad Rutter":["He's won a fortune answering questions. And yet here he is, asking for more.","They call him the Buzzsaw. Let's hope he doesn't cut the show short."],
  "Victoria Groce":["They call her the Queen. Unfortunately, the palace hasn't returned our calls.","The Queen is here. We've rolled out the carpet; she can vacuum it later."],
  "Brandon Blackwell":["He's Lightning Bolt. Hopefully his answers are quicker than his entrance.","A brilliant quizzer, though I'm still waiting for him to find the off switch."],
  "Buzzy Cohen":["He's The Stunner. We'll let the audience be the judge of that.","He's won tournaments, but can he survive this introduction?"]
 }
 var lines: Array = roasts.get(name, [])
 if lines.is_empty():
  var nickname := str(custom_chaser_details.get(name, {}).get("nickname","the Chaser"))
  lines = ["Here's %s, %s. Big reputation, even bigger confidence!" % [name,nickname],"They say %s knows everything. We'll test that theory!" % name]
 var joke := str(lines[rng.randi_range(0,lines.size()-1)])
 match host_roast_style():
  "Dry":
   return "Well, %s. That's quite an entrance. %s" % [name, joke]
  "Cheeky":
   return "Oh, this should be fun! %s" % joke
  "Savage":
   return "I was told to be nice, but here goes: %s" % joke
  "Gentle":
   return "Only teasing, of course. %s" % joke
 return joke

func animate_chaser_tunnel_entrance() -> void:
 # Animate a full-body pixel-art Chaser from the rear tunnel down the runway to the desk.
 reveal_entrance_step = 2
 chaser_revealed = true
 phase = "chaser_entrance"
 clear_ui()
 draw_studio()
 heading("HERE COMES THE CHASER!")
 label("%s: Please welcome %s!" % [current_host(), active_chaser])
 var walker := Node2D.new()
 walker.position = Vector2(640, 290)
 stage.add_child(walker)
 var body := Color("#1c243c")
 var skin := Color("#c58b66")
 var head := Polygon2D.new()
 head.polygon = PackedVector2Array([Vector2(-12,-65), Vector2(12,-65), Vector2(15,-43), Vector2(-15,-43)])
 head.color = skin
 walker.add_child(head)
 var torso := Polygon2D.new()
 torso.polygon = PackedVector2Array([Vector2(-21,-42), Vector2(21,-42), Vector2(25,5), Vector2(-25,5)])
 torso.color = body
 walker.add_child(torso)
 var left_leg := Polygon2D.new()
 left_leg.polygon = PackedVector2Array([Vector2(-20,4), Vector2(-3,4), Vector2(-3,45), Vector2(-20,45)])
 left_leg.color = Color("#101728")
 walker.add_child(left_leg)
 var right_leg := Polygon2D.new()
 right_leg.polygon = PackedVector2Array([Vector2(3,4), Vector2(20,4), Vector2(20,45), Vector2(3,45)])
 right_leg.color = Color("#101728")
 walker.add_child(right_leg)
 var face := cast_portrait(active_chaser, 34)
 face.position = Vector2(-17,-70)
 walker.add_child(face)
 walker.scale = Vector2(0.52,0.52)
 var walk := create_tween()
 walk.set_loops(6)
 walk.tween_property(left_leg, "rotation", 0.24, 0.15)
 walk.parallel().tween_property(right_leg, "rotation", -0.24, 0.15)
 walk.tween_property(left_leg, "rotation", -0.24, 0.15)
 walk.parallel().tween_property(right_leg, "rotation", 0.24, 0.15)
 var travel := create_tween()
 travel.tween_property(walker, "position", Vector2(640, 425), 2.0).set_trans(Tween.TRANS_SINE)
 travel.parallel().tween_property(walker, "scale", Vector2(1.1,1.1), 2.0)
 travel.tween_callback(func():
  walk.kill()
  if phase == "chaser_entrance":
   show_chaser_entrance()
 )


func show_chaser_entrance() -> void:
 phase = "chaser_entrance"
 clear_ui()
 draw_studio()
 if reveal_entrance_step == 0:
  heading("THE HOST RETURNS TO THE STAGE")
  cast_card(current_host())
  label("%s welcomes %s back to the studio." % [current_host(), contestant_name(current_contestant - 1)])
  label("%s: You've put %s on the table. Not bad at all!" % [current_host(), format_cash(cash_winnings)])
  label("%s: But can you keep it? That depends on who comes down those stairs." % current_host())
  label("%s: Audience, I think it's time to meet our Chaser!" % current_host())
  # Broadcast cue: automatically advance after the host finishes the introduction.
  get_tree().create_timer(4.0).timeout.connect(func():
   if phase == "chaser_entrance" and reveal_entrance_step == 0:
    reveal_entrance_step = 1
    show_chaser_entrance()
  )
 elif reveal_entrance_step == 1:
  heading("HERE COMES THE CHASER!")
  chaser_led_intro(active_chaser)
  cast_card(current_host())
  label("%s: Contestant, this is the moment you've been waiting for." % current_host())
  label("%s: %s" % [current_host(), chaser_host_roast(active_chaser)])
  label("%s: Please welcome your Chaser..." % current_host())
  label("%s: %s" % [current_host(), btc_chaser_introduction(active_chaser)])
  label("The studio lights dim. The Chaser's entrance music begins.")
  action("CHASER ENTERS THROUGH THE TUNNEL", animate_chaser_tunnel_entrance)
 else:
  heading("THE CHASER HAS ARRIVED!")
  cast_card(active_chaser)
  label("%s · %s" % [active_chaser, str(CAST_NICKNAMES.get(active_chaser, custom_chaser_details.get(active_chaser, {}).get("nickname", "THE CHASER")))])
  label("%s: %s, meet %s. How are you feeling?" % [current_host(), contestant_name(current_contestant - 1), active_chaser])
  label("%s: I'm here to catch contestants, not make friends." % active_chaser)
  label("%s: Well, let's see whether you can back that up!" % current_host())
  action("CONTINUE TO OFFERS", show_regular_offers)

func begin_head_to_head() -> void:
 phase = "head_to_head"
 if imported_tracks.has(mode + ":head"):
  play_track("head")
 head_chaser_step = 0
 head_question = 0
 last_chaser_result = ""
 if prepare_question():
  show_head_to_head()
 else:
  show_question_exhausted()

func show_head_to_head() -> void:
 clear_ui()
 draw_studio()
 heading("THE HEAD-TO-HEAD")
 cast_card(active_chaser)
 label("TO GET HOME: %d MORE CORRECT   |   CHASER: %d STEPS" % [maxi(0, 6 - head_player_step), head_chaser_step])
 label("GREEN ARROW: CONTESTANT    RED ARROW: CHASER")
 action("WATCH THE CHASER LOUNGE", show_chaser_lounge)
 if last_chaser_result != "":
  label(last_chaser_result)
 if head_player_step >= 6:
  heading("YOU MADE IT HOME!")
  action("CONTINUE", func(): complete_contestant(true))
  action("BACK TO SETUP", func(): select_mode(mode))
  return
 if head_chaser_step >= head_player_step:
  heading("THE CHASER HAS CAUGHT YOU")
  action("CONTINUE", func(): complete_contestant(false))
  return
 var q: Array = current_question
 if question_warning != "":
  label(question_warning)
 if is_ai_contestant():
  label("AI PARTNER %s IS ANSWERING..." % contestant_name(current_contestant - 1))
  schedule_ai_head()
 else:
  lower_third_question(q, answer_head)

func chaser_answer_comment(question: Array) -> String:
 # Optional, non-scoring banter only for facts we can explain reliably.
 if question.size() < 3 or rng.randf() > 0.40:
  return ""
 var prompt := str(question[0]).to_lower()
 var fact := ""
 if "red planet" in prompt:
  fact = "Mars gets its reddish appearance from iron oxide on its surface."
 elif "hexagon" in prompt:
  fact = "Hexa means six. You see hexagons in honeycomb patterns."
 elif "capital of france" in prompt:
  fact = "Paris has been France's political centre for centuries."
 elif "chemical symbol o" in prompt:
  fact = "O is oxygen. The symbol comes from the element's English name."
 elif "ocean borders california" in prompt:
  fact = "The Pacific is the world's largest ocean."
 elif "minutes are in one hour" in prompt:
  fact = "Sixty comes from an ancient base-60 counting tradition."
 elif "12 multiplied by 8" in prompt:
  fact = "Twelve times eight is ninety-six. Breaking it into ten eights and two eights helps."
 if fact.is_empty():
  return ""
 return "%s: %s" % [active_chaser, fact]

func answer_head(index: int) -> void:
 var q: Array = current_question
 play_answer_sting(index == int(q[2]))
 phase = "head_to_head_reveal"
 clear_ui()
 draw_studio()
 heading("THE ANSWER")
 lower_third_question(q, Callable(), true, index)
 label("METALLIC BLUE = CORRECT ANSWER · METALLIC RED = WRONG ANSWER")
 var comment := chaser_answer_comment(q)
 if not comment.is_empty():
  cast_card(active_chaser)
  label(comment)
 # Keep the answer reveal visible briefly, then advance automatically.
 get_tree().create_timer(1.4).timeout.connect(func():
  if phase == "head_to_head_reveal":
   resolve_head_answer(index)
 )
 
func resolve_head_answer(index: int) -> void:
 var q: Array = current_question
 phase = "head_to_head"
 last_chaser_result = ""
 if index == q[2]:
  head_player_step += 1
 else:
  last_chaser_result = "YOU ANSWERED INCORRECTLY. YOUR POSITION DOES NOT MOVE."
 # Chaser performance is determined by the selected AI profile.
 if chaser_answers_correctly(current_question_category()):
  head_chaser_step += 1
  last_chaser_result += " THE CHASER MOVES ONE STEP."
 else:
  last_chaser_result += " THE CHASER GOT IT WRONG AND STAYS PUT."
 head_question += 1
 if head_player_step >= 6 or head_chaser_step >= head_player_step:
  show_head_to_head()
 elif prepare_question():
  show_head_to_head()
 else:
  show_question_exhausted()


func complete_contestant(survived: bool) -> void:
 music.stop()
 if survived:
  surviving_contestants += 1
  team_bank += selected_head_offer
  team_members.append(contestant_name(current_contestant - 1))
 current_contestant += 1
 if current_contestant <= int(FORMATS[mode]["players"]):
  show_next_contestant()
 elif surviving_contestants == 0:
  show_all_caught_special()
 else:
  begin_final_chase()

func show_next_contestant() -> void:
 phase = "next_contestant"
 clear_ui()
 draw_studio()
 heading("NEXT CONTESTANT")
 label("%d OF %d CONTESTANTS COMPLETED" % [current_contestant - 1, int(FORMATS[mode]["players"])])
 label("%d THROUGH · TEAM BANK: %s" % [surviving_contestants, format_cash(team_bank)])
 label("%s, STEP UP TO THE CASH BUILDER!" % contestant_name(current_contestant - 1))
 if is_ai_contestant():
  label("YOUR AI TEAMMATE IS STEPPING UP...")
  get_tree().create_timer(1.8).timeout.connect(func():
   if phase == "next_contestant" and is_ai_contestant():
    begin_cash()
  )
 else:
  action("START CASH BUILDER", begin_cash)

func show_all_caught_special() -> void:
 phase = "all_caught"
 clear_ui()
 draw_studio()
 heading("ALL CONTESTANTS CAUGHT!")
 label("ONE CONTESTANT RETURNS FOR A CONSOLATION FINAL CHASE.")
 var consolation := 30000 if mode == "abc" else 4000
 label("TOTAL PRIZE: %s · SPLIT BETWEEN ALL %d ORIGINAL CONTESTANTS" % [format_cash(consolation), int(FORMATS[mode]["players"])])
 action("PLAY CONSOLATION FINAL CHASE", func():
  all_caught_special = true
  surviving_contestants = 1
  team_bank = consolation
  team_members = [contestant_name(0)]
  begin_final_chase()
 )
 action("BACK TO SETUP", func(): select_mode(mode))

func prepare_final_question() -> bool:
 var set_name: String = final_team_set if final_stage == "team" else final_chaser_set
 if not final_question_sets.has(set_name):
  return false
 var questions: Array = final_question_sets[set_name]
 var position: int = int(final_set_positions.get(set_name, 0))
 if position >= questions.size():
  return false
 current_question = questions[position]
 final_set_positions[set_name] = position + 1
 return true

func choose_final_question_set(choice: String) -> void:
 final_team_set = choice
 final_chaser_set = "B" if choice == "A" else "A"
 final_stage = "team"
 phase = "final_chase"
 final_seconds_left = 120
 final_message = "CONTESTANTS: SET %s · CHASER: SET %s. TWO MINUTES ON THE CLOCK." % [final_team_set, final_chaser_set]
 play_track("final")
 clock.start()
 if prepare_final_question():
  show_final_chase()
 else:
  show_question_exhausted()

func show_final_set_selection() -> void:
 phase = "final_set_select"
 clear_ui()
 draw_studio()
 heading("THE FINAL CHASE · CHOOSE YOUR QUESTION SET")
 label("%s: You've made it to the Final Chase. Now it's time to choose." % current_host())
 label("%s: Set A or Set B? Whichever you don't pick goes to the Chaser." % current_host())
 label("THE SURVIVING TEAM CHOOSES FIRST. THE CHASER GETS THE OTHER SET.")
 label("QUESTIONS ARE SECRET UNTIL THE ROUND BEGINS.")
 label("TEAM: " + ", ".join(team_members))
 action("CHOOSE SET A", func(): choose_final_question_set("A"))
 action("CHOOSE SET B", func(): choose_final_question_set("B"))

func begin_final_chase() -> void:
 phase = "final_set_select"
 final_stage = "team"
 final_team_score = clampi(surviving_contestants, 1, int(FORMATS[mode]["players"]))
 final_chaser_score = 0
 final_questions_asked = 0
 final_seconds_left = 120
 final_buzzer = -1
 final_question_sets = {"A": [], "B": []}
 final_set_positions = {"A": 0, "B": 0}
 final_team_set = ""
 final_chaser_set = ""
 # Reserve two non-overlapping question decks before revealing either set.
 for i in range(FINAL_TEAM_QUESTIONS + FINAL_CHASER_QUESTIONS):
  var question_a := next_unique_question()
  var question_b := next_unique_question()
  if question_a.is_empty() or question_b.is_empty():
   show_question_exhausted()
   return
  final_question_sets["A"].append(question_a)
  final_question_sets["B"].append(question_b)
 show_final_set_selection()

func begin_chaser_final_round() -> void:
 clock.stop()
 final_stage = "chaser"
 final_seconds_left = 120
 final_questions_asked = 0
 final_message = "THE CHASER HAS TWO MINUTES. INCORRECT ANSWERS GIVE THE TEAM A PUSHBACK."
 if prepare_final_question():
  clock.start()
  show_final_chase()
 else:
  show_question_exhausted()

func finish_final_round() -> void:
 clock.stop()
 final_stage = "finished"
 show_final_chase()

func show_final_chase() -> void:
 phase = "final_chase"
 clear_ui()
 draw_studio()
 heading("THE FINAL CHASE")
 cast_card(active_chaser)
 label("SCORE DISPLAYED ON THE BLUE LED BOARD · TEAM TARGET %d" % final_team_score)
 if final_stage == "team" and final_questions_asked == 0:
  label("%s: Two minutes on the clock. Your time starts now!" % current_host())
 elif final_stage == "chaser" and final_questions_asked == 0:
  label("%s: Chaser, your time starts now. Good luck!" % current_host())
 label("CONTESTANTS: SET %s   ·   CHASER: SET %s" % [final_team_set, final_chaser_set])
 if final_stage != "finished":
  label("TIME REMAINING: %d:%02d" % [final_seconds_left / 60, final_seconds_left % 60])
 label(final_message)
 if final_stage == "finished":
  var won := final_chaser_score < final_team_score
  heading("THE TEAM WINS!" if won else "THE CHASER WINS!")
  if won:
   if unlock_maverick_if_earned():
    heading("SECRET CHASER UNLOCKED: MAVERICK!")
    label("THE SHADOW CHASER IS NOW AVAILABLE IN THE CHASE AND BTC.")
   var shares := int(FORMATS[mode]["players"]) if all_caught_special else surviving_contestants
   label("PRIZE: %s · %s EACH" % [format_cash(team_bank), format_cash(team_bank / maxi(1, shares))])
  action("BACK TO SETUP", func(): select_mode(mode))
  return
 if final_stage == "team" and final_seconds_left <= 0:
  clock.stop()
  heading("TIME UP! THE TEAM'S ROUND IS COMPLETE.")
  action("START CHASER'S TWO-MINUTE ROUND", begin_chaser_final_round)
  return
 if final_stage != "team" and final_seconds_left <= 0:
  finish_final_round()
  return
 if final_stage == "chaser" and final_chaser_score >= final_team_score:
  finish_final_round()
  return
 if final_stage == "team":
  label("TEAM ROUND · QUESTION %d · %d SURVIVORS" % [final_questions_asked + 1, surviving_contestants])
  chase_question_bar(str(current_question[0]))
  if final_buzzer < 0:
   if ai_partners_enabled and surviving_contestants > 1:
    action("YOU · BUZZ IN", func(): final_buzz(0))
    label("YOUR AI PARTNERS CAN ALSO BUZZ IN.")
    var question_number := final_questions_asked
    get_tree().create_timer(rng.randf_range(1.5, 3.2)).timeout.connect(func():
     if phase == "final_chase" and final_stage == "team" and final_buzzer < 0 and final_questions_asked == question_number and final_seconds_left > 0:
      final_buzz(rng.randi_range(1, surviving_contestants - 1))
    )
   else:
    for i in range(surviving_contestants):
     var contestant_id := i
     action("CONTESTANT %d · BUZZ IN" % (i + 1), func(): final_buzz(contestant_id))
  else:
   label("CONTESTANT %d BUZZED FIRST" % (final_buzzer + 1))
   if ai_partners_enabled and final_buzzer > 0:
    var buzzer_id := final_buzzer
    var question_number := final_questions_asked
    label("AI PARTNER IS ANSWERING...")
    get_tree().create_timer(1.6).timeout.connect(func():
     if phase == "final_chase" and final_stage == "team" and final_buzzer == buzzer_id and final_questions_asked == question_number and final_seconds_left > 0:
      resolve_final_team_answer(ai_answer_index(), false)
    )
   else:
    final_answer_buttons(false)
 elif final_stage == "pushback":
  label("PUSHBACK OPPORTUNITY — TEAM CONFERS")
  chase_question_bar(str(current_question[0]))
  final_answer_buttons(true)
 else:
  label("CHASER ROUND · QUESTION %d" % (final_questions_asked + 1))
  chase_question_bar(str(current_question[0]))
  action("CHASER ANSWERS", resolve_final_chaser)

func final_buzz(contestant_id: int) -> void:
 if final_stage != "team" or final_buzzer >= 0 or final_seconds_left <= 0:
  return
 final_buzzer = contestant_id
 show_final_chase()

func final_answer_buttons(pushback: bool) -> void:
 lower_third_question(current_question, func(answer_id: int): resolve_final_team_answer(answer_id, pushback))

func resolve_final_team_answer(answer_id: int, pushback: bool) -> void:
 if final_seconds_left <= 0:
  return
 var correct := answer_id == int(current_question[2])
 play_answer_sting(correct)
 if pushback:
  if correct:
   if final_chaser_score <= 0:
    final_team_score += 1
    final_message = "CORRECT PUSHBACK AT ZERO! THE TEAM TARGET INCREASES BY ONE."
   else:
    final_chaser_score -= 1
    final_message = "CORRECT PUSHBACK! THE CHASER MOVES BACK ONE."
  else:
   final_message = "PUSHBACK MISSED. THE CHASER STAYS PUT."
  final_stage = "chaser"
 else:
  if correct:
   final_team_score += 1
   final_message = "CONTESTANT %d CORRECT! TEAM SCORES." % (final_buzzer + 1)
  else:
   final_message = "INCORRECT. NO POINT FOR THE TEAM."
  final_buzzer = -1
 final_questions_asked += 1
 if final_seconds_left <= 0:
  show_final_chase()
 elif prepare_final_question():
  show_final_chase()
 else:
  show_question_exhausted()

func resolve_final_chaser() -> void:
 if final_stage != "chaser" or final_seconds_left <= 0:
  return
 if chaser_answers_correctly(current_question_category(), profile_for(active_chaser), "final_chase"):
  final_chaser_score += 1
  final_questions_asked += 1
  final_message = "CHASER CORRECT — ONE STEP CLOSER."
  if final_chaser_score >= final_team_score:
   finish_final_round()
  elif prepare_final_question():
   show_final_chase()
  else:
   show_question_exhausted()
 else:
  final_stage = "pushback"
  final_message = "CHASER WRONG! TEAM CAN PUSH BACK."
  show_final_chase()

func cash_value() -> int:
 return 10000 if mode == "abc" or mode == "revival" else 5000 if mode == "gsn" else 1000

func format_cash(amount: int) -> String:
 var symbol := "$" if mode == "abc" or mode == "gsn" or mode == "revival" else "£"
 var digits := str(amount)
 var grouped := ""
 while digits.length() > 3:
  grouped = "," + digits.substr(digits.length() - 3, 3) + grouped
  digits = digits.substr(0, digits.length() - 3)
 return symbol + digits + grouped

func begin_cash() -> void:
 phase = "cash"
 question_index = 0
 cash_correct = 0
 cash_winnings = 0
 seconds_left = 60
 play_track("cash")
 if mode != "btc":
  clock.start()
 if prepare_question():
  show_question()
 else:
  show_question_exhausted()

func cash_builder_scoreboard() -> void:
 # Classic Chase-style broadcast score: royal-blue cash box and teal clock box.
 var scoreboard := HBoxContainer.new()
 scoreboard.alignment = BoxContainer.ALIGNMENT_CENTER
 scoreboard.add_theme_constant_override("separation", 0)
 scoreboard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
 for part in ["money", "clock"]:
  var panel := PanelContainer.new()
  panel.custom_minimum_size = Vector2(290, 94) if part == "money" else Vector2(160, 94)
  var style := StyleBoxFlat.new()
  # Layered metallic gradient: cool highlights, deep edges and a reflective band.
  style.bg_color = Color("#07316f") if part == "money" else Color("#075c66")
  var gradient := Gradient.new()
  gradient.set_color(0, Color("#061c4d") if part == "money" else Color("#06454f"))
  gradient.add_point(0.17, Color("#287fcb") if part == "money" else Color("#29c7ce"))
  gradient.add_point(0.34, Color("#6cb8ec") if part == "money" else Color("#7ce5e5"))
  gradient.add_point(0.43, Color("#16569c") if part == "money" else Color("#159ca8"))
  gradient.add_point(0.73, Color("#0a3678") if part == "money" else Color("#09616e"))
  gradient.set_color(gradient.get_point_count() - 1, Color("#041b45") if part == "money" else Color("#043d49"))
  var texture := GradientTexture2D.new()
  texture.gradient = gradient
  texture.fill_from = Vector2(0.5, 0)
  texture.fill_to = Vector2(0.5, 1)
  var metallic := TextureRect.new()
  metallic.texture = texture
  metallic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  metallic.stretch_mode = TextureRect.STRETCH_SCALE
  metallic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  metallic.mouse_filter = Control.MOUSE_FILTER_IGNORE
  panel.add_child(metallic)
  style.border_color = Color("#e9f6ff")
  style.set_border_width_all(2)
  style.content_margin_left = 15
  style.content_margin_right = 15
  style.content_margin_top = 8
  style.content_margin_bottom = 8
  panel.add_theme_stylebox_override("panel", style)
  var stack := VBoxContainer.new()
  stack.alignment = BoxContainer.ALIGNMENT_CENTER
  panel.add_child(stack)
  panel.move_child(metallic, 0)
  var caption := Label.new()
  caption.text = "CASH BUILDER" if part == "money" else "TIME LEFT"
  caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  caption.add_theme_font_size_override("font_size", 16)
  caption.add_theme_color_override("font_color", Color.WHITE)
  stack.add_child(caption)
  var value := Label.new()
  value.text = format_cash(cash_winnings) if part == "money" else "%d:%02d" % [seconds_left / 60, seconds_left % 60]
  value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  value.add_theme_font_size_override("font_size", 37)
  value.add_theme_color_override("font_color", Color.WHITE)
  value.add_theme_color_override("font_shadow_color", Color("#06223b"))
  value.add_theme_constant_override("shadow_offset_x", 2)
  value.add_theme_constant_override("shadow_offset_y", 2)
  stack.add_child(value)
  scoreboard.add_child(panel)
 overlay.add_child(scoreboard)

func show_question() -> void:
 clear_ui()
 draw_studio()
 heading("CASH BUILDER")
 if mode == "btc":
  label("QUESTION %d OF 5" % (question_index + 1))
  label("CASH BUILDER TOTAL: %s" % format_cash(cash_winnings))
 else:
  cash_builder_scoreboard()
 if mode != "btc":
  label("%s · PLAYER %d OF %d · TEAM BANK: %s" % [contestant_name(current_contestant - 1), current_contestant, int(FORMATS[mode]["players"]), format_cash(team_bank)])
 var q: Array = current_question
 if question_warning != "":
  label(question_warning)
 if is_ai_contestant():
  label("AI PARTNER %s IS ANSWERING..." % contestant_name(current_contestant - 1))
  schedule_ai_cash()
 else:
  lower_third_question(q, answer)
 action("MAIN MENU", show_menu)

# Original electronic answer stings, synthesized locally (no licensed show audio).
func play_answer_sting(correct: bool) -> void:
 var rate := 22050
 var duration := 0.28 if correct else 0.34
 var frames := int(rate * duration)
 var data := PackedByteArray()
 data.resize(frames * 2)
 for i in range(frames):
  var t := float(i) / rate
  var envelope := pow(1.0 - float(i) / frames, 1.7)
  var frequency := (880.0 if t < 0.11 else 1174.66) if correct else (392.0 if t < 0.15 else 261.63)
  var sample := sin(TAU * frequency * t) * 0.35 + sin(TAU * frequency * 2.0 * t) * 0.08
  var value := int(clampf(sample * envelope, -1.0, 1.0) * 32767.0)
  if value < 0:
   value += 65536
  data[i * 2] = value & 255
  data[i * 2 + 1] = (value >> 8) & 255
 var wav := AudioStreamWAV.new()
 wav.format = AudioStreamWAV.FORMAT_16_BITS
 wav.mix_rate = rate
 wav.stereo = false
 wav.data = data
 var player := AudioStreamPlayer.new()
 player.stream = wav
 add_child(player)
 player.play()
 player.finished.connect(player.queue_free)

func answer(index: int) -> void:
 var q: Array = current_question
 play_answer_sting(index == int(q[2]))
 if mode == "btc" and index != int(q[2]):
  if question_index == 0:
   btc_first_question_loss()
  else:
   finish_cash()
  return
 if index == q[2]:
  cash_correct += 1
  cash_winnings += cash_value()
 question_index += 1
 if (mode == "btc" and question_index >= 5) or (mode != "btc" and seconds_left <= 0):
  finish_cash()
 else:
  if prepare_question():
   show_question()
  else:
   show_question_exhausted()

func _on_tick() -> void:
 if phase == "btc_battle":
  if btc_battle_over:
   clock.stop()
   return
  if btc_turn == "player":
   btc_player_seconds = maxi(0, btc_player_seconds - 1)
  else:
   btc_chaser_seconds = maxi(0, btc_chaser_seconds - 1)
  if btc_player_seconds <= 0 or btc_chaser_seconds <= 0:
   btc_battle_over = true
   clock.stop()
  show_btc_battle()
  return
 if phase == "final_chase":
  if final_stage == "finished":
   clock.stop()
   return
  final_seconds_left = maxi(0, final_seconds_left - 1)
  if final_seconds_left == 0:
   clock.stop()
  show_final_chase()
  return
 if phase != "cash":
  return
 seconds_left -= 1
 if seconds_left <= 5:
  music.volume_db = linear_to_db(maxf(0.001, float(seconds_left) / 5.0))
 if seconds_left <= 0:
  finish_cash()
 else:
  show_question()

func btc_first_question_loss() -> void:
 clock.stop()
 music.stop()
 phase = "btc_first_question_loss"
 clear_ui()
 draw_studio()
 heading("BEAT THE CHASERS · GAME OVER")
 label("FIRST CASH BUILDER QUESTION INCORRECT.")
 label("NO MONEY WON · NO CHASER OFFERS")
 action("BACK TO MAIN MENU", show_menu)
 action("PLAY AGAIN", func(): select_mode("btc"))

func finish_cash() -> void:
 clock.stop()
 music.stop()
 phase = "cash_result"
 clear_ui()
 draw_studio()
 heading("CASH BUILDER COMPLETE")
 label("%d CORRECT ANSWERS" % cash_correct)
 label("TOTAL: %s" % format_cash(cash_winnings))
 label("The next round is ready." if mode != "btc" else "The Chasers are preparing their offers.")
 if mode == "btc":
  begin_btc_offers()
 else:
  # The reveal is a timed broadcast cue, never a manual menu choice.
  get_tree().create_timer(2.5).timeout.connect(func():
   if phase == "cash_result" and mode != "btc":
    reveal_chaser()
  )

func begin_btc_offers() -> void:
 phase = "btc_offers"
 btc_revealed = 2
 btc_offers.clear()
 # Each subsequent Chaser adds a new offer. All offers are displayed before selection.
 for n in range(2, btc_lineup().size() + 1):
  btc_offers.append({"chasers": n, "money": offer_round((cash_winnings + (n - 1) * 10000) * offer_factor()), "clock": clampi(60 - n * 5 - int(round((float(profile_for(btc_lineup()[n - 1]).get("btc_time_aggression", 55)) - 50.0) / 10.0)), 20, 60)})
 if cash_correct == 5:
  var regular_five: Dictionary = btc_offers[btc_offers.size() - 1]
  var super_amount := maxi(int(regular_five["money"]) + 50000, offer_round(float(regular_five["money"]) * 1.5))
  btc_offers.append({"chasers": btc_lineup().size(), "money": super_amount, "clock": int(regular_five["clock"]), "super": true})
 show_btc_offers()

func show_btc_offers() -> void:
 clear_ui()
 draw_studio()
 heading("BEAT THE CHASERS · THE OFFERS")
 btc_chaser_portrait_row(btc_revealed)
 cast_card(btc_lineup()[btc_revealed - 1])
 label("%d CHASERS REVEALED" % btc_revealed)
 for i in range(btc_revealed):
  label(btc_lineup()[i])
 var current: Dictionary = btc_offers[btc_revealed - 2]
 label("%s OFFERS: £%d · CHASERS GET %d SECONDS" % [btc_lineup()[btc_revealed - 1], current["money"], current["clock"]])
 if btc_revealed < btc_lineup().size():
  action("REVEAL NEXT CHASER AND OFFER", func():
   btc_revealed += 1
   show_btc_offers()
  )
 else:
  action("VIEW ALL OFFERS", show_btc_selection)

func show_btc_selection() -> void:
 phase = "btc_selection"
 clear_ui()
 draw_studio()
 heading("NOW CHOOSE YOUR OFFER")
 btc_chaser_portrait_row()
 label("All Chasers and their offers have been revealed.")
 if cash_correct == 5:
  label("PERFECT CASH BUILDER! SUPER OFFER UNLOCKED: ALL AVAILABLE CHASERS FOR A HIGHER PRIZE.")
 for offer in btc_offers:
  var selected: Dictionary = offer
  action(("%s · " % ("SUPER OFFER" if selected.get("super", false) else "STANDARD OFFER")) + ("%d CHASERS · £%d · %d SECONDS" % [selected["chasers"], selected["money"], selected["clock"]]), func(): choose_btc_offer(selected))

func choose_btc_offer(offer: Dictionary) -> void:
 btc_selected_offer = offer.duplicate()
 btc_player_seconds = 60
 btc_chaser_seconds = int(offer["clock"])
 btc_turn = "player"
 btc_buzzed_chaser = -1
 btc_battle_over = false
 btc_battle_message = "Your turn. A correct answer switches the clock to the Chasers."
 play_track("btc-battle")
 clock.start()
 if prepare_question():
  show_btc_battle()
 else:
  show_question_exhausted()

func show_btc_battle() -> void:
 phase = "btc_battle"
 clear_ui()
 draw_studio()
 heading("BEAT THE CHASERS · FACE THE CHASERS")
 btc_chaser_portrait_row(int(btc_selected_offer.get("chasers", 2)))
 label("CONTESTANT: %d SEC     CHASERS: %d SEC" % [btc_player_seconds, btc_chaser_seconds])
 label("%d CHASERS ON STAGE · %d COMPETING" % [btc_lineup().size(), int(btc_selected_offer.get("chasers", 2))])
 label(btc_battle_message)
 if btc_battle_over:
  clock.stop()
  music.stop()
  heading("YOU BEAT THE CHASERS!" if btc_chaser_seconds <= 0 else "THE CHASERS WIN!")
  action("BACK TO SETUP", func(): select_mode(mode))
  return
 label("TURN: " + ("CONTESTANT" if btc_turn == "player" else "CHASERS"))
 chase_question_bar(str(current_question[0]))
 if btc_turn == "player":
  lower_third_question(current_question, func(answer_id: int): btc_player_answer(answer_id))
 else:
  if btc_buzzed_chaser < 0:
   label("ONE CHASER BUZZES IN TO ANSWER.")
   for i in range(int(btc_selected_offer["chasers"])):
    var chaser_id := i
    action(btc_lineup()[i] + " · BUZZ IN", func(): btc_chaser_buzz(chaser_id))
  else:
   label(btc_lineup()[btc_buzzed_chaser].to_upper() + " HAS BUZZED IN.")
   action("ANSWER QUESTION", btc_chaser_answer)

func btc_next_question() -> void:
 if btc_player_seconds <= 0 or btc_chaser_seconds <= 0:
  btc_battle_over = true
  clock.stop()
  show_btc_battle()
 elif prepare_question():
  show_btc_battle()
 else:
  show_question_exhausted()

func btc_player_answer(answer_id: int) -> void:
 if btc_turn != "player" or btc_battle_over:
  return
 if answer_id == int(current_question[2]):
  btc_turn = "chasers"
  btc_battle_message = "CORRECT! CHASERS' CLOCK IS ACTIVE."
 else:
  btc_battle_message = "INCORRECT. CONTESTANT CONTINUES."
 btc_next_question()

func btc_chaser_buzz(chaser_id: int) -> void:
 if btc_turn != "chasers" or btc_buzzed_chaser >= 0 or btc_battle_over:
  return
 if chaser_id < 0 or chaser_id >= int(btc_selected_offer["chasers"]):
  return
 btc_buzzed_chaser = chaser_id
 show_btc_battle()

func btc_chaser_answer() -> void:
 if btc_turn != "chasers" or btc_buzzed_chaser < 0 or btc_battle_over:
  return
 var name: String = btc_lineup()[btc_buzzed_chaser]
 if chaser_answers_correctly(current_question_category(), profile_for(name), "btc"):
  btc_turn = "player"
  btc_battle_message = name + " ANSWERED CORRECTLY. CONTESTANT'S TURN."
 else:
  btc_battle_message = name + " ANSWERED INCORRECTLY. CHASERS CONTINUE."
 btc_buzzed_chaser = -1
 btc_next_question()


func music_save_path(slot: String, for_mode: String) -> String:
 return "user://chase_audio_%s_%s.mp3" % [for_mode, slot]

func load_personal_music_pack() -> void:
 # Optional personal-only ZIP beside the executable; never stored in public repo.
 var zip_path := OS.get_executable_path().get_base_dir().path_join("TheChase-Personal-Music-Pack.zip")
 if not FileAccess.file_exists(zip_path):
  return
 var reader := ZIPReader.new()
 if reader.open(zip_path) != OK:
  push_warning("Could not open personal music pack.")
  return
 var paths := {
  "btc:intro": "btc/intro.mp3",
  "uk:intro": "uk/intro.mp3",
  "uk:preshow": "uk/preshow.mp3",
  "uk:cash": "uk/cash.mp3",
  "uk:final": "uk/final.mp3",
  "uk:head": "uk/head.mp3",
  "gsn:final": "gsn/final.mp3"
 }
 for key in paths:
  var entry: String = paths[key]
  if not reader.file_exists(entry):
   continue
  var data := reader.read_file(entry)
  if data.is_empty():
   continue
  var track := AudioStreamMP3.new()
  track.data = data
  track.loop = true
  imported_tracks[key] = track
 reader.close()

func restore_music_imports() -> void:
 for format_id in FORMATS:
  for slot in ["intro", "chaser-entrance", "cash", "final", "btc-battle"]:
   var path := music_save_path(slot, str(format_id))
   if FileAccess.file_exists(path):
    var loaded := AudioStreamMP3.load_from_file(path)
    if loaded != null:
     loaded.loop = true
     imported_tracks[str(format_id) + ":" + slot] = loaded

var retro_audio_enabled := false
var retro_audio_bus := -1

func setup_retro_audio() -> void:
 AudioServer.add_bus()
 retro_audio_bus = AudioServer.bus_count - 1
 AudioServer.set_bus_name(retro_audio_bus, "ChaseRetroMusic")
 AudioServer.set_bus_send(retro_audio_bus, "Master")
 var crusher := AudioEffectDistortion.new()
 crusher.mode = AudioEffectDistortion.MODE_LOFI
 crusher.pre_gain = 0.0
 crusher.drive = 0.55
 crusher.post_gain = -2.0
 AudioServer.add_bus_effect(retro_audio_bus, crusher)
 music.bus = "ChaseRetroMusic"
 AudioServer.set_bus_effect_enabled(retro_audio_bus, 0, retro_audio_enabled)

func toggle_retro_audio() -> void:
 retro_audio_enabled = not retro_audio_enabled
 if retro_audio_bus >= 0:
  AudioServer.set_bus_effect_enabled(retro_audio_bus, 0, retro_audio_enabled)
 select_mode(mode)

func import_music(slot: String) -> void:
 music_slot = slot
 file_dialog.popup_centered_ratio(0.7)

func _on_music_file(path: String) -> void:
 if music_slot == "menu-theme":
  if path.get_extension().to_lower() != "mp3":
   label("Please select an MP3 for the menu theme.")
   return
  var source := FileAccess.open(path, FileAccess.READ)
  if source == null:
   label("Unable to read the selected MP3.")
   return
  var data := source.get_buffer(source.get_length())
  var target := FileAccess.open(MENU_MUSIC_PATH, FileAccess.WRITE)
  if target == null:
   label("Unable to save the menu music.")
   return
  target.store_buffer(data)
  target.close()
  var custom_stream := AudioStreamMP3.load_from_file(MENU_MUSIC_PATH)
  if custom_stream == null:
   label("Unable to decode the selected MP3.")
   return
  custom_stream.loop = true
  menu_theme_player.stop()
  menu_theme_player.stream = custom_stream
  menu_theme_player.play()
  show_menu()
  return
 var ext := path.get_extension().to_lower()
 var stream: AudioStream
 if ext == "mp3":
  stream = AudioStreamMP3.load_from_file(path)
 elif ext == "ogg":
  stream = AudioStreamOggVorbis.load_from_file(path)
 elif ext == "wav":
  stream = AudioStreamWAV.load_from_file(path)
 if stream != null:
  if ext == "mp3":
   var source := FileAccess.open(path, FileAccess.READ)
   if source != null:
    var target := FileAccess.open(music_save_path(music_slot, mode), FileAccess.WRITE)
    if target != null:
     target.store_buffer(source.get_buffer(source.get_length()))
     target.close()
  imported_tracks[mode + ":" + music_slot] = stream
  if music_slot == "cash":
   imported_tracks["btc:cash"] = stream
   imported_tracks["uk:cash"] = stream
  label("IMPORTED: " + path.get_file())
 else:
  label("Could not decode this audio file.")

func play_track(slot: String) -> void:
 music.stop()
 music.volume_db = 0.0
 var key := mode + ":" + slot
 if mode == "btc" and (slot == "cash" or slot == "final") and not imported_tracks.has(key):
  key = "uk:" + slot
 if imported_tracks.has(key):
  music.stream = imported_tracks[key]
  music.play()

func rect(parent: Control, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
 var r := ColorRect.new()
 r.position = pos
 r.size = size
 r.color = color
 parent.add_child(r)
 return r

func polygon(parent: Control, vertices: PackedVector2Array, color: Color) -> void:
 var p := Polygon2D.new()
 p.polygon = vertices
 p.color = color
 parent.add_child(p)

func stage_portrait(name: String, at: Vector2, size: int = 92) -> void:
 var height_inches := 66
 if contestant_avatars.has(name):
  height_inches = int(contestant_avatars[name].get("height_inches", 66))
 elif custom_chaser_details.has(name):
  height_inches = int(custom_chaser_details[name].get("height_inches", 66))
 elif custom_hosts.has(name):
  height_inches = int(custom_hosts[name].get("height_inches", 66))
 var scale_factor := clampf(float(height_inches) / 66.0, 0.82, 1.37)
 var scaled_size := roundi(float(size) * scale_factor)
 var image := cast_portrait(name, scaled_size)
 image.position = at + Vector2((size - scaled_size) / 2.0, size - scaled_size)
 image.size = Vector2(scaled_size, scaled_size)
 image.mouse_filter = Control.MOUSE_FILTER_IGNORE
 stage.add_child(image)

func final_led_scoreboard() -> void:
 # Raised blue LED display behind the contestants, refreshed whenever scores change.
 var panel := Color("#071e48")
 var blue := Color("#16a9ff")
 rect(stage, Vector2(420, 100), Vector2(440, 116), Color("#6ccaff"))
 rect(stage, Vector2(428, 108), Vector2(424, 100), panel)
 for row_index in range(4):
  for col_index in range(33):
   rect(stage, Vector2(436 + col_index * 12, 113 + row_index * 27), Vector2(2, 2), Color("#185489"))
 var left_title := Label.new()
 left_title.text = "CONTESTANTS"
 left_title.position = Vector2(448, 115)
 left_title.add_theme_font_size_override("font_size", 17)
 left_title.add_theme_color_override("font_color", blue)
 stage.add_child(left_title)
 var right_title := Label.new()
 right_title.text = "CHASER"
 right_title.position = Vector2(696, 115)
 right_title.add_theme_font_size_override("font_size", 17)
 right_title.add_theme_color_override("font_color", blue)
 stage.add_child(right_title)
 var score := Label.new()
 score.text = "%02d       %02d" % [final_team_score, final_chaser_score]
 score.position = Vector2(474, 139)
 score.custom_minimum_size = Vector2(360, 65)
 score.add_theme_font_size_override("font_size", 52)
 score.add_theme_color_override("font_color", Color("#d7f8ff"))
 score.add_theme_color_override("font_shadow_color", Color("#1789dd"))
 score.add_theme_constant_override("shadow_offset_x", 2)
 score.add_theme_constant_override("shadow_offset_y", 2)
 stage.add_child(score)

func draw_chaser_c_tunnel() -> void:
 # Rear entrance behind the Chaser desk, visible in UK and GSN studios.
 var red := Color("#f1263d")
 var glow := Color("#ff6b77")
 var dark_red := Color("#410b21")
 rect(stage, Vector2(492, 211), Vector2(296, 100), dark_red)
 # Layered illuminated C-shaped arch: open on the right.
 for layer in range(5):
  var inset := float(layer * 9)
  var thickness := 10.0 if layer % 2 == 0 else 6.0
  var color := glow if layer % 2 == 0 else red
  rect(stage, Vector2(430 + inset, 118 + inset), Vector2(400 - 2 * inset, thickness), color)
  rect(stage, Vector2(430 + inset, 118 + inset), Vector2(thickness, 250 - 2 * inset), color)
  rect(stage, Vector2(430 + inset, 358 - inset - thickness), Vector2(400 - 2 * inset, thickness), color)
 # Dark central doorway and red light strips inside the tunnel.
 rect(stage, Vector2(515, 174), Vector2(250, 192), Color("#090711"))
 for i in range(6):
  rect(stage, Vector2(520 + i * 35, 184), Vector2(10, 162), Color("#6f0e2d"))
 if phase == "chaser_entrance":
  polygon(stage, PackedVector2Array([Vector2(545, 185),Vector2(735, 185),Vector2(810, 370),Vector2(470, 370)]), Color(red, 0.23))

func draw_contestant_podiums() -> void:
 # Separate, clearly visible contestant stations on the right studio wing.
 var count := int(FORMATS[mode]["players"])
 if mode == "btc":
  return
 for i in range(count):
  var y := 278.0 + float(i) * (80.0 if count == 4 else 103.0)
  var x := 1052.0
  var active := i == current_contestant - 1
  var accent := Color("#f5d478") if active else Color("#69b9eb")
  rect(stage, Vector2(x - 6, y - 6), Vector2(198, 74), Color("#040b20"))
  rect(stage, Vector2(x, y), Vector2(186, 62), Color("#142d59"))
  rect(stage, Vector2(x, y), Vector2(186, 7), accent)
  rect(stage, Vector2(x + 10, y + 44), Vector2(166, 8), accent.darkened(0.4))
  var name_label := Label.new()
  name_label.text = contestant_name(i)
  name_label.position = Vector2(x + 9, y + 12)
  name_label.size = Vector2(170, 32)
  name_label.add_theme_font_size_override("font_size", 18)
  name_label.add_theme_color_override("font_color", Color.WHITE)
  name_label.add_theme_color_override("font_shadow_color", Color.BLACK)
  name_label.add_theme_constant_override("shadow_offset_x", 2)
  name_label.add_theme_constant_override("shadow_offset_y", 2)
  name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
  name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
  stage.add_child(name_label)

func show_chaser_lounge() -> void:
 phase = "chaser_lounge"
 clear_ui()
 draw_studio()
 heading("CHASER LOUNGE · " + str(FORMATS[mode]["title"]))
 var watching: Array = []
 var roster: Array = btc_lineup() if mode == "btc" else OFFICIAL_CHASERS
 for person in roster:
  if str(person) != active_chaser and watching.size() < 4:
   watching.append(str(person))
 var screen := PanelContainer.new()
 screen.add_theme_stylebox_override("panel", chase_metal_style("blue"))
 var screen_text := Label.new()
 screen_text.text = "LIVE FROM THE CHASE TABLE\n" + active_chaser.to_upper() + " VS THE CONTESTANT\n" + ("CHASER ADVANCING!" if head_chaser_step > 0 else "THE GAME IS ON!")
 screen_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 screen_text.add_theme_font_size_override("font_size", 26)
 screen.add_child(screen_text)
 overlay.add_child(screen)
 for i in range(watching.size()):
  var person_name: String = str(watching[i])
  cast_card(person_name)
  label(person_name + ": " + ("That's a tough question!" if i % 2 == 0 else "Come on, bring that money home!"))
 action("RETURN TO THE CHASE", show_head_to_head)

var live_studio: Node3D
var live_view: SubViewport
var live_format := ""

func draw_studio() -> void:
 if phase == "menu":
  draw_legacy_studio()
  return
 var visual_mode := studio_mode().to_upper()
 if not is_instance_valid(live_view):
  var container := SubViewportContainer.new()
  container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  container.mouse_filter = Control.MOUSE_FILTER_IGNORE
  container.stretch = true
  stage.add_child(container)
  live_view = SubViewport.new()
  live_view.own_world_3d = true
  live_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
  container.add_child(live_view)
 if not is_instance_valid(live_studio) or live_format != visual_mode:
  if is_instance_valid(live_studio):
   live_studio.queue_free()
  var studio_script := load("res://scripts/studio_3d.gd") as GDScript
  if studio_script == null or not studio_script.can_instantiate():
   draw_legacy_studio()
   return
  live_studio = studio_script.new() as Node3D
  if live_studio == null:
   draw_legacy_studio()
   return
  live_studio.set("embedded", true)
  live_studio.set("studio_format", visual_mode)
  live_view.add_child(live_studio)
  live_format = visual_mode
 if live_studio.has_method("set_broadcast_shot"):
  live_studio.call("set_broadcast_shot", phase)
 if visual_mode == "BTC" and live_studio.has_method("update_btc_clocks"):
  live_studio.call("update_btc_clocks", btc_player_seconds, btc_chaser_seconds)
 if phase in ["head_to_head", "head_to_head_reveal", "regular_offers"]:
  live_studio.call("update_live_board", clampi(head_player_step, 0, 8), clampi(head_chaser_step, 0, 8))

func draw_legacy_studio() -> void:
 var visual_mode := studio_mode()
 var bg := Color("#111c49") if visual_mode == "uk" else Color("#103668") if visual_mode == "gsn" else Color("#163c70") if visual_mode == "abc" else Color("#291143")
 rect(stage, Vector2.ZERO, Vector2(1280, 720), bg)
 # The set image is a scenic backdrop; live boards, podiums and gameplay stay interactive.
 var studio_art_id := "uk" if visual_mode == "uk" else "gsn" if visual_mode == "gsn" else "abc" if visual_mode == "abc" else ""
 if not studio_art_id.is_empty():
  var backdrop_path := "res://assets/studios/" + studio_art_id + "_studio.svg"
  var backdrop_texture := load(backdrop_path) as Texture2D
  if backdrop_texture != null:
   var backdrop := TextureRect.new()
   backdrop.texture = backdrop_texture
   backdrop.position = Vector2.ZERO
   backdrop.size = Vector2(1280, 720)
   backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
   backdrop.stretch_mode = TextureRect.STRETCH_SCALE
   backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
   stage.add_child(backdrop)
 # Full 8-bit television studio: roof rig, side wings, audience banks,
 # backlit wall, LED strips, camera platforms and reflective stage floor.
 var trim := Color("#f3c65c") if visual_mode == "uk" else Color("#6be3f5") if visual_mode == "gsn" else Color("#eb6795") if visual_mode == "abc" else Color("#c88aff")
 var dark := Color("#070c1e")
 rect(stage, Vector2(0, 0), Vector2(1280, 68), dark)
 for rig in range(0, 1280, 80):
  rect(stage, Vector2(rig, 40), Vector2(56, 5), trim.darkened(0.3))
  rect(stage, Vector2(rig + 22, 46), Vector2(13, 22), Color("#e7f5ff"))
  polygon(stage, PackedVector2Array([Vector2(rig + 24, 68), Vector2(rig + 32, 68), Vector2(rig + 75, 210), Vector2(rig - 16, 210)]), Color(trim, 0.09))
 # Side walls and curved LED columns frame the studio rather than a bare board.
 for side in range(2):
  var x := 0.0 if side == 0 else 1100.0
  rect(stage, Vector2(x, 78), Vector2(180, 468), dark.lightened(0.18))
  for column in range(4):
   var cx := x + 15 + column * 43
   rect(stage, Vector2(cx, 105), Vector2(18, 365), trim.darkened(0.42))
   for light_row in range(10):
    rect(stage, Vector2(cx + 4, 112 + light_row * 34), Vector2(10, 14), trim)
 # Tiered studio audience silhouettes on both wings.
 for side in range(2):
  var audience_x := 18.0 if side == 0 else 1090.0
  for row_index in range(3):
   var audience_y := 315.0 + row_index * 63
   rect(stage, Vector2(audience_x, audience_y + 28), Vector2(175, 30), Color("#15152e"))
   for seat in range(6):
    var sx := audience_x + seat * 29 + (row_index % 2) * 7
    rect(stage, Vector2(sx + 7, audience_y + 2), Vector2(14, 17), Color("#26314f"))
    rect(stage, Vector2(sx + 3, audience_y + 20), Vector2(22, 28), Color("#1b243f"))
 # Broad studio floor and runway with perspective lighting.
 polygon(stage, PackedVector2Array([Vector2(0, 530), Vector2(1280, 530), Vector2(1280, 720), Vector2(0, 720)]), Color("#0a1026"))
 for floor_strip in range(9):
  var floor_x := float(floor_strip) * 160.0
  polygon(stage, PackedVector2Array([Vector2(640 + (floor_x - 640) * 0.4, 535), Vector2(640 + (floor_x - 640) * 0.42 + 3, 535), Vector2(floor_x + 6, 720), Vector2(floor_x, 720)]), Color(trim, 0.23))
 if phase == "final_chase":
  final_led_scoreboard()
 # Audience, lighting trusses and illuminated rear wall.
 for i in range(14):
  rect(stage, Vector2(35 + i * 92, 80), Vector2(42, 13), Color("#f6d185"))
  rect(stage, Vector2(35 + i * 92, 105), Vector2(22, 190), bg.lightened(0.14))
 rect(stage, Vector2(205, 160), Vector2(870, 365), bg.lightened(0.25))
 for led in range(11):
  rect(stage, Vector2(220 + led * 76, 175), Vector2(35, 11), trim)
  rect(stage, Vector2(220 + led * 76, 198), Vector2(35, 6), trim.darkened(0.35))
 polygon(stage, PackedVector2Array([Vector2(0, 550), Vector2(1280, 550), Vector2(1280, 720), Vector2(0, 720)]), Color("#081128"))
 if visual_mode == "btc":
  if mode == "revival":
   var logo := Label.new()
   logo.text = "THE CHASE"
   logo.position = Vector2(490, 105)
   logo.add_theme_font_size_override("font_size", 48)
   logo.add_theme_color_override("font_color", Color.WHITE)
   stage.add_child(logo)
  # Oversized illuminated C insignia on the BTC Chasers' booth.
  var c_logo := Label.new()
  c_logo.text = "C"
  c_logo.position = Vector2(570, 112)
  c_logo.size = Vector2(140, 130)
  c_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  c_logo.add_theme_font_size_override("font_size", 112)
  c_logo.add_theme_color_override("font_color", Color("#f3ddff"))
  c_logo.add_theme_color_override("font_shadow_color", Color("#9f36ee"))
  c_logo.add_theme_constant_override("shadow_offset_x", 5)
  c_logo.add_theme_constant_override("shadow_offset_y", 4)
  c_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
  stage.add_child(c_logo)
  rect(stage, Vector2(230, 195), Vector2(820, 35), Color("#d2a4fa"))
  rect(stage, Vector2(230, 195), Vector2(52, 230), Color("#9e6cdb"))
  rect(stage, Vector2(998, 195), Vector2(52, 230), Color("#9e6cdb"))
  polygon(stage, PackedVector2Array([Vector2(300, 380), Vector2(980, 380), Vector2(900, 455), Vector2(380, 455)]), Color("#a274dd"))
  polygon(stage, PackedVector2Array([Vector2(580, 450), Vector2(700, 450), Vector2(790, 720), Vector2(490, 720)]), Color("#55317e"))
  rect(stage, Vector2(35, 425), Vector2(175, 105), Color("#56316f"))
  rect(stage, Vector2(35, 420), Vector2(175, 12), trim)
  for desk in range(3 if mode == "revival" else btc_lineup().size()):
   var desk_x := 295.0 + desk * (115.0 if btc_include_maverick else 140.0)
   rect(stage, Vector2(desk_x, 370), Vector2(106, 82), Color("#311848"))
   rect(stage, Vector2(desk_x, 365), Vector2(106, 12), trim)
  stage_portrait(current_host(), Vector2(70, 330), 108)
  if phase == "chaser_entrance":
   draw_chaser_c_tunnel()
  if mode != "revival":
   for i in range(btc_lineup().size()):
    stage_portrait(str(btc_lineup()[i]), Vector2(310 + i * (115 if btc_include_maverick else 140), 252), 100)
  return
 # The Chase table runs from the Chaser's raised desk at the back
 # down toward the contestant's desk at the front of the studio.
 polygon(stage, PackedVector2Array([Vector2(535, 250), Vector2(745, 250), Vector2(1065, 665), Vector2(215, 665)]), Color("#dfb65e") if visual_mode == "uk" else Color("#80c8f5"))
 polygon(stage, PackedVector2Array([Vector2(548, 262), Vector2(732, 262), Vector2(1032, 647), Vector2(248, 647)]), Color("#0c2454"))
 for i in range(7):
  var t := float(i + 1) / 8.0
  var y := lerpf(270.0, 635.0, t)
  var half_width := lerpf(95.0, 370.0, t)
  polygon(stage, PackedVector2Array([Vector2(640 - half_width, y), Vector2(640 + half_width, y), Vector2(640 + half_width + 8, y + 12), Vector2(640 - half_width - 8, y + 12)]), Color("#e6bc65") if visual_mode == "uk" else Color("#71c7ed"))
 if phase == "chaser_entrance":
  draw_chaser_c_tunnel()
 # Chaser raised desk, contestant desk, and host side lectern.
 rect(stage, Vector2(480, 175), Vector2(320, 75), Color("#142246"))
 rect(stage, Vector2(480, 175), Vector2(320, 12), trim)
 rect(stage, Vector2(340, 635), Vector2(600, 70), Color("#101a35"))
 rect(stage, Vector2(340, 635), Vector2(600, 10), trim)
 rect(stage, Vector2(45, 400), Vector2(185, 155), Color("#1a2443"))
 rect(stage, Vector2(45, 400), Vector2(185, 10), trim)
 rect(stage, Vector2(505, 225), Vector2(270, 35), Color("#e2b55d") if visual_mode == "uk" else Color("#8ad0f5"))
 rect(stage, Vector2(370, 648), Vector2(540, 35), Color("#d2a653") if visual_mode == "uk" else Color("#7eb9e9"))
 rect(stage, Vector2(72, 440), Vector2(135, 95), Color("#b68a45"))
 draw_contestant_podiums()
 # Larger, high-contrast chase board. Seven visible lanes run down the table.
 if phase == "regular_offers":
  var lane_y := [345.0, 460.0, 580.0]
  for offer_index in range(mini(3, normal_offers.size())):
   var displayed: Dictionary = normal_offers[offer_index]
   var board_text := Label.new()
   board_text.text = "%s   %s" % [str(displayed["name"]).to_upper(), format_cash(displayed["amount"])]
   board_text.position = Vector2(455, lane_y[offer_index])
   board_text.custom_minimum_size = Vector2(370, 45)
   board_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
   board_text.add_theme_font_size_override("font_size", 27)
   board_text.add_theme_color_override("font_color", Color("#fff5c5"))
   board_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
   stage.add_child(board_text)
 if phase == "head_to_head" or phase == "head_to_head_reveal":
  var top_y := 278.0
  var bottom_y := 632.0
  var chaser_lane := clampi(head_chaser_step, 0, 8)
  var player_lane := clampi(head_player_step, 0, 8)
  # The accepted offer is displayed directly on the contestant's moving table lane.
  var money_label := Label.new()
  money_label.text = format_cash(selected_head_offer)
  money_label.position = Vector2(530, lerpf(top_y, bottom_y, float(player_lane) / 8.0) - 23)
  money_label.size = Vector2(220, 45)
  money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  money_label.add_theme_font_size_override("font_size", 30)
  money_label.add_theme_color_override("font_color", Color("#fff0a0"))
  money_label.add_theme_color_override("font_shadow_color", Color("#030914"))
  money_label.add_theme_constant_override("shadow_offset_x", 2)
  money_label.add_theme_constant_override("shadow_offset_y", 2)
  money_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
  stage.add_child(money_label)
  # A red arrow tracks the Chaser; green tracks the contestant.
  var cy := lerpf(top_y, bottom_y, float(chaser_lane) / 8.0)
  var py := lerpf(top_y, bottom_y, float(player_lane) / 8.0)
  var chaser_x := 640.0 + lerpf(103.0, 368.0, float(chaser_lane) / 8.0)
  var player_x := 640.0 - lerpf(103.0, 368.0, float(player_lane) / 8.0)
  polygon(stage, PackedVector2Array([
   Vector2(chaser_x - 32, cy - 24),
   Vector2(chaser_x + 20, cy - 24),
   Vector2(chaser_x + 20, cy - 43),
   Vector2(chaser_x + 75, cy),
   Vector2(chaser_x + 20, cy + 43),
   Vector2(chaser_x + 20, cy + 24),
   Vector2(chaser_x - 32, cy + 24)
  ]), Color("#ff273a"))
  polygon(stage, PackedVector2Array([
   Vector2(player_x - 22, py - 24),
   Vector2(player_x - 58, py),
   Vector2(player_x - 22, py + 24),
   Vector2(player_x - 22, py + 11),
   Vector2(player_x + 18, py + 11),
   Vector2(player_x + 18, py - 11),
   Vector2(player_x - 22, py - 11)
  ]), Color("#35ff91"))


 # Studio cast portraits are part of the background set, not the question UI.
 stage_portrait(current_host(), Vector2(55, 330), 108)
 if chaser_revealed:
  stage_portrait(active_chaser, Vector2(1070, 330), 108)

func open_3d_studio_preview() -> void:
 get_tree().change_scene_to_file("res://scenes/studio_3d.tscn")
