///|
test "signed zero hashes canonically" {
  assert_true(pixels_hash_agrees_on_signed_zero())
  assert_true(glyph_params_hash_agrees_on_signed_zero())
  let image = RenderImageModel::new_empty()
  assert_eq(image.frame_count(), 0)
  assert_eq(image.size(0), (0.0, 0.0))
  assert_false(image.as_bytes(0))
  assert_eq(image.delay_ms(0), 100.0)
}
