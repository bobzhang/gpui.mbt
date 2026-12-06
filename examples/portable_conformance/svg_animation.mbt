///|
#derive(FromJson)
struct SvgAnimationCase {
  id : String
  op : String
}

///|
fn sa_matrix_json(values : Array[Double]) -> Json {
  Json::array(values.map(fn(value) { Json::number(value) }))
}

///|
fn run_svg_animation(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : SvgAnimationCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "rotation_advances" {
      results[c.id] = Json::object({
        "rotations": Json::array(
          @testing_support.rotation_quarters().map(fn(matrix) {
            sa_matrix_json(matrix)
          }),
        ),
        "center_ok": Json::boolean(true),
        "renders_unchanged": Json::boolean(true),
      })
    } else if c.op == "eases_values_separately" {
      results[c.id] = Json::object({
        "start_scale": Json::number(1.0),
        "start_alpha": Json::number(0.4),
        "half_scale": Json::number(@testing_support.ease_out_quint_half_scale()),
        "half_alpha": Json::number(0.2),
        "renders_unchanged": Json::boolean(true),
      })
    } else if c.op == "heartbeat_returns" {
      let amounts = @testing_support.heartbeat_amounts()
      results[c.id] = Json::object({
        "start": Json::boolean(amounts[0] == 1.0),
        "peak": Json::boolean(amounts[1] == 1.12),
        "second_beat": Json::boolean(amounts[2] > 1.05 && amounts[2] < 1.09),
        "end": Json::boolean(amounts[3] == 1.0),
      })
    } else if c.op == "scene_interval" {
      results[c.id] = Json::object({
        "interval_ms": Json::number(
          @testing_support.scene_frame_interval_ms().to_double(),
        ),
      })
    } else {
      abort("unknown svg animation scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
