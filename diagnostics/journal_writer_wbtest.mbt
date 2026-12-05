///|
test "journal sealer groups work until a boundary" {
  let sealer = JournalSealer::new(0)
  assert_eq(sealer.push_entries([JInput(1000, 2000)]).length(), 0)
  let snapshots = sealer.push_entries([JIdle(3000)])
  assert_eq(snapshots.length(), 1)
  assert_eq(snapshots[0].boundary(), "idle")
  assert_eq(snapshots[0].interval_start(), 1000)
  assert_eq(snapshots[0].interval_end(), 3000)
  assert_eq(snapshots[0].events_len(), 1)
  assert_eq(snapshots[0].occupancy(), 1000)
}

///|
test "journal writer blocks idle while a frame is pending" {
  let writer = JournalWriter::new()
  writer.record_frame_pending(1, 0)
  writer.begin_turn()
  writer.record_input(0, 1000)
  writer.end_turn(1000)
  assert_eq(writer.drain().length(), 2)
  writer.record_present(1, 2000, 3000, Some(0UL), true)
  let entries = writer.drain()
  assert_eq(entries[entries.length() - 1].kind(), "presented")
}
