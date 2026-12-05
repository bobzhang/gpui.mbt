///|
#derive(FromJson)
struct PathWindingCase {
  id : String
  op : String
}

///|
fn run_path_winding(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : PathWindingCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "rectangle" {
      let path = @scene.bin_rect(100.0, 40.0, 900.0, 600.0, 1.25)
      results[c.id] = Json::object({
        "tiles": Json::number(path.tiles_len().to_double()),
        "painted": Json::number(path.painted_tile_count().to_double()),
      })
    } else if c.op == "huge" {
      let path = @scene.bin_rect(-20000.0, -20000.0, 20000.0, 20000.0, 1.5)
      let tiles = path.tiles_len()
      results[c.id] = Json::object({
        "tiles": Json::number(tiles.to_double()),
        "under_limit": Json::boolean(tiles < 10000),
        "painted": Json::number(path.painted_tile_count().to_double()),
        "painted_ok": Json::boolean(
          path.painted_tile_count() > 0 && path.painted_tile_count() < 20,
        ),
      })
    } else if c.op == "overflow" {
      let small = @scene.bin_rect(-8.5e37, -8.5e37, 8.5e37, 8.5e37, 1.0)
      let oversized = @scene.bin_rect(-8.5e37, -8.5e37, 8.5e37, 8.5e37, 4.0)
      let extreme = @scene.bin_rect(-2.55e38, -2.55e38, 2.55e38, 2.55e38, 1.0)
      results[c.id] = Json::object({
        "small_nonempty": Json::boolean(!small.is_empty()),
        "scaled_empty": Json::boolean(oversized.is_empty()),
        "extreme_empty": Json::boolean(extreme.is_empty()),
      })
    } else if c.op == "non_finite" {
      results[c.id] = Json::object({
        "fails": Json::boolean(@scene.outline_with_non_finite_point_fails()),
      })
    } else {
      abort("unknown path winding scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
