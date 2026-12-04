///|
test "highlight style blends and overrides" {
  let style_b = highlight_style_full(
    Some(HighlightColor::red()),
    Some(300.0),
    Some(HighlightItalic),
    Some(HighlightColor::yellow()),
    Some(highlight_underline(2.0, Some(HighlightColor::red()), true)),
    Some(highlight_strikethrough(2.0, Some(HighlightColor::blue()))),
    Some(0.0),
  )
  let style_d = highlight_style_full(
    Some(HighlightColor::blue().with_alpha(0.7)),
    Some(800.0),
    Some(HighlightOblique),
    Some(HighlightColor::green()),
    Some(highlight_underline(4.0, None, false)),
    Some(highlight_strikethrough(4.0, Some(HighlightColor::red()))),
    Some(0.0),
  )
  let blended = style_b.highlight(style_d)
  assert_true(blended.font_weight == Some(800.0))
  assert_true(blended.font_style == Some(HighlightOblique))
  match blended.color {
    Some(color) => {
      assert_true((color.h - 0.738095).abs() < 0.000001)
      assert_true(color.l == 0.35)
    }
    None => abort("expected blended color")
  }
}
