///|
test "rectangle bins to nine tiles and overflow is skipped" {
  let path = bin_rect(100.0, 40.0, 900.0, 600.0, 1.25)
  assert_eq(path.tiles_len(), 9)
  assert_eq(path.painted_tile_count(), 1)
  let huge = bin_rect(-20000.0, -20000.0, 20000.0, 20000.0, 1.5)
  assert_eq(huge.tiles_len(), 9)
  assert_true(bin_rect(-8.5e37, -8.5e37, 8.5e37, 8.5e37, 4.0).is_empty())
  assert_false(bin_rect(-8.5e37, -8.5e37, 8.5e37, 8.5e37, 1.0).is_empty())
  assert_true(outline_with_non_finite_point_fails())
}
