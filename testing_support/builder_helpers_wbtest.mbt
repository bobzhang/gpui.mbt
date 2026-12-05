///|
test "menu builders expose state" {
  let menu = AppMenu::new("App")
    .items([AppMenuItem::action("Action 1"), AppMenuItem::separator()])
    .disabled(true)
  assert_eq(menu.name(), "App")
  assert_eq(menu.items_len(), 2)
  assert_true(menu.is_disabled())
  let submenu = AppMenuItem::submenu(AppMenu::new("Submenu").disabled(true))
  assert_true(submenu.is_disabled())
  assert_false(submenu.is_checked())
}

///|
test "seeds follow iterations and explicit seeds" {
  assert_eq(calculate_seeds(1UL, [], None, None), [0UL])
  assert_eq(calculate_seeds(3UL, [], None, None), [0UL, 1UL, 2UL])
  assert_eq(calculate_seeds(1UL, [10UL, 20UL], None, None), [10UL, 20UL])
  assert_eq(calculate_seeds(2UL, [10UL], None, None), [0UL, 1UL, 10UL])
  assert_eq(calculate_seeds(2UL, [10UL], Some(7UL), None), [7UL, 8UL])
}

///|
test "border widths snap to stroke pixels" {
  let (top, right, bottom, left) = border_widths_to_taffy(
    0.0, 0.4, 0.5, 1.6, 16.0, 1.0,
  )
  assert_eq((top, right, bottom, left), (0.0, 1.0, 1.0, 2.0))
}
