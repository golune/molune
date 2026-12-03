use ratatui_core::{buffer::Buffer, layout::{Constraint, Layout, Margin, Position, Rect}, style::Modifier, text::Span, widgets::Widget};
use ratatui_widgets::paragraph::Paragraph;
use yazi_config::THEME;

pub(crate) struct Buttons(pub(crate) Option<bool>);

impl Buttons {
	fn areas(row: Rect) -> [Rect; 2] {
		Layout::horizontal([Constraint::Fill(1), Constraint::Fill(1)]).areas(row)
	}

	pub(crate) fn hit(area: Rect, point: Position) -> Option<bool> {
		let inner = area.inner(Margin::new(0, 1));
		if inner.is_empty() {
			return None;
		}

		let row = Rect { y: inner.bottom() - 1, height: 1, ..inner };
		Self::areas(row).into_iter().position(|area| area.contains(point)).map(|i| i == 0)
	}
}

impl Widget for Buttons {
	fn render(self, area: Rect, buf: &mut Buffer) {
		let labels = THEME.confirm.btn_labels.load();
		let styles = [THEME.confirm.btn_yes.get(), THEME.confirm.btn_no.get()];

		for (i, area) in Self::areas(area).into_iter().enumerate() {
			let mut style = styles[i].0;
			if self.0 == Some(i == 0) {
				style = style.add_modifier(Modifier::REVERSED);
			}
			Paragraph::new(Span::raw(&labels[i]).style(style)).centered().render(area, buf);
		}
	}
}
