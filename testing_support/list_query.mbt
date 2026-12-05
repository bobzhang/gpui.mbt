///|
/// A measured list with a logical scroll top and painted viewport.
pub struct ListQueryModel {
  priv count : Int32
  priv item_height : Double
  priv top_item : Ref[Int32]
  priv top_offset : Ref[Double]
  priv layout_height : Ref[Double?]
}

///|
pub fn ListQueryModel::new(
  count : Int32,
  item_height : Double,
) -> ListQueryModel {
  {
    count,
    item_height,
    top_item: Ref(0),
    top_offset: Ref(0.0),
    layout_height: Ref(None),
  }
}

///|
pub fn ListQueryModel::draw(self : ListQueryModel, height : Double) -> Unit {
  self.layout_height.val = Some(height)
}

///|
pub fn ListQueryModel::scroll_to(
  self : ListQueryModel,
  item : Int32,
  offset : Double,
) -> Unit {
  self.top_item.val = item
  self.top_offset.val = offset
}

///|
pub fn ListQueryModel::scroll_to_end(self : ListQueryModel) -> Unit {
  self.top_item.val = self.count
  self.top_offset.val = 0.0
}

///|
pub fn ListQueryModel::logical_item(self : ListQueryModel) -> Int32 {
  self.top_item.val
}

///|
pub fn ListQueryModel::item_count(self : ListQueryModel) -> Int32 {
  self.count
}

///|
fn ListQueryModel::item_top(self : ListQueryModel, ix : Int32) -> Double {
  let scroll_pixels = self.top_item.val.to_double() * self.item_height +
    self.top_offset.val
  ix.to_double() * self.item_height - scroll_pixels
}

///|
pub fn ListQueryModel::item_is_above(
  self : ListQueryModel,
  ix : Int32,
) -> Bool? {
  match self.layout_height.val {
    None => None
    Some(_) =>
      if ix < self.top_item.val {
        Some(true)
      } else {
        Some(self.item_top(ix) + self.item_height <= 0.0)
      }
  }
}

///|
pub fn ListQueryModel::item_is_below(
  self : ListQueryModel,
  ix : Int32,
) -> Bool? {
  match self.layout_height.val {
    None => None
    Some(height) =>
      if ix < self.top_item.val {
        Some(false)
      } else {
        Some(self.item_top(ix) >= height)
      }
  }
}
