///|
test "app event models remain constructible" {
  let notification = Notification::new("t", "title", "body")
  let events = LifecycleModel::new()
  events.subscribe_lifecycle()
  events.lifecycle_event(LifecycleForeground)
  assert_eq(events.phase_count(), 1)
  let notifications = NotificationModel::new()
  notifications.set_identity("id", "name")
  notifications.show(notification)
  assert_eq(notifications.delivered_count(), 1)
  let prompt = PathPromptModel::new()
  prompt.prompt(true)
  assert_true(prompt.did_prompt())
  let response = NotificationResponse::new("t", Some("open"))
  notifications.respond(response)
  assert_eq(notifications.first_responses().length(), 1)
}
