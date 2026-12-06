# What tulsipkgs builds and distributes (CI: .github/workflows/tulsi-build.yml).
#
#   nix-build pkgs/top-level/tulsi-release.nix -A built     # what TulsiOS changes
#   nix-build pkgs/top-level/tulsi-release.nix -A curated   # TulsiOS's app suite
#
# `built` is pushed to https://cache.skarptech.org/tulsi. `curated` must not
# depend on anything in `built`: CI fails if a curated package would have to be
# rebuilt because of a TulsiOS change, since that means the fork diverged
# somewhere expensive. (Packages upstream simply has not cached are listed,
# not failed.)
{
  nixpkgs ? ../..,
  system ? builtins.currentSystem,
}:

let
  pkgs = import nixpkgs { inherit system; };
  inherit (pkgs) lib;
in
{
  built = {
    # Ocimum Desktop and the Cinnamon 6.8 suite it needs (nixpkgs ships 6.6)
    inherit (pkgs)
      cinnamon
      cinnamon-gsettings-overrides
      cinnamon-screensaver
      muffin
      cinnamon-desktop
      cinnamon-menus
      cinnamon-session
      cinnamon-settings-daemon
      cinnamon-control-center
      cinnamon-translations
      nemo
      xapp
      xdg-desktop-portal-xapp
      ;
    # The XApps Ocimum Desktop ships, built against the xapp above, so neither
    # cache.nixos.org nor anything else has them: Linux Mint 27's (Clockenstein,
    # Velocitty, Unfold, Superlight, Xepub; TulsiOS ADR 0068) and the older ones.
    inherit (pkgs)
      clockenstein
      velocitty
      unfold
      superlight
      xepub
      xreader
      xviewer
      pix
      xed-editor
      bulky
      warpinator
      ;
    # GTK3-O and its ABI guard
    inherit (pkgs) gtk3-o;
    gtk3-o-abi = pkgs.gtk3-o.abiCheck;
    # OTK, the ABI-breaking toolkit that installs alongside GTK 3
    inherit (pkgs) otk;
    # XLibre, the X server (pkgs/top-level/tulsi-overrides.nix), with XLibre's driver
    # forks and what is built against it
    inherit (pkgs) xorg-server xinit;
    # fastfetch with TulsiOS's logo built in (fastfetch-unwrapped's postPatch)
    inherit (pkgs) fastfetch;
  }
  # Fast-tracked AI agent CLIs (ci/tulsi/agents.txt, tulsi-agents.yml). While a version
  # is ahead of nixpkgs it is built here; otherwise it is substituted from
  # cache.nixos.org, and Attic does not store it again.
  // lib.genAttrs (lib.filter (l: l != "" && !lib.hasPrefix "#" l) (
    lib.splitString "\n" (builtins.readFile ../../ci/tulsi/agents.txt)
  )) (n: pkgs.${n})
  // lib.filterAttrs (
    # drivers nixpkgs does not build on this platform or that are unfree
    _: drv: (builtins.tryEval drv.drvPath).success
  ) (lib.genAttrs (lib.attrNames (import ../by-name/xl/xlibre-xserver/drivers.nix)) (n: pkgs.${n}));

  curated = lib.recurseIntoAttrs {
    # Parts of the Cinnamon desktop taken unchanged from upstream
    inherit (pkgs)
      cjs
      mint-themes
      mint-y-icons
      ;
    # TulsiOS's opinionated app suite
    inherit (pkgs)
      firefox
      thunderbird
      libreoffice
      gimp
      vlc
      git
      htop
      ;
  };
}
