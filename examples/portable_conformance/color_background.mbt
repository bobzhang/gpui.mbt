///|
#derive(FromJson)
struct BackgroundCase {
  id : String
  color : Array[Double]
  opacity : Double
}

///|
fn rounded_channel(value : Double) -> Double {
  (value * 1_000_000.0).round() / 1_000_000.0
}

///|
fn hsla_json(color : @primitives.FloatHsla) -> Json {
  Json::object({
    "h": Json::number(rounded_channel(color.h)),
    "s": Json::number(rounded_channel(color.s)),
    "l": Json::number(rounded_channel(color.l)),
    "a": Json::number(rounded_channel(color.a)),
  })
}

///|
fn run_color_background(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : BackgroundCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    guard c.color.length() == 4 else { abort("invalid color") }
    let color = match
      @primitives.FloatColor::rgba(
        c.color[0],
        c.color[1],
        c.color[2],
        c.color[3],
      ) {
      Ok(color) => color
      Err(_) => abort("invalid color")
    }
    let solid = color.to_hsla()
    let opacified = solid.opacity(c.opacity)
    let zero = solid.opacity(0.0)
    let transparent = @primitives.FloatHsla::new(0.0, 0.0, 0.0, 0.0)
    results[c.id] = Json::object({
      "solid": hsla_json(solid),
      "opacity": hsla_json(opacified),
      "solid_transparent": Json::boolean(solid.a == 0.0),
      "zero_transparent": Json::boolean(zero.a == 0.0),
      "transparent_background": Json::boolean(transparent.a == 0.0),
    })
  }
  println(Json::object(results).stringify())
}
