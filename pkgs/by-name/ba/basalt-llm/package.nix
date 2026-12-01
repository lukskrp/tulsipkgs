{
  lib,
  fetchFromGitHub,
  cmake,
  ninja,
  python3,
  cudaPackages_13_0,
  autoAddDriverRunpath,
  ffmpeg,
  nix-update-script,
  runCommand,
  # Every model by default; a list of ids (such as [ "qwen4exp" ]) builds fewer, faster.
  models ? [ "all" ],
}:

let
  # Basalt's release archives are built with CUDA 13.0, and its parent Strata notes that
  # 13.2.x miscompiles for sm_120.
  cudaPackages = cudaPackages_13_0;
  python = python3.withPackages (
    ps: with ps; [
      numpy
      jinja2
      markupsafe
      regex
      pyyaml
      tqdm
      pillow
      pypdf
      psutil
    ]
  );
in
cudaPackages.backendStdenv.mkDerivation (finalAttrs: {
  # tulsipkgs' `basalt` is an unrelated Obsidian notes TUI.
  pname = "basalt-llm";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "jesdga95";
    repo = "basalt";
    tag = "v${finalAttrs.version}";
    hash = "sha256-p0mC0eWBfu3oCd5cLBP7nf85JHQI/yik8erihsZtf/4=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    cudaPackages.cuda_nvcc
    autoAddDriverRunpath
  ];

  buildInputs = [
    cudaPackages.cuda_cudart
    cudaPackages.cuda_cccl
    cudaPackages.libcublas
  ];

  cmakeFlags = [
    (lib.cmakeFeature "CMAKE_BUILD_TYPE" "Release")
    (lib.cmakeFeature "BASALT_MODELS" (lib.concatStringsSep ";" models))
    # Blackwell desktop cards (RTX 50-series, compute capability 12.0).
    (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" "120")
  ];

  # `basalt serve` runs `python3 -m serve.server` from the folder above its binary
  # (src/program/cli/serve.cpp); use a Python with the server's requirements.
  postPatch = ''
    substituteInPlace src/platform/system.cpp \
      --replace-fail 'path_executable(venv) ? venv : "python3"' \
                     'path_executable(venv) ? venv : "${python.interpreter}"'
  '';

  # The engine's binaries go to bin/ in the source tree; the server, its data and the
  # model converter sit beside them, as in the release archives.
  installPhase = ''
    runHook preInstall
    cd "$NIX_BUILD_TOP/$sourceRoot"
    share=$out/share/basalt-llm
    mkdir -p $share $out/bin
    cp -r bin serve data tools LICENSE THIRD_PARTY_LICENSES $share/
    rm -rf $share/serve/tests
    for b in $share/bin/*; do
      ln -s "$b" $out/bin/$(basename "$b")
    done
    runHook postInstall
  '';

  # Video input loads FFmpeg's shared libraries at run time.
  postFixup = ''
    for b in $out/share/basalt-llm/bin/*; do
      patchelf --add-rpath ${lib.makeLibraryPath [ ffmpeg ]} "$b" || true
    done
  '';

  passthru = {
    # TulsiOS' weekly upkeep (ci/tulsi/engines.txt): newer tags, then tests.smoke.
    updateScript = nix-update-script { };
    # Without a GPU: the command is there, and `basalt serve`'s server loads with the
    # Python it is given.
    tests.smoke = runCommand "basalt-llm-smoke" { } ''
      pkg=${finalAttrs.finalPackage}
      test -x $pkg/bin/basalt
      cd $pkg/share/basalt-llm
      PYTHONDONTWRITEBYTECODE=1 ${python.interpreter} -c 'import serve.server'
      touch $out
    '';
  };

  meta = {
    description = "Local LLM inference engine for NVIDIA Blackwell GPUs (RTX 50-series), with OpenAI and Anthropic APIs";
    homepage = "https://basalt.jgulfo.com";
    changelog = "https://github.com/jesdga95/basalt/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "basalt";
    platforms = [ "x86_64-linux" ];
    maintainers = [ ];
  };
})
