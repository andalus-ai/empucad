//! Text to outlines, using the font's own glyph shapes (via `ttf-parser`).
//!
//! Each glyph becomes one group of closed rings (outer rings plus holes) in millimetres, Y up, so the result
//! drops straight into the same pipeline as imported SVG shapes: extrude, machine, burn, mirror.
//!
//! Not done: kerning pairs and ligatures (plain advance widths only), right-to-left or joined scripts, and
//! colour or bitmap glyphs. Characters the font lacks are reported, not drawn.
use crate::error::{EngineError, Result};
use crate::geom2d::Region;
use crate::types::{Polyline, Pt};
use ttf_parser::{Face, OutlineBuilder};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TextAlign {
    Left,
    Center,
    Right,
}

#[derive(Clone, Debug, PartialEq)]
pub struct TextStyle {
    /// Height of capital letters, mm.
    pub size_mm: f64,
    /// Extra space between characters, mm (may be negative to tighten).
    pub letter_spacing_mm: f64,
    /// Multiplier on the font's natural line height.
    pub line_spacing: f64,
    pub align: TextAlign,
    /// Largest distance a flattened curve may stray from the true outline, mm.
    pub tolerance_mm: f64,
}

impl Default for TextStyle {
    fn default() -> Self {
        Self { size_mm: 10.0, letter_spacing_mm: 0.0, line_spacing: 1.0, align: TextAlign::Left, tolerance_mm: 0.02 }
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct TextOutlines {
    /// One entry per drawn glyph; each is that glyph's closed rings.
    pub glyphs: Vec<Vec<Polyline>>,
    pub width_mm: f64,
    pub height_mm: f64,
    /// Characters the font has no glyph for (each listed once).
    pub missing: String,
}

pub const MAX_CHARS: usize = 2000;

struct Collector {
    done: Vec<Vec<Pt>>,
    cur: Vec<Pt>,
    tol: f64,
}

impl Collector {
    fn finish(&mut self) {
        if self.cur.len() > 2 {
            self.done.push(std::mem::take(&mut self.cur));
        } else {
            self.cur.clear();
        }
    }

    fn last(&self) -> Pt {
        *self.cur.last().unwrap_or(&[0.0, 0.0])
    }

    fn cubic(&mut self, p0: Pt, p1: Pt, p2: Pt, p3: Pt, depth: u32) {
        let (dx, dy) = (p3[0] - p0[0], p3[1] - p0[1]);
        let len = dx.hypot(dy);
        let dist = |p: Pt| if len < 1e-9 { (p[0] - p0[0]).hypot(p[1] - p0[1]) } else { ((p[0] - p0[0]) * dy - (p[1] - p0[1]) * dx).abs() / len };
        if depth >= 14 || (dist(p1) <= self.tol && dist(p2) <= self.tol) {
            self.cur.push(p3);
            return;
        }
        let mid = |a: Pt, b: Pt| [(a[0] + b[0]) / 2.0, (a[1] + b[1]) / 2.0];
        let (a, b, c) = (mid(p0, p1), mid(p1, p2), mid(p2, p3));
        let (d, e) = (mid(a, b), mid(b, c));
        let m = mid(d, e);
        self.cubic(p0, a, d, m, depth + 1);
        self.cubic(m, e, c, p3, depth + 1);
    }
}

impl OutlineBuilder for Collector {
    fn move_to(&mut self, x: f32, y: f32) {
        self.finish();
        self.cur.push([x as f64, y as f64]);
    }
    fn line_to(&mut self, x: f32, y: f32) {
        self.cur.push([x as f64, y as f64]);
    }
    fn quad_to(&mut self, x1: f32, y1: f32, x: f32, y: f32) {
        let p0 = self.last();
        let (c, p3) = ([x1 as f64, y1 as f64], [x as f64, y as f64]);
        // raise the quadratic to a cubic with the same shape
        let p1 = [p0[0] + 2.0 / 3.0 * (c[0] - p0[0]), p0[1] + 2.0 / 3.0 * (c[1] - p0[1])];
        let p2 = [p3[0] + 2.0 / 3.0 * (c[0] - p3[0]), p3[1] + 2.0 / 3.0 * (c[1] - p3[1])];
        self.cubic(p0, p1, p2, p3, 0);
    }
    fn curve_to(&mut self, x1: f32, y1: f32, x2: f32, y2: f32, x: f32, y: f32) {
        let p0 = self.last();
        self.cubic(p0, [x1 as f64, y1 as f64], [x2 as f64, y2 as f64], [x as f64, y as f64], 0);
    }
    fn close(&mut self) {
        // fonts repeat the first point at the end of a closed contour; drop the duplicate
        if self.cur.len() > 1 && self.cur.first() == self.cur.last() {
            self.cur.pop();
        }
        self.finish();
    }
}

pub fn text_to_outlines(font: &[u8], text: &str, st: &TextStyle) -> Result<TextOutlines> {
    if !st.size_mm.is_finite() || st.size_mm <= 0.0 {
        return Err(EngineError::InvalidInput("text size must be positive".into()));
    }
    if text.trim().is_empty() {
        return Err(EngineError::InvalidInput("there is no text".into()));
    }
    if text.chars().count() > MAX_CHARS {
        return Err(EngineError::InvalidInput(format!("text is limited to {MAX_CHARS} characters")));
    }
    let face = Face::parse(font, 0).map_err(|_| EngineError::InvalidInput("that is not a usable font file".into()))?;
    let upem = face.units_per_em() as f64;
    let cap = face.capital_height().map(|c| c as f64).filter(|c| *c > 0.0).unwrap_or(0.7 * upem);
    let scale = st.size_mm / cap;
    let tol_units = st.tolerance_mm.max(0.001) / scale;
    let line_h = (face.ascender() as f64 - face.descender() as f64 + face.line_gap() as f64) * scale * st.line_spacing.max(0.1);

    let cleaned = text.replace('\r', "").replace('\t', "    ");
    let mut missing = String::new();
    let mut glyphs: Vec<Vec<Polyline>> = Vec::new();
    let (mut lo, mut hi) = ([f64::MAX; 2], [f64::MIN; 2]);

    for (li, line) in cleaned.split('\n').enumerate() {
        // pen positions along the line, then the alignment shift once its width is known
        let mut placed: Vec<(ttf_parser::GlyphId, f64)> = Vec::new();
        let mut pen = 0.0;
        for ch in line.chars() {
            if ch.is_control() {
                continue;
            }
            match face.glyph_index(ch) {
                Some(g) => {
                    placed.push((g, pen));
                    pen += face.glyph_hor_advance(g).unwrap_or((upem * 0.5) as u16) as f64 * scale + st.letter_spacing_mm;
                }
                None => {
                    if !missing.contains(ch) {
                        missing.push(ch);
                    }
                    pen += 0.5 * upem * scale + st.letter_spacing_mm;
                }
            }
        }
        let width = (pen - st.letter_spacing_mm).max(0.0);
        let shift = match st.align {
            TextAlign::Left => 0.0,
            TextAlign::Center => -width / 2.0,
            TextAlign::Right => -width,
        };
        let baseline = -(li as f64) * line_h;
        for (g, x0) in placed {
            let mut c = Collector { done: vec![], cur: vec![], tol: tol_units };
            if face.outline_glyph(g, &mut c).is_none() {
                continue; // a blank glyph such as a space
            }
            c.finish();
            let rings: Vec<Polyline> = c
                .done
                .iter()
                .map(|r| Polyline::closed(r.iter().map(|p| [p[0] * scale + x0 + shift, p[1] * scale + baseline]).collect()))
                .collect();
            let region = Region::from_outlines_nonzero(&rings);
            let out: Vec<Polyline> = region.rings().into_iter().map(|(r, _)| Polyline::closed(r)).collect();
            for p in out.iter().flat_map(|p| p.pts.iter()) {
                lo = [lo[0].min(p[0]), lo[1].min(p[1])];
                hi = [hi[0].max(p[0]), hi[1].max(p[1])];
            }
            if !out.is_empty() {
                glyphs.push(out);
            }
        }
    }
    if glyphs.is_empty() {
        return Err(EngineError::InvalidInput(if missing.is_empty() {
            "the text has no visible characters".into()
        } else {
            format!("this font has none of the characters: {missing}")
        }));
    }
    for p in glyphs.iter_mut().flatten().flat_map(|p| p.pts.iter_mut()) {
        p[0] -= lo[0];
        p[1] -= lo[1];
    }
    Ok(TextOutlines { glyphs, width_mm: hi[0] - lo[0], height_mm: hi[1] - lo[1], missing })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::geom2d::signed_area;
    use approx::assert_abs_diff_eq;

    const ROBOTO: &[u8] = include_bytes!("../../../../assets/fonts/Roboto.ttf");

    fn st() -> TextStyle {
        TextStyle { size_mm: 10.0, ..Default::default() }
    }
    fn run(text: &str, s: &TextStyle) -> TextOutlines {
        text_to_outlines(ROBOTO, text, s).unwrap()
    }
    fn bounds(g: &[Polyline]) -> ([f64; 2], [f64; 2]) {
        let mut lo = [f64::MAX; 2];
        let mut hi = [f64::MIN; 2];
        for p in g.iter().flat_map(|p| p.pts.iter()) {
            lo = [lo[0].min(p[0]), lo[1].min(p[1])];
            hi = [hi[0].max(p[0]), hi[1].max(p[1])];
        }
        (lo, hi)
    }

    #[test]
    fn a_capital_letter_is_exactly_the_requested_height_and_sits_at_the_origin() {
        let r = run("I", &st());
        assert_abs_diff_eq!(r.height_mm, 10.0, epsilon = 0.05);
        let (lo, _) = bounds(&r.glyphs[0]);
        assert_abs_diff_eq!(lo[0], 0.0, epsilon = 1e-9);
        assert_abs_diff_eq!(lo[1], 0.0, epsilon = 1e-9);
        assert!(r.missing.is_empty());
    }

    #[test]
    fn size_scales_linearly() {
        let (a, b) = (run("Hello", &TextStyle { size_mm: 5.0, ..st() }), run("Hello", &TextStyle { size_mm: 20.0, ..st() }));
        assert_abs_diff_eq!(b.width_mm / a.width_mm, 4.0, epsilon = 0.01);
    }

    #[test]
    fn letters_with_a_counter_have_a_hole_and_it_is_wound_the_other_way() {
        let o = &run("O", &st()).glyphs[0];
        assert_eq!(o.len(), 2, "outer ring + inner ring");
        let (outer, inner) = (&o[0], &o[1]);
        assert!(signed_area(&outer.pts).abs() > signed_area(&inner.pts).abs());
        assert!(signed_area(&outer.pts) * signed_area(&inner.pts) < 0.0, "hole winds opposite to the outer ring");
        let region = Region::from_outlines(o);
        assert_abs_diff_eq!(region.area(), signed_area(&outer.pts).abs() - signed_area(&inner.pts).abs(), epsilon = 1e-6);
    }

    #[test]
    fn the_dot_of_an_i_is_a_separate_ring_and_nothing_is_carved_out_of_the_stem() {
        let i = &run("i", &st()).glyphs[0];
        assert_eq!(i.len(), 2, "dot and stem");
        assert!(i.iter().all(|r| signed_area(&r.pts) > 0.0), "both are filled regions (all outer rings, counter-clockwise)");
    }

    #[test]
    fn every_glyph_is_a_proper_region_with_no_overlap_carved_out() {
        // area of the resolved region must equal the sum of signed ring areas; with the even-odd rule, overlapping
        // contours would be subtracted and this would fail
        for ch in "abdgkpqtwxyz&%@#$ABEKRSWXYZ0123456789".chars() {
            for glyph in &run(&ch.to_string(), &st()).glyphs {
                let rings_total: f64 = glyph.iter().map(|r| signed_area(&r.pts)).sum();
                let region = Region::from_outlines(glyph);
                assert!((region.area() - rings_total).abs() < 1e-6, "{ch}: region {} vs signed rings {}", region.area(), rings_total);
                assert!(region.area() > 0.0, "{ch}");
            }
        }
    }

    #[test]
    fn letter_spacing_adds_exactly_between_characters() {
        let a = run("HHH", &st()).width_mm;
        let b = run("HHH", &TextStyle { letter_spacing_mm: 2.0, ..st() }).width_mm;
        assert_abs_diff_eq!(b - a, 4.0, epsilon = 1e-6); // two gaps
        assert!(run("HHH", &TextStyle { letter_spacing_mm: -1.0, ..st() }).width_mm < a);
    }

    #[test]
    fn lines_stack_downward_by_the_line_height_and_spacing_scales_it() {
        let one = run("H", &st());
        let two = run("H\nH", &st());
        assert_eq!(two.glyphs.len(), 2);
        let (l0, l1) = (bounds(&two.glyphs[0]), bounds(&two.glyphs[1]));
        assert!(l0.0[1] > l1.0[1], "first line is above the second (Y up)");
        let step = l0.0[1] - l1.0[1];
        assert!(step > one.height_mm, "line height exceeds the cap height: {step}");
        let wide = run("H\nH", &TextStyle { line_spacing: 2.0, ..st() });
        let (w0, w1) = (bounds(&wide.glyphs[0]), bounds(&wide.glyphs[1]));
        assert_abs_diff_eq!(w0.0[1] - w1.0[1], 2.0 * step, epsilon = 1e-6);
    }

    #[test]
    fn alignment_lines_up_left_edges_centres_or_right_edges() {
        let text = "HHHH\nHH";
        let edges = |a: TextAlign| {
            let r = run(text, &TextStyle { align: a, ..st() });
            let line = |from: usize, to: usize| {
                let b: Vec<_> = r.glyphs[from..to].iter().map(|g| bounds(g)).collect();
                (b.iter().map(|x| x.0[0]).fold(f64::MAX, f64::min), b.iter().map(|x| x.1[0]).fold(f64::MIN, f64::max))
            };
            (line(0, 4), line(4, 6))
        };
        let (l1, l2) = edges(TextAlign::Left);
        assert_abs_diff_eq!(l1.0, l2.0, epsilon = 1e-6);
        let (r1, r2) = edges(TextAlign::Right);
        assert_abs_diff_eq!(r1.1, r2.1, epsilon = 1e-6);
        let (c1, c2) = edges(TextAlign::Center);
        assert_abs_diff_eq!((c1.0 + c1.1) / 2.0, (c2.0 + c2.1) / 2.0, epsilon = 0.2);
    }

    #[test]
    fn characters_the_font_lacks_are_reported_not_drawn_and_do_not_break_the_rest() {
        let r = run("A\u{1F600}B\u{1F600}", &st());
        assert_eq!(r.missing, "\u{1F600}", "listed once");
        assert_eq!(r.glyphs.len(), 2);
        assert!(text_to_outlines(ROBOTO, "\u{1F600}", &st()).is_err(), "nothing drawable");
    }

    #[test]
    fn finer_tolerance_gives_more_points_and_the_same_size() {
        let coarse = run("O", &TextStyle { tolerance_mm: 0.5, ..st() });
        let fine = run("O", &TextStyle { tolerance_mm: 0.005, ..st() });
        let n = |t: &TextOutlines| t.glyphs[0].iter().map(|r| r.pts.len()).sum::<usize>();
        assert!(n(&fine) > n(&coarse) * 2, "{} vs {}", n(&fine), n(&coarse));
        assert_abs_diff_eq!(fine.width_mm, coarse.width_mm, epsilon = 0.3);
    }

    #[test]
    fn spaces_tabs_and_blank_lines_take_room_but_draw_nothing() {
        let tight = run("AB", &st()).width_mm;
        assert!(run("A B", &st()).width_mm > tight + 1.0);
        assert!(run("A\tB", &st()).width_mm > run("A B", &st()).width_mm, "a tab is four spaces");
        assert_eq!(run("A\n\nB", &st()).glyphs.len(), 2);
        assert!(run("A\n\nB", &st()).height_mm > run("A\nB", &st()).height_mm);
    }

    #[test]
    fn bad_input_is_a_clear_error() {
        for (label, r) in [
            ("empty", text_to_outlines(ROBOTO, "", &st())),
            ("only spaces", text_to_outlines(ROBOTO, "   \n ", &st())),
            ("zero size", text_to_outlines(ROBOTO, "A", &TextStyle { size_mm: 0.0, ..st() })),
            ("NaN size", text_to_outlines(ROBOTO, "A", &TextStyle { size_mm: f64::NAN, ..st() })),
            ("not a font", text_to_outlines(b"definitely not a font", "A", &st())),
            ("too long", text_to_outlines(ROBOTO, &"A".repeat(MAX_CHARS + 1), &st())),
        ] {
            assert!(matches!(r, Err(EngineError::InvalidInput(_))), "{label}: {r:?}");
        }
    }
}
