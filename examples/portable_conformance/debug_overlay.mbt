///|
#derive(FromJson)
struct DebugOverlayCase {
  id : String
  op : String
}

///|
fn overlay_lines(line : String) -> Json {
  Json::string(line)
}

///|
fn overlay_lines_json(lines : Array[String]) -> Json {
  Json::array(lines.map(overlay_lines))
}

///|
fn run_debug_overlay(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : DebugOverlayCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "glyphs" {
      let overlay = @diagnostics.DebugFrameOverlay::new()
      overlay.set_mode(Full)
      let all_lines : Array[String] = []
      for duration in [0.0, 0.001, 8.333, 123.0, 2000.0] {
        overlay.record_frame(duration)
        for line in overlay.lines() {
          all_lines.push(line)
        }
      }
      overlay.set_total_frame_count(100000L)
      for line in overlay.lines() {
        all_lines.push(line)
      }
      let empty = @diagnostics.DebugFrameOverlay::new()
      empty.set_mode(Full)
      for line in empty.lines() {
        all_lines.push(line)
      }
      let mut all = true
      for line in all_lines {
        for character in line {
          if character != ' ' &&
            !@diagnostics.overlay_glyph_available(character) {
            all = false
          }
        }
      }
      results[c.id] = Json::object({ "all": Json::boolean(all) })
    } else if c.op == "percentiles" {
      let overlay = @diagnostics.DebugFrameOverlay::new()
      overlay.set_mode(Full)
      for millis in 1..<=100 {
        overlay.record_frame(millis.to_double())
      }
      results[c.id] = Json::object({
        "lines": overlay_lines_json(overlay.lines()),
      })
    } else if c.op == "reset" {
      let overlay = @diagnostics.DebugFrameOverlay::new()
      overlay.set_mode(Full)
      for _ in 0..<10 {
        overlay.record_frame(10.0)
      }
      overlay.reset_stats()
      let after_reset = overlay.lines()
      overlay.record_frame(20.0)
      let after_record = overlay.lines()
      results[c.id] = Json::object({
        "reset_lines": overlay_lines_json([
          after_reset[0],
          after_reset[3],
          after_reset[4],
        ]),
        "record_lines": overlay_lines_json([after_record[0], after_record[4]]),
      })
    } else if c.op == "mode_changes" {
      let overlay = @diagnostics.DebugFrameOverlay::new()
      for _ in 0..<3 {
        overlay.record_frame(10.0)
      }
      overlay.set_mode(Minimal)
      let minimal = overlay.lines()
      overlay.set_mode(Full)
      overlay.record_frame(10.0)
      let full_first = overlay.lines()[4]
      overlay.set_mode(Hidden)
      overlay.record_frame(10.0)
      overlay.set_mode(Full)
      let full_second = overlay.lines()[4]
      results[c.id] = Json::object({
        "minimal": overlay_lines_json(minimal),
        "full_first": Json::string(full_first),
        "full_second": Json::string(full_second),
      })
    } else if c.op == "alignment" {
      let overlay = @diagnostics.DebugFrameOverlay::new()
      overlay.set_mode(Full)
      overlay.record_frame(10.0)
      let first = overlay.lines()[4]
      overlay.set_total_frame_count(99999L)
      let saturated = overlay.lines()[4]
      overlay.set_total_frame_count(100000L)
      let lots = overlay.lines()[4]
      results[c.id] = Json::object({
        "first": Json::string(first),
        "saturated": Json::string(saturated),
        "lots": Json::string(lots),
      })
    } else if c.op == "toggling" {
      let overlay = @diagnostics.DebugFrameOverlay::new()
      overlay.record_frame(10.0)
      overlay.set_mode(Minimal)
      results[c.id] = Json::object({
        "lines": overlay_lines_json(overlay.lines()),
      })
    } else {
      abort("unknown debug overlay scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
