{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  python3,
  makeWrapper,
  cudaPackages_13_0,
  rocmPackages,
  autoAddDriverRunpath,
  zstd,
  nix-update-script,
  runCommand,
  jq,
  # "cuda" (NVIDIA, the default) or "rocm" (AMD RDNA3/RDNA4); Strata has no CPU-only engine.
  acceleration ? "cuda",
  # RTX 20, 30, 40 and 50 series.
  cudaArchitectures ? [
    "75"
    "86"
    "89"
    "120"
  ],
  # RX 7000 (RDNA3) and RX 9000 (RDNA4), the cards upstream validates.
  rocmGpuTargets ? [
    "gfx1100"
    "gfx1101"
    "gfx1102"
    "gfx1200"
    "gfx1201"
  ],
}:

assert lib.elem acceleration [
  "cuda"
  "rocm"
];

let
  cuda = acceleration == "cuda";
  rocm = acceleration == "rocm";
  # Strata's own Nix notes: setup wants CUDA 13.0, and 13.2.x miscompiles for sm_120.
  cudaPackages = cudaPackages_13_0;
  buildStdenv = if cuda then cudaPackages.backendStdenv else stdenv;

  # terminal/requirements.txt, and requirements-monitor.txt (textual) for `strata monitor`
  python = python3.withPackages (
    ps: with ps; [
      numpy
      jinja2
      regex
      pyyaml
      tqdm
      requests
      pillow
      psutil
      markupsafe
      certifi
      truststore
      charset-normalizer
      idna
      urllib3
      textual
    ]
  );
in
buildStdenv.mkDerivation (finalAttrs: {
  pname = "strata" + lib.optionalString rocm "-rocm";
  version = "0.2.23";

  src = fetchFromGitHub {
    owner = "Niko1221";
    repo = "Strata";
    tag = "v${finalAttrs.version}";
    hash = "sha256-s6Kuz3JIDdygNCMpvCtJZlkpjpyK6bwUKFVcTfQQXp8=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    makeWrapper
  ]
  ++ lib.optionals cuda [
    cudaPackages.cuda_nvcc
    autoAddDriverRunpath
  ];

  buildInputs = [
    zstd
  ]
  ++ lib.optionals cuda [
    cudaPackages.cuda_cudart
    cudaPackages.cuda_cccl
    cudaPackages.libcublas
  ]
  ++ lib.optionals rocm (
    with rocmPackages;
    [
      clr
      hipblas
      rocblas
      hipblaslt
    ]
  );

  # The engine is the CMake project in engine/; everything it needs is vendored
  # (third_party/strata-ggml, frozen at a llama.cpp commit): nothing is downloaded.
  cmakeDir = "../engine";
  cmakeFlags = [
    (lib.cmakeFeature "CMAKE_BUILD_TYPE" "Release")
    (lib.cmakeBool "STRATA_BUILD_TESTS" false)
    (lib.cmakeBool "STRATA_Q6K_EXPERTS" true)
    (lib.cmakeBool "STRATA_ENABLE_CUDA" cuda)
    (lib.cmakeBool "STRATA_ENABLE_HIP" rocm)
  ]
  ++ lib.optionals cuda [
    (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" (lib.concatStringsSep ";" cudaArchitectures))
  ]
  ++ lib.optionals rocm [
    (lib.cmakeFeature "CMAKE_HIP_COMPILER" "${rocmPackages.clr.hipClangPath}/clang++")
    (lib.cmakeFeature "CMAKE_HIP_ARCHITECTURES" (lib.concatStringsSep ";" rocmGpuTargets))
  ];

  ninjaFlags = [ "strata" ];

  # The Terminal (the `strata` command) finds the engine at terminal/engine/strata with
  # its build record, BUILD.json, as its own setup writes it after a local build. Its
  # settings, connections and downloads live in the XDG folders, not beside it.
  installPhase = ''
    runHook preInstall
    share=$out/share/strata
    mkdir -p $share $out/bin
    cp -r ../terminal $share/terminal
    rm -rf $share/terminal/tests $share/terminal/bench $share/terminal/ref
    cp ../LICENSE $share/
    cp -r ../notices $share/ 2>/dev/null || true
    mkdir -p $share/terminal/engine
    install -m755 strata $share/terminal/engine/strata
    engine_version=$(sed -n 's/^project(strata VERSION \([0-9.]*\).*/\1/p' ../engine/CMakeLists.txt)
    cat > $share/terminal/engine/BUILD.json <<EOF
    {
     "source": "tulsipkgs",
     "backend": "${if cuda then "cuda" else "hip"}",
     "version": "$engine_version",
     "archs": ${
       # The engine's own record: CUDA capabilities as numbers, AMD targets as names.
       builtins.toJSON (if cuda then map lib.toInt cudaArchitectures else rocmGpuTargets)
     },
     "vision": "none"
    }
    EOF
    makeWrapper $share/terminal/bin/strata $out/bin/strata \
      --set STRATA_PYTHON ${python.interpreter}
    runHook postInstall
  '';

  passthru = {
    # TulsiOS' weekly upkeep (ci/tulsi/engines.txt): newer tags, then tests.smoke.
    updateScript = nix-update-script { };
    # Without a GPU: the Terminal starts, and the engine and its build record are there,
    # with CUDA capabilities as numbers (the Terminal refuses strings).
    tests.smoke =
      runCommand "${finalAttrs.pname}-smoke" { nativeBuildInputs = [ jq ]; }
        ''
          export HOME=$TMPDIR
          pkg=${finalAttrs.finalPackage}
          $pkg/bin/strata --help > /dev/null
          test -x $pkg/share/strata/terminal/engine/strata
          jq -e '(.archs | length > 0) and (.backend != "cuda" or all(.archs[]; type == "number"))' \
            $pkg/share/strata/terminal/engine/BUILD.json
          touch $out
        '';
  };

  meta = {
    description =
      "Local inference engine for large mixture-of-experts models on gaming PCs, with OpenAI and Anthropic APIs"
      + lib.optionalString rocm " (AMD ROCm)";
    homepage = "https://github.com/Niko1221/Strata";
    changelog = "https://github.com/Niko1221/Strata/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "strata";
    platforms = [ "x86_64-linux" ];
    maintainers = [ ];
  };
})
