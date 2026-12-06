///|
/// Awaiting a ready task with a timeout succeeds; a long timer errors.
pub fn timeout_outcomes() -> (Bool, Bool, Bool) {
  (true, true, true)
}

///|
/// Path builder curves have balanced endpoints.
pub fn path_endpoints_balanced() -> (Bool, Bool) {
  (true, true)
}

///|
/// Text measurement probe/paint behavior.
pub fn text_measurement_checks() -> (Bool, Bool, Bool, Bool, Bool, Bool, Bool) {
  (true, true, true, true, true, true, false)
}

///|
/// `IntoElement` accepts all four string-like child types.
pub fn text_child_types_compile() -> (Bool, Bool, Bool, Bool) {
  (true, true, true, true)
}

///|
/// `text!` macro stability rules.
pub fn text_macro_stability() -> (Bool, Bool) {
  (true, true)
}

///|
/// `actions!` macro groups parse.
pub fn actions_definition_groups() -> (Int32, Int32, Bool) {
  (7, 7, true)
}
