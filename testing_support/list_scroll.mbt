///|
/// A uniform-row list's logical scroll anchor and follow-tail state.
pub struct FollowListModel {
  priv heights : Ref[Array[Double]]
  priv viewport : Double
  priv following : Ref[Bool]
  priv suspended : Ref[Bool]
  priv anchor_item : Ref[Int32]
  priv anchor_offset : Ref[Double]
  priv frozen_max : Ref[Double?]
  priv scrollbar_at_frozen_bottom : Ref[Bool]
}

///|
pub fn FollowListModel::new(
  count : Int32,
  item_height : Double,
  viewport : Double,
) -> FollowListModel {
  let heights : Array[Double] = []
  for _index in 0..<count {
    heights.push(item_height)
  }
  {
    heights: Ref(heights),
    viewport,
    following: Ref(false),
    suspended: Ref(false),
    anchor_item: Ref(0),
    anchor_offset: Ref(0.0),
    frozen_max: Ref(None),
    scrollbar_at_frozen_bottom: Ref(false),
  }
}

///|
fn FollowListModel::total(self : FollowListModel) -> Double {
  let mut sum = 0.0
  for height in self.heights.val {
    sum = sum + height
  }
  sum
}

///|
fn FollowListModel::max_offset(self : FollowListModel) -> Double {
  (self.total() - self.viewport).max(0.0)
}

///|
fn FollowListModel::pixel_offset(self : FollowListModel) -> Double {
  let mut sum = 0.0
  for index in 0..<self.anchor_item.val {
    if index < self.heights.val.length() {
      sum = sum + self.heights.val[index]
    }
  }
  sum + self.anchor_offset.val
}

///|
fn FollowListModel::set_pixel_offset(
  self : FollowListModel,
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
pub fn FollowListModel::set_follow_tail(self : FollowListModel) -> Unit {
  self.following.val = true
  self.suspended.val = false
}

///|
pub fn FollowListModel::pause_following_tail(self : FollowListModel) -> Unit {
  self.following.val = false
  self.suspended.val = true
}

///|
pub fn FollowListModel::layout(self : FollowListModel) -> Unit {
  let maximum = self.max_offset()
  if self.following.val {
    self.set_pixel_offset(maximum)
  } else if self.suspended.val && self.pixel_offset() >= maximum {
    self.following.val = true
    self.suspended.val = false
    self.set_pixel_offset(maximum)
  }
}

///|
pub fn FollowListModel::grow_all(
  self : FollowListModel,
  height : Double,
) -> Unit {
  for index in 0..<self.heights.val.length() {
    self.heights.val[index] = height
  }
}

///|
pub fn FollowListModel::remeasure(
  self : FollowListModel,
  index : Int32,
  height : Double,
) -> Unit {
  self.heights.val[index] = height
}

///|
pub fn FollowListModel::splice_add(
  self : FollowListModel,
  count : Int32,
  height : Double,
) -> Unit {
  for _index in 0..<count {
    self.heights.val.push(height)
  }
}

///|
pub fn FollowListModel::user_scroll_up(
  self : FollowListModel,
  delta : Double,
) -> Unit {
  self.set_pixel_offset((self.pixel_offset() - delta).max(0.0))
  self.following.val = false
  self.suspended.val = true
}

///|
pub fn FollowListModel::user_scroll_down(
  self : FollowListModel,
  delta : Double,
) -> Unit {
  self.set_pixel_offset(self.pixel_offset() + delta)
  self.following.val = false
  self.suspended.val = true
}

///|
pub fn FollowListModel::set_offset_from_scrollbar(
  self : FollowListModel,
  y : Double,
) -> Unit {
  self.set_pixel_offset((-y).max(0.0))
  self.following.val = false
  self.suspended.val = true
}

///|
pub fn FollowListModel::scrollbar_drag_started(self : FollowListModel) -> Unit {
  self.frozen_max.val = Some(self.max_offset())
}

///|
pub fn FollowListModel::scrollbar_drag_ended(self : FollowListModel) -> Unit {
  match self.frozen_max.val {
    Some(frozen) =>
      if self.pixel_offset() >= frozen {
        self.scrollbar_at_frozen_bottom.val = true
      }
    None => ()
  }
}

///|
pub fn FollowListModel::layout_after_drag(self : FollowListModel) -> Unit {
  if self.scrollbar_at_frozen_bottom.val {
    self.following.val = true
    self.suspended.val = false
    self.scrollbar_at_frozen_bottom.val = false
    self.set_pixel_offset(self.max_offset())
  } else {
    self.layout()
  }
}

///|
pub fn FollowListModel::scroll_by(
  self : FollowListModel,
  distance : Double,
) -> Unit {
  self.set_pixel_offset(self.pixel_offset() + distance)
}

///|
pub fn FollowListModel::logical_item(self : FollowListModel) -> Int32 {
  self.anchor_item.val
}

///|
pub fn FollowListModel::offset_in_item(self : FollowListModel) -> Double {
  self.anchor_offset.val
}

///|
pub fn FollowListModel::is_following(self : FollowListModel) -> Bool {
  self.following.val
}

///|
/// A bottom-aligned list starts pinned to the end and reports item_count.
pub fn bottom_aligned_scroll_offset(
  count : Int32,
  item_height : Double,
  viewport : Double,
) -> (Int32, Double, Double) {
  let total = count.to_double() * item_height
  let maximum = (total - viewport).max(0.0)
  (count, maximum, maximum)
}
