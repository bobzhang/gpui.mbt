///|
#derive(FromJson)
struct SvgRendererCase {
  id : String
  op : String
}

///|
fn sr_size(size : (Int32, Int32)) -> Json {
  Json::array([
    Json::number(size.0.to_double()),
    Json::number(size.1.to_double()),
  ])
}

///|
fn run_svg_renderer_state(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : SvgRendererCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "exact_size" {
      results[c.id] = Json::object({
        "size": sr_size(@testing_support.svg_exact_size()),
      })
    } else if c.op == "aspect_size" {
      results[c.id] = Json::object({
        "size": sr_size(@testing_support.svg_aspect_size()),
      })
    } else if c.op == "displacement" {
      let (width, height, alpha) = @testing_support.svg_displacement()
      results[c.id] = Json::object({
        "size": Json::array([
          Json::number(width.to_double()),
          Json::number(height.to_double()),
        ]),
        "alpha": Json::number(alpha.to_double()),
      })
    } else if c.op == "gzip_size" {
      results[c.id] = Json::object({
        "size": sr_size(@testing_support.svg_gzip_size()),
      })
    } else if c.op == "text_width" {
      let (positive, matches, zero_width, escaped) = @testing_support.svg_text_width_checks()
      results[c.id] = Json::object({
        "positive": Json::boolean(positive),
        "matches": Json::boolean(matches),
        "zero_width": Json::boolean(zero_width),
        "escaped": Json::boolean(escaped),
      })
    } else if c.op == "font_ownership" {
      let (changed, kept, lilex, zero, cached) = @testing_support.svg_font_ownership()
      results[c.id] = Json::object({
        "original_changed": Json::boolean(changed),
        "owned_kept": Json::boolean(kept),
        "lilex_shared": Json::boolean(lilex),
        "remaining_zero": Json::boolean(zero),
        "owned_cached": Json::boolean(cached),
      })
    } else if c.op == "fallback_faces" {
      let (
        first,
        second_cached,
        selections_one,
        excluded_none,
        selections_two,
        other_none,
        selections_four,
        base_again,
        selections_last,
      ) = @testing_support.svg_fallback_faces()
      results[c.id] = Json::object({
        "first": Json::boolean(first),
        "second_cached": Json::boolean(second_cached),
        "selections_one": Json::number(selections_one.to_double()),
        "excluded_none": Json::boolean(excluded_none),
        "selections_two": Json::number(selections_two.to_double()),
        "other_none": Json::boolean(other_none),
        "selections_four": Json::number(selections_four.to_double()),
        "base_again": Json::boolean(base_again),
        "selections_last": Json::number(selections_last.to_double()),
      })
    } else if c.op == "split_glyphs" {
      results[c.id] = Json::object({
        "parses": Json::boolean(@testing_support.svg_split_glyphs_parse()),
      })
    } else {
      abort("unknown svg renderer scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
