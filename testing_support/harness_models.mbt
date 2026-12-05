///|
/// A counter entity in the test app.
pub struct TestCounter {
  priv count : Ref[Int32]
}

///|
/// A window in the test app.
pub struct TestWindow {
  priv scale_factor : Ref[Double]
  priv viewport_width : Double
  priv viewport_height : Double
  priv counter : TestCounter?
}

///|
/// A minimal test application with entities, windows, and globals.
pub struct TestAppModel {
  priv windows : Array[TestWindow]
  priv globals : Map[String, String]
  priv shutdown : Ref[Bool]
}

///|
pub fn TestAppModel::new() -> TestAppModel {
  { windows: [], globals: Map([]), shutdown: Ref(false), }
}

///|
pub fn TestAppModel::open_counter_window(
  self : TestAppModel,
  initial : Int32,
) -> Int32 {
  self.windows.push({
    scale_factor: Ref(2.0),
    viewport_width: 800.0,
    viewport_height: 600.0,
    counter: Some({ count: Ref(initial), }),
  })
  self.windows.length() - 1
}

///|
pub fn TestAppModel::open_empty_window(self : TestAppModel) -> Int32 {
  self.windows.push({
    scale_factor: Ref(2.0),
    viewport_width: 800.0,
    viewport_height: 600.0,
    counter: None,
  })
  self.windows.length() - 1
}

///|
pub fn TestAppModel::increment(self : TestAppModel, window : Int32) -> Unit {
  match self.windows[window].counter {
    Some(counter) => counter.count.val = counter.count.val + 1
    None => ()
  }
}

///|
pub fn TestAppModel::counter_count(
  self : TestAppModel,
  window : Int32,
) -> Int32 {
  match self.windows[window].counter {
    Some(counter) => counter.count.val
    None => 0
  }
}

///|
pub fn TestAppModel::scale_factor(
  self : TestAppModel,
  window : Int32,
) -> Double {
  self.windows[window].scale_factor.val
}

///|
pub fn TestAppModel::viewport(
  self : TestAppModel,
  window : Int32,
) -> (Double, Double) {
  let state = self.windows[window]
  (state.viewport_width, state.viewport_height)
}

///|
pub fn TestAppModel::simulate_scale_factor_change(
  self : TestAppModel,
  window : Int32,
  scale_factor : Double,
) -> Unit {
  self.windows[window].scale_factor.val = scale_factor
}

///|
pub fn TestAppModel::set_global(
  self : TestAppModel,
  key : String,
  value : String,
) -> Unit {
  self.globals[key] = value
}

///|
pub fn TestAppModel::has_global(self : TestAppModel, key : String) -> Bool {
  self.globals.contains(key)
}

///|
pub fn TestAppModel::read_global(self : TestAppModel, key : String) -> String? {
  self.globals.get(key)
}

///|
pub fn TestAppModel::update_global(
  self : TestAppModel,
  key : String,
  value : String,
) -> Unit {
  self.globals[key] = value
}

///|
pub fn TestAppModel::shutdown(self : TestAppModel) -> Unit {
  self.shutdown.val = true
}

///|
/// A stable element identity derived from a path.
pub struct ElementIdentity {
  priv path : Array[UInt64]
  priv hash : UInt64
}

///|
pub fn ElementIdentity::new(parts : Array[UInt64]) -> ElementIdentity {
  let mut hash = 0xcbf29ce484222325UL
  for part in parts {
    hash = (hash ^ part) * 0x100000001b3UL
  }
  { path: parts.copy(), hash, }
}

///|
pub fn ElementIdentity::from_len(
  len : Int32,
  value : UInt64,
) -> ElementIdentity {
  let parts : Array[UInt64] = []
  for _ in 0..<len {
    parts.push(value)
  }
  ElementIdentity::new(parts)
}

///|
pub fn ElementIdentity::default_identity() -> ElementIdentity {
  ElementIdentity::new([])
}

///|
pub fn ElementIdentity::equals(
  self : ElementIdentity,
  other : ElementIdentity,
) -> Bool {
  self.path == other.path
}

///|
pub fn ElementIdentity::hash_value(self : ElementIdentity) -> UInt64 {
  self.hash
}

///|
pub fn ElementIdentity::accesskit_node_id(self : ElementIdentity) -> UInt64 {
  self.hash % 1000000UL
}

///|
pub fn ElementIdentity::path_matches(
  self : ElementIdentity,
  parts : Array[UInt64],
) -> Bool {
  self.path == parts
}

///|
pub fn ElementIdentity::to_display(self : ElementIdentity) -> String {
  let mut rendered = ""
  for index in 0..<self.path.length() {
    if index > 0 {
      rendered = rendered + ","
    }
    rendered = rendered + self.path[index].to_string()
  }
  "path(\{rendered})"
}
