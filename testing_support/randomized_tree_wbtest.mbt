///|
test "randomized tree topology shapes" {
  let wide = RandomizedTree::new(0, 64)
  assert_eq(wide.children_len(), 64)
  assert_eq(wide.max_depth(), 1)
  let deep = RandomizedTree::new(1, 64)
  assert_eq(deep.children_len(), 1)
  assert_eq(deep.max_depth(), 64)
  let empty = RandomizedTree::new(2, 0)
  assert_eq(empty.descendant_count(), 0)
}
