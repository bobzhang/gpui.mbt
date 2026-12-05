///|
test "journal ring drains each entry once and accounts losses" {
  let ring = JournalRing::new(4, 2)
  for _ in 0..<6 {
    ignore(ring.publish_one())
  }
  let cursor = Ref(0UL)
  let drain = ring.collect(cursor)
  assert_eq(drain.entries(), [2UL, 3UL, 4UL, 5UL])
  assert_eq(drain.lost(), 2UL)
  assert_eq(ring.collect(cursor).entries(), [])
}
