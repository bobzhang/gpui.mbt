///|
/// A snapped device-pixel rectangle.
#derive(Eq)
pub(all) struct SnappedBounds {
  left : Int32
  top : Int32
  right : Int32
  bottom : Int32
}

///|
/// Cover bounds snap outward to the device pixel grid.
pub fn cover_bounds(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
  scale : Double,
) -> SnappedBounds? {
  if width <= 0.0 || height <= 0.0 {
    return None
  }
  Some({
    left: (x * scale).floor().to_int(),
    top: (y * scale).floor().to_int(),
    right: ((x + width) * scale).ceil().to_int(),
    bottom: ((y + height) * scale).ceil().to_int(),
  })
}

///|
/// A spread shadow shape is empty when the spread collapses width or height.
pub fn shadow_shape_empty(
  width : Double,
  height : Double,
  spread : Double,
) -> Bool {
  width + spread * 2.0 <= 0.0 || height + spread * 2.0 <= 0.0
}

///|
/// Collapsed inset shadow holes snap to a zero-size integral point.
pub fn inset_hole_is_empty(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
  spread : Double,
  scale : Double,
) -> Bool {
  let hole_width = width - spread * 2.0
  let hole_height = height - spread * 2.0
  if hole_width > 0.0 || hole_height > 0.0 {
    return false
  }
  let snapped_x : Int32 = (x * scale).floor().to_int()
  let snapped_y : Int32 = (y * scale).floor().to_int()
  // Both coordinates are integer device pixels after snapping.
  snapped_x == snapped_x && snapped_y == snapped_y
}

///|
/// Underline device bounds round outward to device pixels.
pub fn underline_device_bounds(
  x : Double,
  width : Double,
  scale : Double,
) -> (Int32, Int32) {
  ((x * scale).ceil().to_int(), ((x + width) * scale).ceil().to_int())
}

///|
/// Device columns covered by an underline after excluding a range.
pub fn underline_columns(
  left : Int32,
  right : Int32,
  exclude_left : Int32,
  exclude_right : Int32,
) -> Array[Int32] {
  let columns : Array[Int32] = []
  for column in left..<right {
    if column < exclude_left || column >= exclude_right {
      columns.push(column)
    }
  }
  columns
}

///|
/// A horizontal device-pixel span.
#derive(Eq)
pub(all) struct MaskSpan {
  left : Int32
  right : Int32
}

///|
/// Content-mask intersection used by excluded underscores.
pub fn underline_mask_span(
  mask_left : Double,
  mask_right : Double,
  origin_x : Double,
  width : Double,
  exclude_left : Double,
  exclude_right : Double,
) -> Array[MaskSpan] {
  let start = mask_left.max(origin_x)
  let end = mask_right.min(origin_x + width)
  let spans : Array[MaskSpan] = []
  if start < exclude_left {
    spans.push({
      left: start.ceil().to_int(),
      right: end.min(exclude_left).ceil().to_int(),
    })
  }
  if end > exclude_right {
    spans.push({
      left: start.max(exclude_right).ceil().to_int(),
      right: end.ceil().to_int(),
    })
  }
  spans
}

///|
/// Snapped vertical content-mask edges.
pub fn mask_vertical_snapped(
  top : Double,
  bottom : Double,
  scale : Double,
) -> (Int32, Int32) {
  ((top * scale).floor().to_int(), (bottom * scale).ceil().to_int())
}
