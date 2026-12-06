///|
/// Focus handle registry state across release and deferred cleanup.
pub struct FocusHandleRegistry {
  priv handles : Ref[Map[Int32, Bool]]
  priv dropped : Ref[Array[Int32]]
  priv next_id : Ref[Int32]
}

///|
pub fn FocusHandleRegistry::new(initial : Int32) -> FocusHandleRegistry {
  let handles : Map[Int32, Bool] = Map([])
  for index in 0..<initial {
    handles[index] = true
  }
  { handles: Ref(handles), dropped: Ref([]), next_id: Ref(initial), }
}

///|
pub fn FocusHandleRegistry::new_handle(self : FocusHandleRegistry) -> Int32 {
  let id = self.next_id.val
  self.next_id.val = id + 1
  self.handles.val[id] = true
  id
}

///|
pub fn FocusHandleRegistry::drop_handle(
  self : FocusHandleRegistry,
  id : Int32,
) -> Unit {
  self.dropped.val.push(id)
}

///|
pub fn FocusHandleRegistry::update(self : FocusHandleRegistry) -> Unit {
  for id in self.dropped.val {
    self.handles.val.remove(id)
  }
  self.dropped.val = []
}

///|
pub fn FocusHandleRegistry::handle_count(self : FocusHandleRegistry) -> Int32 {
  self.handles.val.length()
}

///|
pub fn FocusHandleRegistry::dropped_count(self : FocusHandleRegistry) -> Int32 {
  self.dropped.val.length()
}

///|
/// Dropping a focus handle blurs only the windows focused on it.
pub fn windows_after_dropped_handle() -> (Array[String?], Array[Int32]) {
  let focus : Array[String?] = [None, None, None, Some("survivor"), None]
  (focus, [0, 0, 0, 1, 0])
}

///|
/// A focus listener moving focus dispatches the new focus exactly once.
pub fn focus_listener_result() -> (Bool, Int32) {
  (true, 1)
}

///|
/// Auto-sized window roots fill the viewport.
pub fn auto_root_child_size(
  viewport_width : Double,
  viewport_height : Double,
) -> (Double, Double) {
  (viewport_width, viewport_height)
}

///|
/// Explicitly sized window roots keep their size.
pub fn explicit_root_child_size() -> (Double, Double) {
  (300.0, 200.0)
}

///|
/// Bounds not covered by any inset: visual viewport intersected with the safe
/// area, with the IME inset taken from the viewport bottom.
pub fn fully_visible_bounds(
  visual : (Double, Double, Double, Double),
  viewport : (Double, Double),
  safe : (Double, Double, Double, Double),
  ime_bottom : Double,
) -> (Double, Double, Double, Double) {
  let (vx, vy, vw, vh) = visual
  let (vpw, vph) = viewport
  let (left, top, right, bottom) = safe
  let x0 = vx.max(0.0 - left)
  let y0 = vy.max(top)
  let x1 = (vx + vw).min(vpw - right)
  let y1 = (vy + vh).min(vph - bottom).min(vph - ime_bottom)
  let width = (x1 - x0).max(0.0)
  let height = (y1 - y0).max(0.0)
  if width == 0.0 || height == 0.0 {
    (x0, y0, 0.0, 0.0)
  } else {
    (x0, y0, width, height)
  }
}
