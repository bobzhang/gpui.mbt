///|
/// A variable-height list's anchor and remeasurement behavior.
pub struct ListRemeasureModel {
  priv heights : Ref[Array[Double]]
  priv viewport : Double
  priv anchor_item : Ref[Int32]
  priv anchor_offset : Ref[Double]
  priv frozen_max : Ref[Double?]
  priv dragging : Ref[Bool]
}

///|
pub fn ListRemeasureModel::new(
  count : Int32,
  item_height : Double,
  viewport : Double,
) -> ListRemeasureModel {
  let heights : Array[Double] = []
  for _index in 0..<count {
    heights.push(item_height)
  }
  {
    heights: Ref(heights),
    viewport,
    anchor_item: Ref(0),
    anchor_offset: Ref(0.0),
    frozen_max: Ref(None),
    dragging: Ref(false),
  }
}

///|
fn ListRemeasureModel::total(self : ListRemeasureModel) -> Double {
  let mut sum = 0.0
  for height in self.heights.val {
    sum = sum + height
  }
  sum
}

///|
fn ListRemeasureModel::live_max(self : ListRemeasureModel) -> Double {
  (self.total() - self.viewport).max(0.0)
}

///|
pub fn ListRemeasureModel::max_offset(self : ListRemeasureModel) -> Double {
  if self.dragging.val {
    match self.frozen_max.val {
      Some(frozen) => frozen
      None => self.live_max()
    }
  } else {
    self.live_max()
  }
}

///|
pub fn ListRemeasureModel::scroll_to(
  self : ListRemeasureModel,
  item : Int32,
  offset : Double,
) -> Unit {
  self.anchor_item.val = item
  self.anchor_offset.val = offset
}

///|
pub fn ListRemeasureModel::pixel_offset(self : ListRemeasureModel) -> Double {
  let mut sum = 0.0
  for index in 0..<self.anchor_item.val {
    if index < self.heights.val.length() {
      sum = sum + self.heights.val[index]
    }
  }
  sum + self.anchor_offset.val
}

///|
fn ListRemeasureModel::set_pixel_offset(
  self : ListRemeasureModel,
  offset : Double,
) -> Unit {
  let clamped = offset.max(0.0).min(self.total())
  let mut remaining = clamped
  let mut index = 0
  while index < self.heights.val.length() {
    let height = self.heights.val[index]
    if remaining < height {
      break
    }
    remaining = remaining - height
    index = index + 1
  }
  self.anchor_item.val = index
  self.anchor_offset.val = remaining
}

///|
pub fn ListRemeasureModel::scroll_by(
  self : ListRemeasureModel,
  distance : Double,
) -> Unit {
  self.set_pixel_offset(self.pixel_offset() + distance)
}

///|
/// Clamp the anchor offset to the current item height (shrunk items).
pub fn ListRemeasureModel::clamp_layout(self : ListRemeasureModel) -> Unit {
  let index = self.anchor_item.val
  if index < self.heights.val.length() {
    self.anchor_offset.val = self.anchor_offset.val.min(self.heights.val[index])
  }
}

///|
/// Remeasure all items while preserving the anchor's fraction within its item.
pub fn ListRemeasureModel::remeasure_all(
  self : ListRemeasureModel,
  height : Double,
) -> Unit {
  let index = self.anchor_item.val
  let mut fraction = 0.0
  if index < self.heights.val.length() && self.heights.val[index] > 0.0 {
    fraction = self.anchor_offset.val / self.heights.val[index]
  }
  for item in 0..<self.heights.val.length() {
    self.heights.val[item] = height
  }
  self.anchor_offset.val = fraction * height
}

///|
pub fn ListRemeasureModel::remeasure_item(
  self : ListRemeasureModel,
  index : Int32,
  height : Double,
) -> Unit {
  if index < self.heights.val.length() {
    self.heights.val[index] = height
  }
}

///|
pub fn ListRemeasureModel::drag_started(self : ListRemeasureModel) -> Unit {
  self.dragging.val = true
  self.frozen_max.val = Some(self.live_max())
}

///|
pub fn ListRemeasureModel::drag_ended(self : ListRemeasureModel) -> Unit {
  self.dragging.val = false
}

///|
pub fn ListRemeasureModel::set_scrollbar(
  self : ListRemeasureModel,
  y : Double,
) -> Unit {
  self.set_pixel_offset((-y).max(0.0).min(self.max_offset()))
}

///|
pub fn ListRemeasureModel::anchor(self : ListRemeasureModel) -> (Int32, Double) {
  (self.anchor_item.val, self.anchor_offset.val)
}

///|
pub fn ListRemeasureModel::scrollbar_offset(
  self : ListRemeasureModel,
) -> Double {
  self.pixel_offset()
}

///|
pub fn ListRemeasureModel::scroll_within_item(
  self : ListRemeasureModel,
  distance : Double,
) -> Unit {
  self.anchor_offset.val = (self.anchor_offset.val + distance).max(0.0)
}
