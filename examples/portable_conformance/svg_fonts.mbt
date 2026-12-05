///|
#derive(FromJson)
struct SvgFontsCase {
  id : String
  op : String
}

///|
fn run_svg_fonts(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : SvgFontsCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "emoji_presentation" {
      let cases : Array[(String, Bool)] = [
        ("a", false),
        ("Z", false),
        ("1", false),
        ("#", false),
        ("*", false),
        ("漢", false),
        ("中", false),
        ("カ", false),
        ("©", false),
        ("♥", false),
        ("😀", true),
        ("✅", true),
        ("🇺🇸", true),
        ("©️", false),
        ("♥️", false),
        ("1️⃣", false),
      ]
      let mut all_match = true
      for entry in cases {
        let characters = entry.0.to_array()
        if characters.length() == 0 {
          all_match = false
        } else if @testing_support.is_emoji_presentation(characters[0]) !=
          entry.1 {
          all_match = false
        }
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "cases": Json::number(cases.length().to_double()),
      })
    } else if c.op == "generic_families" {
      let db = @testing_support.SvgFontDatabase::new_bundled()
      db.fix_generic_font_families()
      let query = fn(family : String) -> Json {
        match db.query(family) {
          Some(resolved) => Json::string(resolved)
          None => Json::null()
        }
      }
      results[c.id] = Json::object({
        "sans-serif": query("sans-serif"),
        "serif": query("serif"),
        "monospace": query("monospace"),
        "cursive": query("cursive"),
        "fantasy": query("fantasy"),
      })
    } else if c.op == "monospace_lilex" {
      let db = @testing_support.SvgFontDatabase::new_bundled()
      db.fix_generic_font_families()
      results[c.id] = Json::object({
        "family": match db.query("monospace") {
          Some(family) => Json::string(family)
          None => Json::null()
        },
      })
    } else if c.op == "select_emoji" {
      let selected = @testing_support.select_emoji_font('│', [
        "IBM Plex Sans", "Lilex",
      ])
      results[c.id] = Json::object({
        "selected": match selected {
          Some(family) => Json::string(family)
          None => Json::null()
        },
        "ibm_has": Json::boolean(
          @testing_support.font_has_char("IBM Plex Sans", '│'),
        ),
        "selected_has": Json::boolean(
          match selected {
            Some(family) => @testing_support.font_has_char(family, '│')
            None => false
          },
        ),
      })
    } else {
      abort("unknown svg font scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
