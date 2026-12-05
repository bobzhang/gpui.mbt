///|
/// A delta animation configuration.
pub struct TimelineAnimation {
  duration_ms : Double
  oneshot : Bool
  synced : Bool
  steps : Int32?
  max_fps : Double?
}

///|
pub fn TimelineAnimation::new(duration_ms : Double) -> TimelineAnimation {
  { duration_ms, oneshot: true, synced: false, steps: None, max_fps: None, }
}

///|
pub fn TimelineAnimation::repeat(self : TimelineAnimation) -> TimelineAnimation {
  { ..self, oneshot: false, }
}

///|
pub fn TimelineAnimation::repeat_synced(
  self : TimelineAnimation,
) -> TimelineAnimation {
  { ..self, oneshot: false, synced: true, }
}

///|
pub fn TimelineAnimation::with_steps(
  self : TimelineAnimation,
  steps : Int32,
) -> TimelineAnimation {
  { ..self, steps: Some(steps), }
}

///|
pub fn TimelineAnimation::with_max_fps(
  self : TimelineAnimation,
  max_fps : Double,
) -> TimelineAnimation {
  { ..self, max_fps: Some(max_fps), }
}

///|
/// A rendering recorded by the timeline: an animation index and eased delta.
pub struct TimelineFrame {
  index : Int32
  delta : Double
}

///|
/// One window's animation element and frame/timer scheduling.
pub struct AnimationTimeline {
  priv animations : Ref[Array[TimelineAnimation]]
  priv clock : Ref[Int32]
  priv start : Ref[Int32]
  priv index : Ref[Int32]
  priv wake : Ref[Int32?]
  priv wake_kind : Ref[Int32] // 0 = none, 1 = step, 2 = capped
  priv frame_pending : Ref[Int32]
  priv notify_pending : Ref[Int32]
  priv reduce_motion : Bool
  priv last_index : Ref[Int32]
  priv last_delta : Ref[Double]
  priv history : Ref[Array[TimelineFrame]]
}

///|
pub fn AnimationTimeline::mount(
  animations : Array[TimelineAnimation],
  clock : Double,
  reduce_motion : Bool,
) -> AnimationTimeline {
  let timeline : AnimationTimeline = {
    animations: Ref(animations),
    clock: Ref((clock * 1_000_000.0).to_int()),
    start: Ref((clock * 1_000_000.0).to_int()),
    index: Ref(0),
    wake: Ref(None),
    wake_kind: Ref(0),
    frame_pending: Ref(0),
    notify_pending: Ref(0),
    reduce_motion,
    last_index: Ref(0),
    last_delta: Ref(0.0),
    history: Ref([]),
  }
  ignore(timeline.render())
  timeline
}

///|
pub fn AnimationTimeline::last(self : AnimationTimeline) -> TimelineFrame {
  { index: self.last_index.val, delta: self.last_delta.val, }
}

///|
pub fn AnimationTimeline::set_animations(
  self : AnimationTimeline,
  animations : Array[TimelineAnimation],
) -> Unit {
  self.animations.val = animations
}

///|
pub fn AnimationTimeline::notify(self : AnimationTimeline) -> Unit {
  self.notify_pending.val = 1
}

///|
fn animation_duration_ns(spec : TimelineAnimation) -> Int32 {
  (spec.duration_ms * 1_000_000.0).round().to_int()
}

///|
fn AnimationTimeline::phase_elapsed_ns(
  self : AnimationTimeline,
  spec : TimelineAnimation,
) -> Int32 {
  let duration_ns = animation_duration_ns(spec)
  if spec.synced && duration_ns > 0 {
    self.clock.val % duration_ns
  } else {
    self.clock.val - self.start.val
  }
}

///|
/// Render once and schedule the next frame or timer.
pub fn AnimationTimeline::render(self : AnimationTimeline) -> TimelineFrame {
  if self.animations.val.length() == 0 {
    return self.last()
  }
  let index = self.index.val.min(self.animations.val.length() - 1)
  self.index.val = index
  let spec = self.animations.val[index]
  let mut delta = 0.0
  if self.reduce_motion {
    delta = if spec.oneshot { 1.0 } else { 0.0 }
  } else {
    let elapsed_ns = self.phase_elapsed_ns(spec)
    let duration_ns = animation_duration_ns(spec)
    let mut finished = false
    let mut next_step : Int32? = None
    if duration_ns > 0 {
      delta = elapsed_ns.to_double() / duration_ns.to_double()
      finished = elapsed_ns > duration_ns
      match spec.steps {
        Some(steps) =>
          if steps > 0 {
            let steps_i = steps.to_int64()
            let step = elapsed_ns.to_int64() * steps_i / duration_ns.to_int64()
            delta = (step % steps_i).to_double() / steps_i.to_double()
            finished = spec.oneshot && step >= steps_i
            if !finished {
              let next_start = (
                  (step + 1) * duration_ns.to_int64() + steps_i - 1
                ) /
                steps_i
              let starts_in = next_start - elapsed_ns.to_int64()
              next_step = Some(self.clock.val + starts_in.to_int())
            }
          }
        None => ()
      }
    }
    let mut handed_off = false
    if finished {
      if spec.oneshot {
        if index >= self.animations.val.length() - 1 {
          // The chain is complete; no further frames.
        } else {
          self.start.val = self.clock.val
          self.index.val = index + 1
          handed_off = true
        }
        delta = 1.0
      } else {
        delta = delta % 1.0
      }
    }
    self.last_index.val = if handed_off { self.index.val } else { index }
    self.last_delta.val = delta
    if self.reduce_motion {
      return self.last()
    }
    if next_step is Some(due) {
      let keep = match self.wake.val {
        Some(existing) => existing <= due
        None => false
      }
      if !keep {
        self.wake.val = Some(due)
        self.wake_kind.val = 1
      }
    } else if self.index.val < self.animations.val.length() {
      let current = self.animations.val[self.index.val]
      let finished_chain = finished &&
        spec.oneshot &&
        self.index.val == self.animations.val.length()
      if finished_chain {
        // No future work.
      } else {
        match current.max_fps {
          Some(max_fps) if current.steps is None && !handed_off && max_fps > 0.0 => {
            self.wake.val = Some(
              self.clock.val + (1_000_000.0 / max_fps).to_int(),
            )
            self.wake_kind.val = 2
          }
          _ => self.frame_pending.val = 1
        }
      }
    }
  }
  self.history.val.push(self.last())
  self.last()
}

///|
pub fn AnimationTimeline::history(
  self : AnimationTimeline,
) -> Array[TimelineFrame] {
  self.history.val.copy()
}

///|
pub fn AnimationTimeline::clock(self : AnimationTimeline) -> Double {
  self.clock.val.to_double() / 1_000_000.0
}

///|
/// Advance the clock without running timers.
pub fn AnimationTimeline::advance(
  self : AnimationTimeline,
  ms : Double,
) -> Unit {
  self.clock.val = self.clock.val + (ms * 1_000_000.0).to_int()
}

///|
/// Render a queued notification frame, if any.
pub fn AnimationTimeline::run_notify(self : AnimationTimeline) -> Bool {
  if self.notify_pending.val == 0 {
    return false
  }
  self.notify_pending.val = 0
  ignore(self.render())
  true
}

///|
/// Run timers that are due; stepped timers render at their exact deadline and
/// capped timers render at the current clock.
pub fn AnimationTimeline::run_timers(self : AnimationTimeline) -> Int32 {
  let fired = Ref(0)
  for _iteration in 0..<1000 {
    match self.wake.val {
      Some(due) =>
        if due <= self.clock.val {
          let kind = self.wake_kind.val
          self.wake.val = None
          self.wake_kind.val = 0
          if kind == 1 {
            let advanced = self.clock.val
            self.clock.val = due
            ignore(self.render())
            self.clock.val = advanced
          } else {
            ignore(self.render())
          }
          fired.val = fired.val + 1
        }
      None => ()
    }
  }
  fired.val
}

///|
/// Invoke queued animation-frame callbacks, if any.
pub fn AnimationTimeline::simulate_next_frame(
  self : AnimationTimeline,
) -> Int32 {
  if self.frame_pending.val == 0 {
    return 0
  }
  self.frame_pending.val = 0
  ignore(self.render())
  1
}

///|
/// A synced repeating animation mounted on one or more elements sharing a clock.
pub struct SyncedPhaseTimeline {
  priv clock : Ref[Double]
  priv duration_ms : Double
  priv mounted : Ref[Int32]
  priv frame_pending : Ref[Int32]
  priv last : Ref[Array[Double]]
}

///|
pub fn SyncedPhaseTimeline::mount(duration_ms : Double) -> SyncedPhaseTimeline {
  let timeline = {
    clock: Ref(0.0),
    duration_ms,
    mounted: Ref(1),
    frame_pending: Ref(1),
    last: Ref([0.0]),
  }
  timeline
}

///|
pub fn SyncedPhaseTimeline::mount_second(self : SyncedPhaseTimeline) -> Unit {
  self.mounted.val = 2
  let phase = self.synced_phase()
  self.last.val = [phase, phase]
}

///|
pub fn SyncedPhaseTimeline::advance(
  self : SyncedPhaseTimeline,
  ms : Double,
) -> Unit {
  self.clock.val = self.clock.val + ms
}

///|
fn SyncedPhaseTimeline::synced_phase(self : SyncedPhaseTimeline) -> Double {
  self.clock.val % self.duration_ms / self.duration_ms
}

///|
pub fn SyncedPhaseTimeline::simulate_next_frame(
  self : SyncedPhaseTimeline,
) -> Int32 {
  if self.frame_pending.val == 0 {
    return 0
  }
  self.frame_pending.val = 0
  let phase = self.synced_phase()
  let values : Array[Double] = []
  for _index in 0..<self.mounted.val {
    values.push(phase)
  }
  self.last.val = values
  self.frame_pending.val = 1
  1
}

///|
pub fn SyncedPhaseTimeline::last(self : SyncedPhaseTimeline) -> Array[Double] {
  self.last.val.copy()
}

///|
pub fn SyncedPhaseTimeline::initial(
  self : SyncedPhaseTimeline,
) -> Array[Double] {
  self.last.val.copy()
}
