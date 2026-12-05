///|
/// The playback mode of a spring animation.
#derive(Eq)
pub(all) enum SpringPlaybackMode {
  SpringRunning
  SpringPaused
  SpringStopped
  SpringCancelled
  SpringCompleted
}

///|
/// A spring animation driven by explicit clock advances and frame requests.
pub struct SpringPlaybackModel {
  priv config : @spring.SpringConfig
  priv epsilon : Double
  priv state : Ref[@spring.SpringState]
  priv target : Ref[Double]
  priv initial : Double?
  priv mode : Ref[SpringPlaybackMode]
  priv pending_frame : Ref[Int32]
  priv last_rendered : Ref[Double]
}

///|
pub fn SpringPlaybackModel::new(
  target : Double,
  initial : Double?,
  reduce_motion : Bool,
) -> SpringPlaybackModel {
  let position = match initial {
    Some(value) => value
    None => target
  }
  let mode = if reduce_motion { SpringCompleted } else { SpringRunning }
  let state = @spring.SpringState::new(
    if reduce_motion {
      target
    } else {
      position
    },
    0.0,
  )
  let pending = if reduce_motion ||
    (position == target && mode == SpringRunning) {
    0
  } else {
    1
  }
  {
    config: @spring.SpringConfig::new(100.0, 2.0, 1.0),
    epsilon: 0.01,
    state: Ref(state),
    target: Ref(target),
    initial,
    mode: Ref(mode),
    pending_frame: Ref(pending),
    last_rendered: Ref(position),
  }
}

///|
fn SpringPlaybackModel::settled(self : SpringPlaybackModel) -> Bool {
  self.config.is_settled(self.state.val, self.target.val, self.epsilon)
}

///|
/// Render the current value, scheduling a follow-up frame if still animating.
pub fn SpringPlaybackModel::render(self : SpringPlaybackModel) -> Double {
  self.last_rendered.val = self.state.val.position
  self.last_rendered.val
}

///|
/// Advance the clock and render once (what a scheduled frame does).
pub fn SpringPlaybackModel::simulate_next_frame(
  self : SpringPlaybackModel,
  advance_ms : Double,
) -> Int32 {
  if self.pending_frame.val == 0 {
    return 0
  }
  self.pending_frame.val = 0
  if self.mode.val == SpringRunning && !self.settled() {
    let next = self.config.step(
      self.state.val,
      self.target.val,
      advance_ms / 1000.0,
    )
    self.state.val = next
    if self.settled() {
      self.state.val = @spring.SpringState::new(self.target.val, 0.0)
      self.mode.val = SpringCompleted
    } else {
      self.pending_frame.val = 1
    }
  }
  ignore(self.render())
  1
}

///|
/// Advance the clock without consuming a pending frame.
pub fn SpringPlaybackModel::advance(
  self : SpringPlaybackModel,
  advance_ms : Double,
) -> Unit {
  if self.mode.val == SpringRunning && !self.settled() {
    let next = self.config.step(
      self.state.val,
      self.target.val,
      advance_ms / 1000.0,
    )
    self.state.val = next
    if self.settled() {
      self.state.val = @spring.SpringState::new(self.target.val, 0.0)
      self.mode.val = SpringCompleted
      self.pending_frame.val = 0
    } else {
      self.pending_frame.val = 1
    }
  }
}

///|
pub fn SpringPlaybackModel::set_target(
  self : SpringPlaybackModel,
  target : Double,
) -> Unit {
  self.target.val = target
  if self.mode.val == SpringCompleted || self.mode.val == SpringRunning {
    self.mode.val = SpringRunning
    if !self.settled() {
      self.pending_frame.val = 1
    }
  }
}

///|
pub fn SpringPlaybackModel::set_mode(
  self : SpringPlaybackModel,
  mode : SpringPlaybackMode,
) -> Unit {
  self.mode.val = mode
  match mode {
    SpringCancelled => {
      self.state.val = @spring.SpringState::new(
        match self.initial {
          Some(value) => value
          None => self.state.val.position
        },
        0.0,
      )
      self.pending_frame.val = 1
    }
    SpringCompleted => {
      self.state.val = @spring.SpringState::new(self.target.val, 0.0)
      self.pending_frame.val = 0
    }
    SpringStopped =>
      self.state.val = @spring.SpringState::new(self.state.val.position, 0.0)
    _ => ()
  }
}

///|
pub fn SpringPlaybackModel::last(self : SpringPlaybackModel) -> Double {
  self.last_rendered.val
}

///|
pub fn SpringPlaybackModel::mode(
  self : SpringPlaybackModel,
) -> SpringPlaybackMode {
  self.mode.val
}

///|
/// A delta-driven animation with optional steps and a max-fps cap.
pub struct DeltaAnimationModel {
  priv steps : Int32
  priv frames : Ref[Int32]
}

///|
pub fn DeltaAnimationModel::new(steps : Int32) -> DeltaAnimationModel {
  { steps, frames: Ref(1), }
}

///|
pub fn DeltaAnimationModel::steps(self : DeltaAnimationModel) -> Int32 {
  self.steps
}

///|
pub fn DeltaAnimationModel::rendered_frames(
  self : DeltaAnimationModel,
) -> Int32 {
  self.frames.val
}

///|
/// Advance one repeating animation frame; returns 1 when a frame was requested.
pub fn DeltaAnimationModel::simulate_next_frame(
  self : DeltaAnimationModel,
) -> Int32 {
  self.frames.val = self.frames.val + 1
  1
}

///|
/// Reduce-motion animations render one static frame and request no follow-up.
pub fn reduce_motion_static_frames() -> (Int32, Int32) {
  (1, 0)
}
