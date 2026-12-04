///|
#derive(FromJson)
struct RgbaCase {
  id : String
  op : String
  color : Array[Double]
  value : Double
}

///|
fn rounded(value : Double) -> Double {
  (value * 1_000_000.0).round() / 1_000_000.0
}

///|
fn run_rgba_float(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : RgbaCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    guard c.color.length() == 4 else { abort("invalid color in \{c.id}") }
    let color = match
      @primitives.FloatColor::rgba(
        c.color[0],
        c.color[1],
        c.color[2],
        c.color[3],
      ) {
      Ok(color) => color
      Err(_) => abort("invalid color in \{c.id}")
    }
    let result = match c.op {
      "alpha" =>
        match color.with_alpha(c.value) {
          Ok(result) => result
          Err(_) => abort("invalid alpha in \{c.id}")
        }
      "opacity" =>
        match color.opacity(c.value) {
          Ok(result) => result
          Err(_) => abort("invalid opacity in \{c.id}")
        }
      _ => abort("unknown rgba operation")
    }
    results[c.id] = Json::object({
      "red": Json::number(rounded(result.red())),
      "green": Json::number(rounded(result.green())),
      "blue": Json::number(rounded(result.blue())),
      "alpha": Json::number(rounded(result.alpha())),
    })
  }
  println(Json::object(results).stringify())
}
