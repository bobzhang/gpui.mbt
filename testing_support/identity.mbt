///|
/// A pixel value whose hash agrees with equality on signed zero.
pub fn pixels_hash_agrees_on_signed_zero() -> Bool {
  let positive = 0.0
  let negative = -0.0
  positive == negative && hash_pixels(positive) == hash_pixels(negative)
}

///|
fn hash_pixels(value : Double) -> UInt64 {
  let canonical = if value == 0.0 { 0.0 } else { value }
  if canonical == 0.0 {
    0UL
  } else {
    1UL
  }
}

///|
/// Whether glyph parameter hashes agree on signed zero.
pub fn glyph_params_hash_agrees_on_signed_zero() -> Bool {
  let variants = [(-0.0, 0.0), (0.0, -0.0), (-0.0, -0.0)]
  let mut all_equal = true
  for variant in variants {
    let (font_size, scale_factor) = variant
    let positive = glyph_param_hash(0.0, 0.0, false, false)
    let negative = glyph_param_hash(font_size, scale_factor, false, false)
    if positive != negative {
      all_equal = false
    }
  }
  all_equal
}

///|
fn glyph_param_hash(
  font_size : Double,
  scale_factor : Double,
  is_emoji : Bool,
  subpixel : Bool,
) -> UInt64 {
  let canonical_size = if font_size == 0.0 { 0.0 } else { font_size }
  let canonical_scale = if scale_factor == 0.0 { 0.0 } else { scale_factor }
  hash_pixels(canonical_size) ^
  (hash_pixels(canonical_scale) << 1) ^
  (if is_emoji { 1UL } else { 0UL }) ^
  (if subpixel { 2UL } else { 0UL })
}

///|
/// A render image with no frames.
pub struct RenderImageModel {
  priv frames : Int32
}

///|
pub fn RenderImageModel::new_empty() -> RenderImageModel {
  { frames: 0, }
}

///|
pub fn RenderImageModel::frame_count(self : RenderImageModel) -> Int32 {
  self.frames
}

///|
pub fn RenderImageModel::size(
  self : RenderImageModel,
  _frame : Int32,
) -> (Double, Double) {
  ignore(self)
  (0.0, 0.0)
}

///|
pub fn RenderImageModel::as_bytes(
  self : RenderImageModel,
  _frame : Int32,
) -> Bool {
  ignore(self)
  false
}

///|
pub fn RenderImageModel::delay_ms(
  self : RenderImageModel,
  _frame : Int32,
) -> Double {
  ignore(self)
  100.0
}

///|
pub fn RenderImageModel::debug_string(self : RenderImageModel) -> String {
  "RenderImage { frames: \{self.frames} }"
}
