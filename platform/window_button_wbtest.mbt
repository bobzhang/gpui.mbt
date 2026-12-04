///|
test "window button layouts parse GNOME strings" {
  assert_eq(
    WindowButtonLayout::parse("close,minimize:maximize").unwrap().format(),
    "close,minimize:maximize",
  )
  assert_eq(
    WindowButtonLayout::parse("minimize,maximize,close").unwrap().format(),
    ":minimize,maximize,close",
  )
  assert_eq(
    WindowButtonLayout::parse("close,minimize,maximize:").unwrap().format(),
    "close,minimize,maximize:",
  )
  assert_eq(
    WindowButtonLayout::parse(" close , minimize : maximize ").unwrap().format(),
    "close,minimize:maximize",
  )
  assert_eq(WindowButtonLayout::parse("").unwrap().format(), ":")
  assert_eq(WindowButtonLayout::parse(":").unwrap().format(), ":")
}

///|
test "window button layouts skip invalid names and deduplicate" {
  assert_eq(
    WindowButtonLayout::parse("close,invalid,minimize:maximize,foo")
    .unwrap()
    .format(),
    "close,minimize:maximize",
  )
  assert_true(WindowButtonLayout::parse("asdfghjkl") is Err(_))
  assert_eq(
    WindowButtonLayout::parse("close,close,minimize").unwrap().format(),
    ":close,minimize",
  )
  assert_eq(
    WindowButtonLayout::parse("close:maximize,close,minimize").unwrap().format(),
    "close:maximize,minimize",
  )
}

///|
test "window button layouts round trip and default to linux order" {
  for
    case in [
      "close:minimize,maximize", "minimize,maximize,close:", ":close", "close:",
      "close:maximize", ":",
    ] {
    let layout = WindowButtonLayout::parse(case).unwrap()
    assert_eq(layout.format(), case)
  }
  let fallback = WindowButtonLayout::linux_default()
  assert_eq(fallback.format(), ":minimize,maximize,close")
  assert_eq(
    WindowButtonLayout::parse(fallback.format()).unwrap().format(),
    fallback.format(),
  )
}

///|
test "refresh intervals reject unknown rates" {
  assert_eq(refresh_interval_from_hz(50.0), Some(20_000_000L))
  assert_eq(refresh_interval_from_hz(120.0), Some(8_333_333L))
  for unknown in [0.0, -60.0, 0.0 / 0.0, 1.0 / 0.0] {
    assert_eq(refresh_interval_from_hz(unknown), None)
  }
}
