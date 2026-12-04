use std::{path::{Path, PathBuf}, sync::LazyLock};

use anyhow::Result;
use image::{DynamicImage, ImageDecoder, ImageReader, Limits, codecs::{jpeg::JpegEncoder, png::PngEncoder}, imageops::FilterType, metadata::Orientation};
use ratatui_core::layout::Rect;
use tokio::sync::Semaphore;
use yazi_config::YAZI;
use yazi_emulator::Dimension;
use yazi_fs::engine::{Engine, local::Local};

use crate::Icc;

static DECODERS: LazyLock<Semaphore> =
	LazyLock::new(|| Semaphore::new(YAZI.preview.image_workers.get().into()));

pub struct Image;

impl Image {
	pub async fn precache(src: PathBuf, cache: &Path) -> Result<()> {
		let permit = DECODERS.acquire().await?;
		let buf = tokio::task::spawn_blocking(move || {
			let _permit = permit;
			let img = Self::decode_from(src, (YAZI.preview.max_width, YAZI.preview.max_height))?;

			let mut buf = Vec::new();
			if img.has_alpha() {
				let encoder = PngEncoder::new(&mut buf);
				img.write_with_encoder(encoder)?;
			} else {
				let encoder = JpegEncoder::new_with_quality(&mut buf, YAZI.preview.image_quality);
				img.write_with_encoder(encoder)?;
			}

			Ok::<_, anyhow::Error>(buf)
		})
		.await??;

		Ok(Local::regular(&cache).write(buf).await?)
	}

	pub(super) async fn downscale(path: PathBuf, rect: Rect) -> Result<DynamicImage> {
		let permit = DECODERS.acquire().await?;
		let bounds = Self::max_pixel(rect);
		Ok(
			tokio::task::spawn_blocking(move || {
				let _permit = permit;
				Self::decode_from(path, bounds)
			})
			.await??,
		)
	}

	fn max_pixel(rect: Rect) -> (u16, u16) {
		Dimension::cell_size()
			.map(|(cw, ch)| {
				let (w, h) = ((rect.width as f64 * cw) as u16, (rect.height as f64 * ch) as u16);
				(w.min(YAZI.preview.max_width), h.min(YAZI.preview.max_height))
			})
			.unwrap_or((YAZI.preview.max_width, YAZI.preview.max_height))
	}

	pub(super) fn pixel_area(size: (u32, u32), rect: Rect) -> Rect {
		Dimension::cell_size()
			.map(|(cw, ch)| Rect {
				x:      rect.x,
				y:      rect.y,
				width:  (size.0 as f64 / cw).ceil() as u16,
				height: (size.1 as f64 / ch).ceil() as u16,
			})
			.unwrap_or(rect)
	}

	fn filter() -> FilterType {
		match YAZI.preview.image_filter.as_str() {
			"nearest" => FilterType::Nearest,
			"catmull-rom" => FilterType::CatmullRom,
			"gaussian" => FilterType::Gaussian,
			"lanczos3" => FilterType::Lanczos3,
			_ => FilterType::Triangle,
		}
	}

	fn decode_from(path: PathBuf, bounds: (u16, u16)) -> Result<DynamicImage> {
		let mut limits = Limits::no_limits();
		if YAZI.tasks.image_alloc > 0 {
			limits.max_alloc = Some(YAZI.tasks.image_alloc as u64);
		}
		if YAZI.tasks.image_bound[0] > 0 {
			limits.max_image_width = Some(YAZI.tasks.image_bound[0] as u32);
		}
		if YAZI.tasks.image_bound[1] > 0 {
			limits.max_image_height = Some(YAZI.tasks.image_bound[1] as u32);
		}

		let mut reader = ImageReader::open(path)?;
		reader.limits(limits);
		let mut decoder = reader.with_guessed_format()?.into_decoder()?;
		let orientation = decoder.orientation().unwrap_or(Orientation::NoTransforms);
		let mut image = Icc::transform(decoder)?;
		let (w, h) = Self::flip_size(orientation, bounds);

		if image.width() > w || image.height() > h {
			image = image.resize(w, h, Self::filter());
		}
		if orientation != Orientation::NoTransforms {
			image.apply_orientation(orientation);
		}
		Ok(image)
	}

	fn flip_size(orientation: Orientation, (w, h): (u16, u16)) -> (u32, u32) {
		use image::metadata::Orientation::{Rotate90, Rotate90FlipH, Rotate270, Rotate270FlipH};
		match orientation {
			Rotate90 | Rotate270 | Rotate90FlipH | Rotate270FlipH => (h as u32, w as u32),
			_ => (w as u32, h as u32),
		}
	}
}
