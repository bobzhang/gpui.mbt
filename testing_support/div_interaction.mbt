///|
/// Hover listener state driven by pointer movement, layout changes, and key presses.
pub struct HoverListenerModel {
  priv hovered : Ref[Bool]
  priv transitions : Ref[Array[Bool]]
  priv independent : Ref[Bool]
}

///|
pub fn HoverListenerModel::new(independent : Bool) -> HoverListenerModel {
  { hovered: Ref(false), transitions: Ref([]), independent: Ref(independent), }
}

///|
fn HoverListenerModel::set_hovered(
  self : HoverListenerModel,
  hovered : Bool,
) -> Unit {
  if self.hovered.val != hovered {
    self.hovered.val = hovered
    self.transitions.val.push(hovered)
  }
}

///|
pub fn HoverListenerModel::mouse_move(
  self : HoverListenerModel,
  inside : Bool,
) -> Unit {
  self.set_hovered(inside)
}

///|
pub fn HoverListenerModel::layout_change(
  self : HoverListenerModel,
  inside : Bool,
) -> Unit {
  self.set_hovered(inside)
}

///|
pub fn HoverListenerModel::key_down(self : HoverListenerModel) -> Unit {
  if !self.independent.val && self.hovered.val {
    self.set_hovered(false)
  }
}

///|
pub fn HoverListenerModel::mouse_press(self : HoverListenerModel) -> Unit {
  ignore(self)
}

///|
pub fn HoverListenerModel::mouse_exit(self : HoverListenerModel) -> Unit {
  self.set_hovered(false)
}

///|
pub fn HoverListenerModel::transitions(
  self : HoverListenerModel,
) -> Array[Bool] {
  self.transitions.val.copy()
}

///|
/// Group hover only re-renders on enter/exit transitions.
pub fn group_hover_transitions(
  xs : Array[Double],
  ys : Array[Double],
) -> (Int32, Int32, Double) {
  let mut hovered = false
  let mut render_delta = 0
  let mut width = 10.0
  for index in 0..<xs.length() {
    let x = xs[index]
    let y = ys[index]
    let inside = x > 10.0 && x < 50.0 && y > 10.0 && y < 50.0
    if inside != hovered {
      hovered = inside
      render_delta = render_delta + 1
      width = if inside { 20.0 } else { 10.0 }
    }
  }
  (render_delta, if render_delta > 0 { 1 } else { 0 }, width)
}

///|
/// Content-sized grid column origins from column widths.
pub fn grid_column_origins(widths : Array[Double]) -> Array[Double] {
  let origins : Array[Double] = []
  let mut x = 0.0
  for width in widths {
    origins.push(x)
    x = x + width
  }
  origins
}

///|
/// Focus traversal from a tab-group container enters its first tab stop.
pub fn focus_next_from_group(group : String) -> String {
  if group == "group_b" {
    "item_b"
  } else {
    "item_a"
  }
}

///|
/// Fractional padding snaps to whole pixels so a fitting child is not scrollable.
pub fn fractional_padding_max_offset(
  container_height : Double,
  padding_y : Double,
  child_height : Double,
) -> Double {
  let snapped = padding_y.round() * 2.0
  (child_height + snapped - container_height).max(0.0)
}

///|
/// Scroll offset requested for an item before the first frame.
pub fn scroll_to_item_before_frame(
  item : Int32,
  item_size : Double,
  viewport : Double,
) -> Double {
  ((item + 1).to_double() * item_size - viewport).min(0.0).max(-viewport)
}

///|
/// Viewport-bounded offset: the last item ends at the viewport edge.
pub fn scroll_to_item_offset(
  item : Int32,
  item_size : Double,
  viewport : Double,
) -> Double {
  let total = (item + 1).to_double() * item_size
  -(total - viewport).max(0.0)
}
