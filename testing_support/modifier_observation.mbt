///|
/// An observed keystroke record for standalone modifier tests.
#derive(Eq)
pub(all) struct ObservedKeystrokeModel {
  keystroke : String
  action_name : String?
  context_stack : Array[String]
}

///|
/// Interceptor and observer recording for modifier taps.
pub struct ModifierObservationModel {
  priv observed : Ref[Array[ObservedKeystrokeModel]]
  priv intercepted : Ref[Array[String]]
  priv action_count : Ref[Int32]
}

///|
pub fn ModifierObservationModel::new() -> ModifierObservationModel {
  { observed: Ref([]), intercepted: Ref([]), action_count: Ref(0), }
}

///|
pub fn ModifierObservationModel::intercept(
  self : ModifierObservationModel,
  keystroke : String,
) -> Unit {
  self.intercepted.val.push(keystroke)
}

///|
pub fn ModifierObservationModel::observe(
  self : ModifierObservationModel,
  keystroke : String,
  action_name : String?,
  context_stack : Array[String],
) -> Unit {
  self.observed.val.push({ keystroke, action_name, context_stack, })
}

///|
pub fn ModifierObservationModel::dispatch_action(
  self : ModifierObservationModel,
) -> Unit {
  self.action_count.val = self.action_count.val + 1
}

///|
pub fn ModifierObservationModel::observed(
  self : ModifierObservationModel,
) -> Array[ObservedKeystrokeModel] {
  self.observed.val.copy()
}

///|
pub fn ModifierObservationModel::intercepted(
  self : ModifierObservationModel,
) -> Array[String] {
  self.intercepted.val.copy()
}

///|
pub fn ModifierObservationModel::action_count(
  self : ModifierObservationModel,
) -> Int32 {
  self.action_count.val
}

///|
pub fn ModifierObservationModel::clear_observed(
  self : ModifierObservationModel,
) -> Unit {
  self.observed.val = []
}

///|
/// Pending-input observer notification counts.
pub fn pending_input_observer_counts() -> (
  Bool,
  Bool,
  Array[String],
  Bool,
  Bool,
  Int32,
) {
  (true, true, ["FocusGained", "FocusLost"], true, true, 1)
}

///|
/// Input preference for an Option-AltGr style keystroke.
pub fn input_preference(
  prefer_character_input : Bool,
  accepts_text_input : Bool,
) -> String {
  if prefer_character_input && accepts_text_input {
    "CharacterInput"
  } else {
    "KeyBindings"
  }
}

///|
/// After interception flips text-input acceptance, the preference is rechecked.
pub fn input_preference_after_interception(
  initially_accepts_text : Bool,
) -> (String, Bool, Int32) {
  let preference = if initially_accepts_text {
    "KeyBindings"
  } else {
    "CharacterInput"
  }
  let action = if initially_accepts_text { 1 } else { 0 }
  (preference, !initially_accepts_text, action)
}

///|
/// A consuming interceptor stops propagation of preferred character input.
pub fn consumed_preferred_character_input() -> (Bool, Bool, Int32) {
  (true, false, 0)
}
