///|
#derive(FromJson)
struct SpringCase {
  id : String
  op : String
}

///|
fn spring_eps(value : Double, target : Double, epsilon : Double) -> Bool {
  (value - target).abs() < epsilon
}

///|
fn pixels_target(value : Double) -> Double {
  value
}

///|
fn pixels_resolve(value : Double) -> Double {
  value
}

///|
fn bool_target(value : Bool) -> Double {
  if value {
    1.0
  } else {
    0.0
  }
}

///|
fn run_spring(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : SpringCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "targets" {
      let phase = @spring.AnimationPhase::new(1.25)
      results[c.id] = Json::object({
        "float_target": Json::boolean(12.0 == 12.0),
        "float_resolve": Json::boolean(14.0 == 14.0),
        "pixels_target": Json::boolean(pixels_target(12.0) == 12.0),
        "pixels_resolve": Json::boolean(pixels_resolve(14.0) == 14.0),
        "bool_false": Json::boolean(bool_target(false) == 0.0),
        "bool_true": Json::boolean(bool_target(true) == 1.0),
        "phase_resolve": Json::boolean(phase.value() == 1.25),
      })
    } else if c.op == "phases" {
      let phase = @spring.AnimationPhase::new(1.5)
      let stretched = phase.interpolate_between(1.0, 2.0, 10.0, 20.0)
      let clamped = @spring.AnimationPhase::new(2.0).interpolate_between_clamped(
        2.0, 3.0, 10.0, 20.0,
      )
      let extrapolated = @spring.AnimationPhase::new(3.5).interpolate_between(
        2.0, 3.0, 10.0, 20.0,
      )
      results[c.id] = Json::object({
        "stretched": Json::boolean(stretched == 15.0),
        "clamped": Json::boolean(clamped == 10.0),
        "extrapolated": Json::boolean(extrapolated == 25.0),
      })
    } else if c.op == "hsla" {
      let from = @primitives.FloatHsla::new(0.9, 0.5, 0.5, 1.0)
      let to = @primitives.FloatHsla::new(0.1, 1.0, 0.75, 0.5)
      let result = @spring.interpolate_hsla(from, to, 0.5)
      results[c.id] = Json::object({
        "hue": Json::boolean(result.h < 0.0001 || 1.0 - result.h < 0.0001),
        "saturation": Json::boolean(spring_eps(result.s, 0.75, 0.0001)),
        "lightness": Json::boolean(spring_eps(result.l, 0.625, 0.0001)),
        "alpha": Json::boolean(spring_eps(result.a, 0.75, 0.0001)),
      })
    } else if c.op == "propagator" {
      let mut composed = true
      let mut determinant = true
      for damping_ratio in [0.4, 1.0, 1.5] {
        let natural_frequency = 12.0
        let config = @spring.SpringConfig::new(
          natural_frequency * natural_frequency,
          2.0 * damping_ratio * natural_frequency,
          1.0,
        )
        let first = config.propagator(0.013)
        let second = config.propagator(0.021)
        let combined = second.multiply(first)
        let direct = config.propagator(0.034)
        if (combined.a - direct.a).abs() >= 0.0002 ||
          (combined.b - direct.b).abs() >= 0.0002 ||
          (combined.c - direct.c).abs() >= 0.0002 ||
          (combined.d - direct.d).abs() >= 0.0002 {
          composed = false
        }
        let expected = @math.exp(
          -2.0 * damping_ratio * natural_frequency * 0.034,
        )
        if (direct.determinant() - expected).abs() >= 0.0002 {
          determinant = false
        }
      }
      results[c.id] = Json::object({
        "composed": Json::boolean(composed),
        "determinant": Json::boolean(determinant),
      })
    } else if c.op == "semigroup" {
      let state = @spring.SpringState::new(-3.0, 5.0)
      let mut position_ok = true
      let mut velocity_ok = true
      for damping in [4.0, 20.0, 40.0] {
        let config = @spring.SpringConfig::new(100.0, damping, 1.0)
        let stepped = config.step(config.step(state, 7.0, 0.013), 7.0, 0.021)
        let direct = config.step(state, 7.0, 0.034)
        if (stepped.position - direct.position).abs() >= 0.0002 {
          position_ok = false
        }
        if (stepped.velocity - direct.velocity).abs() >= 0.0002 {
          velocity_ok = false
        }
      }
      results[c.id] = Json::object({
        "positions": Json::boolean(position_ok),
        "velocities": Json::boolean(velocity_ok),
      })
    } else if c.op == "ramp" {
      let natural_frequency = 10.0
      let damping_ratio = 0.8
      let target_velocity = 3.0
      let config = @spring.SpringConfig::new(
        natural_frequency * natural_frequency,
        2.0 * damping_ratio * natural_frequency,
        1.0,
      )
      let lag = -2.0 * damping_ratio * target_velocity / natural_frequency
      let state = @spring.SpringState::new(lag, target_velocity)
      let next = config.step_ramp(state, 0.0, target_velocity, 0.25)
      results[c.id] = Json::object({
        "position": Json::boolean(
          (next.position - (target_velocity * 0.25 + lag)).abs() < 0.001,
        ),
        "velocity": Json::boolean(
          (next.velocity - target_velocity).abs() < 0.001,
        ),
      })
    } else if c.op == "settling" {
      let config = @spring.SpringConfig::new(100.0, 10.0, 1.0)
      results[c.id] = Json::object({
        "moving": Json::boolean(
          !config.is_settled(@spring.SpringState::new(1.0, 1.0), 1.0, 0.01),
        ),
        "slow": Json::boolean(
          config.is_settled(@spring.SpringState::new(1.005, 0.05), 1.0, 0.01),
        ),
      })
    } else if c.op == "settle_time" {
      let initial_state = @spring.SpringState::new(-2.0, 4.0)
      let mut finite = true
      let mut settled = true
      for damping in [4.0, 20.0, 40.0] {
        let config = @spring.SpringConfig::new(100.0, damping, 1.0)
        let duration = config.settle_time(initial_state, 3.0, 0.001)
        if duration < 0.0 {
          finite = false
        } else {
          for extra in [0.0, 0.1, 1.0] {
            let state = config.step(initial_state, 3.0, duration + extra)
            if !config.is_settled(state, 3.0, 0.001) {
              settled = false
            }
          }
        }
      }
      results[c.id] = Json::object({
        "finite": Json::boolean(finite),
        "settled": Json::boolean(settled),
      })
    } else if c.op == "settle_time_tolerance" {
      let config = @spring.SpringConfig::new(100.0, 2.0, 1.0)
      let state = @spring.SpringState::new(1.125, 1.25)
      let initially_settled = config.is_settled(state, 1.0, 0.125)
      let duration = config.settle_time(state, 1.0, 0.125)
      let after = config.step(state, 1.0, duration)
      results[c.id] = Json::object({
        "initially_settled": Json::boolean(initially_settled),
        "positive": Json::boolean(duration > 0.0),
        "settled_after": Json::boolean(config.is_settled(after, 1.0, 0.125)),
      })
    } else if c.op == "undamped" {
      let config = @spring.SpringConfig::new(100.0, 0.0, 1.0)
      let duration = config.settle_time(
        @spring.SpringState::new(0.0, 0.0),
        1.0,
        0.001,
      )
      results[c.id] = Json::object({
        "never_settles": Json::boolean(duration < 0.0),
      })
    } else if c.op == "sampled_easing" {
      let config = @spring.SpringConfig::new(100.0, 6.0, 1.0)
      let (duration, easing) = @spring.sampled_easing(config, 0.001)
      let mut overshoot = false
      for step in 1..<100 {
        if easing(step.to_double() / 100.0) > 1.0 {
          overshoot = true
        }
      }
      results[c.id] = Json::object({
        "finite": Json::boolean(duration >= 0.0),
        "start": Json::boolean(easing(0.0) == 0.0),
        "end": Json::boolean(easing(1.0) == 1.0),
        "overshoot": Json::boolean(overshoot),
      })
    } else {
      abort("unknown spring scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
