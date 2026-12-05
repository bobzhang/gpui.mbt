///|
/// A centered (offset, size) rectangle.
#derive(Eq)
pub(all) struct FitRect {
  x : Double
  y : Double
  width : Double
  height : Double
}

///|
/// Compute the visible tile rectangle for object-fit cover.
pub fn cover_tile(
  image_width : Double,
  image_height : Double,
  element_width : Double,
  element_height : Double,
) -> FitRect {
  let scale_x = element_width / image_width
  let scale_y = element_height / image_height
  let scale = if scale_x > scale_y { scale_x } else { scale_y }
  let scaled_width = image_width * scale
  let scaled_height = image_height * scale
  {
    x: (scaled_width - element_width) / 2.0,
    y: (scaled_height - element_height) / 2.0,
    width: element_width,
    height: element_height,
  }
}

///|
/// Compute the painted rectangle for object-fit contain.
pub fn contain_bounds(
  image_width : Double,
  image_height : Double,
  element_width : Double,
  element_height : Double,
) -> FitRect {
  let scale_x = element_width / image_width
  let scale_y = element_height / image_height
  let scale = if scale_x < scale_y { scale_x } else { scale_y }
  let width = image_width * scale
  let height = image_height * scale
  {
    x: (element_width - width) / 2.0,
    y: (element_height - height) / 2.0,
    width,
    height,
  }
}

///|
/// Clamp a corner radius to half of the visible covered bounds.
pub fn clamp_cover_radius(
  radius : Double,
  image_width : Double,
  image_height : Double,
  element_width : Double,
  element_height : Double,
) -> Double {
  let visible = cover_tile(
    image_width, image_height, element_width, element_height,
  )
  let limit = visible.width.min(visible.height) / 2.0
  radius.min(limit)
}

///|
/// Clamp a stale cached frame index to the replacement image's frame count.
/// Returns -1 when the image has no frames.
pub fn clamp_frame_index(cached : Int32, frame_count : Int32) -> Int32 {
  if frame_count <= 0 {
    -1
  } else if cached >= frame_count {
    frame_count - 1
  } else if cached < 0 {
    0
  } else {
    cached
  }
}

///|
/// Paint outcome for an image with no frames.
pub fn zero_frame_paint() -> (Int32, Bool) {
  (0, false)
}
