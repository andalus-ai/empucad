use super::cam::{Outline, ShapeOutlines};
use super::error::EngineApiError;
use empucad_core::text::{text_to_outlines, TextAlign, TextStyle};

#[derive(Debug, Clone, Copy)]
pub enum TextAlignSpec {
    Left,
    Center,
    Right,
}

#[derive(Debug, Clone)]
pub struct TextRequest {
    pub text: String,
    /// Height of capital letters, mm.
    pub size_mm: f64,
    pub letter_spacing_mm: f64,
    /// Multiplier on the font's natural line height.
    pub line_spacing: f64,
    pub align: TextAlignSpec,
    /// Curve flattening tolerance, mm.
    pub tolerance_mm: f64,
}

#[derive(Debug, Clone)]
pub struct TextResult {
    /// One entry per drawn glyph (outer rings plus holes), origin at the bottom-left of the text, Y up, mm.
    pub shapes: Vec<ShapeOutlines>,
    pub width_mm: f64,
    pub height_mm: f64,
    /// Characters the font has no glyph for.
    pub missing: String,
}

/// Turn text into outlines using the glyphs of `font` (the bytes of a .ttf/.otf file).
pub fn make_text_outlines(font: Vec<u8>, request: TextRequest) -> Result<TextResult, EngineApiError> {
    let style = TextStyle {
        size_mm: request.size_mm,
        letter_spacing_mm: request.letter_spacing_mm,
        line_spacing: request.line_spacing,
        align: match request.align {
            TextAlignSpec::Left => TextAlign::Left,
            TextAlignSpec::Center => TextAlign::Center,
            TextAlignSpec::Right => TextAlign::Right,
        },
        tolerance_mm: request.tolerance_mm,
    };
    let r = text_to_outlines(&font, &request.text, &style)?;
    Ok(TextResult {
        shapes: r
            .glyphs
            .into_iter()
            .map(|g| ShapeOutlines { outlines: g.into_iter().map(|p| Outline { points: p.pts.iter().flat_map(|q| [q[0], q[1]]).collect(), closed: true }).collect() })
            .collect(),
        width_mm: r.width_mm,
        height_mm: r.height_mm,
        missing: r.missing,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::api::error::ErrorKind;

    const ROBOTO: &[u8] = include_bytes!("../../../assets/fonts/Roboto.ttf");

    fn req(text: &str) -> TextRequest {
        TextRequest { text: text.into(), size_mm: 12.0, letter_spacing_mm: 0.0, line_spacing: 1.0, align: TextAlignSpec::Left, tolerance_mm: 0.02 }
    }

    #[test]
    fn text_becomes_flat_xy_outlines_one_shape_per_glyph() {
        let r = make_text_outlines(ROBOTO.to_vec(), req("Hi!")).unwrap();
        assert_eq!(r.shapes.len(), 3);
        assert!((r.height_mm - 12.0).abs() < 1.0, "{}", r.height_mm);
        assert!(r.shapes.iter().flat_map(|s| &s.outlines).all(|o| o.closed && o.points.len() % 2 == 0));
        let max_x = r.shapes.iter().flat_map(|s| &s.outlines).flat_map(|o| o.points.chunks_exact(2)).map(|p| p[0]).fold(0.0, f64::max);
        assert!((max_x - r.width_mm).abs() < 1e-6);
    }

    #[test]
    fn errors_are_typed_invalid_input() {
        for e in [make_text_outlines(ROBOTO.to_vec(), req("")), make_text_outlines(vec![1, 2, 3], req("A"))] {
            assert_eq!(e.unwrap_err().kind, ErrorKind::InvalidInput);
        }
    }

    #[test]
    fn text_flows_into_the_machining_pipeline_as_a_normal_shape() {
        use crate::api::cam::{generate_cam, CamJobSpec, OperationSpec, ToolpathKind};
        let r = make_text_outlines(ROBOTO.to_vec(), req("EMPU")).unwrap();
        let op = OperationSpec {
            name: "text".into(), tool_number: 1, tool_diameter: 1.0, tool_angle: 0.0, kind: ToolpathKind::Pocket, shapes: r.shapes,
            depth: 1.0, step_down: 0.5, step_over: 0.4, climb: true, feed: 600.0, plunge: 200.0, rpm: 10000.0,
            tab_count: 0, tab_width: 0.0, tab_height: 0.0, ramp_length: 0.0, dogbones: false,
        };
        let job = CamJobSpec { operations: vec![op], post_id: "grbl".into(), inches: false, safe_z: 5.0, clear_z: 1.0, rapid_rate: 3000.0, arcs: false };
        let out = generate_cam(job).unwrap();
        assert!(out.warnings.is_empty(), "{:?}", out.warnings);
        assert!(out.cut_length > 100.0, "pocketing four 12 mm letters cuts a long path: {}", out.cut_length);
    }
}
