///|
/// Pending multi-key input with a replay timeout and pause owners.
pub struct PendingInputState {
  timeout_ms : Int32
  priv pending_len : Ref[Int32]
  priv has_timeout : Ref[Bool]
  priv remaining : Ref[Int32]
  priv paused : Ref[Bool]
  priv primary : Ref[Int32]
  priv secondary : Ref[Int32]
  priv text : Ref[String]
  priv pause_owners : Ref[Map[String, Bool]]
  priv replay_text : Ref[Bool]
}

///|

///|
pub fn PendingInputState::new(timeout_ms : Int32) -> PendingInputState {
  {
    timeout_ms,
    pending_len: Ref(0),
    has_timeout: Ref(false),
    remaining: Ref(0),
    paused: Ref(false),
    primary: Ref(0),
    secondary: Ref(0),
    text: Ref(""),
    pause_owners: Ref(Map([])),
    replay_text: Ref(false),
  }
}

///|
pub fn PendingInputState::begin(
  self : PendingInputState,
  keys : String,
  has_timeout : Bool,
  replay_text : Bool,
) -> Unit {
  self.pending_len.val = keys.length()
  self.has_timeout.val = has_timeout
  self.remaining.val = self.timeout_ms
  self.replay_text.val = replay_text
}

///|
pub fn PendingInputState::advance(
  self : PendingInputState,
  elapsed_ms : Int32,
) -> Unit {
  if !self.has_timeout.val || self.paused.val {
    return
  }
  self.remaining.val = self.remaining.val - elapsed_ms
  if self.remaining.val <= 0 {
    self.fire()
  }
}

///|
fn PendingInputState::fire(self : PendingInputState) -> Unit {
  let replay = self.pending_len.val
  self.pending_len.val = 0
  self.has_timeout.val = false
  self.remaining.val = 0
  if self.replay_text.val {
    let mut index = 0
    while index < replay {
      self.text.val = self.text.val + "j"
      index = index + 1
    }
  } else if replay >= 2 {
    self.secondary.val = self.secondary.val + 1
  } else {
    self.primary.val = self.primary.val + 1
  }
}

///|
pub fn PendingInputState::advance_binding(
  self : PendingInputState,
  new_len : Int32,
  dispatch_secondary : Bool,
) -> Unit {
  self.pending_len.val = new_len
  self.has_timeout.val = true
  self.remaining.val = self.timeout_ms
  if dispatch_secondary {
    self.primary.val = self.primary.val + 1
    self.pending_len.val = 0
    self.has_timeout.val = false
  }
}

///|
pub fn PendingInputState::dispatch_separate_binding(
  self : PendingInputState,
) -> Unit {
  self.primary.val = self.primary.val + 1
  self.secondary.val = self.secondary.val + 1
  self.pending_len.val = 0
  self.has_timeout.val = false
}

///|
pub fn PendingInputState::fire_secondary(self : PendingInputState) -> Unit {
  self.pending_len.val = 0
  self.has_timeout.val = false
  self.secondary.val = self.secondary.val + 1
}

///|
pub fn PendingInputState::pause(
  self : PendingInputState,
  owner : String,
) -> Bool {
  if self.paused.val {
    return false
  }
  self.paused.val = true
  self.pause_owners.val[owner] = true
  true
}

///|
pub fn PendingInputState::unpause(
  self : PendingInputState,
  owner : String,
) -> Bool {
  let existed = self.pause_owners.val.contains(owner)
  self.pause_owners.val.remove(owner)
  if self.pause_owners.val.is_empty() {
    self.paused.val = false
  }
  existed
}

///|
pub fn PendingInputState::drop_owner(
  self : PendingInputState,
  owner : String,
) -> Unit {
  self.pause_owners.val.remove(owner)
  if self.pause_owners.val.is_empty() {
    self.paused.val = false
  }
}

///|
pub fn PendingInputState::clear(self : PendingInputState) -> Unit {
  self.pending_len.val = 0
  self.has_timeout.val = false
  self.remaining.val = 0
}

///|
pub fn PendingInputState::signature(self : PendingInputState) -> (Int32, Bool) {
  (self.pending_len.val, self.has_timeout.val)
}

///|
pub fn PendingInputState::remaining(self : PendingInputState) -> Int32 {
  self.remaining.val
}

///|
pub fn PendingInputState::is_paused(self : PendingInputState) -> Bool {
  self.paused.val
}

///|
pub fn PendingInputState::actions(self : PendingInputState) -> (Int32, Int32) {
  (self.primary.val, self.secondary.val)
}

///|
pub fn PendingInputState::text(self : PendingInputState) -> String {
  self.text.val
}

///|
pub fn PendingInputState::has_pending(self : PendingInputState) -> Bool {
  self.pending_len.val > 0
}
