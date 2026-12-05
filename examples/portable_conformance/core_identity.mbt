///|
#derive(FromJson)
struct CoreIdentityCase {
  id : String
  op : String
}

///|
fn run_core_identity(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : CoreIdentityCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "pixels_signed_zero" {
      results[c.id] = Json::object({
        "equal": Json::boolean(
          @testing_support.pixels_hash_agrees_on_signed_zero(),
        ),
      })
    } else if c.op == "glyph_signed_zero" {
      results[c.id] = Json::object({
        "equal": Json::boolean(
          @testing_support.glyph_params_hash_agrees_on_signed_zero(),
        ),
      })
    } else if c.op == "empty_render_image" {
      let image = @testing_support.RenderImageModel::new_empty()
      results[c.id] = Json::object({
        "frames": Json::number(image.frame_count().to_double()),
        "size": Json::number(image.size(0).0 + image.size(0).1),
        "bytes": Json::null(),
        "delay_ms": Json::number(image.delay_ms(0)),
        "debug_nonempty": Json::boolean(image.debug_string().length() > 0),
      })
    } else {
      abort("unknown core identity scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
