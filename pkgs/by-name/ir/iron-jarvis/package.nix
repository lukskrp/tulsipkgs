{
  lib,
  stdenv,
  python3Packages,
  fetchFromGitHub,
  fetchPnpmDeps,
  nodejs,
  pnpm,
  pnpmConfigHook,
  makeWrapper,
  xdg-utils,
  curl,
  runCommand,
  nix-update-script,
}:

let
  version = "1.635.0";

  src = fetchFromGitHub {
    owner = "RealDealCPA-VR";
    repo = "Iron-Jarvis";
    tag = "v${version}";
    hash = "sha256-JekBHWRxa7X+c9gyU64ZvqdOw4G2oTriM56AsAT76CI=";
  };

  # The Next.js dashboard, as its standalone server (.next/standalone/server.js)
  # with the client chunks beside it (dashboard/STANDALONE.md).
  dashboard = stdenv.mkDerivation (finalAttrs: {
    pname = "iron-jarvis-dashboard";
    inherit version src;
    sourceRoot = "${src.name}/dashboard";

    nativeBuildInputs = [
      nodejs
      pnpm
      pnpmConfigHook
    ];

    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs) pname version src sourceRoot;
      inherit pnpm;
      fetcherVersion = 4;
      hash = "sha256-hr0xm6r6MxbCNZCijR58ilguFtmn5Cg2J/uugLmKlKw=";
    };

    env.NEXT_TELEMETRY_DISABLED = "1";

    buildPhase = ''
      runHook preBuild
      pnpm build
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      cp -r .next/standalone $out
      mkdir -p $out/.next
      cp -r .next/static $out/.next/static
      if [ -d public ]; then cp -r public $out/public; fi
      runHook postInstall
    '';
  });

  # The Chrome/Edge browser add-on (the Browser Bridge), loaded unpacked.
  addon = stdenv.mkDerivation (finalAttrs: {
    pname = "iron-jarvis-browser-addon";
    inherit version src;
    sourceRoot = "${src.name}/extensions/chrome";

    nativeBuildInputs = [
      nodejs
      pnpm
      pnpmConfigHook
    ];

    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs) pname version src sourceRoot;
      inherit pnpm;
      fetcherVersion = 4;
      hash = "sha256-k4w5kGIGddmXoc+vQ3kAGS8OCJJwljfyCd6wTTmes1M=";
    };

    buildPhase = ''
      runHook preBuild
      pnpm run build
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r manifest.json README.md dist $out/
      for d in icons assets; do if [ -d "$d" ]; then cp -r "$d" $out/; fi; done
      runHook postInstall
    '';
  });
in
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "iron-jarvis";
  inherit version src;
  pyproject = true;

  build-system = [ python3Packages.hatchling ];

  # Upstream's lower bounds are from its own lock; tulsipkgs' newer releases work.
  pythonRelaxDeps = true;

  dependencies =
    with python3Packages;
    [
      fastapi
      starlette
      uvicorn
      pydantic
      sqlmodel
      sqlalchemy
      typer
      httpx
      anthropic
      tomli-w
      cryptography
      rich
      psutil
      numpy
      apscheduler
      docker
      pypdf
      python-docx
      openpyxl
      fpdf2
      python-pptx
      pillow
      playwright
      paramiko
      markitdown
      mammoth
      pikepdf
      pdf-inspector
      xlrd
    ]
    ++ uvicorn.optional-dependencies.standard
    ++ markitdown.optional-dependencies.pdf;

  nativeBuildInputs = [ makeWrapper ];

  # The test suite is large and needs the network and a desktop; the import check
  # and passthru.tests.health cover the package.
  doCheck = false;
  pythonImportsCheck = [ "iron_jarvis" ];

  # `iron-jarvis`: the daemon (127.0.0.1:8787) and the dashboard (localhost:3000)
  # together, with one state home for every project (IRONJARVIS_HOME), in the
  # folder it was started in. Upstream's `ironjarvis up` expects a source checkout
  # with pnpm; this runs the prebuilt standalone dashboard with Node instead.
  postInstall = ''
    mkdir -p $out/share/iron-jarvis
    ln -s ${dashboard} $out/share/iron-jarvis/dashboard
    ln -s ${addon} $out/share/iron-jarvis/browser-addon
    cat > $out/bin/iron-jarvis <<EOF
    #!${stdenv.shell}
    set -eu
    export IRONJARVIS_HOME="\''${IRONJARVIS_HOME:-\''${XDG_DATA_HOME:-\$HOME/.local/share}/iron-jarvis}"
    mkdir -p "\$IRONJARVIS_HOME"
    port="\''${IJ_DASHBOARD_PORT:-3000}"
    PORT="\$port" HOSTNAME=127.0.0.1 ${lib.getExe nodejs} $out/share/iron-jarvis/dashboard/server.js \\
      >"\$IRONJARVIS_HOME/dashboard.log" 2>&1 &
    dashboard=\$!
    trap 'kill \$dashboard 2>/dev/null || true' EXIT INT TERM
    echo "Iron Jarvis: open http://localhost:\$port in your browser."
    echo "Its browser add-on (Chromium, Chrome, Edge: Load unpacked): $out/share/iron-jarvis/browser-addon"
    ${xdg-utils}/bin/xdg-open "http://localhost:\$port" >/dev/null 2>&1 || true
    $out/bin/ironjarvis serve --root "\$PWD" "\$@"
    EOF
    chmod +x $out/bin/iron-jarvis
  '';

  passthru = {
    inherit dashboard addon;
    # TulsiOS' weekly upkeep (ci/tulsi/engines.txt): the release, then the dashboard's
    # and the add-on's pnpm dependencies (each with its own hash), then tests.smoke.
    updateScript = nix-update-script {
      extraArgs = [
        "--subpackage"
        "dashboard"
        "--subpackage"
        "addon"
      ];
    };
    tests.smoke = finalAttrs.finalPackage.tests.health;
    # The daemon starts and answers /health with its version.
    tests.health =
      runCommand "iron-jarvis-health"
        {
          nativeBuildInputs = [
            finalAttrs.finalPackage
            curl
          ];
        }
        ''
          export HOME=$TMPDIR IRONJARVIS_HOME=$TMPDIR/home
          mkdir -p $TMPDIR/project && cd $TMPDIR/project
          ironjarvis serve --port 18787 > $TMPDIR/serve.log 2>&1 &
          for _ in $(seq 120); do
            if curl -sf http://127.0.0.1:18787/health > $TMPDIR/health.json; then break; fi
            sleep 1
          done
          cat $TMPDIR/health.json || { cat $TMPDIR/serve.log; exit 1; }
          grep -q '"ok"' $TMPDIR/health.json
          kill %1 || true
          touch $out
        '';
  };

  meta = {
    description = "Local-first AI control plane: coding agents, browser workflows, MCP tools, memory and automations in one dashboard";
    homepage = "https://github.com/RealDealCPA-VR/Iron-Jarvis";
    # Apache 2.0 with the Commons Clause: source-available, no selling or paid hosting.
    license = {
      shortName = "apache-2.0-commons-clause";
      fullName = "Apache License 2.0 with the Commons Clause";
      url = "https://github.com/RealDealCPA-VR/Iron-Jarvis/blob/v${version}/LICENSE";
      free = false;
      redistributable = true;
    };
    mainProgram = "iron-jarvis";
    platforms = lib.platforms.linux;
    maintainers = [ ];
  };
})
