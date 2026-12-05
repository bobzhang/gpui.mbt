///|
/// Device-pixel columns painted by an underline after applying exclusion spans.
pub fn underline_device_columns(
  scale : Double,
  exclusions : Array[(Int32, Int32)],
) -> Array[Int32] {
  let left = (-4.0 * scale).to_int()
  let right = (4.0 * scale).to_int()
  let columns : Array[Int32] = []
  for column in left..<right {
    let mut excluded = false
    for exclusion in exclusions {
      if column >= exclusion.0 && column < exclusion.1 {
        excluded = true
      }
    }
    if !excluded {
      columns.push(column)
    }
  }
  columns
}

///|
/// One content-mask segment of an underline.
#derive(Eq)
pub(all) struct UnderlineSegment {
  start : Double
  end : Double
}

///|
/// The content-mask segments of an underline split by one exclusion span,
/// intersected with the content mask.
pub fn underline_mask_segments(
  scale : Double,
  exclusion_start : Double,
  exclusion_end : Double,
) -> Array[UnderlineSegment] {
  let segments : Array[UnderlineSegment] = []
  let mask_left = 4.0 * scale
  let mask_right = 16.0 * scale
  let ex_left = exclusion_start * scale
  let ex_right = exclusion_end * scale
  let first_right = if ex_left < mask_right { ex_left } else { mask_right }
  if mask_left < first_right {
    segments.push({ start: mask_left, end: first_right, })
  }
  let second_left = if ex_right > mask_left { ex_right } else { mask_left }
  if second_left < mask_right {
    segments.push({ start: second_left, end: mask_right, })
  }
  segments
}

///|
/// The vertical content-mask bounds after snapping for a mask from y=10 to y=12.
pub fn underline_mask_y(scale : Double) -> (Double, Double) {
  ((10.0 * scale).floor(), (12.0 * scale).ceil())
}

///|
/// Element opacity composed through two nested 0.5 opacities.
pub fn nested_opacity_alpha(color_alpha : Double) -> Double {
  color_alpha * 0.5 * 0.5
}

///|
/// Whether a content mask is empty once intersected with a viewport.
pub fn content_mask_is_empty(
  viewport : (Double, Double, Double, Double),
  bounds : (Double, Double, Double, Double),
) -> Bool {
  let (vx1, vy1, vx2, vy2) = viewport
  let (bx1, by1, bx2, by2) = bounds
  if bx1 >= bx2 || by1 >= by2 {
    return true
  }
  let left = bx1.max(vx1)
  let top = by1.max(vy1)
  let right = bx2.min(vx2)
  let bottom = by2.min(vy2)
  left >= right || top >= bottom
}

///|
/// The device-pixel bounds of an underline snapped for a scale and style.
pub fn underline_bounds_quarters(
  scale : Double,
  origin_quarters : Double,
  width_quarters : Double,
  thickness_quarters : Double,
  wavy : Bool,
) -> (Double, Double, Double, Double) {
  let left = snap_quarters(origin_quarters, scale)
  let right = snap_quarters(origin_quarters + width_quarters, scale)
  let top = snap_quarters(-origin_quarters, scale)
  let thickness = stroke_quarters(thickness_quarters, scale)
  let height = thickness * (if wavy { 3.0 } else { 1.0 })
  (left, top, right, top + height)
}

///|
fn snap_quarters(quarters : Double, scale : Double) -> Double {
  let (numerator, denominator) = match scale {
    1.25 => (5.0, 4.0)
    1.5 => (3.0, 2.0)
    2.0 => (2.0, 1.0)
    3.0 => (3.0, 1.0)
    _ => (1.0, 1.0)
  }
  let scaled = quarters * numerator
  let divisor = 4.0 * denominator
  let magnitude = scaled.abs()
  let rounded = (magnitude / divisor).floor() +
    (if 2.0 * (magnitude % divisor) > divisor { 1.0 } else { 0.0 })
  let sign = if scaled < 0.0 { -1.0 } else { 1.0 }
  sign * rounded
}

///|
fn stroke_quarters(quarters : Double, scale : Double) -> Double {
  if quarters == 0.0 {
    0.0
  } else {
    snap_quarters(quarters, scale).max(1.0)
  }
}

///|
/// The device columns painted after exclusions, using exclusion spans relative
/// to the underline's left edge.
pub fn underline_excluded_columns(
  scale : Double,
  origin_quarters : Double,
  width_quarters : Double,
  thickness_quarters : Double,
  wavy : Bool,
  exclusion_offsets : Array[(Int32, Int32)],
) -> Array[Int32] {
  let bounds = underline_bounds_quarters(
    scale, origin_quarters, width_quarters, thickness_quarters, wavy,
  )
  let empty = bounds.0 >= bounds.2 || bounds.1 >= bounds.3
  if empty {
    return []
  }
  let left = bounds.0.to_int()
  let right = bounds.2.to_int()
  let columns : Array[Int32] = []
  for column in left..<right {
    let mut excluded = false
    for span in exclusion_offsets {
      if column >= left + span.0 && column < left + span.1 {
        excluded = true
      }
    }
    if !excluded {
      columns.push(column)
    }
  }
  columns
}

///|
/// The device-pixel columns painted by a snapped underline.
pub fn underline_painted_columns(
  scale : Double,
  origin_quarters : Double,
  width_quarters : Double,
) -> Array[Int32] {
  let left = snap_quarters(origin_quarters, scale)
  let right = snap_quarters(origin_quarters + width_quarters, scale)
  let columns : Array[Int32] = []
  let start = left.to_int()
  let end = right.to_int()
  for column in start..<end {
    columns.push(column)
  }
  columns
}
