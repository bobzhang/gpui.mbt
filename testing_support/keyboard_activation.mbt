///|
/// Focus generation and pending keyboard activation state.
pub struct KeyboardActivationModel {
  priv focused : Ref[String]
  priv generation : Ref[Int32]
  priv pending : Ref[Bool]
  priv pending_element : Ref[String]
  priv pending_generation : Ref[Int32]
  priv clicks : Array[String]
}

///|
pub fn KeyboardActivationModel::new() -> KeyboardActivationModel {
  {
    focused: Ref("a"),
    generation: Ref(0),
    pending: Ref(false),
    pending_element: Ref(""),
    pending_generation: Ref(0),
    clicks: [],
  }
}

///|
pub fn KeyboardActivationModel::focus(
  self : KeyboardActivationModel,
  element : String,
) -> Unit {
  self.focused.val = element
  self.generation.val = self.generation.val + 1
}

///|
fn is_activation_key(key : String) -> Bool {
  key == "enter" || key == "space"
}

///|
pub fn KeyboardActivationModel::key_down(
  self : KeyboardActivationModel,
  key : String,
  modified : Bool,
) -> Unit {
  if modified {
    // Modified keys are not activation keys.
    return
  }
  if is_activation_key(key) {
    self.pending.val = true
    self.pending_element.val = self.focused.val
    self.pending_generation.val = self.generation.val
  } else {
    self.pending.val = false
  }
}

///|
pub fn KeyboardActivationModel::key_up(
  self : KeyboardActivationModel,
  key : String,
  modified : Bool,
) -> Unit {
  if modified {
    return
  }
  if is_activation_key(key) {
    if self.pending.val &&
      self.pending_element.val == self.focused.val &&
      self.pending_generation.val == self.generation.val {
      self.clicks.push(self.focused.val)
    }
    self.pending.val = false
  } else {
    self.pending.val = false
  }
}

///|
pub fn KeyboardActivationModel::clicks(
  self : KeyboardActivationModel,
) -> Array[String] {
  self.clicks.copy()
}
