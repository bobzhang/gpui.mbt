///|
test "atlas caches only successful inserts" {
  let backend = RecordingAtlasBackend::new()
  let state = AtlasState::new(backend)
  let key = Image(1)
  assert_true(state.get_or_insert_with(key, fn() { Ok(false) }) is Ok(None))
  assert_true(!state.contains(key))
  assert_true(state.get_or_insert_with(key, fn() { Ok(true) }) is Ok(Some(_)))
  assert_true(state.contains(key))
  assert_eq(backend.insert_calls(), 1)
}

///|
test "frame signal keeps the earliest request" {
  let signal = PlatformFrameSignal::new(true)
  signal.record(20.0, LocalSchedule)
  signal.record(10.0, NativeCallback)
  match signal.take() {
    Some((at, source)) => {
      assert_eq(at, 10.0)
      assert_true(source == NativeCallback)
    }
    None => abort("expected a pending signal")
  }
  assert_true(signal.take() is None)
}
