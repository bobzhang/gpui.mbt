///|
/// A system window tab controller model.
pub struct TabGroupModel {
  priv next_group : Ref[Int32]
  priv groups : Array[(Int32, Array[Int32])]
}

///|
pub fn TabGroupModel::new() -> TabGroupModel {
  { next_group: Ref(0), groups: [], }
}

///|
fn TabGroupModel::new_group_id(self : TabGroupModel) -> Int32 {
  let id = self.next_group.val
  self.next_group.val = id + 1
  id
}

///|
fn sorted_ids(ids : Array[Int32]) -> Array[Int32] {
  let copy = ids.copy()
  copy.sort()
  copy
}

///|
pub fn TabGroupModel::add_tab(
  self : TabGroupModel,
  id : Int32,
  tabs : Array[Int32],
) -> Unit {
  let others : Array[Int32] = []
  for tab in tabs {
    if tab != id {
      others.push(tab)
    }
  }
  let expected = sorted_ids(others)
  for group in self.groups {
    let ids : Array[Int32] = []
    for tab in group.1 {
      ids.push(tab)
    }
    if sorted_ids(ids) == expected {
      group.1.push(id)
      return
    }
  }
  let group_id = self.new_group_id()
  self.groups.push((group_id, tabs.copy()))
}

///|
pub fn TabGroupModel::update_tab_position(
  self : TabGroupModel,
  id : Int32,
  index : Int32,
) -> Unit {
  for group in self.groups {
    let mut position = -1
    for position_index in 0..<group.1.length() {
      if group.1[position_index] == id {
        position = position_index
      }
    }
    if position >= 0 &&
      index >= 0 &&
      index < group.1.length() &&
      position != index {
      let tab = group.1.remove(position)
      group.1.insert(index, tab)
    }
  }
}

///|
fn TabGroupModel::group_containing(
  self : TabGroupModel,
  id : Int32,
) -> Array[Int32]? {
  for group in self.groups {
    if group.1.contains(id) {
      return Some(group.1)
    }
  }
  None
}

///|
pub fn TabGroupModel::tab_ids(self : TabGroupModel, id : Int32) -> Array[Int32] {
  match self.group_containing(id) {
    Some(group) => group.copy()
    None => []
  }
}

///|
pub fn TabGroupModel::group_count(self : TabGroupModel) -> Int32 {
  self.groups.length()
}

///|
pub fn TabGroupModel::sync_tab_group(
  self : TabGroupModel,
  platform_ids : Array[Int32],
) -> Unit {
  let mut already_in_sync = false
  for group in self.groups {
    if group.1.length() == platform_ids.length() {
      let mut all_present = true
      for tab in group.1 {
        if !platform_ids.contains(tab) {
          all_present = false
        }
      }
      if all_present {
        already_in_sync = true
      }
    }
  }
  if already_in_sync {
    return
  }

  // Pick the group with the most shared tabs; ties prefer the smaller group id.
  let mut chosen_shared = 0
  let mut chosen_group_id : Int32? = None
  let mut best_ids : Array[Int32] = []
  for group in self.groups {
    let shared : Array[Int32] = []
    for tab in group.1 {
      if platform_ids.contains(tab) {
        shared.push(tab)
      }
    }
    let score = shared.length()
    let better = if score > chosen_shared {
      true
    } else if score == chosen_shared && score > 0 {
      match chosen_group_id {
        Some(existing) => group.0 < existing
        None => true
      }
    } else {
      false
    }
    if better {
      chosen_shared = score
      chosen_group_id = Some(group.0)
      best_ids = shared
    }
  }

  let ordered : Array[Int32] = []
  let mut cursor = 0
  for platform_id in platform_ids {
    if best_ids.contains(platform_id) {
      if cursor < best_ids.length() {
        ordered.push(best_ids[cursor])
        cursor += 1
      } else {
        ordered.push(platform_id)
      }
    } else {
      ordered.push(platform_id)
    }
  }

  // Remove the platform tabs from every existing group.
  let remaining : Array[(Int32, Array[Int32])] = []
  for group in self.groups {
    let kept : Array[Int32] = []
    for tab in group.1 {
      if !platform_ids.contains(tab) {
        kept.push(tab)
      }
    }
    if kept.length() > 0 {
      remaining.push((group.0, kept))
    }
  }
  self.groups.clear()
  for group in remaining {
    self.groups.push(group)
  }
  let group_id = self.new_group_id()
  self.groups.push((group_id, ordered))
}

///|
/// A borrow diagnostic state for the app singleton.
pub struct BorrowModel {
  priv shared : Ref[Int32]
  priv mutable_line : Ref[Int32?]
  priv first_shared_line : Ref[Int32?]
  priv last_origin : Ref[Int32]
}

///|
pub fn BorrowModel::new() -> BorrowModel {
  {
    shared: Ref(0),
    mutable_line: Ref(None),
    first_shared_line: Ref(None),
    last_origin: Ref(0),
  }
}

///|
pub fn BorrowModel::borrow(
  self : BorrowModel,
  line : Int32,
) -> Result[Unit, String] {
  self.last_origin.val = line
  match self.mutable_line.val {
    Some(mutable_line) =>
      Err(
        "attempted shared App borrow at app.rs:\{line}: conflicting with mutable borrow group began at app.rs:\{mutable_line}:",
      )
    None => {
      if self.shared.val == 0 {
        self.first_shared_line.val = Some(line)
      }
      self.shared.val = self.shared.val + 1
      Ok(())
    }
  }
}

///|
pub fn BorrowModel::release_shared(self : BorrowModel) -> Unit {
  if self.shared.val > 0 {
    self.shared.val = self.shared.val - 1
    if self.shared.val == 0 {
      self.first_shared_line.val = None
    }
  }
}

///|
pub fn BorrowModel::try_borrow_mut(self : BorrowModel, line : Int32) -> Bool {
  ignore(line)
  self.shared.val == 0 && self.mutable_line.val is None
}

///|
pub fn BorrowModel::borrow_mut(
  self : BorrowModel,
  line : Int32,
) -> Result[Unit, String] {
  match self.mutable_line.val {
    Some(mutable_line) =>
      Err(
        "mutable App borrow at app.rs:\{line}: conflicting with mutable borrow group began at app.rs:\{mutable_line}:",
      )
    None =>
      if self.shared.val > 0 {
        let first = match self.first_shared_line.val {
          Some(first) => first
          None => 0
        }
        Err(
          "mutable App borrow at app.rs:\{line}: conflicting with shared borrow group began at app.rs:\{first}:",
        )
      } else {
        self.mutable_line.val = Some(line)
        self.last_origin.val = line
        Ok(())
      }
  }
}

///|
pub fn BorrowModel::release_mut(self : BorrowModel) -> Unit {
  self.mutable_line.val = None
}

///|
pub fn BorrowModel::last_origin(self : BorrowModel) -> Int32 {
  self.last_origin.val
}

///|
/// A restart request state.
pub struct RestartModel {
  priv path : Ref[String?]
  priv arguments : Array[String]
}

///|
pub fn RestartModel::new_with_arguments(
  arguments : Array[String],
) -> RestartModel {
  { path: Ref(None), arguments: arguments.copy(), }
}

///|
pub fn RestartModel::set_path(self : RestartModel, path : String) -> Unit {
  self.path.val = Some(path)
}

///|
pub fn RestartModel::set_arguments(
  self : RestartModel,
  arguments : Array[String],
) -> Unit {
  self.arguments.clear()
  for argument in arguments {
    self.arguments.push(argument)
  }
}

///|
pub fn RestartModel::restart(self : RestartModel) -> (String?, Array[String]) {
  (self.path.val, self.arguments.copy())
}

///|
/// A missing-glyph observer registry.
pub struct GlyphObservers {
  priv callbacks : Array[Array[String]]
  priv active : Ref[Int32?]
}

///|
pub fn GlyphObservers::new() -> GlyphObservers {
  { callbacks: [], active: Ref(None), }
}

///|
pub fn GlyphObservers::subscribe(self : GlyphObservers) -> Int32 {
  self.callbacks.push([])
  let index = self.callbacks.length() - 1
  self.active.val = Some(index)
  index
}

///|
pub fn GlyphObservers::drop(self : GlyphObservers, index : Int32) -> Unit {
  match self.active.val {
    Some(active) => if active == index { self.active.val = None }
    None => ()
  }
}

///|
pub fn GlyphObservers::report(self : GlyphObservers, glyph : String) -> Unit {
  match self.active.val {
    Some(index) => self.callbacks[index].push(glyph)
    None => ()
  }
}

///|
pub fn GlyphObservers::observed(
  self : GlyphObservers,
  index : Int32,
) -> Array[String] {
  self.callbacks[index].copy()
}
