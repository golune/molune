extern crate self as yazi_fs;

yazi_macro::mod_pub!(stat casefold copier remover file files mounts mover path engine identity scanner trash op splatter symlinker);

yazi_macro::mod_flat!(auth cwd entries filter fns hash normalizer sorter sorting stage url xdg);

#[cfg(target_os = "linux")]
yazi_macro::mod_flat!(rename_undo);

pub fn init() {
	CWD.init(<_>::default());

	Xdg::load();
}
