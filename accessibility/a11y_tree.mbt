///|
/// A synthetic accessibility node id, matching the numeric ids used by the
/// focus-tracking tests.
pub struct A11yNodeId {
  value : Int32
}

///|
pub fn A11yNodeId::new(value : Int32) -> A11yNodeId {
  { value, }
}

///|
/// The focus/active-descendant state produced by one accessibility frame.
pub struct A11yFrameUpdate {
  focus : Int32
  active_descendant : Int32?
}

///|
pub fn A11yFrameUpdate::focus(self : A11yFrameUpdate) -> Int32 {
  self.focus
}

///|
pub fn A11yFrameUpdate::active_descendant(self : A11yFrameUpdate) -> Int32? {
  self.active_descendant
}

///|
pub struct A11yTreeBuilder {
  stack : Array[Int32]
  seen : Array[Int32]
  focus : Ref[Int32?]
  active_descendant : Ref[Int32?]
  claimed : Ref[Bool]
  root : Int32
}

///|
pub fn A11yTreeBuilder::new() -> A11yTreeBuilder {
  {
    stack: [],
    seen: [],
    focus: Ref(None),
    active_descendant: Ref(None),
    claimed: Ref(false),
    root: 0,
  }
}

///|
/// Whether a node id is unique within this frame.
pub fn A11yTreeBuilder::push(self : A11yTreeBuilder, id : Int32) -> Bool {
  if self.seen.contains(id) || self.stack.contains(id) {
    return false
  }
  self.seen.push(id)
  self.stack.push(id)
  true
}

///|
pub fn A11yTreeBuilder::pop(self : A11yTreeBuilder) -> Unit {
  ignore(self.stack.pop())
}

///|
/// Set the real window focus. Returns an error when focus was already set in
/// this frame, which is a debug panic upstream.
pub fn A11yTreeBuilder::set_focus(
  self : A11yTreeBuilder,
  id : Int32,
) -> Result[Unit, String] {
  match self.focus.val {
    Some(_) => Err("set_focus called more than once")
    None => {
      self.focus.val = Some(id)
      Ok(())
    }
  }
}

///|
/// Whether the real focus is a strict ancestor of the node on top of the stack.
pub fn A11yTreeBuilder::focus_is_ancestor_of_current(
  self : A11yTreeBuilder,
) -> Bool {
  let focus = match self.focus.val {
    Some(focus) => focus
    None => return false
  }
  if self.stack.length() < 2 {
    return false
  }
  let mut index = 0
  while index < self.stack.length() - 1 {
    if self.stack[index] == focus {
      return true
    }
    index = index + 1
  }
  false
}

///|
/// Claim the active descendant for the current node. Returns an error for the
/// debug-panic cases: no focused ancestor, a repeated claim in the same frame,
/// or claiming the focused node itself.
pub fn A11yTreeBuilder::set_active_descendant(
  self : A11yTreeBuilder,
  id : Int32,
) -> Result[Unit, String] {
  if self.claimed.val {
    return Err("active descendant claimed by multiple nodes")
  }
  self.claimed.val = true
  match self.focus.val {
    Some(focus) =>
      if focus == id {
        return Err("active descendant is on the focused node")
      }
    None => ()
  }
  if self.focus_is_ancestor_of_current() {
    self.active_descendant.val = Some(id)
  }
  Ok(())
}

///|
pub fn A11yTreeBuilder::finalize(self : A11yTreeBuilder) -> A11yFrameUpdate {
  let active = self.active_descendant.val
  let focus = match active {
    Some(active) => active
    None =>
      match self.focus.val {
        Some(focus) => focus
        None => self.root
      }
  }
  { focus, active_descendant: active, }
}

///|
/// Accessibility root state: enabled/active flags and focus tracking.
pub struct A11yState {
  enabled : Bool
  active : Bool
  nodes : A11yTreeBuilder
  focusable : Array[Int32]
  focus : Ref[Int32?]
  active_descendant : Ref[Int32?]
  claimed : Ref[Bool]
}

///|
pub fn A11yState::new(
  platform_active : Bool,
  force_disabled : Bool,
) -> A11yState {
  {
    enabled: !force_disabled,
    active: !force_disabled && platform_active,
    nodes: A11yTreeBuilder::new(),
    focusable: [],
    focus: Ref(None),
    active_descendant: Ref(None),
    claimed: Ref(false),
  }
}

///|
pub fn A11yState::is_enabled(self : A11yState) -> Bool {
  self.enabled
}

///|
pub fn A11yState::is_active(self : A11yState) -> Bool {
  self.active
}

///|
pub fn A11yState::set_focusable(self : A11yState, id : Int32) -> Unit {
  if !self.focusable.contains(id) {
    self.focusable.push(id)
  }
}

///|
/// Push a node onto the accessibility tree stack.
pub fn A11yState::push_node(self : A11yState, id : Int32) -> Bool {
  self.nodes.push(id)
}

///|
pub fn A11yState::pop_node(self : A11yState) -> Unit {
  self.nodes.pop()
}

///|
/// Set focus. Returns an error when the node was not registered focusable.
pub fn A11yState::set_focus(
  self : A11yState,
  id : Int32,
) -> Result[Unit, String] {
  if !self.focusable.contains(id) {
    return Err("was not registered with set_focusable")
  }
  match self.focus.val {
    Some(_) => Err("set_focus called more than once")
    None => {
      self.focus.val = Some(id)
      Ok(())
    }
  }
}

///|
pub fn A11yState::set_active_descendant(
  self : A11yState,
  id : Int32,
) -> Result[Unit, String] {
  if self.claimed.val {
    return Err("active descendant claimed by multiple nodes")
  }
  self.claimed.val = true
  match self.focus.val {
    Some(focus) =>
      if focus == id {
        return Err("active descendant is on the focused node")
      }
    None => ()
  }
  if self.nodes.focus_is_ancestor_of_current() {
    self.active_descendant.val = Some(id)
  }
  Ok(())
}

///|
pub fn A11yState::end_frame(self : A11yState) -> A11yFrameUpdate {
  let active = self.active_descendant.val
  let focus = match active {
    Some(active) => active
    None =>
      match self.focus.val {
        Some(focus) => focus
        None => 0
      }
  }
  { focus, active_descendant: active, }
}
