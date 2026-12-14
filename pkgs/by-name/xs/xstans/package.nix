# xstans: modular, Linux-first display server hard-forked from XLibre
# (https://github.com/lukskrp/xstans).
#
# Coexists side-by-side with xlibre-xserver (-Dxorg_compat_symlink=false):
# installs bin/xstans, bin/xstans-headless, bin/xstans-ctl, bin/xstans-starah-bridge,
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
  version = "0.5.0";

  outputs = [
    "out"
    "dev"
  ];

  src = fetchFromGitHub {
    owner = "lukskrp";
    repo = "xstans";
    rev = "5184e5d4f710ded264780c5fd3efe9b1b0012d94";
    hash = "sha256-UYEm4Ai1prv23KNKER5buwyndxfWD0IcjXG9oMqmQxc=";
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
    "-Dnamespace=true"
    "-Dcap_rust=true"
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
