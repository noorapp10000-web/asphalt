extends RefCounted
## Static layout facts shared by the city builder, GPS and the map screen.
## The city is procedural (scripts/city.gd); these bounds match it exactly.

## Drivable-surface grid (2 m cells), origin = north-west corner (x, z).
const GRID_ORIGIN := Vector2(-310.0, -700.0)   # v48: extends north to z = -700
const CELL := 2.0
const GRID_W := 310
const GRID_H := 505
## Top-down map bounds (x, z) and size in metres.
const MAP_MIN := Vector2(-310.0, -700.0)   # v48: Sayeda Zeinab district
const MAP_SIZE := Vector2(620.0, 1010.0)

## "face" = direction from the sign towards the street it faces.
const POIS := [
	{"en": "Asfalt Station — Downtown", "ar": "محطة ع الأسفلت — وسط البلد", "pos": Vector3(-30.0, 0.0, -30.0), "kind": "fuel"},
	{"en": "Parking Challenges", "ar": "تحديات الركن", "pos": Vector3(46.0, 0.0, 46.0), "kind": "lot"},
	{"en": "Tahrir Square", "ar": "ميدان التحرير", "pos": Vector3(0.0, 0.0, 0.0), "kind": "city"},
	{"en": "Nile Canal Bridges", "ar": "كباري الترعة", "pos": Vector3(0.0, 0.0, 135.0), "kind": "city"},
	{"en": "Al-Azhar Park", "ar": "حديقة الأزهر", "pos": Vector3(-135.0, 0.0, 45.0), "kind": "city"},
	{"en": "Koshary El-Tahrir", "ar": "كشري التحرير", "pos": Vector3(10.3, 0.0, -45.0), "kind": "food", "face": Vector3(-1, 0, 0)},
	{"en": "Abou Tarek Grill", "ar": "مشويات أبو طارق", "pos": Vector3(-98.3, 0.0, -135.0), "kind": "food", "face": Vector3(1, 0, 0)},
	{"en": "Café Riche", "ar": "كافيه ريش", "pos": Vector3(-10.3, 0.0, 45.0), "kind": "cafe", "face": Vector3(1, 0, 0)},
	{"en": "El Fishawy Café", "ar": "قهوة الفيشاوي", "pos": Vector3(188.3, 0.0, -45.0), "kind": "cafe", "face": Vector3(-1, 0, 0)},
]
