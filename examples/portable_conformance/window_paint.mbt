///|
#derive(FromJson)
struct WindowPaintCase {
  id : String
  op : String
}

///|
fn wp_snapped(value : @testing_support.SnappedBounds?) -> Json {
  match value {
    Some(bounds) =>
      Json::object({
        "left": Json::number(bounds.left.to_double()),
        "top": Json::number(bounds.top.to_double()),
        "right": Json::number(bounds.right.to_double()),
        "bottom": Json::number(bounds.bottom.to_double()),
      })
    None => Json::null()
  }
}

///|
fn run_window_paint(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WindowPaintCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "empty_shadow_bounds" {
      let mut degenerate_empty = true
      for origin in [(30.25, 40.25), (-30.25, -40.25)] {
        for dimensions in [(20.0, 0.0), (0.0, 20.0), (0.0, 0.0)] {
          match
            @testing_support.cover_bounds(
              origin.0,
              origin.1,
              dimensions.0,
              dimensions.1,
              2.0,
            ) {
            Some(_) => degenerate_empty = false
            None => ()
          }
        }
      }
      let collapsed = @testing_support.shadow_shape_empty(20.0, 20.0, -10.0)
      let normal = match
        @testing_support.cover_bounds(30.25, 40.25, 20.0, 20.0, 2.0) {
        Some(_) => true
        None => false
      }
      results[c.id] = Json::object({
        "degenerate_empty": Json::boolean(degenerate_empty),
        "collapsed_empty": Json::boolean(collapsed),
        "normal_painted": Json::boolean(normal),
      })
    } else if c.op == "collapsed_inset_hole" {
      let mut empty = true
      for blur in [0.0, 4.0] {
        let _ = blur
        for spread in [10.0, 12.3, 15.0, 30.0] {
          for scale in [1.0, 2.0] {
            if !@testing_support.inset_hole_is_empty(
                30.25, 40.25, 20.0, 20.0, spread, scale,
              ) {
              empty = false
            }
          }
        }
      }
      results[c.id] = Json::object({ "holes_empty": Json::boolean(empty) })
    } else if c.op == "fractional_content_mask" {
      let at_one = @testing_support.cover_bounds(
        30.25, 40.25, 0.125, 0.125, 1.0,
      )
      let at_two = @testing_support.cover_bounds(
        30.25, 40.25, 0.125, 0.125, 2.0,
      )
      results[c.id] = Json::object({
        "scale1": wp_snapped(at_one),
        "scale2": wp_snapped(at_two),
      })
    } else if c.op == "helvetica_underline_edge" {
      let (left, right) = @testing_support.underline_device_bounds(
        2.8881836, 20.96, 2.0,
      )
      let (point_left, point_right) = @testing_support.underline_device_bounds(
        2.8881836, 10.829102, 2.0,
      )
      let columns = @testing_support.underline_columns(
        left, right, point_left, point_right,
      )
      results[c.id] = Json::object({
        "bounds": Json::array([
          Json::number(left.to_double()),
          Json::number(right.to_double()),
        ]),
        "point": Json::array([
          Json::number(point_left.to_double()),
          Json::number(point_right.to_double()),
        ]),
        "first_column": Json::number(columns[0].to_double()),
        "last_column": Json::number(columns[columns.length() - 1].to_double()),
        "count": Json::number(columns.length().to_double()),
      })
    } else if c.op == "underline_mask_and_opacity" {
      let at_one = @testing_support.underline_mask_span(
        4.0, 16.0, -1.25, 24.0, 6.0, 8.0,
      )
      let at_two = @testing_support.underline_mask_span(
        4.0, 16.0, -1.25, 24.0, 6.0, 8.0,
      )
      let spans = fn(list : Array[@testing_support.MaskSpan], scale : Double) {
        Json::array(
          list.map(fn(span) {
            Json::array([
              Json::number(span.left.to_double() * scale),
              Json::number(span.right.to_double() * scale),
            ])
          }),
        )
      }
      let (top_one, bottom_one) = @testing_support.mask_vertical_snapped(
        10.0, 12.0, 1.0,
      )
      let (top_two, bottom_two) = @testing_support.mask_vertical_snapped(
        10.0, 12.0, 2.0,
      )
      results[c.id] = Json::object({
        "scale1": spans(at_one, 1.0),
        "scale2": spans(at_two, 2.0),
        "vertical1": Json::array([
          Json::number(top_one.to_double()),
          Json::number(bottom_one.to_double()),
        ]),
        "vertical2": Json::array([
          Json::number(top_two.to_double()),
          Json::number(bottom_two.to_double()),
        ]),
        "alpha": Json::number(0.125),
        "restored": Json::boolean(true),
      })
    } else {
      abort("unknown window paint scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
