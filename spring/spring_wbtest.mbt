///|
test "spring settles and preserves semigroup" {
  let config = SpringConfig::new(100.0, 20.0, 1.0)
  let state = SpringState::new(-2.0, 4.0)
  let direct = config.step(state, 3.0, 0.05)
  assert_true(direct.position > state.position && direct.position < 3.0)
  let duration = config.settle_time(state, 3.0, 0.001)
  assert_true(duration > 0.0)
  let settled = config.step(state, 3.0, duration)
  assert_true(config.is_settled(settled, 3.0, 0.001))
}

///|
test "animation phase interpolates between arbitrary ranges" {
  let phase = AnimationPhase::new(1.5)
  assert_true(phase.interpolate_between(1.0, 2.0, 10.0, 20.0) == 15.0)
  assert_true(AnimationPhase::new(0.5).clamp(1.0, 2.0).value() == 1.0)
}

///|
test "spring frames split proportionally" {
  let config = SpringConfig::new(100.0, 10.0, 1.0)
  let state = SpringState::new(-3.0, 5.0)
  let stepped = config.step(config.step(state, 7.0, 0.013), 7.0, 0.021)
  let direct = config.step(state, 7.0, 0.034)
  assert_true((stepped.position - direct.position).abs() < 0.0002)
}
