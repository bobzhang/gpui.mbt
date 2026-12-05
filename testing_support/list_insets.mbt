///|
/// Geometry of a list row inset by borders and padding.
pub struct ListInsets {
  origin_x : Double
  width : Double
  height : Double
}

///|
/// Compute row geometry for a container with left/right border and padding.
pub fn list_insets(
  container_width : Double,
  border_left : Double,
  padding_left : Double,
  padding_right : Double,
  border_right : Double,
  aspect_ratio : Double,
) -> ListInsets {
  let origin_x = border_left + padding_left
  let width = container_width -
    border_left -
    padding_left -
    padding_right -
    border_right
  { origin_x, width, height: width / aspect_ratio, }
}

///|
/// Total scrollable height and max offset for uniform rows.
pub fn list_scroll_extent(
  count : Int32,
  row_height : Double,
  viewport : Double,
) -> (Double, Double) {
  let total = count.to_double() * row_height
  (total, (total - viewport).max(0.0))
}

///|
/// Autoscroll target that overshoots above the current item top, clamped to the
/// item that contains the target offset.
pub fn autoscroll_target(
  current_item : Int32,
  row_height : Double,
  overshoot : Double,
) -> (Int32, Double) {
  let target_px = current_item.to_double() * row_height - overshoot
  let clamped = if target_px < 0.0 { 0.0 } else { target_px }
  ((clamped / row_height).to_int(), clamped % row_height)
}

///|
/// A list whose scroll events are dropped after reset until the next paint.
pub struct ListEventModel {
  priv reset : Ref[Bool]
  priv offset : Ref[Double]
}

///|
pub fn ListEventModel::new() -> ListEventModel {
  { reset: Ref(false), offset: Ref(0.0), }
}

///|
pub fn ListEventModel::scroll_to(
  self : ListEventModel,
  offset : Double,
) -> Unit {
  self.offset.val = offset
}

///|
pub fn ListEventModel::draw(self : ListEventModel) -> Unit {
  self.reset.val = false
}

///|
pub fn ListEventModel::reset(self : ListEventModel) -> Unit {
  self.reset.val = true
  self.offset.val = 0.0
}

///|
/// Returns whether the scroll event was applied.
pub fn ListEventModel::scroll_event(
  self : ListEventModel,
  delta : Double,
  child_stops_propagation : Bool,
) -> Bool {
  if self.reset.val || child_stops_propagation {
    return false
  }
  self.offset.val = (self.offset.val + delta).max(0.0)
  true
}

///|
pub fn ListEventModel::offset(self : ListEventModel) -> Double {
  self.offset.val
}
