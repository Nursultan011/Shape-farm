class_name Palette
extends RefCounted
## Общая палитра «Shape Farm: Match Party». Яркая, сочная, конфетная.
## Добавлять можно, менять существующие ключи — только через оркестратора.

## Цвета фигурок: [основной, светлый (блик/верх), тёмный (низ/обводка)].
const PIECES := [
	[Color("#ff4d6d"), Color("#ff9eb0"), Color("#b3123a")],  # 0 красный — сердечко/круг
	[Color("#3d8bff"), Color("#9cc6ff"), Color("#1d4fb8")],  # 1 синий — квадрат
	[Color("#3ddc5a"), Color("#a6f5b4"), Color("#14903a")],  # 2 зелёный — листик/треугольник
	[Color("#ffc928"), Color("#fff09a"), Color("#d98a00")],  # 3 жёлтый — ромб
	[Color("#a65bff"), Color("#d6b3ff"), Color("#6324c4")],  # 4 фиолетовый — звезда
	[Color("#ff8a1f"), Color("#ffc58f"), Color("#c24f00")],  # 5 оранжевый — шестиугольник
]
const PIECE_NAMES := ["Клубничка", "Черничка", "Листик", "Солнышко", "Звёздочка", "Тыковка"]
const SHAPE_IDS := ["circle", "square", "triangle", "diamond", "star", "hexagon"]

const GOLD := Color("#ffd23f")
const GOLD_DARK := Color("#e08a00")
const WHITE := Color("#ffffff")
const INK := Color("#3a1f5c")          # тёмный фиолетовый для текста на светлом
const INK_SOFT := Color("#6b4f8f")
const OUTLINE := Color("#2b1450")      # обводка текста

# UI
const PANEL := Color("#fff7e8")
const PANEL_EDGE := Color("#ffb347")
const BTN_GREEN := Color("#35d05c")
const BTN_GREEN_DARK := Color("#1e9a3f")
const BTN_BLUE := Color("#3fa9ff")
const BTN_BLUE_DARK := Color("#1f6fd1")
const BTN_ORANGE := Color("#ff9f1c")
const BTN_ORANGE_DARK := Color("#d06b00")
const BTN_PINK := Color("#ff5c9a")
const BTN_PINK_DARK := Color("#c42a68")
const BTN_GREY := Color("#b9b3c9")
const BTN_GREY_DARK := Color("#857d99")
const DANGER := Color("#ff3b5c")

# Поле
const BOARD_BG := Color("#2b1a5a", 0.55)
const CELL_A := Color("#fff4d6", 0.92)
const CELL_B := Color("#ffe8b8", 0.92)
const GRASS_1 := Color("#7fe06a")
const GRASS_2 := Color("#43b83a")
const HAY := Color("#f2c14e")
const HAY_DARK := Color("#b8791f")
const ICE := Color("#bfefff", 0.75)
const ICE_EDGE := Color("#ffffff", 0.9)
const CARROT := Color("#ff7a1a")
const CARROT_LEAF := Color("#2fbf4a")

## Зоны карты: по 10 уровней.
const ZONES := [
	{"name": "Солнечный луг", "sky_top": Color("#5fd3ff"), "sky_bottom": Color("#b8f7a0"), "accent": Color("#35d05c")},
	{"name": "Ягодная долина", "sky_top": Color("#ff8fc8"), "sky_bottom": Color("#ffd1e8"), "accent": Color("#ff4d6d")},
	{"name": "Подсолнуховое поле", "sky_top": Color("#ffb347"), "sky_bottom": Color("#fff1a8"), "accent": Color("#ffc928")},
	{"name": "Тыквенная ярмарка", "sky_top": Color("#ff7b54"), "sky_bottom": Color("#ffd6a5"), "accent": Color("#ff8a1f")},
	{"name": "Черничный лес", "sky_top": Color("#5b6cff"), "sky_bottom": Color("#b8c4ff"), "accent": Color("#3d8bff")},
	{"name": "Звёздная мельница", "sky_top": Color("#7a3cff"), "sky_bottom": Color("#e0b3ff"), "accent": Color("#a65bff")},
	{"name": "Зимний амбар", "sky_top": Color("#4fc3f7"), "sky_bottom": Color("#e8fbff"), "accent": Color("#7fd8ff")},
	{"name": "Радужные холмы", "sky_top": Color("#ff5c9a"), "sky_bottom": Color("#9cf7ff"), "accent": Color("#ffd23f")},
]


static func piece(color_idx: int) -> Color:
	return PIECES[posmod(color_idx, PIECES.size())][0]


static func piece_light(color_idx: int) -> Color:
	return PIECES[posmod(color_idx, PIECES.size())][1]


static func piece_dark(color_idx: int) -> Color:
	return PIECES[posmod(color_idx, PIECES.size())][2]


static func zone(index: int) -> Dictionary:
	return ZONES[posmod(index, ZONES.size())]
