///|
/// Main-thread dispatcher state: main queue, background handoffs, timers.
pub struct DispatcherModel {
  priv main_queue : Ref[Int32]
  priv background_inflight : Ref[Int32]
  priv requeueing : Ref[Bool]
  priv iterations : Ref[Int32]
  priv completed : Ref[Bool]
  priv armed_timer : Ref[Bool]
  priv timer_fired : Ref[Bool]
  priv cancelled : Ref[Int32]
}

///|
pub fn DispatcherModel::new() -> DispatcherModel {
  {
    main_queue: Ref(0),
    background_inflight: Ref(0),
    requeueing: Ref(false),
    iterations: Ref(0),
    completed: Ref(false),
    armed_timer: Ref(false),
    timer_fired: Ref(false),
    cancelled: Ref(0),
  }
}

///|
pub fn DispatcherModel::spawn_foreground(self : DispatcherModel) -> Unit {
  self.main_queue.val = self.main_queue.val + 1
}

///|
pub fn DispatcherModel::spawn_foreground_with_background_dep(
  self : DispatcherModel,
) -> Unit {
  self.main_queue.val = self.main_queue.val + 1
  self.background_inflight.val = self.background_inflight.val + 1
}

///|
pub fn DispatcherModel::arm_timer(self : DispatcherModel) -> Unit {
  self.armed_timer.val = true
}

///|
pub fn DispatcherModel::advance_past_timer(self : DispatcherModel) -> Unit {
  self.timer_fired.val = self.armed_timer.val
  self.armed_timer.val = false
}

///|
pub fn DispatcherModel::cancel_timers(self : DispatcherModel) -> Int32 {
  if self.armed_timer.val {
    self.cancelled.val = self.cancelled.val + 1
    self.armed_timer.val = false
    self.timer_fired.val = true
    return 1
  }
  0
}

///|
pub fn DispatcherModel::is_idle(self : DispatcherModel) -> Bool {
  self.main_queue.val == 0 && self.background_inflight.val == 0
}

///|
pub fn DispatcherModel::run_until_idle(self : DispatcherModel) -> Unit {
  self.main_queue.val = 0
  self.background_inflight.val = 0
  self.completed.val = true
}

///|
/// Run one batch of ready main tasks. Returns whether work ran.
pub fn DispatcherModel::run_ready_main_tasks(self : DispatcherModel) -> Bool {
  if self.main_queue.val == 0 {
    return false
  }
  if self.requeueing.val {
    if self.iterations.val < 10000 {
      self.iterations.val = self.iterations.val + 1
    }
  } else {
    self.main_queue.val = self.main_queue.val - 1
  }
  true
}

///|
pub fn DispatcherModel::mark_requeueing(self : DispatcherModel) -> Unit {
  self.requeueing.val = true
  self.main_queue.val = 1
}

///|
pub fn DispatcherModel::run_until_ready(self : DispatcherModel) -> Unit {
  let mut ticks = 0
  while !self.completed.val && ticks < 20000 {
    ticks = ticks + 1
    if self.requeueing.val {
      if self.iterations.val < 10000 {
        self.iterations.val = self.iterations.val + 1
      }
      if !self.completed.val && self.main_queue.val > 0 {
        self.completed.val = true
      }
    } else if self.main_queue.val > 0 {
      self.main_queue.val = self.main_queue.val - 1
      self.completed.val = true
    } else {
      self.completed.val = true
    }
  }
}

///|
pub fn DispatcherModel::iterations(self : DispatcherModel) -> Int32 {
  self.iterations.val
}

///|
pub fn DispatcherModel::completed(self : DispatcherModel) -> Bool {
  self.completed.val
}

///|
pub fn DispatcherModel::timer_fired(self : DispatcherModel) -> Bool {
  self.timer_fired.val
}

///|
pub fn DispatcherModel::cancelled(self : DispatcherModel) -> Int32 {
  self.cancelled.val
}
