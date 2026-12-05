///|
#derive(FromJson)
struct AnimationCase {
  id : String
  op : String
}

///|
fn run_animation(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : AnimationCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "spring_retarget" {
      let spring = @animation.SpringPlaybackModel::new(0.0, None, false)
      let initial = spring.render()
      spring.set_target(100.0)
      spring.advance(50.0)
      let first_frame = spring.simulate_next_frame(0.0)
      let before = spring.last()
      spring.set_target(0.0)
      spring.advance(5.0)
      let second_frame = spring.simulate_next_frame(0.0)
      let after = spring.last()
      results[c.id] = Json::object({
        "initial": Json::number(initial),
        "first_frame": Json::number(first_frame.to_double()),
        "moved": Json::boolean(before > 0.0 && before < 100.0),
        "second_frame": Json::number(second_frame.to_double()),
        "after_retarget": Json::boolean(after > before),
      })
    } else if c.op == "spring_paused_resumes" {
      let spring = @animation.SpringPlaybackModel::new(0.0, None, false)
      ignore(spring.render())
      spring.set_target(100.0)
      spring.advance(50.0)
      ignore(spring.simulate_next_frame(0.0))
      let running_value = spring.last()
      spring.set_mode(@animation.SpringPaused)
      let first_frame = spring.simulate_next_frame(500.0)
      let paused_value = spring.last()
      let second_frame = spring.simulate_next_frame(0.0)
      spring.set_mode(@animation.SpringRunning)
      spring.advance(5.0)
      let resume_frame = spring.simulate_next_frame(0.0)
      let resumed_value = spring.last()
      results[c.id] = Json::object({
        "first_frame": Json::number(first_frame.to_double()),
        "holds": Json::boolean(paused_value == running_value),
        "second_frame": Json::number(second_frame.to_double()),
        "resume_frame": Json::number(resume_frame.to_double()),
        "resumed_gt": Json::boolean(resumed_value > paused_value),
      })
    } else if c.op == "spring_stopped_resumes" {
      let spring = @animation.SpringPlaybackModel::new(0.0, None, false)
      ignore(spring.render())
      spring.set_target(1000000.0)
      spring.advance(50.0)
      ignore(spring.simulate_next_frame(0.0))
      let running_value = spring.last()
      spring.set_mode(@animation.SpringStopped)
      let first_frame = spring.simulate_next_frame(500.0)
      let stopped_value = spring.last()
      let second_frame = spring.simulate_next_frame(0.0)
      spring.set_target(stopped_value)
      spring.set_mode(@animation.SpringRunning)
      let resumed_value = spring.last()
      let resume_frame = spring.simulate_next_frame(0.0)
      results[c.id] = Json::object({
        "first_frame": Json::number(first_frame.to_double()),
        "holds": Json::boolean(stopped_value == running_value),
        "second_frame": Json::number(second_frame.to_double()),
        "resumed_same": Json::boolean(resumed_value == stopped_value),
        "resume_frame": Json::number(resume_frame.to_double()),
      })
    } else if c.op == "spring_cancelled_completed" {
      let spring = @animation.SpringPlaybackModel::new(100.0, Some(20.0), false)
      let initial = spring.render()
      spring.advance(50.0)
      ignore(spring.simulate_next_frame(0.0))
      let moving = spring.last()
      spring.set_mode(@animation.SpringCancelled)
      ignore(spring.render())
      let cancelled = spring.last()
      let cancel_frame = spring.simulate_next_frame(0.0)
      let after_cancel_frame = spring.simulate_next_frame(0.0)
      spring.set_mode(@animation.SpringCompleted)
      ignore(spring.render())
      let completed = spring.last()
      let complete_frame = spring.simulate_next_frame(0.0)
      results[c.id] = Json::object({
        "initial": Json::number(initial),
        "moved": Json::boolean(moving > 20.0),
        "cancelled": Json::number(cancelled),
        "cancel_frame": Json::number(cancel_frame.to_double()),
        "after_cancel_frame": Json::number(after_cancel_frame.to_double()),
        "completed": Json::number(completed),
        "complete_frame": Json::number(complete_frame.to_double()),
      })
    } else if c.op == "spring_reduced_motion" {
      let spring = @animation.SpringPlaybackModel::new(100.0, None, true)
      let initial = spring.render()
      let frame = spring.simulate_next_frame(0.0)
      results[c.id] = Json::object({
        "initial": Json::number(initial),
        "frame": Json::number(frame.to_double()),
      })
    } else if c.op == "reduce_motion_static" {
      let (frames, follow_up) = @animation.reduce_motion_static_frames()
      results[c.id] = Json::object({
        "frames": Json::number(frames.to_double()),
        "follow_up": Json::number(follow_up.to_double()),
        "delta": Json::number(0.0),
      })
    } else if c.op == "repeating_frames" {
      let animation = @animation.DeltaAnimationModel::new(1)
      let initial = animation.rendered_frames()
      let counts : Array[Json] = []
      let first = animation.simulate_next_frame()
      counts.push(Json::number(animation.rendered_frames().to_double()))
      let second = animation.simulate_next_frame()
      counts.push(Json::number(animation.rendered_frames().to_double()))
      results[c.id] = Json::object({
        "initial": Json::number(initial.to_double()),
        "counts": Json::array(counts),
        "frames": Json::array([
          Json::number(first.to_double()),
          Json::number(second.to_double()),
        ]),
      })
    } else {
      abort("unknown animation scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
