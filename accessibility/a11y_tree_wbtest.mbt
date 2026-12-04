///|
test "a11y active descendant requires strict focused ancestor" {
  let builder = A11yTreeBuilder::new()
  assert_true(builder.push(1))
  assert_true(builder.set_focus(1) is Ok(_))
  assert_true(builder.push(2))
  assert_true(builder.focus_is_ancestor_of_current())
  assert_true(builder.set_active_descendant(2) is Ok(_))
  builder.pop()
  builder.pop()
  assert_eq(builder.finalize().focus(), 2)
}

///|
test "a11y duplicate active descendant claim is rejected" {
  let builder = A11yTreeBuilder::new()
  assert_true(builder.set_active_descendant(1) is Ok(_))
  assert_true(builder.set_active_descendant(2) is Err(_))
}

///|
test "a11y disabled state ignores platform activation" {
  let disabled = A11yState::new(true, true)
  assert_false(disabled.is_enabled())
  assert_false(disabled.is_active())
  let active = A11yState::new(true, false)
  assert_true(active.is_enabled())
  assert_true(active.is_active())
}
