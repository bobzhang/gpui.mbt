///|
test "spring playback pauses and resumes with velocity" {
  let spring = SpringPlaybackModel::new(0.0, None, false)
  ignore(spring.render())
  spring.set_target(100.0)
  spring.advance(50.0)
  assert_eq(spring.simulate_next_frame(0.0), 1)
  let moving = spring.last()
  assert_true(moving > 0.0 && moving < 100.0)
  spring.set_mode(SpringPaused)
  assert_eq(spring.simulate_next_frame(500.0), 1)
  assert_eq(spring.last(), moving)
  assert_eq(spring.simulate_next_frame(0.0), 0)
  spring.set_mode(SpringRunning)
  spring.advance(5.0)
  assert_eq(spring.simulate_next_frame(0.0), 1)
  assert_true(spring.last() > moving)
}
