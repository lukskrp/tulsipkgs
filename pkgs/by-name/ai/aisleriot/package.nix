{
  stdenv,
  lib,
  fetchurl,
  pkg-config,
  itstool,
  gtk3,
  wrapGAppsHook3,
  meson,
  librsvg,
  libxml2,
  desktop-file-utils,
  guile,
  libcanberra-gtk3,
  ninja,
  yelp-tools,
  gnome,
  removeReferencesTo,
}:

let
  # TulsiOS: libguile keeps gcc's include directory as a string (build info), which
  # makes the whole compiler (~280 MB) part of AisleRiot's closure. Nothing uses it
  # at run time, so AisleRiot's own Guile drops it; the system's Guile is untouched.
  guileNoCC = guile.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ removeReferencesTo ];
    postFixup = (old.postFixup or "") + ''
      find $out/lib -type f -name '*.so*' -exec remove-references-to -t ${stdenv.cc.cc} {} +
    '';
    disallowedReferences = (old.disallowedReferences or [ ]) ++ [ stdenv.cc.cc ];
  });
in
stdenv.mkDerivation (finalAttrs: {
  pname = "aisleriot";
  version = "3.22.35";

  src = fetchurl {
    url = "mirror://gnome/sources/aisleriot/${lib.versions.majorMinor finalAttrs.version}/aisleriot-${finalAttrs.version}.tar.xz";
    hash = "sha256-AeYEzXAJo2wMXxVCSpBORvg2LDBrpfa8cfrIpedGO/A=";
  };

  nativeBuildInputs = [
    wrapGAppsHook3
    meson
    ninja
    pkg-config
    itstool
    libxml2
    desktop-file-utils
    yelp-tools
  ];

  buildInputs = [
    gtk3
    librsvg
    guileNoCC
    libcanberra-gtk3
  ];

  prePatch = ''
    patchShebangs cards/meson_svgz.sh
    patchShebangs data/meson_desktopfile.py
    patchShebangs data/icons/meson_updateiconcache.py
    patchShebangs src/lib/meson_compileschemas.py
  '';

  mesonFlags = [ "-Dtheme_kde=false" ];

  disallowedReferences = [ stdenv.cc.cc ];

  passthru = {
    updateScript = gnome.updateScript {
      packageName = "aisleriot";
    };
  };

  meta = {
    homepage = "https://gitlab.gnome.org/GNOME/aisleriot";
    description = "Collection of patience games written in guile scheme";
    mainProgram = "sol";
    teams = [ lib.teams.gnome ];
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
  };
})
