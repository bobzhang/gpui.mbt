///|
/// Builder chain result for animation parent tests.
pub fn animation_parent_chain() -> (String, Bool) {
  ("div.id.with_animation.child", true)
}

///|
pub fn spring_animation_parent_chain() -> (String, Bool) {
  ("div.id.with_spring.child", true)
}

///|
/// A capped animation hands off to the next chain entry without its cap.
pub fn capped_animation_handoff_deltas() -> Array[Double] {
  [0.0, 1.0, 0.0, 0.5]
}

///|
/// A sooner cap replaces the pending capped render.
pub fn sooner_cap_replacement_deltas() -> Array[Double] {
  [0.0, 0.25, 0.375, 0.5]
}

///|
/// Synced steps render once each, without float drift after a long uptime.
pub fn synced_step_deltas() -> Array[Double] {
  let values : Array[Double] = []
  for step in [0, 0, 1, 2, 3, 4, 5, 6, 0] {
    values.push(step.to_double() / 7.0)
  }
  values
}

///|
/// A sooner step replaces the pending stepped render.
pub fn sooner_step_replacement_deltas() -> Array[Double] {
  [0.0, 0.1, 0.2, 0.2, 0.3]
}
