//! `{"open":path}` decodes the first frame once and returns an `image` event
//! with oriented dimensions and real-pixel swatches. `{x,y,size,id}` asks for
//! one `sample`; the id lets a click keep its slot even while the mouse moves.
use crate::protocol::{emit, error, hello, read_commands};
use image::{DynamicImage, ImageDecoder, ImageReader, RgbaImage};
use serde::Deserialize;
use serde_json::{json, Value};
use std::{collections::BTreeMap, path::PathBuf, process::ExitCode};

#[derive(Deserialize)]
#[serde(untagged)]
enum Request {
    Open { open: PathBuf },
    Pick { x: u32, y: u32, size: u32, id: u64 },
}

fn decode(path: PathBuf) -> Result<RgbaImage, Box<dyn std::error::Error>> {
    let mut decoder = ImageReader::open(path)?
        .with_guessed_format()?
        .into_decoder()?;
    let (w, h) = decoder.dimensions();
    if w == 0 || h == 0 || u64::from(w) * u64::from(h) > 64_000_000 {
        return Err("Pick an image of up to 64 megapixels".into());
    }
    let orientation = decoder.orientation()?;
    let mut image = DynamicImage::from_decoder(decoder)?;
    image.apply_orientation(orientation);
    Ok(image.into_rgba8())
}

fn hex([r, g, b, _]: [u8; 4]) -> String {
    format!("#{r:02x}{g:02x}{b:02x}")
}

fn sample(im: &RgbaImage, x: u32, y: u32, size: u32) -> Option<[u8; 4]> {
    if x >= im.width() || y >= im.height() || !matches!(size, 1 | 5) {
        return None;
    }
    if size == 1 {
        return Some(im.get_pixel(x, y).0);
    }
    // No invented black at the border, and no RGB from fully transparent pixels.
    let mut channels = [[0; 25]; 4];
    let mut n = 0;
    for j in y.saturating_sub(2)..(y + 3).min(im.height()) {
        for i in x.saturating_sub(2)..(x + 3).min(im.width()) {
            let pixel = im.get_pixel(i, j).0;
            if pixel[3] != 0 {
                for (channel, v) in channels.iter_mut().zip(pixel) {
                    channel[n] = v;
                }
                n += 1;
            }
        }
    }
    Some(channels.map(|mut c| {
        c[..n].sort_unstable();
        c[n / 2]
    }))
}

type Lab = [f64; 3];

// sRGB -> OKLab. Distances include lightness, so both a shadow and a
// highlight of the same hue can earn a place on the tray.
fn lab(rgb: [u8; 4]) -> Lab {
    let linear = |c: u8| {
        let v = f64::from(c) / 255.;
        if v <= 0.04045 {
            v / 12.92
        } else {
            ((v + 0.055) / 1.055).powf(2.4)
        }
    };
    let (r, g, b) = (linear(rgb[0]), linear(rgb[1]), linear(rgb[2]));
    let l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b).cbrt();
    let m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b).cbrt();
    let s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b).cbrt();
    [
        0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s,
    ]
}

fn distance(a: Lab, b: Lab) -> f64 {
    ((a[0] - b[0]).powi(2) + (a[1] - b[1]).powi(2) + (a[2] - b[2]).powi(2)).sqrt()
}

fn swatches(im: &RgbaImage) -> Vec<String> {
    let (w, h) = im.dimensions();
    let scale = (512. / f64::from(w.max(h))).min(1.);
    let cols = (f64::from(w) * scale).round().max(1.) as u32;
    let rows = (f64::from(h) * scale).round().max(1.) as u32;
    let mut bins = BTreeMap::new();
    let mut total = 0;
    for y in 0..rows {
        for x in 0..cols {
            let mid = |i: u32, dim: u32, n: u32| {
                ((i as u64 * 2 + 1) * dim as u64 / (n as u64 * 2)) as u32
            };
            let rgb = im.get_pixel(mid(x, w, cols), mid(y, h, rows)).0;
            if rgb[3] != 255 {
                continue;
            }
            let pt = lab(rgb);
            bins.entry(pt.map(|v| (v / 0.04).round() as i16))
                .or_insert_with(Vec::new)
                .push((pt, rgb));
            total += 1;
        }
    }
    // Keep a real pixel nearest each bin's mean. Ignore tiny JPEG speckles.
    let mut candidates = Vec::new();
    for bin in bins.values().filter(|b| b.len() * 2500 >= total) {
        let mean =
            std::array::from_fn(|i| bin.iter().map(|(p, _)| p[i]).sum::<f64>() / bin.len() as f64);
        let &(pt, rgb) = bin
            .iter()
            .min_by(|a, b| distance(a.0, mean).total_cmp(&distance(b.0, mean)))
            .unwrap();
        candidates.push((pt, rgb, bin.len(), f64::INFINITY));
    }
    let population = candidates.iter().map(|c| c.2).sum::<usize>() as f64;
    let mut tray = Vec::new();
    // Start with area, then favour variety, intensity and log area. The log
    // lets a tiny coloured detail compete with a large quiet background.
    while tray.len() < 8 && !candidates.is_empty() {
        let score = |(pt, _, n, d): &(Lab, [u8; 4], usize, f64)| {
            if tray.is_empty() {
                *n as f64
            } else {
                d * (0.05 + pt[1].hypot(pt[2])) * (10000. * *n as f64 / population).ln_1p()
            }
        };
        let (k, _) = candidates
            .iter()
            .enumerate()
            .max_by(|(_, a), (_, b)| score(a).total_cmp(&score(b)))
            .unwrap();
        let (picked, rgb, _, _) = candidates.swap_remove(k);
        tray.push(hex(rgb));
        for (pt, _, _, d) in &mut candidates {
            *d = d.min(distance(*pt, picked));
        }
    }
    tray
}

pub fn run() -> ExitCode {
    hello("wallpaper");
    let mut image = None;
    read_commands(|command: Value| match serde_json::from_value(command) {
        Ok(Request::Open { open }) => {
            image = None;
            match decode(open) {
                Ok(im) => {
                    emit(
                        json!({"event":"image", "width":im.width(), "height":im.height(), "swatches":swatches(&im)}),
                    );
                    image = Some(im);
                }
                Err(err) => error(err),
            }
        }
        Ok(Request::Pick { x, y, size, id }) => {
            match image.as_ref().and_then(|im| sample(im, x, y, size)) {
                Some(c) => emit(json!({"event":"sample", "id":id, "x":x, "y":y, "size":size,
                                   "hex":if c[3] == 0 {String::new()} else {hex(c)}, "alpha":c[3]})),
                None => error("Pick a pixel inside the image"),
            }
        }
        Err(_) => error("Expected a wallpaper path or pixel coordinates"),
    });
    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::Rgba;

    #[test]
    fn visible_detail_survives_a_flat_field() {
        let mut im = RgbaImage::from_pixel(100, 100, Rgba([20, 40, 90, 255]));
        assert_eq!(swatches(&im), ["#14285a"]);
        for x in 0..6 {
            im.put_pixel(x, 0, Rgba([235, 30, 45, 255]));
        }
        im.put_pixel(3, 3, Rgba([0, 255, 0, 255]));
        assert_eq!(swatches(&im), ["#14285a", "#eb1e2d"]);
    }

    #[test]
    fn median_clips_to_image_and_ignores_hidden_pixels() {
        let mut im = RgbaImage::new(2, 3);
        assert!(swatches(&im).is_empty());
        for y in 0..3 {
            im.put_pixel(0, y, Rgba([20 + y as u8, 0, 0, 255]));
        }
        assert_eq!(sample(&im, 0, 0, 1), Some([20, 0, 0, 255]));
        assert_eq!(sample(&im, 0, 0, 5), Some([21, 0, 0, 255]));
        assert_eq!(sample(&im, 2, 0, 1), None);
    }
}
