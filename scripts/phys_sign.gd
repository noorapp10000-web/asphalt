extends RefCounted
## v18 — description of one physical sign / lettering job.
## city._label() returns one of these instead of a Label3D. The fields
## mirror the Label3D properties older code sets (font, font_size, modulate,
## outline_*, position, rotation) so every call site keeps working, but the
## text is finally built as raised geometry (TextMesh glyphs) on a real
## plate, merged into a few per-chunk kit meshes (city._build_phys_signs).
var text := ""
var font: Font
var font_size := 32
var modulate := Color.WHITE
var outline_size := 0
var outline_modulate := Color(0, 0, 0, 1)
var position := Vector3.ZERO
var rotation := Vector3.ZERO
var billboard := false
var vis := 90.0
var plate := false        # force a backing plate even without an outline
var glow := 0.35          # letter emission (lit letters / reflective film)
# Label3D-compatible fields that have no meaning for physical lettering.
var double_sided := false
var pixel_size := 0.005
var width := 0.0
var horizontal_alignment := 1
var autowrap_mode := 0
var visibility_range_end := 0.0
var shaded := true
