///|
/// A menu entry.
pub(all) enum AppMenuItem {
  AppMenuAction(String, Bool, Bool)
  AppMenuSeparator
  AppMenuSubmenu(String, Bool)
}

///|
/// An application menu.
pub struct AppMenu {
  priv name : String
  priv items : Array[AppMenuItem]
  priv disabled : Bool
}

///|
pub fn AppMenu::new(name : String) -> AppMenu {
  { name, items: [], disabled: false, }
}

///|
pub fn AppMenu::items(self : AppMenu, items : Array[AppMenuItem]) -> AppMenu {
  { name: self.name, items, disabled: self.disabled, }
}

///|
pub fn AppMenu::disabled(self : AppMenu, disabled : Bool) -> AppMenu {
  { name: self.name, items: self.items, disabled, }
}

///|
pub fn AppMenu::name(self : AppMenu) -> String {
  self.name
}

///|
pub fn AppMenu::items_len(self : AppMenu) -> Int32 {
  self.items.length()
}

///|
pub fn AppMenu::is_disabled(self : AppMenu) -> Bool {
  self.disabled
}

///|
pub fn AppMenuItem::action(name : String) -> AppMenuItem {
  AppMenuAction(name, false, false)
}

///|
pub fn AppMenuItem::separator() -> AppMenuItem {
  AppMenuSeparator
}

///|
pub fn AppMenuItem::submenu(menu : AppMenu) -> AppMenuItem {
  let name = menu.name
  let disabled = menu.disabled
  AppMenuSubmenu(name, disabled)
}

///|
pub fn AppMenuItem::checked(self : AppMenuItem, checked : Bool) -> AppMenuItem {
  match self {
    AppMenuAction(name, _, disabled) => AppMenuAction(name, checked, disabled)
    other => other
  }
}

///|
pub fn AppMenuItem::disabled(
  self : AppMenuItem,
  disabled : Bool,
) -> AppMenuItem {
  match self {
    AppMenuAction(name, checked, _) => AppMenuAction(name, checked, disabled)
    other => other
  }
}

///|
pub fn AppMenuItem::is_checked(self : AppMenuItem) -> Bool {
  match self {
    AppMenuAction(_, checked, _) => checked
    _ => false
  }
}

///|
pub fn AppMenuItem::is_disabled(self : AppMenuItem) -> Bool {
  match self {
    AppMenuAction(_, _, disabled) => disabled
    AppMenuSubmenu(_, disabled) => disabled
    _ => false
  }
}

///|
pub fn AppMenuItem::action_name(self : AppMenuItem) -> String? {
  match self {
    AppMenuAction(name, _, _) => Some(name)
    _ => None
  }
}

///|
pub fn AppMenuItem::submenu_name(self : AppMenuItem) -> String? {
  match self {
    AppMenuSubmenu(name, _) => Some(name)
    _ => None
  }
}

///|
/// The seeds a randomized test runs with.
pub fn calculate_seeds(
  iterations : UInt64,
  explicit_seeds : Array[UInt64],
  env_seed : UInt64?,
  env_iterations : UInt64?,
) -> Array[UInt64] {
  let iterations = match env_iterations {
    Some(value) => value
    None => iterations
  }
  let seeds : Array[UInt64] = []
  match env_seed {
    Some(seed) =>
      for offset in 0..<iterations.to_int() {
        seeds.push(seed + offset.to_uint64())
      }
    None =>
      if iterations == 1UL && explicit_seeds.length() > 0 {
        for seed in explicit_seeds {
          seeds.push(seed)
        }
      } else {
        for offset in 0..<iterations.to_int() {
          seeds.push(offset.to_uint64())
        }
        for seed in explicit_seeds {
          seeds.push(seed)
        }
      }
  }
  seeds
}

///|
/// Round a positive logical length to a whole device pixel, counting a
/// half-pixel toward zero.
pub fn round_half_toward_zero(value : Double) -> Double {
  let sign = if value < 0.0 { -1.0 } else { 1.0 }
  (value.abs() - 0.5).ceil() * sign
}

///|
/// Snap a stroke width to at least one device pixel.
pub fn snap_stroke_to_device_pixel(
  logical : Double,
  scale_factor : Double,
) -> Double {
  if logical == 0.0 {
    0.0
  } else {
    round_half_toward_zero(logical.max(0.0) * scale_factor).max(1.0)
  }
}

///|
/// Snap four border widths for a layout engine.
pub fn border_widths_to_taffy(
  top : Double,
  right : Double,
  bottom : Double,
  left : Double,
  rem_size : Double,
  scale_factor : Double,
) -> (Double, Double, Double, Double) {
  ignore(rem_size)
  (
    snap_stroke_to_device_pixel(top, scale_factor),
    snap_stroke_to_device_pixel(right, scale_factor),
    snap_stroke_to_device_pixel(bottom, scale_factor),
    snap_stroke_to_device_pixel(left, scale_factor),
  )
}
