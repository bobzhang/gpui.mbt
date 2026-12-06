///|
/// A rectangle in logical pixels.
#derive(Eq)
pub(all) struct Rect {
  x : Double
  y : Double
  width : Double
  height : Double
}

///|
/// Snap an anchored overlay into the window.
pub fn snap_to_window(
  origin : (Double, Double),
  size : (Double, Double),
  window : (Double, Double),
) -> (Double, Double) {
  let max_x = (window.0 - size.0).max(0.0)
  let max_y = (window.1 - size.1).max(0.0)
  (origin.0.max(0.0).min(max_x), origin.1.max(0.0).min(max_y))
}

///|
/// Horizontal attach side: 0 = right of target, 1 = left of target,
/// 2 = centered, 3 = right without flipping sides.
pub fn attach_origin(
  target : Rect,
  menu : (Double, Double),
  window : (Double, Double),
  margin : Double,
  horizontal_side : Int32,
  vertical_side : Int32,
  vertical_mode : Int32,
  offset : (Double, Double),
) -> (Double, Double) {
  let preferred_right = target.x + target.width + offset.0
  let preferred_left = target.x - menu.0 - offset.0
  let centered = target.x + target.width / 2.0 - menu.0 / 2.0 + offset.0
  let mut x = match horizontal_side {
    0 => preferred_right
    1 => preferred_left
    2 => centered
    _ => target.x + offset.0
  }
  let mut snap = horizontal_side == 2 || horizontal_side == 3
  if horizontal_side == 0 || horizontal_side == 1 {
    let right_fits = preferred_right >= 0.0 &&
      preferred_right + menu.0 <= window.0
    let left_fits = preferred_left >= 0.0 && preferred_left + menu.0 <= window.0
    if !right_fits && left_fits {
      x = preferred_left
      snap = true
    } else if !right_fits && !left_fits {
      let right_overflow = (preferred_right + menu.0 - window.0).max(0.0) +
        (-preferred_right).max(0.0)
      let left_overflow = (preferred_left + menu.0 - window.0).max(0.0) +
        (-preferred_left).max(0.0)
      x = if left_overflow < right_overflow {
        preferred_left
      } else {
        preferred_right
      }
      snap = true
    }
  }
  if snap {
    x = x.max(margin).min(window.0 - menu.0 - margin)
  } else {
    x = x.max(0.0).min(window.0 - menu.0)
  }
  let below = target.y + target.height + offset.1
  let above = target.y - menu.1 - offset.1
  let mut y = if vertical_mode == 0 {
    target.y + offset.1
  } else if vertical_side == 0 {
    below
  } else {
    above
  }
  if vertical_mode == 1 && vertical_side == 0 && below + menu.1 > window.1 {
    y = above
  } else if vertical_mode == 1 && vertical_side == 1 && above < 0.0 {
    y = below
  }
  y = y.max(0.0).min(window.1 - menu.1)
  (x, y)
}

///|
pub fn rect(x : Double, y : Double, width : Double, height : Double) -> Rect {
  { x, y, width, height, }
}
