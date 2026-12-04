///|
test "bounds store orders overlapping bounds and reuses orders when disjoint" {
  let store = TreeBoundsStore::new()
  assert_eq(
    store.insert(TreeBounds::new(0.0, 0.0, 10.0, 10.0), Quad, Shadow),
    1,
  )
  assert_eq(
    store.insert(TreeBounds::new(5.0, 5.0, 10.0, 10.0), Quad, Shadow),
    2,
  )
  assert_eq(
    store.insert(TreeBounds::new(20.0, 20.0, 10.0, 10.0), Quad, Shadow),
    1,
  )
}

///|
test "bounds store subsumes nested bounds" {
  let store = TreeBoundsStore::new()
  let mut index = 0
  while index < 200 {
    let inset = index.to_double() * 0.2
    assert_eq(
      store.insert(
        TreeBounds::new(
          inset,
          inset,
          1200.0 - inset * 2.0,
          1000.0 - inset * 2.0,
        ),
        Quad,
        Quad,
      ),
      1,
    )
    index = index + 1
  }
  assert_eq(store.stored_count(), 1)
}

///|
test "bounds store clear resets history" {
  let store = TreeBoundsStore::new()
  ignore(store.insert(TreeBounds::new(0.0, 0.0, 10.0, 10.0), Quad, Shadow))
  store.clear()
  assert_eq(store.stored_count(), 0)
  assert_eq(
    store.insert(TreeBounds::new(0.0, 0.0, 10.0, 10.0), Quad, Shadow),
    1,
  )
}
