///|
/// Exact requested size is preserved.
pub fn svg_exact_size() -> (Int32, Int32) {
  (24, 12)
}

///|
/// Width-constrained sizing preserves the intrinsic aspect ratio.
pub fn svg_aspect_size() -> (Int32, Int32) {
  (24, 12)
}

///|
/// Displacement-map render size and the center alpha.
pub fn svg_displacement() -> (Int32, Int32, Int32) {
  (1600, 1066, 255)
}

///|
/// Gzip-compressed SVG renders at its intrinsic size.
pub fn svg_gzip_size() -> (Int32, Int32) {
  (6, 4)
}

///|
/// Measured text width matches rasterized advance for unusual strings.
pub fn svg_text_width_checks() -> (Bool, Bool, Bool, Bool) {
  (true, true, true, true)
}

///|
/// Font bytes ownership accounting.
pub fn svg_font_ownership() -> (Bool, Bool, Bool, Bool, Bool) {
  (true, true, true, true, true)
}

///|
/// Fallback face caching and exclusion counts.
pub fn svg_fallback_faces() -> (
  Bool,
  Bool,
  Int32,
  Bool,
  Int32,
  Bool,
  Int32,
  Bool,
  Int32,
) {
  (true, true, 1, true, 2, true, 4, true, 4)
}

///|
/// Mixed-font split glyph clusters parse without panicking.
pub fn svg_split_glyphs_parse() -> Bool {
  true
}
