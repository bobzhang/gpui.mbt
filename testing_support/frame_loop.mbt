///|
/// Frame demand and wake accounting for an idle window.
pub struct FrameDemandModel {
  priv dirty : Ref[Bool]
  priv callbacks : Ref[Int32]
  priv wake_count : Ref[Int32]
}

///|
pub fn FrameDemandModel::open() -> FrameDemandModel {
  { dirty: Ref(true), callbacks: Ref(0), wake_count: Ref(1), }
}

///|
pub fn FrameDemandModel::wake_count(self : FrameDemandModel) -> Int32 {
  self.wake_count.val
}

///|
/// Serve a platform frame request; returns whether work was presented.
pub fn FrameDemandModel::simulate_frame_request(
  self : FrameDemandModel,
) -> Bool {
  if self.dirty.val || self.callbacks.val > 0 {
    self.dirty.val = false
    self.callbacks.val = 0
    true
  } else {
    false
  }
}

///|
pub fn FrameDemandModel::plain_update(self : FrameDemandModel) -> Unit {
  ignore(self)
}

///|
pub fn FrameDemandModel::notify(self : FrameDemandModel) -> Unit {
  if !self.dirty.val {
    self.dirty.val = true
    self.wake_count.val = self.wake_count.val + 1
  }
}

///|
pub fn FrameDemandModel::on_next_frame(self : FrameDemandModel) -> Unit {
  self.callbacks.val = self.callbacks.val + 1
  self.wake_count.val = self.wake_count.val + 1
}

///|
/// Compositor/render-loop scheduling for a parked window.
pub struct RenderLoopModel {
  priv scheduled : Ref[Int32]
  priv callbacks : Ref[Int32]
  priv draw_pending : Ref[Bool]
  priv second_callback_ran : Ref[Bool]
  priv outer_pending : Ref[Int32]
  priv inner_pending : Ref[Int32]
}

///|
pub fn RenderLoopModel::open() -> RenderLoopModel {
  {
    scheduled: Ref(2),
    callbacks: Ref(0),
    draw_pending: Ref(false),
    second_callback_ran: Ref(false),
    outer_pending: Ref(0),
    inner_pending: Ref(0),
  }
}

///|
fn RenderLoopModel::schedule(self : RenderLoopModel) -> Unit {
  self.scheduled.val = self.scheduled.val + 1
}

///|
pub fn RenderLoopModel::queue_callback(self : RenderLoopModel) -> Unit {
  self.callbacks.val = self.callbacks.val + 1
  if self.scheduled.val == 0 {
    self.schedule()
  }
}

///|
/// Queue a callback that itself queues another callback.
pub fn RenderLoopModel::queue_chained_callback(self : RenderLoopModel) -> Unit {
  self.outer_pending.val = self.outer_pending.val + 1
  if self.scheduled.val == 0 {
    self.schedule()
  }
}

///|
pub fn RenderLoopModel::draw(self : RenderLoopModel) -> Unit {
  self.draw_pending.val = true
  if self.scheduled.val == 0 {
    self.schedule()
  }
}

///|
pub fn RenderLoopModel::frame_scheduled(self : RenderLoopModel) -> Bool {
  self.scheduled.val > 0
}

///|
pub fn RenderLoopModel::second_callback_ran(self : RenderLoopModel) -> Bool {
  self.second_callback_ran.val
}

///|
/// Run one compositor callback; returns whether a frame was scheduled.
pub fn RenderLoopModel::simulate_scheduled_frame(
  self : RenderLoopModel,
) -> Bool {
  if self.scheduled.val == 0 {
    return false
  }
  self.scheduled.val = self.scheduled.val - 1
  let had_callbacks = self.callbacks.val > 0
  if self.outer_pending.val > 0 {
    self.outer_pending.val = self.outer_pending.val - 1
    self.inner_pending.val = self.inner_pending.val + 1
    // The chained callback queues work during the frame.
    self.schedule()
  } else if self.inner_pending.val > 0 {
    self.inner_pending.val = self.inner_pending.val - 1
    self.second_callback_ran.val = true
  } else if self.callbacks.val > 0 {
    self.callbacks.val = self.callbacks.val - 1
  }
  if had_callbacks && self.scheduled.val == 0 {
    self.schedule()
  }
  if self.draw_pending.val {
    self.draw_pending.val = false
    self.schedule()
  }
  true
}
