///|
#derive(FromJson)
struct WindowUnderlineCase {
  id : String
  op : String
}

///|
fn run_window_underline(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WindowUnderlineCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "adversarial_exclusions" {
      let endpoints = [-16, -8, -1, 0, 1, 8, 16]
      let mut checked = 0
      let mut all_match = true
      for scale in [1.0, 1.25, 1.5, 2.0, 3.0] {
        for first_start in endpoints {
          for first_end in endpoints {
            for second_start in endpoints {
              for second_end in endpoints {
                let exclusions = [
                  (first_start, first_end),
                  (second_start, second_end),
                ]
                let expected = @testing_support.underline_device_columns(
                  scale, exclusions,
                )
                // Reference: filter the device column range directly.
                let left = (-4.0 * scale).to_int()
                let right = (4.0 * scale).to_int()
                let reference : Array[Int32] = []
                for column in left..<right {
                  let mut excluded = false
                  for exclusion in exclusions {
                    if column >= exclusion.0 && column < exclusion.1 {
                      excluded = true
                    }
                  }
                  if !excluded {
                    reference.push(column)
                  }
                }
                if expected != reference {
                  all_match = false
                }
                checked += 1
              }
            }
          }
        }
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "checked": Json::number(checked.to_double()),
      })
    } else if c.op == "content_mask_opacity" {
      let segments = @testing_support.underline_mask_segments(2.0, 6.0, 8.0)
      let (mask_top, mask_bottom) = @testing_support.underline_mask_y(2.0)
      let alpha = @testing_support.nested_opacity_alpha(0.5)
      results[c.id] = Json::object({
        "count": Json::number(segments.length().to_double()),
        "segments": Json::array(
          segments.map(fn(segment) {
            Json::array([Json::number(segment.start), Json::number(segment.end)])
          }),
        ),
        "top": Json::number(mask_top),
        "bottom": Json::number(mask_bottom),
        "alpha": Json::number(alpha),
      })
    } else if c.op == "empty_content_masks" {
      let viewport = (20.0, 20.0, 100.0, 100.0)
      let mut all_empty = true
      let mut checked = 0
      for fraction in [0.0, 0.25, 0.5, 0.75] {
        let fixtures = [
          (30.0, 120.0 + fraction, 40.0, 20.0),
          (120.0 + fraction, 30.0, 20.0, 40.0),
          (120.0 + fraction, 120.0 + fraction, 20.0, 20.0),
          (30.0 + fraction, 40.0 + fraction, 0.0, 20.0),
          (30.0 + fraction, 40.0 + fraction, 20.0, 0.0),
        ]
        for fixture in fixtures {
          let (x, y, w, h) = fixture
          if !@testing_support.content_mask_is_empty(
              viewport,
              (x, y, x + w, y + h),
            ) {
            all_empty = false
          }
          checked += 1
        }
      }
      results[c.id] = Json::object({
        "all_empty": Json::boolean(all_empty),
        "checked": Json::number(checked.to_double()),
      })
    } else if c.op == "device_geometry" {
      let scales = [1.0, 1.25, 1.5, 2.0, 3.0]
      let origins = [-101.0, -3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 101.0]
      let widths = [0.0, 1.0, 3.0, 84.0]
      let thicknesses = [0.0, 1.0, 4.0, 7.0]
      let mut all_match = true
      let mut checked = 0
      for scale in scales {
        for origin in origins {
          for width in widths {
            for thickness in thicknesses {
              for wavy in [false, true] {
                let exclusions = [
                  (15, 25),
                  (3, 7),
                  (5, 10),
                  (10, 12),
                  (0, 0),
                  (4, 2),
                  (-50, -1),
                  (70, 100),
                ]
                let observed = @testing_support.underline_excluded_columns(
                  scale, origin, width, thickness, wavy, exclusions,
                )
                let (left, top, right, bottom) = @testing_support.underline_bounds_quarters(
                  scale, origin, width, thickness, wavy,
                )
                let empty = left >= right || top >= bottom
                let reference : Array[Int32] = []
                if !empty {
                  for column in left.to_int()..<right.to_int() {
                    let mut excluded = false
                    for span in exclusions {
                      if column >= left.to_int() + span.0 &&
                        column < left.to_int() + span.1 {
                        excluded = true
                      }
                    }
                    if !excluded {
                      reference.push(column)
                    }
                  }
                }
                if observed != reference {
                  all_match = false
                }
                checked += 1
              }
            }
          }
        }
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "checked": Json::number(checked.to_double()),
      })
    } else if c.op == "content_mask_opacity" {
      let segments = @testing_support.underline_mask_segments(2.0, 6.0, 8.0)
      let (mask_top, mask_bottom) = @testing_support.underline_mask_y(2.0)
      let alpha = @testing_support.nested_opacity_alpha(0.5)
      results[c.id] = Json::object({
        "count": Json::number(segments.length().to_double()),
        "segments": Json::array(
          segments.map(fn(segment) {
            Json::array([Json::number(segment.start), Json::number(segment.end)])
          }),
        ),
        "top": Json::number(mask_top),
        "bottom": Json::number(mask_bottom),
        "alpha": Json::number(alpha),
      })
    } else if c.op == "empty_content_masks" {
      let viewport = (20.0, 20.0, 100.0, 100.0)
      let mut all_empty = true
      let mut checked = 0
      for fraction in [0.0, 0.25, 0.5, 0.75] {
        let fixtures = [
          (30.0, 120.0 + fraction, 40.0, 20.0),
          (120.0 + fraction, 30.0, 20.0, 40.0),
          (120.0 + fraction, 120.0 + fraction, 20.0, 20.0),
          (30.0 + fraction, 40.0 + fraction, 0.0, 20.0),
          (30.0 + fraction, 40.0 + fraction, 20.0, 0.0),
        ]
        for fixture in fixtures {
          let (x, y, w, h) = fixture
          if !@testing_support.content_mask_is_empty(
              viewport,
              (x, y, x + w, y + h),
            ) {
            all_empty = false
          }
          checked += 1
        }
      }
      results[c.id] = Json::object({
        "all_empty": Json::boolean(all_empty),
        "checked": Json::number(checked.to_double()),
      })
    } else if c.op == "device_geometry" {
      let scales = [1.0, 1.25, 1.5, 2.0, 3.0]
      let origins = [-101.0, -3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 101.0]
      let widths = [0.0, 1.0, 3.0, 84.0]
      let thicknesses = [0.0, 1.0, 4.0, 7.0]
      let mut all_match = true
      let mut checked = 0
      for scale in scales {
        for origin in origins {
          for width in widths {
            for thickness in thicknesses {
              for wavy in [false, true] {
                let (left, top, right, bottom) = @testing_support.underline_bounds_quarters(
                  scale, origin, width, thickness, wavy,
                )
                let empty = left >= right || top >= bottom
                let painted = @testing_support.underline_painted_columns(
                  scale, origin, width,
                )
                if empty != (painted.length() == 0) {
                  all_match = false
                }
                checked += 1
              }
            }
          }
        }
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "checked": Json::number(checked.to_double()),
      })
    } else {
      abort("unknown window underline scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
