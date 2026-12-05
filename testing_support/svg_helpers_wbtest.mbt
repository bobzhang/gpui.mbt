///|
test "emoji presentation and generic font families" {
  assert_true(is_emoji_presentation('😀'))
  assert_true(is_emoji_presentation('✅'))
  assert_false(is_emoji_presentation('©'))
  assert_false(is_emoji_presentation('♥'))
  let db = SvgFontDatabase::new_bundled()
  assert_true(db.query("monospace") is None)
  db.fix_generic_font_families()
  assert_eq(db.query("monospace"), Some("Lilex"))
  assert_eq(select_emoji_font('│', ["IBM Plex Sans", "Lilex"]), Some("Lilex"))
}
