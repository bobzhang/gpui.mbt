///|
#derive(FromJson)
struct ColorCase {
  id : String
  hex : String
}

///|
fn run_color_hex(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ColorCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let color = match @primitives.Color::from_hex(c.hex) {
      Ok(color) => color
      Err(_) => abort("reference hex color was rejected: \{c.hex}")
    }
    results[c.id] = Json::object({
      "rgba": Json::array([
        Json::number(color.red().to_double()),
        Json::number(color.green().to_double()),
        Json::number(color.blue().to_double()),
        Json::number(color.alpha().to_double()),
      ]),
    })
  }
  println(Json::object(results).stringify())
}
