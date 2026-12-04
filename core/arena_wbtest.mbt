///|
test "arena defers clear while a scope is active" {
  let arena = Arena::new(64)
  arena.begin_scope()
  let value = arena.alloc(8, 8, 42L, None)
  arena.begin_scope()
  ignore(arena.alloc(8, 8, 7L, None))
  assert_true(arena.end_scope() is Ok(_))
  arena.clear()
  assert_eq(value.read().unwrap(), 42L)
  assert_true(arena.end_scope() is Ok(_))
  arena.clear()
  assert_true(value.read() is Err(_))
}

///|
test "arena capacity grows by chunk" {
  let arena = Arena::new(8)
  ignore(arena.alloc(8, 8, 1L, None))
  ignore(arena.alloc(8, 8, 2L, None))
  assert_eq(arena.capacity(), 16)
  assert_true(arena.end_scope() is Err(_))
}
