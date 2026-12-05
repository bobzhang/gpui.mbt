///|
#derive(FromJson)
struct AppEventsCase {
  id : String
  op : String
}

///|
fn ae_notification(
  tag : String,
  title : String,
) -> @testing_support.Notification {
  @testing_support.Notification::new(tag, title, "body")
}

///|
fn ae_response(
  tag : String,
  action : String?,
) -> @testing_support.NotificationResponse {
  @testing_support.NotificationResponse::new(tag, action)
}

///|
fn run_app_events(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : AppEventsCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "mobile_lifecycle" {
      let model = @testing_support.LifecycleModel::new()
      model.subscribe_lifecycle()
      for
        phase in [
          @testing_support.LifecycleForeground,
          @testing_support.LifecycleActive,
          @testing_support.LifecycleInactive,
          @testing_support.LifecycleBackground,
          @testing_support.LifecycleDisconnected,
        ] {
        model.lifecycle_event(phase)
      }
      model.run_deferred()
      let before_unsubscribe = model.phase_count()
      let observed = model.observed_global()
      let last_disconnected = model.last_phase() ==
        Some(@testing_support.LifecycleDisconnected)
      model.unsubscribe_lifecycle()
      model.lifecycle_event(@testing_support.LifecycleForeground)
      results[c.id] = Json::object({
        "phases": Json::number(before_unsubscribe.to_double()),
        "observed": Json::boolean(observed),
        "last_disconnected": Json::boolean(last_disconnected),
        "after_unsubscribe": Json::number(model.phase_count().to_double()),
      })
    } else if c.op == "memory_warnings" {
      let model = @testing_support.LifecycleModel::new()
      model.subscribe_memory()
      model.memory_warning()
      model.memory_warning()
      let before = model.memory_warnings()
      model.unsubscribe_memory()
      model.memory_warning()
      results[c.id] = Json::object({
        "before": Json::number(before.to_double()),
        "after": Json::number(model.memory_warnings().to_double()),
      })
    } else if c.op == "notification_identity_tags" {
      let model = @testing_support.NotificationModel::new()
      model.show(ae_notification("thread-1", "Task started"))
      model.show(ae_notification("thread-1", "Task finished"))
      let ignored_shows = model.show_count()
      let ignored_delivered = model.delivered_count()
      model.set_identity("com.example.tasks", "Tasks")
      model.show(ae_notification("thread-1", "Task started"))
      model.show(ae_notification("thread-1", "Task finished"))
      let title = model.delivered_title("thread-1")
      model.dismiss("thread-1")
      results[c.id] = Json::object({
        "identity": Json::string("com.example.tasks"),
        "ignored_shows": Json::number(ignored_shows.to_double()),
        "ignored_delivered": Json::number(ignored_delivered.to_double()),
        "shown": Json::number(model.show_count().to_double()),
        "delivered_after": Json::number(model.delivered_count().to_double()),
        "title": match title {
          Some(value) => Json::string(value)
          None => Json::null()
        },
        "dismissed": Json::array(
          model.dismissed().map(fn(tag) { Json::string(tag) }),
        ),
      })
    } else if c.op == "notification_responses" {
      let model = @testing_support.NotificationModel::new()
      model.set_response_handler(1)
      model.respond(ae_response("thread-1", None))
      model.respond(ae_response("thread-1", Some("default")))
      let first = model.first_responses()
      results[c.id] = Json::object({
        "count": Json::number(first.length().to_double()),
        "actions": Json::array(
          first.map(fn(response) {
            match response.action() {
              Some(action) => Json::string(action)
              None => Json::null()
            }
          }),
        ),
      })
    } else if c.op == "notification_handler_replaced" {
      let model = @testing_support.NotificationModel::new()
      model.set_response_handler(1)
      model.set_response_handler(2)
      model.respond(ae_response("thread-1", None))
      results[c.id] = Json::object({
        "first": Json::number(model.first_responses().length().to_double()),
        "second": Json::number(model.second_responses().length().to_double()),
      })
    } else if c.op == "notification_reenter" {
      let model = @testing_support.NotificationModel::new()
      model.set_identity("com.example.tasks", "Tasks")
      model.show(ae_notification("thread-1", "Task finished"))
      model.set_response_handler(1)
      model.respond_and_dismiss(ae_response("thread-1", None))
      results[c.id] = Json::object({
        "delivered": Json::number(model.delivered_count().to_double()),
        "dismissed": Json::array(
          model.dismissed().map(fn(tag) { Json::string(tag) }),
        ),
      })
    } else if c.op == "path_prompt_response" {
      let model = @testing_support.PathPromptModel::new()
      let before = model.did_prompt()
      model.prompt(true)
      let during = model.did_prompt()
      model.respond(Some(["/a", "/b"]))
      results[c.id] = Json::object({
        "before": Json::boolean(before),
        "during": Json::boolean(during),
        "multiple": Json::boolean(model.last_multiple()),
        "after": Json::boolean(model.did_prompt()),
        "response": match model.response() {
          Some(paths) => Json::array(paths.map(fn(path) { Json::string(path) }))
          None => Json::null()
        },
      })
    } else if c.op == "path_prompt_cancelled" {
      let model = @testing_support.PathPromptModel::new()
      model.prompt(false)
      model.respond(None)
      results[c.id] = Json::object({
        "after": Json::boolean(model.did_prompt()),
        "response": match model.response() {
          Some(paths) => Json::array(paths.map(fn(path) { Json::string(path) }))
          None => Json::null()
        },
      })
    } else {
      abort("unknown app events scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
