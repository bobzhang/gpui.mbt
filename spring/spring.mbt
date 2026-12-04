///|
fn spring_sqrt(value : Double) -> Double {
  @math.pow(value, 0.5)
}

///|
pub const CRITICAL_DAMPING_TOLERANCE : Double = 0.0001

///|
pub const DEFAULT_SPRING_EPSILON : Double = 0.001

///|
/// The physical parameters of a damped harmonic oscillator.
pub struct SpringConfig {
  stiffness : Double
  damping : Double
  mass : Double
}

///|
pub fn SpringConfig::new(
  stiffness : Double,
  damping : Double,
  mass : Double,
) -> SpringConfig {
  { stiffness, damping, mass, }
}

///|
/// The natural angular frequency and damping ratio.
pub fn SpringConfig::canonical(self : SpringConfig) -> (Double, Double) {
  let natural_frequency = spring_sqrt(self.stiffness / self.mass)
  let damping_ratio = self.damping /
    (2.0 * spring_sqrt(self.stiffness * self.mass))
  (natural_frequency, damping_ratio)
}

///|
/// The instantaneous position and velocity of a spring.
pub struct SpringState {
  position : Double
  velocity : Double
}

///|
pub fn SpringState::new(position : Double, velocity : Double) -> SpringState {
  { position, velocity, }
}

///|
/// The exact state-transition matrix for a constant target.
pub struct SpringMatrix {
  a : Double
  b : Double
  c : Double
  d : Double
}

///|
pub fn SpringMatrix::new(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> SpringMatrix {
  { a, b, c, d, }
}

///|
fn mat_vec(
  matrix : SpringMatrix,
  displacement : Double,
  velocity : Double,
) -> (Double, Double) {
  (
    matrix.a * displacement + matrix.b * velocity,
    matrix.c * displacement + matrix.d * velocity,
  )
}

///|
pub fn SpringMatrix::multiply(
  self : SpringMatrix,
  right : SpringMatrix,
) -> SpringMatrix {
  {
    a: self.a * right.a + self.b * right.c,
    b: self.a * right.b + self.b * right.d,
    c: self.c * right.a + self.d * right.c,
    d: self.c * right.b + self.d * right.d,
  }
}

///|
pub fn SpringMatrix::determinant(self : SpringMatrix) -> Double {
  self.a * self.d - self.b * self.c
}

///|
pub fn SpringConfig::propagator(
  self : SpringConfig,
  delta_time : Double,
) -> SpringMatrix {
  let (natural_frequency, damping_ratio) = self.canonical()
  if damping_ratio < 1.0 - CRITICAL_DAMPING_TOLERANCE {
    let decay = damping_ratio * natural_frequency
    let damped_frequency = natural_frequency *
      spring_sqrt(1.0 - damping_ratio * damping_ratio)
    let exponential = @math.exp(-decay * delta_time)
    let sine = @math.sin(damped_frequency * delta_time)
    let cosine = @math.cos(damped_frequency * delta_time)
    let sine_over_frequency = sine / damped_frequency
    {
      a: exponential * (cosine + decay * sine_over_frequency),
      b: exponential * sine_over_frequency,
      c: -exponential *
      natural_frequency *
      natural_frequency *
      sine_over_frequency,
      d: exponential * (cosine - decay * sine_over_frequency),
    }
  } else if damping_ratio > 1.0 + CRITICAL_DAMPING_TOLERANCE {
    let root = spring_sqrt(damping_ratio * damping_ratio - 1.0)
    let root_sum = damping_ratio + root
    let slow_root = -natural_frequency / root_sum
    let fast_root = -natural_frequency * root_sum
    let denominator = slow_root - fast_root
    let slow_exponential = @math.exp(slow_root * delta_time)
    let fast_exponential = @math.exp(fast_root * delta_time)
    {
      a: (-fast_root * slow_exponential + slow_root * fast_exponential) /
      denominator,
      b: (slow_exponential - fast_exponential) / denominator,
      c: slow_root *
      fast_root *
      (fast_exponential - slow_exponential) /
      denominator,
      d: (slow_root * slow_exponential - fast_root * fast_exponential) /
      denominator,
    }
  } else {
    let exponential = @math.exp(-natural_frequency * delta_time)
    {
      a: exponential * (1.0 + natural_frequency * delta_time),
      b: exponential * delta_time,
      c: -exponential * natural_frequency * natural_frequency * delta_time,
      d: exponential * (1.0 - natural_frequency * delta_time),
    }
  }
}

///|
pub fn SpringConfig::step(
  self : SpringConfig,
  state : SpringState,
  target : Double,
  delta_time : Double,
) -> SpringState {
  let propagator = self.propagator(delta_time)
  let displacement = state.position - target
  let (position_delta, velocity) = mat_vec(
    propagator,
    displacement,
    state.velocity,
  )
  { position: target + position_delta, velocity, }
}

///|
pub fn SpringConfig::step_ramp(
  self : SpringConfig,
  state : SpringState,
  target : Double,
  target_velocity : Double,
  delta_time : Double,
) -> SpringState {
  let (natural_frequency, damping_ratio) = self.canonical()
  let steady_state_lag = -2.0 *
    damping_ratio *
    target_velocity /
    natural_frequency
  let displacement = state.position - target - steady_state_lag
  let velocity = state.velocity - target_velocity
  let propagator = self.propagator(delta_time)
  let shifted_target = target + target_velocity * delta_time
  let (position_delta, velocity_delta) = mat_vec(
    propagator, displacement, velocity,
  )
  {
    position: shifted_target + steady_state_lag + position_delta,
    velocity: target_velocity + velocity_delta,
  }
}

///|
pub fn SpringConfig::is_settled(
  self : SpringConfig,
  state : SpringState,
  target : Double,
  epsilon : Double,
) -> Bool {
  let (natural_frequency, _) = self.canonical()
  epsilon.is_finite() &&
  epsilon >= 0.0 &&
  (state.position - target).abs() <= epsilon &&
  state.velocity.abs() <= epsilon * natural_frequency
}

///|
/// A conservative time after which the spring remains settled. Returns a
/// negative value when the spring has no finite settling time.
pub fn SpringConfig::settle_time(
  self : SpringConfig,
  state : SpringState,
  target : Double,
  epsilon : Double,
) -> Double {
  let displacement = state.position - target
  if displacement == 0.0 && state.velocity == 0.0 {
    return 0.0
  }
  let (natural_frequency, damping_ratio) = self.canonical()
  if !natural_frequency.is_finite() ||
    natural_frequency <= 0.0 ||
    !damping_ratio.is_finite() ||
    damping_ratio <= 0.0 ||
    !epsilon.is_finite() ||
    epsilon <= 0.0 {
    return -1.0
  }
  let velocity_threshold = epsilon * natural_frequency
  if damping_ratio < 1.0 - CRITICAL_DAMPING_TOLERANCE {
    let decay = damping_ratio * natural_frequency
    let damped_frequency = natural_frequency *
      spring_sqrt(1.0 - damping_ratio * damping_ratio)
    let sine_coefficient = (state.velocity + decay * displacement) /
      damped_frequency
    let position_envelope = spring_sqrt(
      displacement * displacement + sine_coefficient * sine_coefficient,
    )
    let velocity_cosine = damped_frequency * sine_coefficient -
      decay * displacement
    let velocity_sine = -damped_frequency * displacement -
      decay * sine_coefficient
    let velocity_envelope = spring_sqrt(
      velocity_cosine * velocity_cosine + velocity_sine * velocity_sine,
    )
    find_settle_time(epsilon, velocity_threshold, 0.0, natural_frequency, fn(
      time,
    ) {
      let exponential = @math.exp(-decay * time)
      (position_envelope * exponential, velocity_envelope * exponential)
    })
  } else if damping_ratio > 1.0 + CRITICAL_DAMPING_TOLERANCE {
    let root = spring_sqrt(damping_ratio * damping_ratio - 1.0)
    let root_sum = damping_ratio + root
    let slow_root = -natural_frequency / root_sum
    let fast_root = -natural_frequency * root_sum
    let denominator = slow_root - fast_root
    let slow_coefficient = (state.velocity - fast_root * displacement) /
      denominator
    let fast_coefficient = (slow_root * displacement - state.velocity) /
      denominator
    find_settle_time(epsilon, velocity_threshold, 0.0, natural_frequency, fn(
      time,
    ) {
      let slow_term = slow_coefficient.abs() * @math.exp(slow_root * time)
      let fast_term = fast_coefficient.abs() * @math.exp(fast_root * time)
      (
        slow_term + fast_term,
        slow_root.abs() * slow_term + fast_root.abs() * fast_term,
      )
    })
  } else {
    let linear_coefficient = state.velocity + natural_frequency * displacement
    let position_constant = displacement.abs()
    let position_linear = linear_coefficient.abs()
    let velocity_constant = (linear_coefficient -
    natural_frequency * displacement).abs()
    let velocity_linear = natural_frequency * linear_coefficient.abs()
    let position_decay_start = envelope_decay_start(
      position_constant, position_linear, natural_frequency,
    )
    let velocity_decay_start = envelope_decay_start(
      velocity_constant, velocity_linear, natural_frequency,
    )
    find_settle_time(
      epsilon,
      velocity_threshold,
      if position_decay_start > velocity_decay_start {
        position_decay_start
      } else {
        velocity_decay_start
      },
      natural_frequency,
      fn(time) {
        let exponential = @math.exp(-natural_frequency * time)
        (
          (position_constant + position_linear * time) * exponential,
          (velocity_constant + velocity_linear * time) * exponential,
        )
      },
    )
  }
}

///|
fn envelope_decay_start(
  constant : Double,
  linear : Double,
  decay : Double,
) -> Double {
  if linear == 0.0 {
    0.0
  } else {
    let value = 1.0 / decay - constant / linear
    if value > 0.0 {
      value
    } else {
      0.0
    }
  }
}

///|
fn duration_from_secs(seconds : Double) -> Double {
  if !seconds.is_finite() {
    -1.0
  } else if seconds <= 0.0 {
    0.0
  } else {
    seconds
  }
}

///|
fn find_settle_time(
  position_threshold : Double,
  velocity_threshold : Double,
  decay_start : Double,
  natural_frequency : Double,
  envelope : (Double) -> (Double, Double),
) -> Double {
  let is_below_threshold = fn(time) {
    let (position, velocity) = envelope(time)
    position <= position_threshold && velocity <= velocity_threshold
  }
  if is_below_threshold(decay_start) {
    return duration_from_secs(decay_start)
  }
  let mut lower_bound = decay_start
  let mut upper_bound = if decay_start > 1.0 / natural_frequency {
    decay_start
  } else {
    1.0 / natural_frequency
  }
  while !is_below_threshold(upper_bound) {
    lower_bound = upper_bound
    upper_bound = upper_bound * 2.0
    if !upper_bound.is_finite() {
      return -1.0
    }
  }
  for _ in 0..<32 {
    let midpoint = (lower_bound + upper_bound) / 2.0
    if is_below_threshold(midpoint) {
      upper_bound = midpoint
    } else {
      lower_bound = midpoint
    }
  }
  duration_from_secs(upper_bound)
}

///|
/// A potentially overshooting coordinate within an animation.
pub struct AnimationPhase {
  value : Double
}

///|
pub fn AnimationPhase::new(value : Double) -> AnimationPhase {
  { value, }
}

///|
pub fn AnimationPhase::value(self : AnimationPhase) -> Double {
  self.value
}

///|
pub fn AnimationPhase::clamp(
  self : AnimationPhase,
  start : Double,
  end : Double,
) -> AnimationPhase {
  let lower = if start < end { start } else { end }
  let upper = if start < end { end } else { start }
  let value = if self.value < lower {
    lower
  } else if self.value > upper {
    upper
  } else {
    self.value
  }
  { value, }
}

///|
fn interpolation_phase(
  phase : Double,
  start : Double,
  end : Double,
  clamped : Bool,
) -> Double {
  let raw = if start == end {
    if phase < start {
      0.0
    } else {
      1.0
    }
  } else {
    (phase - start) / (end - start)
  }
  if !clamped {
    raw
  } else if raw < 0.0 {
    0.0
  } else if raw > 1.0 {
    1.0
  } else {
    raw
  }
}

///|
pub fn AnimationPhase::interpolate_between(
  self : AnimationPhase,
  start : Double,
  end : Double,
  from : Double,
  to : Double,
) -> Double {
  let phase = interpolation_phase(self.value, start, end, false)
  from + (to - from) * phase
}

///|
pub fn AnimationPhase::interpolate_between_clamped(
  self : AnimationPhase,
  start : Double,
  end : Double,
  from : Double,
  to : Double,
) -> Double {
  let phase = interpolation_phase(self.value, start, end, true)
  from + (to - from) * phase
}

///|
/// Interpolate two colors along the shortest hue path.
pub fn interpolate_hsla(
  from : @primitives.FloatHsla,
  to : @primitives.FloatHsla,
  phase : Double,
) -> @primitives.FloatHsla {
  let raw_delta = to.h - from.h + 0.5
  let wrapped = raw_delta % 1.0
  let positive = if wrapped < 0.0 { wrapped + 1.0 } else { wrapped }
  let hue_delta = positive - 0.5
  let hue = from.h + hue_delta * phase
  let wrapped_hue = hue % 1.0
  {
    h: if wrapped_hue < 0.0 {
      wrapped_hue + 1.0
    } else {
      wrapped_hue
    },
    s: from.s + (to.s - from.s) * phase,
    l: from.l + (to.l - from.l) * phase,
    a: from.a + (to.a - from.a) * phase,
  }
}

///|
/// The settling time and easing of a spring starting at zero with no velocity.
pub fn sampled_easing(
  config : SpringConfig,
  epsilon : Double,
) -> (Double, (Double) -> Double) {
  let initial_state = SpringState::new(0.0, 0.0)
  let duration = config.settle_time(initial_state, 1.0, epsilon)
  let easing = fn(progress : Double) {
    if progress <= 0.0 {
      0.0
    } else if progress >= 1.0 {
      1.0
    } else if duration < 0.0 {
      1.0
    } else {
      config.step(initial_state, 1.0, progress * duration).position
    }
  }
  (duration, easing)
}
