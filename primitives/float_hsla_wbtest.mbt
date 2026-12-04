///|
fn hsla_close(left : Double, right : Double) -> Bool {
  (left - right).abs() < 0.0000001
}

///|
test "hsla opacity clamps and scales alpha" {
  let color = FloatHsla::new(0.2, 0.4, 0.6, 0.8)
  assert_true(hsla_close(color.opacity(0.5).a, 0.4))
  assert_true(hsla_close(color.opacity(2.0).a, 0.8))
  assert_true(hsla_close(color.opacity(-1.0).a, 0.0))
  assert_true(hsla_close(color.opacity(0.25).a, 0.2))
}

///|
test "hsla conversion preserves saturation and lightness branches" {
  let red_dominant = match FloatColor::rgba(0.9, 0.1, 0.5, 1.0) {
    Ok(color) => color.to_hsla()
    Err(_) => abort("valid color rejected")
  }
  assert_true(hsla_close(red_dominant.h, 0.9166666666))
  assert_true(hsla_close(red_dominant.s, 0.8))
  assert_true(hsla_close(red_dominant.l, 0.5))
  assert_true(hsla_close(red_dominant.a, 1.0))
  let green_dominant = match FloatColor::rgba(0.1, 0.3, 0.2, 1.0) {
    Ok(color) => color.to_hsla()
    Err(_) => abort("valid color rejected")
  }
  assert_true(hsla_close(green_dominant.h, 0.4166666666))
  assert_true(hsla_close(green_dominant.s, 0.5))
  assert_true(hsla_close(green_dominant.l, 0.2))
  let blue_dominant = match FloatColor::rgba(0.2, 0.3, 0.9, 1.0) {
    Ok(color) => color.to_hsla()
    Err(_) => abort("valid color rejected")
  }
  assert_true(hsla_close(blue_dominant.h, 0.6428571428))
  assert_true(hsla_close(blue_dominant.s, 0.7777777777))
  assert_true(hsla_close(blue_dominant.l, 0.55))
}

///|
test "hsla conversion handles achromatic and extreme lightness" {
  let black = match FloatColor::rgba(0.0, 0.0, 0.0, 1.0) {
    Ok(color) => color.to_hsla()
    Err(_) => abort("valid color rejected")
  }
  assert_true(hsla_close(black.h, 0.0))
  assert_true(hsla_close(black.s, 0.0))
  assert_true(hsla_close(black.l, 0.0))
  let white = match FloatColor::rgba(1.0, 1.0, 1.0, 1.0) {
    Ok(color) => color.to_hsla()
    Err(_) => abort("valid color rejected")
  }
  assert_true(hsla_close(white.h, 0.0))
  assert_true(hsla_close(white.s, 0.0))
  assert_true(hsla_close(white.l, 1.0))
  let gray = match FloatColor::rgba(0.5, 0.5, 0.5, 0.5) {
    Ok(color) => color.to_hsla()
    Err(_) => abort("valid color rejected")
  }
  assert_true(hsla_close(gray.h, 0.0))
  assert_true(hsla_close(gray.s, 0.0))
  assert_true(hsla_close(gray.l, 0.5))
  assert_true(hsla_close(gray.a, 0.5))
}
