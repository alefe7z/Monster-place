extends RefCounted

const SPACING := 0.5
const SIDE := 512
const ORIGIN := -128.0

# Coordinates are (X, Z), with north toward negative Z.
const ROADS := [
	[Vector2(-13, 3), Vector2(-15, 8), Vector2(-23, 11), Vector2(-31, 10)],
	[Vector2(-25, 0), Vector2(-23, -6), Vector2(-17, -9), Vector2(-13, -13), Vector2(-8, -17), Vector2(-3, -23), Vector2(3, -34)],
	[Vector2(-32, -29), Vector2(-24, -22), Vector2(-13, -21), Vector2(-8, -17)],
	[Vector2(27, 13), Vector2(33, 10), Vector2(37, 6), Vector2(35, -1), Vector2(31, -11), Vector2(33, -19), Vector2(39, -24), Vector2(44, -26)],
	[Vector2(34, 10), Vector2(36, 19), Vector2(43, 23), Vector2(52, 24)],
	# Estradas dos novos sítios
	[Vector2(-31, 10), Vector2(-36, 6), Vector2(-39, 0), Vector2(-40, -5)],
	[Vector2(-15, 11), Vector2(-17, 15), Vector2(-22, 18), Vector2(-29, 18), Vector2(-34, 17)],
	[Vector2(2, 7), Vector2(2, 13), Vector2(4, 17)],
	[Vector2(37, 6), Vector2(44, 4), Vector2(50, 5), Vector2(55, 8)],
	[Vector2(33, -19), Vector2(30, -23), Vector2(27, -24)]
]
const HOUSES := [
	[Vector2(-13, -0.45), 7.59, 4.71, "Armazém", "#e1b968", "#a84235"],
	[Vector2(-27.5, 5.5), 5.40, 4.25, "Casa do Oleiro", "#efd8a2", "#a0544a"],
	[Vector2(-25.5, -7.5), 5.29, 4.14, "Casa da Colina", "#a2cac0", "#ae523f"],
	[Vector2(-18.0, -13.2), 5.86, 4.48, "Casa das Flores", "#e6ad91", "#915053"],
	[Vector2(-5.0, -12.7), 5.06, 4.25, "Casa da Horta", "#f0cf91", "#a65334"],
	[Vector2(-8.0, 12.2), 5.29, 4.37, "Casa do Pomar", "#b6c3e1", "#a65845"],
	[Vector2(32.8, 3.2), 5.40, 4.37, "Casa da Ponte", "#eed2a5", "#a65b3a"],
	[Vector2(43.1, 11.2), 5.86, 4.37, "Casa do Ribeiro", "#9ec6d5", "#984e4a"],
	[Vector2(28.8, -8.5), 4.94, 4.02, "Casa da Trilha", "#e3c593", "#a65a43"],
	[Vector2(-45.0, 3.0), 5.40, 4.25, "Casa do Ferreiro", "#c9b8e0", "#8f4a4a"],
	[Vector2(-45.0, -8.0), 5.06, 4.14, "Casa do Pastor", "#f2e0b5", "#a85a3a"],
	[Vector2(-21.0, 23.5), 5.29, 4.25, "Casa do Vale", "#b8dcb0", "#9e4b3e"],
	[Vector2(-33.0, 23.0), 4.94, 4.02, "Casa da Lagoa", "#a9cde8", "#a0544a"],
	[Vector2(6.0, 21.5), 5.40, 4.37, "Casa do Carpinteiro", "#f0c9a0", "#93503f"],
	[Vector2(53.0, -2.0), 5.29, 4.25, "Casa do Bosque", "#d8e6b0", "#a25b3c"],
	[Vector2(57.0, 12.0), 4.94, 4.14, "Casa das Abelhas", "#f5d77e", "#a64a3a"],
	[Vector2(25.5, -28.5), 6.20, 4.48, "Padaria", "#f3c6a8", "#b04d38"]
]
const FIELDS := [
	Rect2(-28, -35, 13, 9), Rect2(-12, -35, 10, 9), Rect2(-42, -22, 11, 13),
	Rect2(29, 24, 11, 12), Rect2(44, 27, 13, 10),
	Rect2(-26, 29, 12, 8), Rect2(50, -16, 10, 8), Rect2(5, 28, 9, 9)
]
# Centro dos Monstros: centro (X, Z), tamanho do terreno aplainado (X, Z) e altura do piso.
const CENTRO_MONSTROS := [Vector2(-6.0, 21.0), Vector2(7.6, 8.6), 0.0]
const PLAZA := Vector2(-15, 8)
const MILL := Vector2(44, -30)
const BRIDGE_Z := 11.25

static func river_x(z: float) -> float:
	return 17.4 + 2.6 * sin((z - BRIDGE_Z) * 0.092) + 1.25 * sin((z - BRIDGE_Z) * 0.164)

static func water_y(z: float) -> float:
	return -0.45 - (1.0 - smoothstep(-42.0, 2.0, z)) * 4.75

static func road_y(x: float) -> float:
	var original := -6.18 + 0.62 * sin(x * 0.19) - 0.28 * x
	return lerpf(original, -BRIDGE_Z, 1.0 - smoothstep(4.5, 11.0, absf(x - river_x(BRIDGE_Z))))


static func road_mask(x: float, y: float) -> float:
	var road_width := 1.25 + 0.125 * sin(x)
	var road := 1.0 - smoothstep(road_width - 0.19, road_width + 0.55, abs(y - road_y(x)))
	var walk := 0.0
	if y > road_y(x) - 0.35 and y < -1.55:
		var t := clampf((y + 6.0) / 4.45, 0.0, 1.0)
		var center := -0.93 + 0.13 * sin(t * PI)
		walk = 1.0 - smoothstep(0.36, 0.69, abs(x - center))
	var street := 0.0
	var p := Vector2(x, -y)
	for path in ROADS:
		for i in range(path.size() - 1):
			var start: Vector2 = path[i]
			var segment: Vector2 = path[i + 1] - start
			var distance := (p - start - segment * clampf((p - start).dot(segment) / segment.length_squared(), 0.0, 1.0)).length()
			street = maxf(street, 1.0 - smoothstep(0.80, 1.60, distance))
	var plaza := 1.0 - smoothstep(3.0, 4.0, p.distance_to(PLAZA))
	return maxf(maxf(road, walk), maxf(street, plaza))


static func height(x: float, y: float) -> float:
	var z := -y
	var h := base_height(x, y)
	var dist := absf(x - river_x(z))
	var channel := 1.0 - smoothstep(2.05, 4.65, dist)
	var water := water_y(z)
	var bank := smoothstep(2.0, 3.34, dist) * (1.0 - smoothstep(4.2, 6.0, dist))
	h = lerpf(h, maxf(h, water + 0.18), bank)
	h = lerpf(h, water - 1.34, channel)
	var causeway := (1.0 - smoothstep(1.3, 3.75, absf(z - BRIDGE_Z))) * smoothstep(2.98, 4.7, dist) * (1.0 - smoothstep(5.2, 9.0, dist))
	h = lerpf(h, 0.06, causeway)
	for house in HOUSES:
		var center: Vector2 = house[0]
		var d := (Vector2(x, z) - center).abs() - Vector2(float(house[1]), float(house[2])) * 0.5
		var pad := 1.0 - smoothstep(0.20, 1.45, maxf(d.x, d.y))
		if pad > 0.0:
			h = lerpf(h, base_height(center.x, -center.y), pad)
	var centro: Vector2 = CENTRO_MONSTROS[0]
	var lado := (Vector2(x, z) - centro).abs() - Vector2(CENTRO_MONSTROS[1]) * 0.5
	var assento := 1.0 - smoothstep(0.0, 2.2, maxf(lado.x, lado.y))
	if assento > 0.0:
		h = lerpf(h, float(CENTRO_MONSTROS[2]), assento)
	return h

static func base_height(x: float, y: float) -> float:
	var flat := clampf((absf(x) + absf(y) - 10.0) / 9.0, 0.0, 1.0)
	var meadow := flat * (sin(x * 0.28) * 0.25 + cos(y * 0.32) * 0.4 + sin((x + y) * 0.52) * 0.10)
	meadow -= minf(4.7, maxf(0.0, y - 11.0) * 0.23)
	var outer := smoothstep(18.0, 50.0, maxf(absf(x) * 0.79, absf(y)))
	var hills := 2.0 * sin(x * 0.06 + y * 0.034) + 2.2 * cos(y * 0.067 - x * 0.025)
	var ridge_center := 88.0 + 8.0 * sin(x * 0.031)
	var ridge_shape := exp(-pow((y - ridge_center) / 22.0, 2.0))
	var peaks := 17.0 + 5.0 * sin(x * 0.084) + 3.1 * cos(x * 0.174) + 1.8 * sin(x * 0.254 + y * 0.20)
	var valley_gap := smoothstep(3.0, 19.0, absf(x - river_x(-y)))
	var ridges := ridge_shape * peaks * smoothstep(38.0, 57.0, y) * lerpf(0.25, 1.0, valley_gap)
	var side := 12.0 * smoothstep(39.0, 101.0, absf(x)) * (0.67 + 0.33 * cos(y * 0.072))
	var mill_offset := (Vector2(x, -y) - MILL) / Vector2(11.8, 10.3)
	var knoll := 10.7 * (1.0 - smoothstep(0.20, 2.27, mill_offset.length()))
	var valley := meadow + outer * (hills + side) + ridges
	var crest := 1.0 - smoothstep(0.22, 0.57, mill_offset.length())
	return lerpf(valley + knoll, 9.35, crest)

static func under_house(x: float, y: float) -> bool:
	var position := Vector2(x, -y)
	if position.distance_to(MILL) < 2.6 or absf(x - river_x(-y)) < 3.5:
		return true
	for house in HOUSES:
		var center: Vector2 = house[0]
		var gap := (position - center).abs() - Vector2(float(house[1]), float(house[2])) * 0.5
		if maxf(gap.x, gap.y) < 0.32:
			return true
	var lado_centro := (position - Vector2(CENTRO_MONSTROS[0])).abs() - Vector2(CENTRO_MONSTROS[1]) * 0.5
	if maxf(lado_centro.x, lado_centro.y) < 0.6:
		return true
	for field in FIELDS:
		if field.has_point(position):
			return true
	return absf(x) < 3.42 and y > -1.61 and y < 3.52 or absf(x + 0.9) < 0.88 and y > -2.86 and y < -1.40
