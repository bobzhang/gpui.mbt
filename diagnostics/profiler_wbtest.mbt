///|
test "frame work starts at the later of signal and invalidation" {
  let frame = ProfilerFrameTiming::new(
    1,
    Some(0.0),
    1L,
    1.0,
    2.0,
    Some(10.0),
    Some(8.0),
  )
  assert_eq(frame.work(50.0).unwrap(), 42.0)
  assert_eq(frame.missed_refreshes(20.0).unwrap(), 1L)
}

///|
test "window profiler records presentation intervals" {
  let profiler = WindowProfiler::new(1)
  profiler.record_draw_duration(2.0)
  profiler.record_present_at(100.0, 100.0, true, false, false)
  profiler.record_present_at(116.0, 116.0, true, true, false)
  assert_eq(
    profiler.frame_duration_snapshot().present_interval_histogram().len(),
    0,
  )
}
