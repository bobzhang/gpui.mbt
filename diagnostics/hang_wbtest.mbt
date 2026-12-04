///|
test "hang detection keeps a threshold contributor" {
  let snapshot = hang_snapshot(
    0.0,
    HangIdle(30.0),
    [HangTaskPoll(10.0, 30.0)],
    [],
    0L,
    false,
  )
  let incident = match hang_detect(snapshot, 10.0, 10.0) {
    Some(incident) => incident
    None => abort("expected incident")
  }
  assert_true(incident.trigger() == HangThreshold)
  let serialized = hang_serialize(0.0, incident, 8, None)
  assert_eq(serialized.start_ms(), 10.0)
  assert_eq(serialized.stall_ms(), 20.0)
}
