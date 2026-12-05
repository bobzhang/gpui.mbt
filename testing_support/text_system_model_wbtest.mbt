///|
test "font resolution caches fallbacks" {
  let model = FontModel::new()
  let requested = font_key("Missing Font").bold().italic()
  model.insert_missing(requested)
  model.mark_fallbacks_missing()
  model.insert_direct(font_key("Arial"), 42)
  assert_eq(model.resolve(requested), Some(42))
  assert_true(model.get_font_for_id(42) == Some(font_key("Arial")))
  model.clear_fallback_stack()
  assert_eq(model.resolve(requested), Some(42))
}

///|
test "missing glyph report keeps the newest and bounds the state" {
  let channel = missing_glyph_channel()
  let glyphs : Array[MissingGlyphEntry] = []
  for index in 0..<1024 {
    glyphs.push(missing_glyph_entry(index.to_string(), "proportional"))
  }
  channel.report(glyphs)
  assert_eq(channel.receive().length(), 1024)
  let newest = missing_glyph_entry("newest", "monospace")
  channel.report([newest])
  ignore(channel.receive())
  assert_eq(channel.reported_len(), 1024)
  assert_eq(channel.reported_order_len(), 1024)
  assert_true(channel.reported_contains(newest))
}
