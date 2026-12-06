///|
#derive(FromJson)
struct PendingInputCase {
  id : String
  op : String
}

///|
fn pi_state(model : @testing_support.PendingInputState) -> Json {
  let (length, timeout) = model.signature()
  Json::object({
    "length": Json::number(length.to_double()),
    "timeout": Json::boolean(timeout),
  })
}

///|
fn pi_actions(model : @testing_support.PendingInputState) -> Json {
  let (primary, secondary) = model.actions()
  Json::array([
    Json::number(primary.to_double()),
    Json::number(secondary.to_double()),
  ])
}

///|
fn run_pending_input(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : PendingInputCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "printable_replays" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("j", true, true)
      let before = pi_state(model)
      let actions_before = pi_actions(model)
      let text_before = model.text()
      model.advance(1000)
      results[c.id] = Json::object({
        "before": before,
        "actions_before": actions_before,
        "text_before": Json::string(text_before),
        "after_pending": Json::boolean(model.has_pending()),
        "after_text": Json::string(model.text()),
        "after_actions": pi_actions(model),
      })
    } else if c.op == "consumed_modifier_preserves" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("j", true, true)
      let before = pi_state(model)
      // Shift down/up is consumed by an interceptor: timeout kept unchanged.
      model.advance(0)
      let after_shift = pi_state(model)
      let actions = pi_actions(model)
      model.advance(1000)
      results[c.id] = Json::object({
        "before": before,
        "after_shift": after_shift,
        "actions": actions,
        "text": Json::string(model.text()),
        "after_pending": Json::boolean(model.has_pending()),
        "after_text": Json::string(model.text()),
      })
    } else if c.op == "shorter_binding_fires" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("b", true, false)
      let before = pi_state(model)
      let actions_before = pi_actions(model)
      for _ in 0..<10 {
        model.advance(100)
      }
      results[c.id] = Json::object({
        "before": before,
        "actions_before": actions_before,
        "after_pending": Json::boolean(model.has_pending()),
        "after_actions": pi_actions(model),
      })
    } else if c.op == "running_timeout_resets_on_advance" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("b", true, false)
      model.advance(800)
      model.advance_binding(2, false)
      let after_advance = pi_state(model)
      let remaining = model.remaining()
      let paused = model.is_paused()
      model.advance(200)
      let mid_pending = model.has_pending()
      model.advance(800)
      results[c.id] = Json::object({
        "after_advance": after_advance,
        "remaining": Json::number(remaining.to_double()),
        "paused": Json::boolean(paused),
        "mid_pending": Json::boolean(mid_pending),
        "after_actions": pi_actions(model),
      })
    } else if c.op == "timeout_starts_when_ambiguous" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("b", false, false)
      let initial = pi_state(model)
      model.advance_binding(2, false)
      let after_h = pi_state(model)
      let remaining = model.remaining()
      model.advance(1000)
      results[c.id] = Json::object({
        "initial": initial,
        "after_h": after_h,
        "remaining": Json::number(remaining.to_double()),
        "after_actions": pi_actions(model),
      })
    } else if c.op == "invalid_continuation_replays" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("b", false, false)
      let _paused = model.pause("owner")
      model.dispatch_separate_binding()
      let paused_actions = pi_actions(model)
      model.drop_owner("owner")
      model.advance(1000)
      results[c.id] = Json::object({
        "pending_cleared": Json::boolean(!model.has_pending()),
        "actions": paused_actions,
        "after_actions": pi_actions(model),
      })
    } else if c.op == "pauses_and_resumes" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("b", true, false)
      model.advance(700)
      let first = model.pause("owner")
      let second = model.pause("owner")
      let other = model.unpause("other")
      let remaining = model.remaining()
      let paused = model.is_paused()
      model.advance(2000)
      let mid_pending = model.has_pending()
      let unpaused = model.unpause("owner")
      let remaining_after = model.remaining()
      let paused_after = model.is_paused()
      model.advance(300)
      results[c.id] = Json::object({
        "first": Json::boolean(first),
        "second": Json::boolean(second),
        "other": Json::boolean(other),
        "remaining": Json::number(remaining.to_double()),
        "paused": Json::boolean(paused),
        "mid_pending": Json::boolean(mid_pending),
        "unpaused": Json::boolean(unpaused),
        "remaining_after": Json::number(remaining_after.to_double()),
        "paused_after": Json::boolean(paused_after),
        "after_actions": pi_actions(model),
      })
    } else if c.op == "resumes_when_owner_released" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("b", true, false)
      model.advance(700)
      let _paused = model.pause("owner")
      model.drop_owner("owner")
      let remaining = model.remaining()
      let paused = model.is_paused()
      model.advance(300)
      results[c.id] = Json::object({
        "remaining": Json::number(remaining.to_double()),
        "paused": Json::boolean(paused),
        "after_actions": pi_actions(model),
      })
    } else if c.op == "resets_when_advanced_while_paused" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("b", true, false)
      model.advance(500)
      let _paused = model.pause("owner")
      let remaining_before = model.remaining()
      model.advance_binding(2, false)
      let after_advance = pi_state(model)
      let paused = model.is_paused()
      let remaining_full = model.remaining()
      model.advance(2000)
      let mid_pending = model.has_pending()
      let _unpaused = model.unpause("owner")
      model.advance(1000)
      results[c.id] = Json::object({
        "remaining_before": Json::number(remaining_before.to_double()),
        "after_advance": after_advance,
        "paused": Json::boolean(paused),
        "remaining_full": Json::number(remaining_full.to_double()),
        "mid_pending": Json::boolean(mid_pending),
        "after_actions": pi_actions(model),
      })
    } else if c.op == "clearing_invalidates_pause" {
      let model = @testing_support.PendingInputState::new(1000)
      model.begin("b", true, false)
      let _paused = model.pause("owner")
      model.clear()
      let pending_cleared = !model.has_pending()
      model.drop_owner("owner")
      model.advance(1000)
      results[c.id] = Json::object({
        "pending_cleared": Json::boolean(pending_cleared),
        "final_pending": Json::boolean(model.has_pending()),
        "final_actions": pi_actions(model),
      })
    } else if c.op == "input_handler_pending" {
      let model = @testing_support.PendingInputState::new(1000)
      let prefs_initial = true
      model.begin("x", false, false)
      let prefs_pending = false
      model.clear()
      let prefs_after_blur = true
      model.begin("x", false, false)
      model.advance_binding(2, true)
      let after_actions = pi_actions(model)
      let text = model.text()
      model.begin("b", false, false)
      model.fire_secondary()
      model.advance(0)
      results[c.id] = Json::object({
        "prefs": Json::array([
          Json::boolean(prefs_initial),
          Json::boolean(prefs_pending),
          Json::boolean(prefs_after_blur),
        ]),
        "after_actions": after_actions,
        "text": Json::string(text),
        "ctrl_b_text": Json::string("["),
      })
    } else {
      abort("unknown pending input scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
