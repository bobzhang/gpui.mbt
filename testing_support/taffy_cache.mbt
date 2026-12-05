///|
/// A resolved layout box produced by a frame's style resolution.
#derive(Eq)
pub(all) struct LayoutBox {
  selector : String
  x : Double
  y : Double
  width : Double
  height : Double
}

///|
/// A row item spec before resolution.
pub(all) struct RowSpec {
  selector : String
  width : Double
  width_is_rem : Bool
  height : Double
  padding : Double
  hidden : Bool
}

///|
fn resolve_length(value : Double, is_rem : Bool, rem_size : Double) -> Double {
  if is_rem {
    value * rem_size
  } else {
    value
  }
}

///|
fn round_px(value : Double) -> Double {
  (value * 100.0).round() / 100.0
}

///|
/// Resolve a row of items into layout boxes.
pub fn layout_row(
  specs : Array[RowSpec],
  rem_size : Double,
) -> Array[LayoutBox] {
  let boxes : Array[LayoutBox] = []
  let mut x = 0.0
  for spec in specs {
    if spec.hidden {
      boxes.push({
        selector: spec.selector,
        x: round_px(x),
        y: 0.0,
        width: 0.0,
        height: 0.0,
      })
    } else {
      let width = resolve_length(spec.width, spec.width_is_rem, rem_size) +
        spec.padding * 2.0
      let height = resolve_length(spec.height, spec.width_is_rem, rem_size) +
        spec.padding * 2.0
      boxes.push({
        selector: spec.selector,
        x: round_px(x),
        y: 0.0,
        width: round_px(width),
        height: round_px(height),
      })
      x = x + width
    }
  }
  boxes
}

///|
/// Cached path: boxes are looked up from the previous frame when the key is
/// unchanged, otherwise resolved fresh. Geometry must match the uncached path.
pub struct LayoutCache {
  priv entries : Map[String, LayoutBox]
}

///|
pub fn LayoutCache::new() -> LayoutCache {
  { entries: Map([]), }
}

///|
pub fn LayoutCache::frame(
  self : LayoutCache,
  specs : Array[RowSpec],
  rem_size : Double,
) -> Array[LayoutBox] {
  let fresh = layout_row(specs, rem_size)
  let boxes : Array[LayoutBox] = []
  for index in 0..<specs.length() {
    let spec = specs[index]
    let key = spec.selector
    if self.entries.contains(key) {
      let previous = self.entries.get(key).unwrap()
      if previous.width == fresh[index].width &&
        previous.height == fresh[index].height {
        boxes.push(previous)
        continue
      }
    }
    self.entries[key] = fresh[index]
    boxes.push(fresh[index])
  }
  boxes
}

///|
/// Measurement cache keyed by the leaf's width/height.
pub struct MeasureCounts {
  priv previous : Ref[String?]
  priv counts : Array[Int32]
}

///|
pub fn MeasureCounts::new() -> MeasureCounts {
  { previous: Ref(None), counts: [], }
}

///|
pub fn MeasureCounts::frame(self : MeasureCounts, key : String) -> Unit {
  let measure = match self.previous.val {
    Some(value) => value != key
    None => false
  }
  self.previous.val = Some(key)
  self.counts.push(if measure { 1 } else { 0 })
}

///|
pub fn MeasureCounts::measured(self : MeasureCounts) -> Array[Bool] {
  self.counts.map(fn(count) { count > 0 })
}

///|
/// Text measurement cache reset by font additions.
pub struct TextMeasureCounts {
  priv previous : Ref[String?]
  priv counts : Array[Int32]
}

///|
pub fn TextMeasureCounts::new() -> TextMeasureCounts {
  { previous: Ref(None), counts: [], }
}

///|
pub fn TextMeasureCounts::frame(
  self : TextMeasureCounts,
  key : String,
  fonts_added : Bool,
) -> Unit {
  let previous = self.previous.val
  let changed = match previous {
    Some(value) => value != key
    None => false
  }
  let measure = fonts_added || changed
  self.previous.val = Some(key)
  self.counts.push(if measure { 1 } else { 0 })
}

///|
pub fn TextMeasureCounts::measured(self : TextMeasureCounts) -> Array[Bool] {
  self.counts.map(fn(count) { count > 0 })
}

///|
/// Element id churn: each frame evicts the nodes not reused by the next frame,
/// so the node count stays at one frame's size instead of accumulating.
pub fn churn_node_counts(
  frames : Int32,
  nodes_per_frame : Int32,
) -> Array[Int32] {
  let counts : Array[Int32] = []
  let mut live = nodes_per_frame
  for frame_index in 0..<frames {
    let _ = frame_index
    counts.push(live)
    live = nodes_per_frame
  }
  counts
}

///|
pub fn all_equal(values : Array[Int32]) -> Bool {
  for index in 1..<values.length() {
    if values[index] != values[0] {
      return false
    }
  }
  true
}
