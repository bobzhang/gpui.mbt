///|
/// Tooltip lifecycle: none, waiting for the show delay, or visible.
pub struct TooltipModel {
  priv state : Ref[String]
  priv delay : Double
  priv clock : Ref[Double]
  priv due : Ref[Double]
  priv owner_alive : Ref[Bool]
  priv target_moved : Ref[Bool]
}

///|
pub fn TooltipModel::new() -> TooltipModel {
  {
    state: Ref("none"),
    delay: 500.0,
    clock: Ref(0.0),
    due: Ref(0.0),
    owner_alive: Ref(true),
    target_moved: Ref(false),
  }
}

///|
pub fn TooltipModel::with_delay(delay : Double) -> TooltipModel {
  {
    state: Ref("none"),
    delay,
    clock: Ref(0.0),
    due: Ref(0.0),
    owner_alive: Ref(true),
    target_moved: Ref(false),
  }
}

///|
pub fn TooltipModel::hover(self : TooltipModel) -> Unit {
  if self.owner_alive.val {
    self.state.val = "waiting"
    self.due.val = self.clock.val + self.delay
  }
}

///|
pub fn TooltipModel::advance(self : TooltipModel, now : Double) -> Unit {
  self.clock.val = now
}

///|
pub fn TooltipModel::run_until_parked(self : TooltipModel) -> Unit {
  if self.state.val == "waiting" &&
    self.clock.val >= self.due.val &&
    self.owner_alive.val &&
    !self.target_moved.val {
    self.state.val = "visible"
  } else if self.state.val == "waiting" &&
    self.clock.val >= self.due.val &&
    (!self.owner_alive.val || self.target_moved.val) {
    self.state.val = "none"
  }
}

///|
pub fn TooltipModel::scroll(self : TooltipModel) -> Unit {
  if self.state.val == "waiting" {
    self.state.val = "none"
  }
}

///|
pub fn TooltipModel::remove_window(self : TooltipModel) -> Unit {
  self.owner_alive.val = false
  self.state.val = "none"
}

///|
pub fn TooltipModel::clip_pointer(self : TooltipModel) -> Unit {
  if self.state.val == "visible" {
    self.state.val = "none"
  }
}

///|
pub fn TooltipModel::move_target(self : TooltipModel) -> Unit {
  if self.state.val == "waiting" {
    self.target_moved.val = true
  }
}

///|
pub fn TooltipModel::mouse_leave(self : TooltipModel) -> Unit {
  if self.state.val == "visible" {
    self.state.val = "none"
  }
}

///|
pub fn TooltipModel::state(self : TooltipModel) -> String {
  self.state.val
}
