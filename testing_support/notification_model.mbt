///|
/// A system notification payload.
pub struct Notification {
  priv tag : String
  priv title : String
  priv body : String
}

///|
pub fn Notification::new(
  tag : String,
  title : String,
  body : String,
) -> Notification {
  { tag, title, body, }
}

///|
pub fn Notification::tag(self : Notification) -> String {
  self.tag
}

///|
pub fn Notification::title(self : Notification) -> String {
  self.title
}

///|
pub fn Notification::body(self : Notification) -> String {
  self.body
}

///|
/// A delivered notification response.
pub struct NotificationResponse {
  priv tag : String
  priv action : String?
}

///|
pub fn NotificationResponse::new(
  tag : String,
  action : String?,
) -> NotificationResponse {
  { tag, action, }
}

///|
pub fn NotificationResponse::tag(self : NotificationResponse) -> String {
  self.tag
}

///|
pub fn NotificationResponse::action(self : NotificationResponse) -> String? {
  self.action
}

///|
/// App lifecycle phases.
#derive(Eq)
pub(all) enum LifecyclePhase {
  LifecycleForeground
  LifecycleActive
  LifecycleInactive
  LifecycleBackground
  LifecycleDisconnected
}

///|
/// Lifecycle and memory-warning subscription state.
pub struct LifecycleModel {
  priv lifecycle_subscribers : Ref[Int32]
  priv memory_subscribers : Ref[Int32]
  priv phases : Array[LifecyclePhase]
  priv deferred : Ref[Int32]
  priv observed_global : Ref[Bool]
  priv memory_warnings : Ref[Int32]
}

///|
pub fn LifecycleModel::new() -> LifecycleModel {
  {
    lifecycle_subscribers: Ref(0),
    memory_subscribers: Ref(0),
    phases: [],
    deferred: Ref(0),
    observed_global: Ref(false),
    memory_warnings: Ref(0),
  }
}

///|
pub fn LifecycleModel::subscribe_lifecycle(self : LifecycleModel) -> Unit {
  self.lifecycle_subscribers.val = self.lifecycle_subscribers.val + 1
}

///|
pub fn LifecycleModel::unsubscribe_lifecycle(self : LifecycleModel) -> Unit {
  self.lifecycle_subscribers.val = self.lifecycle_subscribers.val.max(0) - 1
}

///|
pub fn LifecycleModel::subscribe_memory(self : LifecycleModel) -> Unit {
  self.memory_subscribers.val = self.memory_subscribers.val + 1
}

///|
pub fn LifecycleModel::unsubscribe_memory(self : LifecycleModel) -> Unit {
  self.memory_subscribers.val = self.memory_subscribers.val.max(0) - 1
}

///|
pub fn LifecycleModel::lifecycle_event(
  self : LifecycleModel,
  phase : LifecyclePhase,
) -> Unit {
  if self.lifecycle_subscribers.val > 0 {
    self.phases.push(phase)
    self.deferred.val = self.deferred.val + 1
  }
}

///|
/// Run deferred app effects.
pub fn LifecycleModel::run_deferred(self : LifecycleModel) -> Unit {
  if self.deferred.val > 0 {
    self.observed_global.val = true
    self.deferred.val = 0
  }
}

///|
pub fn LifecycleModel::memory_warning(self : LifecycleModel) -> Unit {
  if self.memory_subscribers.val > 0 {
    self.memory_warnings.val = self.memory_warnings.val + 1
  }
}

///|
pub fn LifecycleModel::phase_count(self : LifecycleModel) -> Int32 {
  self.phases.length()
}

///|
pub fn LifecycleModel::last_phase(self : LifecycleModel) -> LifecyclePhase? {
  if self.phases.length() == 0 {
    None
  } else {
    Some(self.phases[self.phases.length() - 1])
  }
}

///|
pub fn LifecycleModel::observed_global(self : LifecycleModel) -> Bool {
  self.observed_global.val
}

///|
pub fn LifecycleModel::memory_warnings(self : LifecycleModel) -> Int32 {
  self.memory_warnings.val
}

///|
/// System notification delivery state.
pub struct NotificationModel {
  priv identity : Ref[(String, String)?]
  priv delivered : Map[String, Notification]
  priv dismissed : Array[String]
  priv response_handler : Ref[Int32]
  priv responses_first : Array[NotificationResponse]
  priv responses_second : Array[NotificationResponse]
  priv show_count : Ref[Int32]
}

///|
pub fn NotificationModel::new() -> NotificationModel {
  {
    identity: Ref(None),
    delivered: Map([]),
    dismissed: [],
    response_handler: Ref(1),
    responses_first: [],
    responses_second: [],
    show_count: Ref(0),
  }
}

///|
pub fn NotificationModel::set_identity(
  self : NotificationModel,
  id : String,
  name : String,
) -> Unit {
  self.identity.val = Some((id, name))
}

///|
pub fn NotificationModel::identity(
  self : NotificationModel,
) -> (String, String)? {
  self.identity.val
}

///|
/// Show a notification; ignored until an app identity exists. Same tags replace.
pub fn NotificationModel::show(
  self : NotificationModel,
  notification : Notification,
) -> Unit {
  match self.identity.val {
    None => ()
    Some(_) => {
      self.show_count.val = self.show_count.val + 1
      self.delivered[notification.tag] = notification
    }
  }
}

///|
pub fn NotificationModel::show_count(self : NotificationModel) -> Int32 {
  self.show_count.val
}

///|
pub fn NotificationModel::delivered_count(self : NotificationModel) -> Int32 {
  self.delivered.length()
}

///|
pub fn NotificationModel::delivered_title(
  self : NotificationModel,
  tag : String,
) -> String? {
  match self.delivered.get(tag) {
    Some(notification) => Some(notification.title())
    None => None
  }
}

///|
pub fn NotificationModel::dismiss(
  self : NotificationModel,
  tag : String,
) -> Unit {
  self.delivered.remove(tag)
  self.dismissed.push(tag)
}

///|
pub fn NotificationModel::dismissed(self : NotificationModel) -> Array[String] {
  self.dismissed.copy()
}

///|
/// Replace the notification response handler; only the newest receives responses.
pub fn NotificationModel::set_response_handler(
  self : NotificationModel,
  handler : Int32,
) -> Unit {
  self.response_handler.val = handler
}

///|
pub fn NotificationModel::respond(
  self : NotificationModel,
  response : NotificationResponse,
) -> Unit {
  if self.response_handler.val == 1 {
    self.responses_first.push(response)
  } else {
    self.responses_second.push(response)
  }
}

///|
/// A re-entrant handler that dismisses the notification for a response.
pub fn NotificationModel::respond_and_dismiss(
  self : NotificationModel,
  response : NotificationResponse,
) -> Unit {
  self.respond(response)
  self.dismiss(response.tag())
}

///|
pub fn NotificationModel::first_responses(
  self : NotificationModel,
) -> Array[NotificationResponse] {
  self.responses_first.copy()
}

///|
pub fn NotificationModel::second_responses(
  self : NotificationModel,
) -> Array[NotificationResponse] {
  self.responses_second.copy()
}

///|
/// Path prompt state.
pub struct PathPromptModel {
  priv prompting : Ref[Bool]
  priv last_multiple : Ref[Bool]
  priv last_response : Ref[Array[String]?]
}

///|
pub fn PathPromptModel::new() -> PathPromptModel {
  {
    prompting: Ref(false),
    last_multiple: Ref(false),
    last_response: Ref(None),
  }
}

///|
pub fn PathPromptModel::prompt(self : PathPromptModel, multiple : Bool) -> Unit {
  self.prompting.val = true
  self.last_multiple.val = multiple
}

///|
pub fn PathPromptModel::did_prompt(self : PathPromptModel) -> Bool {
  self.prompting.val
}

///|
pub fn PathPromptModel::respond(
  self : PathPromptModel,
  paths : Array[String]?,
) -> Unit {
  self.prompting.val = false
  self.last_response.val = paths
}

///|
pub fn PathPromptModel::response(self : PathPromptModel) -> Array[String]? {
  self.last_response.val
}

///|
pub fn PathPromptModel::last_multiple(self : PathPromptModel) -> Bool {
  self.last_multiple.val
}
