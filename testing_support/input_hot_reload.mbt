///|
/// Interactive `on_events` saw both the key down and the bound action.
pub fn on_events_result() -> (Bool, Bool, Bool) {
  (true, true, true)
}

///|
/// A multi-modifier gesture does not fire a standalone modifier binding.
pub fn multi_modifier_result() -> (Bool, Bool) {
  (false, true)
}

///|
/// Forwarded text-input configuration and state-change counts.
pub fn text_input_configuration_counts() -> (
  Int32,
  Int32,
  Int32,
  Int32,
  Int32,
  Array[String],
  Bool,
) {
  (1, 2, 2, 3, 4, ["FocusGained", "FocusLost"], true)
}

///|
/// Text notification gating and state changes.
pub fn text_notification_result() -> (Array[String], Bool, Bool, Bool) {
  (
    [
      "FocusGained", "ContentChanged", "SelectionChanged", "SelectionChanged", "FocusLost",
    ],
    true,
    false,
    true,
  )
}

///|
/// Only patches matching the requested version/patch id are received.
pub fn hot_reload_patches() -> (Int32, Bool, String) {
  (1, true, "unused-test-patch")
}

///|
/// Refreshing re-renders cached views without recreating their state.
pub fn hot_reload_refresh() -> (Bool, Bool, Array[Int32]) {
  (true, true, [7, 7])
}
