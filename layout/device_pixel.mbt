///|
/// Round to the nearest integer with 0.5 ties toward zero. This is the
/// device-pixel policy used by layout snapping.
pub fn round_half_toward_zero(value : Double) -> Double {
  let magnitude = if value < 0.0 { -value } else { value }
  let rounded = (magnitude - 0.5).ceil()
  if value < 0.0 {
    -rounded
  } else {
    rounded
  }
}

///|
/// Snap one logical coordinate to the device-pixel grid and return it in the
/// same logical units.
pub fn round_to_device_pixel(logical : Double, scale_factor : Double) -> Double {
  round_half_toward_zero(logical * scale_factor)
}

///|
/// Snap a stroke width. Zero stays zero; any other width is at least one
/// device pixel and negative widths are clamped before snapping.
pub fn round_stroke_to_device_pixel(
  logical : Double,
  scale_factor : Double,
) -> Double {
  if logical == 0.0 {
    0.0
  } else {
    let clamped = if logical > 0.0 { logical } else { 0.0 }
    let snapped = round_to_device_pixel(clamped, scale_factor)
    if snapped > 1.0 {
      snapped
    } else {
      1.0
    }
  }
}

///|
/// Floor one logical coordinate onto the device-pixel grid.
pub fn floor_to_device_pixel(logical : Double, scale_factor : Double) -> Double {
  (logical * scale_factor).floor()
}

///|
/// Ceil one logical coordinate onto the device-pixel grid.
pub fn ceil_to_device_pixel(logical : Double, scale_factor : Double) -> Double {
  (logical * scale_factor).ceil()
}
