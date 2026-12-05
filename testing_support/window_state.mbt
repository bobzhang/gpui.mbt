///|
/// Window visibility as reported by the platform.
#derive(Eq)
pub(all) enum WindowVisibility {
  WindowVisible
  WindowHidden
}

///|
/// Window appearance.
#derive(Eq)
pub(all) enum WindowAppearance {
  AppearanceLight
  AppearanceDark
}

///|
/// A window's cached and platform-reported visibility.
pub struct DebugWindowState {
  priv cached : Ref[WindowVisibility]
  priv platform : Ref[WindowVisibility]
}

///|
pub fn DebugWindowState::new() -> DebugWindowState {
  { cached: Ref(WindowVisible), platform: Ref(WindowVisible), }
}

///|
pub fn DebugWindowState::simulate_visibility_change(
  self : DebugWindowState,
  visibility : WindowVisibility,
) -> Unit {
  self.cached.val = visibility
  self.platform.val = visibility
}

///|
pub fn DebugWindowState::cached(self : DebugWindowState) -> WindowVisibility {
  self.cached.val
}

///|
pub fn DebugWindowState::platform(self : DebugWindowState) -> WindowVisibility {
  self.platform.val
}

///|
/// Visibility observers with change-only delivery and no frame wakes.
pub struct VisibilityObserverModel {
  priv visibility : Ref[WindowVisibility]
  priv observed : Array[WindowVisibility]
  priv frame_wakes : Ref[Int32]
}

///|
pub fn VisibilityObserverModel::new() -> VisibilityObserverModel {
  { visibility: Ref(WindowVisible), observed: [], frame_wakes: Ref(0), }
}

///|
pub fn VisibilityObserverModel::simulate_visibility_change(
  self : VisibilityObserverModel,
  visibility : WindowVisibility,
) -> Unit {
  if self.visibility.val != visibility {
    self.visibility.val = visibility
    self.observed.push(visibility)
  }
}

///|
pub fn VisibilityObserverModel::is_visible(
  self : VisibilityObserverModel,
) -> Bool {
  self.visibility.val == WindowVisible
}

///|
pub fn VisibilityObserverModel::observed(
  self : VisibilityObserverModel,
) -> Array[WindowVisibility] {
  self.observed.copy()
}

///|
pub fn VisibilityObserverModel::frame_wakes(
  self : VisibilityObserverModel,
) -> Int32 {
  self.frame_wakes.val
}

///|
/// Fullscreen state with bounds observers.
pub struct FullscreenModel {
  priv fullscreen : Ref[Bool]
  priv size : Ref[(Double, Double)]
  priv notifications : Ref[Int32]
}

///|
pub fn FullscreenModel::new(size : (Double, Double)) -> FullscreenModel {
  { fullscreen: Ref(false), size: Ref(size), notifications: Ref(0), }
}

///|
pub fn FullscreenModel::toggle(self : FullscreenModel) -> Unit {
  self.fullscreen.val = !self.fullscreen.val
  if self.fullscreen.val {
    self.notifications.val = self.notifications.val + 1
  }
}

///|
pub fn FullscreenModel::resize(
  self : FullscreenModel,
  width : Double,
  height : Double,
) -> Unit {
  self.size.val = (width, height)
}

///|
pub fn FullscreenModel::is_fullscreen(self : FullscreenModel) -> Bool {
  self.fullscreen.val
}

///|
pub fn FullscreenModel::size(self : FullscreenModel) -> (Double, Double) {
  self.size.val
}

///|
pub fn FullscreenModel::notifications(self : FullscreenModel) -> Int32 {
  self.notifications.val
}

///|
/// Scale factor changes preserve logical bounds and viewport size.
pub struct ScaleFactorModel {
  priv scale : Ref[Double]
  priv bounds : Ref[(Double, Double)]
}

///|
pub fn ScaleFactorModel::new(
  scale : Double,
  bounds : (Double, Double),
) -> ScaleFactorModel {
  { scale: Ref(scale), bounds: Ref(bounds), }
}

///|
pub fn ScaleFactorModel::set_scale(
  self : ScaleFactorModel,
  scale : Double,
) -> Unit {
  self.scale.val = scale
}

///|
pub fn ScaleFactorModel::resize(
  self : ScaleFactorModel,
  width : Double,
  height : Double,
) -> Unit {
  self.bounds.val = (width, height)
}

///|
pub fn ScaleFactorModel::scale(self : ScaleFactorModel) -> Double {
  self.scale.val
}

///|
pub fn ScaleFactorModel::bounds(self : ScaleFactorModel) -> (Double, Double) {
  self.bounds.val
}

///|
pub fn ScaleFactorModel::viewport(self : ScaleFactorModel) -> (Double, Double) {
  self.bounds.val
}

///|
/// Appearance changes are queued and applied after the current app update.
pub struct AppearanceModel {
  priv appearance : Ref[WindowAppearance]
  priv observed : Ref[WindowAppearance?]
}

///|
pub fn AppearanceModel::new() -> AppearanceModel {
  { appearance: Ref(AppearanceLight), observed: Ref(None), }
}

///|
pub fn AppearanceModel::simulate_change(
  self : AppearanceModel,
  appearance : WindowAppearance,
) -> Unit {
  self.appearance.val = appearance
}

///|
/// Applies pending appearance notification after the update completes.
pub fn AppearanceModel::run_until_parked(self : AppearanceModel) -> Unit {
  self.observed.val = Some(self.appearance.val)
}

///|
pub fn AppearanceModel::observed(self : AppearanceModel) -> WindowAppearance? {
  self.observed.val
}

///|
/// Raw window/display handles are not supported by test windows.
pub fn raw_handles_supported() -> (Bool, Bool) {
  (false, false)
}
