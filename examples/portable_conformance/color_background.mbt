///|
#derive(FromJson)
struct BackgroundCase {
  id : String
  op : String
  color : Array[Double]?
  opacity : Double?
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
    if c.op == "solid" {
      let color_values = match c.color {
        Some(values) => values
        None => abort("solid background case needs a color")
      }
      let factor = match c.opacity {
        Some(value) => value
        None => abort("solid background case needs opacity")
      }
      guard color_values.length() == 4 else { abort("invalid color") }
      let color = match
        @primitives.FloatColor::rgba(
          color_values[0],
          color_values[1],
          color_values[2],
          color_values[3],
        ) {
        Ok(color) => color
        Err(_) => abort("invalid color")
      }
      let solid = color.to_hsla()
      let opacified = solid.opacity(factor)
      let zero = solid.opacity(0.0)
      let transparent = @primitives.FloatHsla::new(0.0, 0.0, 0.0, 0.0)
      results[c.id] = Json::object({
        "solid": hsla_json(solid),
        "opacity": hsla_json(opacified),
        "solid_transparent": Json::boolean(solid.a == 0.0),
        "zero_transparent": Json::boolean(zero.a == 0.0),
        "transparent_background": Json::boolean(transparent.a == 0.0),
      })
    } else if c.op == "gradient" {
      let from = match @primitives.FloatColor::rgba(1.0, 0.0, 0.6, 1.0) {
        Ok(color) => color
        Err(_) => abort("invalid color")
      }
      let to = match @primitives.FloatColor::rgba(0.0, 1.0, 0.6, 1.0) {
        Ok(color) => color
        Err(_) => abort("invalid color")
      }
      let gradient = match
        @scene.LinearGradient::new(90.0, from, 0.0, to, 1.0, Srgb) {
        Ok(gradient) => gradient
        Err(_) => abort("invalid gradient")
      }
      let fill = @scene.Gradient(gradient)
      let opacified = fill.opacity(0.5)
      let zero = fill.opacity(0.0)
      let (opacity_start, opacity_end) = match opacified {
        @scene.Gradient(gradient) => (gradient.start, gradient.end)
        _ => abort("expected gradient")
      }
      let tag_ok = match fill {
        @scene.Gradient(_) => true
        _ => false
      }
      results[c.id] = Json::object({
        "tag_ok": Json::boolean(tag_ok),
        "from": hsla_json(from.to_hsla()),
        "to": hsla_json(to.to_hsla()),
        "opacity_from": hsla_json(opacity_start.to_hsla()),
        "opacity_to": hsla_json(opacity_end.to_hsla()),
        "transparent": Json::boolean(fill.is_transparent()),
        "zero_transparent": Json::boolean(zero.is_transparent()),
      })
    } else {
      abort("unknown color background scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
