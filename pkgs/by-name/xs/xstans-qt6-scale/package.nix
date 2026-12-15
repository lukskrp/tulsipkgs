{
  lib,
  stdenv,
  cmake,
  ninja,
  pkg-config,
  qt6,
  libxcb,
}:

stdenv.mkDerivation {
  pname = "xstans-qt6-scale";
  version = "0.9.0";

  src = ./.;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
  ];

  buildInputs = [
    qt6.qtbase
    libxcb
  ];

  dontWrapQtApps = true;

  meta = {
    description = "Zero-rebuild Qt 6 QGenericPlugin bridging XSTANS-DISPLAY 1/120 fractional scaling";
    license = lib.licenses.lgpl21Plus;
    platforms = lib.platforms.linux;
  };
}
