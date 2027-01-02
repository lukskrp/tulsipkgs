{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  wrapGAppsHook3,
  gtkmm3,
  mpv-unwrapped,
  libepoxy,
  libx11,
  xvfb-run,
  mesa,
  dbus,
  unstableGitUpdater,
}:

stdenv.mkDerivation {
  pname = "lunduke-video";
  version = "1.1.0-unstable-2026-12-12";

  src = fetchFromGitHub {
    owner = "BryanLunduke";
    repo = "LundukeVideo";
    rev = "78c43be932c9016384fe9572db7690ddc0fdb598";
    hash = "sha256-QEkcGl6zEfbjzcRSzlEX9rmhzrXBcuVryA2hvKhipUk=";
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    wrapGAppsHook3
  ];

  buildInputs = [
    gtkmm3
    mpv-unwrapped
    libepoxy
    libx11
  ];

  # Some tests start mpv and draw with OpenGL on an X display: Xvfb, with Mesa's
  # software renderer (the sandbox has no GPU and no /run/opengl-driver).
  doCheck = true;
  nativeCheckInputs = [
    xvfb-run
    dbus
  ];
  checkPhase = ''
    runHook preCheck
    export HOME=$TMPDIR
    export LD_LIBRARY_PATH=${lib.getLib mesa}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
    export LIBGL_DRIVERS_PATH=${lib.getLib mesa}/lib/dri __GLX_VENDOR_LIBRARY_NAME=mesa
    export __EGL_VENDOR_LIBRARY_DIRS=${lib.getLib mesa}/share/glvnd/egl_vendor.d LIBGL_ALWAYS_SOFTWARE=1
    # A second launch hands its file to the open window over D-Bus (GApplication).
    dbus-run-session --config-file=${dbus}/share/dbus-1/session.conf \
      xvfb-run -s '-screen 0 1280x720x24' meson test --print-errorlogs
    runHook postCheck
  '';

  # Upstream supports X11 only (libmpv draws through GLX into a GtkGLArea).

  passthru.updateScript = unstableGitUpdater { };

  meta = {
    description = "Simple video and music player with CRT and VHS effects (GTK 3 and libmpv, no Qt)";
    homepage = "https://github.com/BryanLunduke/LundukeVideo";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "lunduke-video";
  };
}
