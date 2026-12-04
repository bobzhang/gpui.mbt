///|
test "ongoing scroll locks and unlocks the dominant axis" {
  let scroll = OngoingScroll::new()
  let first = scroll.filter_at(gesture_point(10.0, 2.0), Started, 0.0)
  assert_true(first.x == 10.0 && first.y == 0.0)
  assert_true(scroll.axis() is Some(Horizontal))
  let second = scroll.filter_at(gesture_point(2.0, 10.0), Moved, 1.0)
  assert_true(second.x == 2.0 && second.y == 10.0)
  assert_true(scroll.axis() is None)
}

///|
test "tap recognition and momentum" {
  let recognizer = TouchGestureRecognizer::new(GestureTuning::default())
  ignore(
    recognizer.handle_event_at(
      gesture_touch_event(1, Started, gesture_point(10.0, 10.0), None),
      0.0,
    ),
  )
  let ended = recognizer.handle_event_at(
    gesture_touch_event(1, Ended, gesture_point(10.0, 10.0), None),
    40.0,
  )
  assert_true(ended is [RecognizedTap(_, 1)])
}
