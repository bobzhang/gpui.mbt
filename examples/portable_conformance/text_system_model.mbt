///|
#derive(FromJson)
struct TextSystemModelCase {
  id : String
  op : String
}

///|
fn run_text_system_model(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : TextSystemModelCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "fallback_cache" {
      let model = @testing_support.FontModel::new()
      let requested = @testing_support.font_key("Missing Font").bold().italic()
      model.insert_missing(requested)
      model.mark_fallbacks_missing()
      model.insert_direct(@testing_support.font_key("Arial"), 42)
      let resolved = model.resolve(requested)
      let font = model.get_font_for_id(42)
      model.clear_fallback_stack()
      let after_clear = model.resolve(requested)
      results[c.id] = Json::object({
        "resolved": match resolved {
          Some(id) => Json::number(id.to_double())
          None => Json::null()
        },
        "font": match font {
          Some(font) => Json::string(font.family)
          None => Json::null()
        },
        "after_clear": match after_clear {
          Some(id) => Json::number(id.to_double())
          None => Json::null()
        },
      })
    } else if c.op == "pooled_wrapper" {
      let text_system = @testing_support.shared_text_system()
      let weak = text_system.downgrade()
      let wrapper = text_system.line_wrapper()
      let before = text_system.strong_count()
      ignore(wrapper.wrap_line("hello world"))
      let after = text_system.strong_count()
      text_system.drop_strong()
      results[c.id] = Json::object({
        "retained": Json::boolean(after > before),
        "upgraded": Json::boolean(weak.upgrade()),
      })
    } else if c.op == "missing_glyph_bounds" {
      let channel = @testing_support.missing_glyph_channel()
      let glyphs : Array[@testing_support.MissingGlyphEntry] = []
      for index in 0..<1024 {
        glyphs.push(
          @testing_support.missing_glyph_entry(
            index.to_string(),
            "proportional",
          ),
        )
      }
      channel.report(glyphs)
      let accepted = channel.receive()
      let newest = @testing_support.missing_glyph_entry("newest", "monospace")
      channel.report([newest])
      ignore(channel.receive())
      results[c.id] = Json::object({
        "accepted": Json::number(accepted.length().to_double()),
        "reported": Json::number(channel.reported_len().to_double()),
        "order": Json::number(channel.reported_order_len().to_double()),
        "contains_newest": Json::boolean(channel.reported_contains(newest)),
      })
    } else if c.op == "dropping_receiver" {
      let channel = @testing_support.missing_glyph_channel()
      channel.report([
        @testing_support.missing_glyph_entry("missing", "proportional"),
      ])
      channel.drop_receiver()
      results[c.id] = Json::object({
        "closed": Json::boolean(channel.sender_closed()),
        "empty": Json::boolean(channel.sender_empty()),
      })
    } else {
      abort("unknown text system model scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
