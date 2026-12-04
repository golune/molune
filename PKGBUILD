pkgname=molune-git
pkgver=26.9.1.r0
pkgrel=1
pkgdesc='Terminal file manager with pinned Places, an icon grid, and Neovim integration'
arch=('x86_64' 'aarch64')
url='https://github.com/golune/molune'
license=('MIT')
depends=('glibc' 'gcc-libs' 'file')
makedepends=('cargo' 'git' 'pkgconf' 'imagemagick')
optdepends=(
  'wl-clipboard: paste desktop clipboard images on Wayland'
  'xclip: paste desktop clipboard images on X11'
  'udisks2: mount and unmount removable volumes'
  '7zip: create and extract ZIP archives, including password-protected archives'
  'libarchive: create and extract plain ZIP archives and extract tarballs'
  'tar: create .tar.gz archives'
  'tmux: open a second Molune pane in split view'
  'ffmpeg: video previews'
  'poppler: PDF previews'
  'imagemagick: additional image formats'
  'noto-fonts-emoji: emoji filenames'
  'fd: search by filename'
  'ripgrep: search file contents'
  'fzf: optional fuzzy ranking for Shift+F and interactive jumps'
  'zoxide: jump to frequently visited folders'
)
provides=('molune')
conflicts=('molune')
options=('!lto')
source=('molune::git+https://github.com/golune/molune.git#branch=molune')
sha256sums=('SKIP')

pkgver() {
  cd molune
  local version
  version=$(sed -nE 's/^version[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' Cargo.toml | head -n1)
  printf '%s.r%s.g%s\n' "$version" "$(git rev-list --count HEAD)" "$(git rev-parse --short HEAD)"
}

prepare() {
  cd molune
  cargo fetch --locked
}

build() {
  cd molune
  cargo build --frozen --release -p yazi-fm -p yazi-cli --bin molune --bin mo
}

package() {
  cd molune
  install -Dm755 target/release/{molune,mo} -t "$pkgdir/usr/bin"
  install -Dm644 LICENSE -t "$pkgdir/usr/share/licenses/$pkgname"
  install -Dm644 assets/molune.desktop "$pkgdir/usr/share/applications/molune.desktop"
  local icons="$pkgdir/usr/share/icons/hicolor/512x512/apps"
  install -dm755 "$icons"
  magick assets/molune.png -resize 512x512 -background none -gravity center -extent 512x512 "$icons/molune.png"
  local cmd
  for cmd in molune mo; do
    install -Dm644 "assets/completions/$cmd.bash" "$pkgdir/usr/share/bash-completion/completions/$cmd"
    install -Dm644 "assets/completions/$cmd.fish" -t "$pkgdir/usr/share/fish/vendor_completions.d"
    install -Dm644 "assets/completions/_$cmd" -t "$pkgdir/usr/share/zsh/site-functions"
  done
}
