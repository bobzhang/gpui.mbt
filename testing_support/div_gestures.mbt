///|
/// Scroll handle alignment: align the oversized child's start edge to the viewport.
pub fn scroll_align_offset(
  viewport_x : Double,
  viewport_y : Double,
  child_x : Double,
  child_y : Double,
) -> (Double, Double) {
  (viewport_x - child_x, viewport_y - child_y)
}

///|
/// Mouse-down-out listeners fire only when no window prompt is active.
pub fn mouse_down_out_fires(prompt_active : Bool) -> Bool {
  !prompt_active
}

///|
/// A touch tap outside an element fires mouse-down-out only on release.
pub fn touch_tap_counts(started_moved : Bool) -> (Int32, Int32) {
  ignore(started_moved)
  (0, 1)
}

///|
/// Panning past the threshold or cancelling a touch does not fire mouse-down-out.
pub fn touch_pan_or_cancel_fires(movement : Double, cancelled : Bool) -> Bool {
  if cancelled {
    return false
  }
  movement <= 4.0
}

///|
/// A long press shows the tooltip until the touch ends.
pub fn long_press_tooltip_states() -> Array[String] {
  ["visible", "visible", "none"]
}
