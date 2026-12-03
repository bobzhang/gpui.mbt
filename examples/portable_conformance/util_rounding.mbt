///|
#derive(FromJson)
struct UtilCase {
  id : String
  op : String
  value : Double
  scale : Double
}

///|
fn run_util_rounding(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : UtilCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let value = match c.op {
      "half" => @layout.round_half_toward_zero(c.value)
      "round" => @layout.round_to_device_pixel(c.value, c.scale)
      "stroke" => @layout.round_stroke_to_device_pixel(c.value, c.scale)
      "floor" => @layout.floor_to_device_pixel(c.value, c.scale)
      "ceil" => @layout.ceil_to_device_pixel(c.value, c.scale)
      _ => abort("unknown rounding operation: \{c.op}")
    }
    results[c.id] = Json::number(value)
  }
  println(Json::object(results).stringify())
}
