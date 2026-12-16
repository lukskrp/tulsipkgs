# xstans: modular, Linux-first display server hard-forked from XLibre
# (https://github.com/lukskrp/xstans).
#
# Coexists side-by-side with xlibre-xserver (-Dxorg_compat_symlink=false):
# installs bin/xstans, bin/xstans-headless, bin/xstans-ctl, bin/xstans-screencast,
# bin/xstans-starah-bridge, share/xdg-desktop-portal/portals/xstans.portal,
# include/xstans/*.h, lib/pkgconfig/xstans.pc, and xstans-namespaced manpages.
{
  lib,
  stdenv,
  fetchFromGitHub,

  # build system
  meson,
  ninja,
  pkg-config,
  gawk,
  python3,
  rustc,
  cargo,

  # deps
  dbus,
  font-util,
  libbsd,
  libdisplay-info,
  libdrm,
  libepoxy,
  libgbm,
  libGL,
  libGLU,
  libinput,
  libpciaccess,
  libtirpc,
  libunwind,
  libx11,
  libxau,
  libxcb,
  libxcb-image,
  libxcb-keysyms,
  libxcb-render-util,
  libxcb-util,
  libxcb-wm,
  libxcvt,
  libxext,
  libxfixes,
  libxfont_2,
  libxkbfile,
  libxshmfence,
  mesa-gl-headers,
  openssl,
  pipewire,
  pixman,
  systemdLibs,
  udev,
  xkbcomp,
  xkeyboard-config,
  xorgproto,
  xtrans,
  zlib,

  testers,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "xstans";
  version = "1.0.1";

  outputs = [
    "out"
    "dev"
  ];

  src = fetchFromGitHub {
    owner = "lukskrp";
    repo = "xstans";
    rev = "b113e79f32fd55daa8ae5aed43f16a1ae15248b5";
    hash = "sha256-3VjUDWJ9p5Wctjp5SKiU+D5t68NMLg0QxHBF7RM7gUo=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    gawk
    python3
    rustc
    cargo
  ];

  buildInputs = [
    dbus
    font-util
    libbsd
    libdisplay-info
    libdrm
    libepoxy
    libgbm
    libGL
    libGLU
    libinput
    libpciaccess
    libtirpc
    libunwind
    libx11
    libxau
    libxcb
    libxcb-image
    libxcb-keysyms
    libxcb-render-util
    libxcb-util
    libxcb-wm
    libxcvt
    libxext
    libxfixes
    libxfont_2
    libxkbfile
    libxshmfence
    mesa-gl-headers
    openssl
    pipewire
    pixman
    python3
    systemdLibs
    udev
    xorgproto
    xtrans
    zlib
  ];

  mesonFlags = [
    "-Dxorg=true"
    "-Dxvfb=true"
    "-Dglamor=true"
    "-Dgbm=true"
    "-Ddrm=true"
    "-Ddri3=true"
    "-Dcap_rust=true"
    "-Dscreencast=true"
    "-Dxorg_compat_symlink=false"

    "-Dlog_dir=/var/log"
    "-Ddefault_font_path="

    "-Dxkb_bin_dir=${xkbcomp}/bin"
    "-Dxkb_dir=${xkeyboard-config}/share/X11/xkb"
    "-Dxkb_output_dir=${placeholder "out"}/share/X11/xkb/compiled"

    "-Dsystemd_logind=true"
    "-Dseatd_libseat=false"
    "-Ddocs=false"
    "-Ddevel-docs=false"
    "-Dtests=false"
  ];

  passthru = {
    tests.pkg-config = testers.testMetaPkgConfig finalAttrs.finalPackage;
  };

  __structuredAttrs = true;

  meta = {
    description = "xstans modular Linux display server (DRM/KMS + GBM/EGL + XSTANS-DISPLAY + XSTANS-CAP)";
    homepage = "https://github.com/lukskrp/xstans";
    license = with lib.licenses; [
      mit
      x11
    ];
    platforms = lib.platforms.linux;
    mainProgram = "xstans";
    pkgConfigModules = [ "xstans" ];
  };
})
