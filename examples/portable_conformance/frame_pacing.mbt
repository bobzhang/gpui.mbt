///|
#derive(FromJson)
struct FramePacingCase {
  id : String
  op : String
}

///|
fn fp_bools(values : Array[Bool]) -> Json {
  Json::array(values.map(fn(value) { Json::boolean(value) }))
}

///|
fn fp_intervals(values : Array[Int32?]) -> Json {
  Json::array(
    values.map(fn(value) {
      match value {
        Some(interval) => Json::number(interval.to_double())
        None => Json::null()
      }
    }),
  )
}

///|
fn run_frame_pacing(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : FramePacingCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "tracks_display_refreshes" {
      let outcomes : Array[Json] = []
      for interval in [16_667, 33_333] {
        let pacer = @testing_support.FramePacerModel::new()
        let elapsed = interval - 1
        let values = [
          pacer.should_defer(0, Some(interval)),
          pacer.should_defer(elapsed / 2, Some(interval)),
          pacer.should_defer(elapsed, Some(interval)),
        ]
        outcomes.push(fp_bools(values))
      }
      results[c.id] = Json::object({ "outcomes": Json::array(outcomes) })
    } else if c.op == "preserves_cadence" {
      let pacer = @testing_support.FramePacerModel::new()
      let interval = 33_333
      let start = 0
      let values = [
        pacer.should_defer(start, Some(interval)),
        pacer.should_defer(start + interval + 5000, Some(interval)),
        pacer.should_defer(start + interval + interval / 2, Some(interval)),
        pacer.should_defer(start + interval * 2, Some(interval)),
        pacer.should_defer(start + interval * 4 - 1000, Some(interval)),
        pacer.should_defer(
          start + interval * 4 - 1000 + interval / 2,
          Some(interval),
        ),
        pacer.should_defer(
          start + interval * 4 - 1000 + interval,
          Some(interval),
        ),
        pacer.should_defer(start + interval * 5 - 1000 + 2000, None),
        pacer.should_defer(
          start + interval * 5 - 1000 + 2000 + interval / 2,
          Some(interval),
        ),
      ]
      results[c.id] = Json::object({ "deferred": fp_bools(values) })
    } else if c.op == "power_modes" {
      let rows : Array[Json] = []
      for
        (mode, active, thermal) in [
          (@testing_support.PowerLowPower, Some(33_333), 33_333),
          (@testing_support.PowerUnknown, None, 16_667),
          (@testing_support.PowerBalanced, None, 16_667),
          (@testing_support.PowerHighPower, None, 16_667),
        ] {
        let nominal = @testing_support.minimum_frame_interval(
          true,
          false,
          None,
          Some(33_333),
          Some(16_667),
          @testing_support.ThermalNominal,
          mode,
        )
        let serious = @testing_support.minimum_frame_interval(
          true,
          false,
          None,
          Some(33_333),
          Some(thermal),
          @testing_support.ThermalSerious,
          mode,
        )
        let first : Int32? = match nominal {
          Some(_) => nominal
          None => active
        }
        rows.push(fp_intervals([first, serious]))
      }
      results[c.id] = Json::object({ "rows": Json::array(rows) })
    } else if c.op == "combine_intervals" {
      let short = Some(10)
      let long = Some(100)
      let cases = [
        (long, short, short),
        (short, long, short),
        (short, short, long),
        (long, None, None),
        (None, long, None),
        (None, None, long),
        (None, None, None),
      ]
      let observed : Array[Int32?] = []
      for (inactive, low_power, thermal) in cases {
        observed.push(
          @testing_support.minimum_frame_interval(
            true,
            true,
            inactive,
            low_power,
            thermal,
            @testing_support.ThermalCritical,
            @testing_support.PowerLowPower,
          ),
        )
      }
      let disabled = @testing_support.minimum_frame_interval(
        false,
        true,
        long,
        long,
        long,
        @testing_support.ThermalCritical,
        @testing_support.PowerLowPower,
      )
      results[c.id] = Json::object({
        "observed": fp_intervals(observed),
        "disabled": fp_intervals([disabled]),
      })
    } else {
      abort("unknown frame pacing scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
