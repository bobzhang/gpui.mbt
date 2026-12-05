///|
#derive(FromJson)
struct BuilderHelpersCase {
  id : String
  op : String
}

///|
fn bh_seeds_json(seeds : Array[UInt64]) -> Json {
  Json::array(seeds.map(fn(seed) { Json::number(seed.to_double()) }))
}

///|
fn run_builder_helpers(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : BuilderHelpersCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "app_menu" {
      let menu = @testing_support.AppMenu::new("App")
        .items([
          @testing_support.AppMenuItem::action("Action 1"),
          @testing_support.AppMenuItem::separator(),
        ])
        .disabled(true)
      results[c.id] = Json::object({
        "name": Json::string(menu.name()),
        "items": Json::number(menu.items_len().to_double()),
        "disabled": Json::boolean(menu.is_disabled()),
      })
    } else if c.op == "menu_item" {
      let item = @testing_support.AppMenuItem::action("Test Action")
      let submenu = @testing_support.AppMenuItem::submenu(
        @testing_support.AppMenu::new("Submenu").disabled(true),
      )
      results[c.id] = Json::object({
        "name": Json::string(
          match item.action_name() {
            Some(name) => name
            None => ""
          },
        ),
        "checked": Json::boolean(item.is_checked()),
        "disabled": Json::boolean(item.is_disabled()),
        "checked_after": Json::boolean(item.checked(true).is_checked()),
        "disabled_after": Json::boolean(item.disabled(true).is_disabled()),
        "submenu_name": Json::string(
          match submenu.submenu_name() {
            Some(name) => name
            None => ""
          },
        ),
        "submenu_checked": Json::boolean(submenu.is_checked()),
        "submenu_disabled": Json::boolean(submenu.is_disabled()),
      })
    } else if c.op == "seeds" {
      results[c.id] = Json::object({
        "default": bh_seeds_json(
          @testing_support.calculate_seeds(1UL, [], None, None),
        ),
        "three": bh_seeds_json(
          @testing_support.calculate_seeds(3UL, [], None, None),
        ),
        "explicit_only": bh_seeds_json(
          @testing_support.calculate_seeds(1UL, [10UL, 20UL], None, None),
        ),
        "explicit_appended": bh_seeds_json(
          @testing_support.calculate_seeds(2UL, [10UL], None, None),
        ),
        "env_seed": bh_seeds_json(
          @testing_support.calculate_seeds(2UL, [10UL], Some(7UL), None),
        ),
      })
    } else if c.op == "taffy_border" {
      let (top, right, bottom, left) = @testing_support.border_widths_to_taffy(
        0.0, 0.4, 0.5, 1.6, 16.0, 1.0,
      )
      results[c.id] = Json::object({
        "top": Json::number(top),
        "right": Json::number(right),
        "bottom": Json::number(bottom),
        "left": Json::number(left),
      })
    } else {
      abort("unknown builder helpers scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
