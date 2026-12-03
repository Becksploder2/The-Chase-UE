extends Node3D
# Native 3D studio foundation; reusable by all formats.
@export_enum("UK", "GSN", "ABC", "REVIVAL", "BTC") var studio_format: String = "UK"
static var selected_preview_format := "UK"
var camera: Camera3D
var orbit := 0.0
var embedded := false
var live_markers: Array[MeshInstance3D] = []
var btc_displays: Array[Label3D] = []

func _unhandled_key_input(event: InputEvent) -> void:
 if embedded:
  return
 if event is InputEventKey and event.pressed:
  if event.keycode == KEY_ESCAPE:
   get_tree().change_scene_to_file("res://scenes/bootstrap.tscn")
  elif event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
   selected_preview_format = ["UK", "GSN", "ABC", "BTC"][event.keycode - KEY_1]
   get_tree().reload_current_scene()

func _process(delta: float) -> void:
 orbit += delta
 if camera != null and not embedded:
  camera.position.x = sin(orbit * 0.15) * 1.4
  camera.look_at(Vector3(0, 1.1, 0))

func _ready() -> void:
 if not embedded:
  studio_format = selected_preview_format
 var root: Node3D = self
 camera = Camera3D.new()
 camera.position = Vector3(0, 8.0, 20)
 camera.current = true
 camera.fov = 60
 root.add_child(camera)
 camera.look_at(Vector3(0, 1.1, 0))
 var environment := WorldEnvironment.new()
 var env := Environment.new()
 env.background_mode = Environment.BG_COLOR
 env.background_color = Color("#080f2b")
 env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color = Color("#8096c9")
 env.ambient_light_energy = 0.6
 environment.environment = env
 root.add_child(environment)
 var key := DirectionalLight3D.new()
 key.rotation_degrees = Vector3(-50, -25, 0)
 key.light_energy = 1.4
 root.add_child(key)
 block(root, Vector3(0, -0.25, 0), Vector3(24, 0.5, 18), Color("#090e1c"))
 block(root, Vector3(0, 4, -8.5), Vector3(24, 8, 0.4), Color("#101c49"))
 for i in range(13):
  block(root, Vector3(-11.5 + i * 1.9, 4.2, -8.15), Vector3(0.23, 6.5, 0.15), Color("#1f80d0"), true)
 for side in [-1, 1]:
  block(root, Vector3(side * 10.7, 2.8, -1.5), Vector3(0.6, 5.6, 13), Color("#143c81"))
  for j in range(7):
   block(root, Vector3(side * 10.25, 0.7 + j * 0.7, -6 + j * 1.6), Vector3(0.18, 0.12, 0.8), Color("#3cb8ff"), true)
 if studio_format == "BTC":
  build_btc_set(root)
  if not embedded:
   add_preview_legend(root)
  return
 if studio_format == "UK":
  build_uk_reference_set(root)
  build_uk_entrance(root)
  if not embedded:
   add_preview_legend(root)
  return
 if studio_format == "GSN":
  build_gsn_reference_set(root)
  if not embedded:
   add_preview_legend(root)
  return
 if studio_format == "ABC":
  build_abc_reference_set(root)
  if not embedded:
   add_preview_legend(root)
  return
 # Illuminated red C entrance arch behind the raised Chaser platform.
 # The right-hand side stays open to form the characteristic C silhouette.
 var entrance_red := Color("#f32642") if studio_format == "UK" else Color("#8d43f0") if studio_format in ["REVIVAL", "BTC"] else Color("#17c1ee") if studio_format == "GSN" else Color("#e74883")
 block(root, Vector3(-3.1, 3.6, -7.65), Vector3(0.55, 5.4, 0.5), entrance_red, true)
 block(root, Vector3(0, 6.05, -7.65), Vector3(6.8, 0.55, 0.5), entrance_red, true)
 block(root, Vector3(0, 1.15, -7.65), Vector3(6.8, 0.55, 0.5), entrance_red, true)
 block(root, Vector3(0.1, 3.5, -7.9), Vector3(5.5, 4.1, 0.12), Color("#090714"))
 var entrance_light := OmniLight3D.new()
 entrance_light.position = Vector3(-1.8, 3.8, -6.9)
 entrance_light.light_color = entrance_red
 entrance_light.light_energy = 2.2
 entrance_light.omni_range = 8.0
 root.add_child(entrance_light)
 # Raised Chaser platform and contestant desks.
 block(root, Vector3(0, 0.65, -5.2), Vector3(7, 1.3, 3.2), Color("#17265a"))
 block(root, Vector3(0, 1.6, -5.1), Vector3(4.4, 0.4, 1.2), Color("#277fd2"), true)
 build_team_desk(root, Vector3(-6.4, 0, 2.8), 4, Color("#17447b"), Color("#4bbcf5"))
 # The Chase table: a long sloping illuminated playing surface.
 block(root, Vector3(0, 0.5, -0.7), Vector3(3.2, 1.0, 7.5), Color("#102e63"))
 for j in range(7):
  block(root, Vector3(0, 1.03, -3.8 + j * 1.02), Vector3(2.95, 0.05, 0.83), Color("#1a9ee6") if j % 2 == 0 else Color("#2863b7"), true)
 # Blue LED Final Chase board at the back of the stage.
 block(root, Vector3(0, 5.0, -8.12), Vector3(7.8, 2.0, 0.25), Color("#087bc4"), true)
 block(root, Vector3(0, 5.0, -7.92), Vector3(7.3, 1.6, 0.14), Color("#051f50"))
 for x in [-3.3, 3.3]:
  var lamp := OmniLight3D.new()
  lamp.position = Vector3(x, 5.8, -2.5)
  lamp.light_color = Color("#39a5ff")
  lamp.light_energy = 1.7
  lamp.omni_range = 11
  root.add_child(lamp)

func block(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color, glowing: bool = false) -> void:
 var mesh := MeshInstance3D.new()
 var box := BoxMesh.new()
 box.size = dimensions
 mesh.mesh = box
 mesh.position = pos
 var mat := StandardMaterial3D.new()
 mat.albedo_color = color
 mat.metallic = 0.15
 mat.roughness = 0.45
 if glowing:
  mat.emission_enabled = true
  mat.emission = color
  mat.emission_energy_multiplier = 1.4
 mesh.material_override = mat
 parent.add_child(mesh)

# UK reference: black glossy floor, blue vertical LEDs, continuous red
# perimeter band, angular central silhouette and red/teal/navy ladder.
func build_uk_reference_set(root: Node3D) -> void:
 # The reference studio has a long red LED perimeter with blue vertical light bars.
 block(root, Vector3(0, 2.15, -8.15), Vector3(23.5, 1.35, 0.22), Color("#a91a2c"), true)
 for side in [-1, 1]:
  block(root, Vector3(side * 10.4, 2.1, -2.3), Vector3(0.22, 1.3, 12), Color("#a91a2c"), true)
  for j in range(8):
   var z := -7.3 + j * 1.55
   block(root, Vector3(side * 10.2, 0.32, z), Vector3(0.18, 0.11, 0.65), Color("#216fff"), true)
 # Integrated sloping Chase table, rising toward the Chaser.
 for j in range(9):
  var z := -4.0 + float(j)
  var y := 2.35 - float(j) * 0.20
  var w := 2.8 + float(j) * 0.20
  block(root, Vector3(0, y * 0.5, z), Vector3(w, y, 0.98), Color("#090d20"))
  block(root, Vector3(0, y + 0.06, z), Vector3(w - 0.14, 0.10, 0.88), Color("#b51c32") if j == 0 else Color("#087da9") if j <= 2 else Color("#142b77"), true)
  for side in [-1, 1]:
   block(root, Vector3(side * w * 0.5, y + 0.10, z), Vector3(0.08, 0.10, 0.96), Color("#d0e8ff"), true)
 block(root, Vector3(0, 1.1, -5.4), Vector3(4.5, 2.2, 1.7), Color("#111529"))
 block(root, Vector3(0, 2.35, -5.4), Vector3(4.7, 0.18, 1.8), Color("#bc2035"), true)
 # Raised circular plinth approximated with a cylinder and luminous rim.
 var plinth := MeshInstance3D.new()
 plinth.name = "Circular stage plinth"
 var cylinder := CylinderMesh.new()
 cylinder.top_radius = 4.1
 cylinder.bottom_radius = 4.1
 cylinder.height = 0.35
 plinth.mesh = cylinder
 plinth.position = Vector3(0, 0.03, 0)
 var plinth_mat := StandardMaterial3D.new()
 plinth_mat.albedo_color = Color("#19153b")
 plinth_mat.metallic = 0.7
 plinth.material_override = plinth_mat
 root.add_child(plinth)
 build_team_desk(root, Vector3(-6.4, 0, 2.8), 4, Color("#102c69"), Color("#7ab7e8"))
 # Bradley's trademark C-shaped podium, modeled with separate upper, lower
 # and left-hand curved segments; right side deliberately stays open.
 var bradley := Node3D.new()
 bradley.name = "Bradley C shaped podium"
 bradley.position = Vector3(5.8, 0, 1.7)
 bradley.rotation_degrees.y = -26
 root.add_child(bradley)
 block(bradley, Vector3(-0.86, 1.06, 0), Vector3(0.32, 1.85, 1.1), Color("#10101d"))
 block(bradley, Vector3(0.0, 1.92, 0), Vector3(2.05, 0.24, 1.28), Color("#151625"))
 block(bradley, Vector3(0.0, 0.25, 0), Vector3(2.05, 0.24, 1.28), Color("#151625"))
 block(bradley, Vector3(0.0, 2.07, 0), Vector3(2.12, 0.07, 1.32), Color("#596b9b"))
 block(bradley, Vector3(-0.94, 1.12, 0.59), Vector3(0.07, 1.65, 0.08), Color("#3566de"), true)
 block(bradley, Vector3(0.0, 0.13, 0.61), Vector3(2.0, 0.08, 0.08), Color("#3566de"), true)
 # Integrated entrance walkway; no duplicate ladder or static prize display.
 block(root, Vector3(0, 1.1, -6.65), Vector3(3.0, 2.2, 0.85), Color("#111529"))
 block(root, Vector3(0, 2.23, -6.65), Vector3(3.0, 0.06, 0.85), Color("#26364e"))
 for side in [-1, 1]:
  block(root, Vector3(side * 1.48, 2.28, -6.65), Vector3(0.06, 0.06, 0.85), Color("#ed3347"), true)
 # Blue overhead spotlights and a red floor reflection effect.
 for i in range(8):
  var spot := SpotLight3D.new()
  spot.position = Vector3(-9.0 + i * 2.6, 7.2, -3.8)
  spot.rotation_degrees.x = -90
  spot.light_color = Color("#307dff") if i % 2 == 0 else Color("#ed2547")
  spot.light_energy = 4.0
  spot.spot_range = 11.0
  root.add_child(spot)

# Prototype US sets are built as real geometry rather than flat photo backdrops.
# Keys 1/2/3 cycle the three separate studio treatments.
func add_preview_legend(root: Node3D) -> void:
 var caption := Label3D.new()
 caption.name = "Preview studio label"
 caption.text = studio_format + " STUDIO   |   1 UK  2 GSN  3 ABC  4 BTC   ESC BACK"
 caption.font_size = 46
 caption.pixel_size = 0.006
 caption.position = Vector3(0, 6.7, -6.5)
 caption.modulate = Color("#d6eaff")
 root.add_child(caption)

func build_gsn_reference_set(root: Node3D) -> void:
 # Cool cyan and steel-blue American studio with stepped central chase track.
 var cyan := Color("#12b6e8")
 var steel := Color("#1a355d")
 for side in [-1, 1]:
  for j in range(6):
   block(root, Vector3(side * (4.3 + j * 1.15), 3.3, -7.6 + j * 1.15), Vector3(0.23, 5.4, 0.25), cyan, true)
  block(root, Vector3(side * 8.4, 0.55, -1.2), Vector3(0.65, 1.1, 11.0), steel)
  block(root, Vector3(side * 8.4, 1.2, -1.2), Vector3(0.14, 0.09, 11.0), cyan, true)
 block(root, Vector3(0, 0.25, -1.2), Vector3(4.0, 0.55, 9.8), Color("#091c3c"))
 for j in range(7):
  block(root, Vector3(0, 0.58 + j * 0.07, -4.2 + j * 1.0), Vector3(3.6, 0.08, 0.85), Color("#0c70b7") if j % 2 == 0 else Color("#1b3e85"), true)
 block(root, Vector3(0, 1.2, -6.4), Vector3(5.2, 1.9, 1.25), steel)
 block(root, Vector3(0, 2.2, -6.4), Vector3(5.4, 0.15, 1.5), cyan, true)
 build_team_desk(root, Vector3(-6.4, 0, 2.8), 4, steel, cyan)
 block(root, Vector3(0, 4.2, -8.0), Vector3(9.4, 2.4, 0.2), Color("#082b5c"))
 block(root, Vector3(0, 4.2, -7.86), Vector3(8.6, 1.9, 0.08), cyan, true)
 us_host_podium(root, cyan, steel)
 for side in [-1, 1]:
  block(root, Vector3(side * 3.0, 3.0, -7.4), Vector3(0.35, 5.6, 0.55), cyan, true)
 block(root, Vector3(0, 5.8, -7.4), Vector3(6.3, 0.32, 0.55), cyan, true)
 add_studio_spots(root, cyan)

func build_abc_reference_set(root: Node3D) -> void:
 # Modern American presentation: magenta/red architectural arches and
 # expansive illuminated desk with central runway.
 var pink := Color("#dd2c77")
 var blue := Color("#2a77ff")
 for side in [-1, 1]:
  for j in range(5):
   block(root, Vector3(side * (3.8 + j * 1.3), 3.3, -7.4 + j * 1.3), Vector3(0.28, 5.4, 0.36), pink, true)
  block(root, Vector3(side * 8.8, 1.5, -1.0), Vector3(0.22, 2.8, 12.0), Color("#4b123e"))
  block(root, Vector3(side * 8.6, 2.85, -1.0), Vector3(0.12, 0.12, 12.0), pink, true)
 block(root, Vector3(0, 0.35, -0.5), Vector3(4.7, 0.65, 10.2), Color("#130f30"))
 for j in range(7):
  block(root, Vector3(0, 0.72, -3.9 + j * 1.0), Vector3(4.3, 0.09, 0.87), pink if j == 0 else blue, true)
 block(root, Vector3(0, 1.1, -6.5), Vector3(6.4, 1.6, 1.5), Color("#1a184a"))
 block(root, Vector3(0, 1.98, -6.5), Vector3(6.7, 0.17, 1.75), pink, true)
 build_team_desk(root, Vector3(-6.4, 0, 2.8), 3, Color("#181c4a"), blue)
 block(root, Vector3(0, 4.0, -8.0), Vector3(10.0, 2.8, 0.2), Color("#220c38"))
 block(root, Vector3(0, 4.0, -7.86), Vector3(9.3, 2.25, 0.08), pink, true)
 us_host_podium(root, blue, Color("#181c4a"))
 for i in range(8):
  block(root, Vector3(0, 0.12 + i * 0.14, -7.1 + i * 0.24), Vector3(3.2, 0.24 + i * 0.28, 0.24), Color("#191d3c"))
 for side in [-1, 1]:
  block(root, Vector3(side * 4.2, 3.4, -7.55), Vector3(0.12, 0.12, 2.2), blue, true)
 add_studio_spots(root, pink)

func build_team_desk(root: Node3D, location: Vector3, seats: int, body: Color, accent: Color) -> void:
 var desk := Node3D.new()
 desk.name = "Continuous contestant team desk"
 desk.position = location
 desk.rotation_degrees.y = 65.0
 root.add_child(desk)
 var width := float(seats) * 1.55
 block(desk, Vector3(0, 0.75, 0), Vector3(width, 1.5, 1.05), body)
 block(desk, Vector3(0, 1.54, 0), Vector3(width + 0.16, 0.12, 1.25), accent, true)
 for seat in range(seats):
  var x := (float(seat) - float(seats - 1) / 2.0) * 1.55
  block(desk, Vector3(x, 0.95, 0.56), Vector3(1.42, 0.62, 0.06), Color("#091a36"))
  block(desk, Vector3(x, 1.65, 0.15), Vector3(0.22, 0.10, 0.22), Color("#e02c43"), true)
  var display := Label3D.new()
  display.text = "PLAYER %d" % (seat + 1)
  display.font_size = 48
  display.pixel_size = 0.006
  display.position = Vector3(x, 0.95, 0.61)
  desk.add_child(display)

func add_studio_spots(root: Node3D, accent: Color) -> void:
 for i in range(7):
  var light := OmniLight3D.new()
  light.position = Vector3(-7.5 + i * 2.5, 5.4, -2.5)
  light.light_color = accent if i % 2 == 0 else Color("#b7d7ff")
  light.light_energy = 1.8
  light.omni_range = 10.0
  root.add_child(light)

func build_uk_entrance(root: Node3D) -> void:
 # Continuous curved red C, with a clear opening and dark entrance behind it.
 block(root, Vector3(0, 4.1, -8.02), Vector3(6.6, 6.8, 0.18), Color("#080913"))
 curved_band(root, Vector3(0, 4.0, -7.78), 2.55, 0.48, 0.38, 45.0, 315.0, Color("#e71d35"), true, false)

# Continuous extruded annular segment, rather than disconnected rectangular pieces.
func curved_band(parent: Node3D, center: Vector3, radius: float, width: float, depth: float, start: float, finish: float, tint: Color, glow: bool, horizontal: bool) -> void:
 var surface := SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(64):
  var points: Array[Vector3] = []
  for angle in [lerpf(start, finish, float(i)/64.0), lerpf(start, finish, float(i+1)/64.0)]:
   var rad := deg_to_rad(angle)
   for edge in [radius-width/2.0, radius+width/2.0]:
    for face in [-depth/2.0, depth/2.0]:
     var p := Vector3(cos(rad)*edge, sin(rad)*edge, face)
     points.append(Vector3(p.x,p.z,p.y) if horizontal else p)
  for indices in [[0,4,6,2],[1,3,7,5],[0,1,5,4],[2,6,7,3],[0,2,3,1],[4,5,7,6]]:
   for index in [indices[0],indices[1],indices[2],indices[0],indices[2],indices[3]]:
    surface.add_vertex(points[index])
 surface.generate_normals()
 var mesh := MeshInstance3D.new()
 mesh.mesh = surface.commit()
 mesh.position = center
 var mat := StandardMaterial3D.new()
 mat.albedo_color = tint
 mat.cull_mode = BaseMaterial3D.CULL_DISABLED
 mat.emission_enabled = glow
 mat.emission = tint
 mesh.material_override = mat
 parent.add_child(mesh)

func us_host_podium(root: Node3D, accent: Color, body: Color) -> void:
 var podium := Node3D.new()
 podium.position = Vector3(5.7,0,2.1)
 podium.rotation_degrees.y = -25
 root.add_child(podium)
 block(podium, Vector3(0,0.65,0), Vector3(1.2,1.3,0.85), body)
 block(podium, Vector3(0,1.36,0), Vector3(1.55,0.13,1.05), accent, true)
 block(podium, Vector3(0,0.75,0.44), Vector3(0.9,0.75,0.05), accent, true)

func update_live_board(player_step: int, chaser_step: int) -> void:
 if live_markers.is_empty():
  for color in [Color("#35ff91"), Color("#ff273a")]:
   var marker := MeshInstance3D.new()
   var shape := SphereMesh.new()
   shape.radius = 0.23
   shape.height = 0.46
   marker.mesh = shape
   var material := StandardMaterial3D.new()
   material.albedo_color = color
   material.emission_enabled = true
   material.emission = color
   marker.material_override = material
   add_child(marker)
   live_markers.append(marker)
 live_markers[0].position = Vector3(-0.65, 2.65 - float(player_step) * 0.20, -4.0 + float(player_step)) if studio_format == "UK" else Vector3(-1.5, 1.8, lerpf(-4.0, 4.0, clampf(float(player_step) / 8.0, 0.0, 1.0)))
 live_markers[1].position = Vector3(0.65, 2.65 - float(chaser_step) * 0.20, -4.0 + float(chaser_step)) if studio_format == "UK" else Vector3(1.5, 1.8, lerpf(-4.0, 4.0, clampf(float(chaser_step) / 8.0, 0.0, 1.0)))

func build_btc_set(root: Node3D) -> void:
 # Dedicated arena: five curved desk stations, central contestant and host.
 var blue := Color("#167dff")
 var red := Color("#e51c43")
 curved_band(root, Vector3(0,0.35,4.5), 10.0, 2.6, 0.7, 238.0, 302.0, Color("#10162c"), false, true)
 curved_band(root, Vector3(0,2.05,4.5), 9.5, 1.05, 0.16, 238.0, 302.0, blue, true, true)
 for i in range(5):
  var angle := deg_to_rad(float(i - 2) * 15.0)
  var station := Node3D.new()
  station.position = Vector3(sin(angle) * 10.0, 0, -5.5 + (1.0 - cos(angle)) * 10.0)
  station.rotation.y = -angle
  root.add_child(station)
  block(station, Vector3(0, 0.35, 0), Vector3(2.65, 0.7, 2.5), Color("#10162c"))
  block(station, Vector3(0, 1.35, 0), Vector3(2.55, 1.3, 0.9), Color("#141e40"))
  block(station, Vector3(0, 2.05, 0), Vector3(2.68, 0.15, 1.1), blue, true)
  block(station, Vector3(0, 1.4, 0.49), Vector3(2.3, 0.82, 0.06), Color("#123f85"), true)
  block(station, Vector3(0, 0.78, 0.49), Vector3(2.45, 0.09, 0.08), red, true)
  var number := Label3D.new()
  number.text = str(i + 1)
  number.font_size = 96
  number.pixel_size = 0.006
  number.position = Vector3(0, 1.4, 0.56)
  station.add_child(number)
 for i in range(40):
  var angle := TAU * float(i) / 40.0
  var segment := Node3D.new()
  segment.position = Vector3(cos(angle) * 3.7, 0.06, sin(angle) * 3.7 + 2.0)
  segment.rotation.y = -angle
  root.add_child(segment)
  block(segment, Vector3.ZERO, Vector3(0.12, 0.10, 0.58), blue, true)
 block(root, Vector3(0, 0.65, 2.0), Vector3(1.5, 1.3, 0.85), Color("#10182e"))
 block(root, Vector3(0, 1.36, 2.0), Vector3(1.65, 0.12, 1.0), blue, true)
 block(root, Vector3(5.8, 0.65, 2.5), Vector3(1.5, 1.3, 0.85), Color("#10182e"))
 block(root, Vector3(5.8, 1.36, 2.5), Vector3(1.65, 0.12, 1.0), red, true)
 for side in [-1, 1]:
  block(root, Vector3(side * 6.1, 4.5, -7.8), Vector3(5.2, 2.1, 0.24), blue if side == -1 else red, true)
  block(root, Vector3(side * 6.1, 4.5, -7.6), Vector3(4.9, 1.8, 0.12), Color("#080e22"))
  var display := Label3D.new()
  display.text = "CONTESTANT" if side == -1 else "CHASERS"
  display.font_size = 80
  display.pixel_size = 0.006
  display.position = Vector3(side * 6.1, 4.5, -7.48)
  root.add_child(display)
  btc_displays.append(display)
 add_studio_spots(root, blue)

func update_btc_clocks(player_seconds: int, chaser_seconds: int) -> void:
 if btc_displays.size() != 2:
  return
 btc_displays[0].text = "CONTESTANT\n%02d" % player_seconds
 btc_displays[1].text = "CHASERS\n%02d" % chaser_seconds

func set_broadcast_shot(game_phase: String) -> void:
 if not is_instance_valid(camera):
  return
 var target := Vector3(0, 1.1, 0)
 var position := Vector3(8.5, 8.0, 18)
 var lens := 60.0
 if studio_format == "UK":
  if game_phase in ["head_to_head", "head_to_head_reveal", "regular_offers"]:
   position = Vector3(8.5, 6.8, 10.5)
   target = Vector3(0, 1.7, -0.8)
   lens = 55.0
  elif game_phase == "cash":
   position = Vector3(1.5, 4.2, 5.5)
   target = Vector3(0, 1.5, 3.5)
   lens = 48.0
 elif studio_format == "BTC" and game_phase == "btc_battle":
  position = Vector3(0, 5.8, 13.8)
  target = Vector3(0, 2.1, -2.0)
  lens = 65.0
 camera.position = position
 camera.fov = lens
 camera.look_at(target)
