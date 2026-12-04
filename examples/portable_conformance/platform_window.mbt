///|
/// A malformed platform-window probe.
#derive(FromJson)
struct PlatformCase {
  id : String
  op : String
  text : String?
  hertz : Double?
  token : String?
}

///|
fn side_ids(side : Array[@platform.WindowButton?]) -> Json {
  let ids : Array[Json] = []
  for button in side {
    match button {
      Some(button) => ids.push(Json::string(button.id()))
      None => ()
    }
  }
  Json::array(ids)
}

///|
fn layout_json(layout : @platform.WindowButtonLayout) -> Json {
  Json::object({
    "left": side_ids(layout.left),
    "right": side_ids(layout.right),
  })
}

///|
fn run_platform_window(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : PlatformCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let value = match c.op {
      "parse" =>
        match
          @platform.WindowButtonLayout::parse(
            match c.text {
              Some(text) => text
              None => abort("parse case without text")
            },
          ) {
          Ok(layout) => layout_json(layout)
          Err(_) => Json::object({ "error": Json::string("no-valid-buttons") })
        }
      "linux_default" =>
        layout_json(@platform.WindowButtonLayout::linux_default())
      "refresh" => {
        let hertz = match c.hertz {
          Some(hertz) => hertz
          None => abort("refresh case without hertz")
        }
        match @platform.refresh_interval_from_hz(hertz) {
          Some(nanos) => Json::number(nanos.to_double())
          None => Json::null()
        }
      }
      "refresh_invalid" => {
        let hertz = match c.token {
          Some("zero") => 0.0
          Some("negative") => -60.0
          Some("nan") => 0.0 / 0.0
          Some("infinity") => 1.0 / 0.0
          _ => abort("invalid refresh token")
        }
        match @platform.refresh_interval_from_hz(hertz) {
          Some(nanos) => Json::number(nanos.to_double())
          None => Json::null()
        }
      }
      _ => abort("unknown platform operation: \{c.op}")
    }
    results[c.id] = value
  }
  println(Json::object(results).stringify())
}
