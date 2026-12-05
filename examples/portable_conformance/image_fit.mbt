///|
#derive(FromJson)
struct ImageFitCase {
  id : String
  op : String
}

///|
fn fit_rect_json(rect : @testing_support.FitRect) -> Json {
  Json::object({
    "x": Json::number(rect.x),
    "y": Json::number(rect.y),
    "width": Json::number(rect.width),
    "height": Json::number(rect.height),
  })
}

///|
fn run_image_fit(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ImageFitCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "cover_crop" {
      let full = @testing_support.cover_tile(200.0, 100.0, 200.0, 100.0)
      let cropped = @testing_support.cover_tile(200.0, 100.0, 100.0, 100.0)
      results[c.id] = Json::object({
        "full": fit_rect_json(full),
        "cropped": fit_rect_json(cropped),
      })
    } else if c.op == "contain_letterbox" {
      let rect = @testing_support.contain_bounds(100.0, 200.0, 100.0, 100.0)
      results[c.id] = Json::object({ "bounds": fit_rect_json(rect) })
    } else if c.op == "cover_radius" {
      let radius = @testing_support.clamp_cover_radius(
        100.0, 200.0, 100.0, 100.0, 100.0,
      )
      results[c.id] = Json::object({ "radius": Json::number(radius) })
    } else if c.op == "stale_frame" {
      results[c.id] = Json::object({
        "clamped": Json::number(
          @testing_support.clamp_frame_index(4, 1).to_double(),
        ),
        "normal": Json::number(
          @testing_support.clamp_frame_index(2, 5).to_double(),
        ),
        "empty": Json::number(
          @testing_support.clamp_frame_index(0, 0).to_double(),
        ),
      })
    } else if c.op == "zero_frame" {
      let (sprites, panicked) = @testing_support.zero_frame_paint()
      results[c.id] = Json::object({
        "sprites": Json::number(sprites.to_double()),
        "panicked": Json::boolean(panicked),
      })
    } else {
      abort("unknown image fit scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
