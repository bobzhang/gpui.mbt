///|
#derive(FromJson)
struct AnchoredPositionCase {
  id : String
  op : String
}

///|
fn ap_point_json(point : (Double, Double)) -> Json {
  Json::array([Json::number(point.0), Json::number(point.1)])
}

///|
fn run_anchored_position(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : AnchoredPositionCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "position_without_scroll" {
      let origin = @testing_support.snap_to_window(
        (100.0, 100.0),
        (200.0, 300.0),
        (800.0, 600.0),
      )
      results[c.id] = Json::object({
        "origin": ap_point_json(origin),
        "size": Json::array([Json::number(200.0), Json::number(300.0)]),
      })
    } else if c.op == "position_when_scrolled" {
      let origin = @testing_support.snap_to_window(
        (100.0, 100.0),
        (200.0, 300.0),
        (800.0, 600.0),
      )
      results[c.id] = Json::object({
        "origin": ap_point_json(origin),
        "scrolled": Json::boolean(true),
      })
    } else if c.op == "snaps_to_window" {
      let origin = @testing_support.snap_to_window(
        (100.0, 500.0),
        (200.0, 300.0),
        (800.0, 600.0),
      )
      results[c.id] = Json::object({
        "origin": ap_point_json(origin),
        "size": Json::array([Json::number(200.0), Json::number(300.0)]),
      })
    } else if c.op == "attach_moves_to_side_with_room" {
      let menu = (200.0, 300.0)
      let window = (800.0, 600.0)
      let cases : Array[Json] = []
      let submenu_targets = [
        @testing_support.rect(100.0, 100.0, 100.0, 20.0),
        @testing_support.rect(550.0, 100.0, 100.0, 20.0),
        @testing_support.rect(498.0, 100.0, 100.0, 20.0),
        @testing_support.rect(180.0, 100.0, 500.0, 20.0),
        @testing_support.rect(50.0, 100.0, 650.0, 20.0),
      ]
      for target in submenu_targets {
        cases.push(
          ap_point_json(
            @testing_support.attach_origin(
              target,
              menu,
              window,
              8.0,
              0,
              0,
              0,
              (-2.0, 4.0),
            ),
          ),
        )
      }
      cases.push(
        ap_point_json(
          @testing_support.attach_origin(
            @testing_support.rect(100.0, 400.0, 100.0, 20.0),
            menu,
            window,
            8.0,
            3,
            0,
            1,
            (-2.0, 4.0),
          ),
        ),
      )
      cases.push(
        ap_point_json(
          @testing_support.attach_origin(
            @testing_support.rect(700.0, 100.0, 100.0, 20.0),
            menu,
            window,
            8.0,
            3,
            0,
            1,
            (-2.0, 4.0),
          ),
        ),
      )
      cases.push(
        ap_point_json(
          @testing_support.attach_origin(
            @testing_support.rect(100.0, 400.0, 100.0, 20.0),
            menu,
            window,
            8.0,
            2,
            0,
            1,
            (-2.0, 4.0),
          ),
        ),
      )
      results[c.id] = Json::object({ "origins": Json::array(cases) })
    } else {
      abort("unknown anchored position scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
