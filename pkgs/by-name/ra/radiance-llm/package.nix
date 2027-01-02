{
  lib,
  stdenv,
  fetchFromGitea,
  cmake,
  ninja,
  pkg-config,
  ffmpeg,
  rocmPackages,
  nix-update-script,
  runCommand,
  # RDNA4 (RX 9000) is what Radiance's own kernels (libr4d) are for; RDNA3 runs the
  # portable HIP kernels. Without a supported card it runs on the CPU.
  gpuTargets ? [
    "gfx1100"
    "gfx1101"
    "gfx1102"
    "gfx1151"
    "gfx1200"
    "gfx1201"
  ],
}:

lib.warn "radiance-llm is deprecated and will be removed in the next TulsiOS release (upstream codeberg.org/StillDeadcode/radiance is no longer available)." (
stdenv.mkDerivation (finalAttrs: {
  # `radiance` is kept for a removed, unrelated lighting simulator (aliases.nix).
  pname = "radiance-llm";
  version = "2.4.1";

  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "StillDeadcode";
    repo = "radiance";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7UIqL9lkYgbSsbBx/j3gpDYW8ZWwF45apwwVH08AZus=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    rocmPackages.clr
  ];

  buildInputs = [
    ffmpeg
    rocmPackages.clr
    rocmPackages.rocm-runtime
  ];

  # arch/inkling2 logs a message through a printf-style call with no arguments, which
  # -Werror=format-security stops.
  hardeningDisable = [ "format" ];

  # Upstream looks for ROCm under /opt/rocm; name each piece instead.
  env.ROCM_PATH = "${rocmPackages.clr}";

  cmakeFlags = [
    (lib.cmakeFeature "CMAKE_BUILD_TYPE" "Release")
    (lib.cmakeFeature "RAD_WITH_HIP" "ON")
    (lib.cmakeFeature "RAD_WITH_FFMPEG" "ON")
    (lib.cmakeBool "RAD_BUILD_TESTS" false)
    (lib.cmakeFeature "RAD_GPU_TARGETS" (lib.concatStringsSep ";" gpuTargets))
    (lib.cmakeFeature "RAD_HIPCC" "${rocmPackages.clr}/bin/hipcc")
    (lib.cmakeFeature "CMAKE_HIP_COMPILER" "${rocmPackages.clr.hipClangPath}/clang++")
    (lib.cmakeFeature "RAD_HIP_RUNTIME" "${rocmPackages.clr}/lib/libamdhip64.so")
    (lib.cmakeFeature "RAD_HSA_RUNTIME" "${rocmPackages.rocm-runtime}/lib/libhsa-runtime64.so")
  ];

  passthru = {
    # TulsiOS' weekly upkeep (ci/tulsi/engines.txt): newer Codeberg tags, then tests.smoke.
    updateScript = nix-update-script { };
    # Without a GPU (it runs on the CPU then): the command starts.
    tests.smoke = runCommand "radiance-llm-smoke" { } ''
      HOME=$TMPDIR ${lib.getExe finalAttrs.finalPackage} --help > /dev/null
      touch $out
    '';
  };

  meta = {
    description = "Local AI inference engine in C++ and HIP for AMD Radeon RX 9000 (RDNA4) cards and x86 CPUs, with OpenAI and Anthropic APIs";
    homepage = "https://radiance.stilldeadco.de";
    changelog = "https://codeberg.org/StillDeadcode/radiance/releases/tag/v${finalAttrs.version}";
    # Apache-2.0; the bundled steering vectors under data/vectors carry their models' own
    # licences (one is the Qwen Community License 1.0).
    license = lib.licenses.asl20;
    mainProgram = "radiance";
    platforms = [ "x86_64-linux" ];
    maintainers = [ ];
  };
})
)
