{
  lib,
  buildPythonPackage,
  cargo,
  fetchPypi,
  nix-update-script,
  oniguruma,
  pkg-config,
  rustc,
  rustPlatform,
}:

buildPythonPackage rec {
  pname = "pdf-inspector";
  version = "1.27.1";
  pyproject = true;

  src = fetchPypi {
    pname = "pdf_inspector";
    inherit version;
    hash = "sha256-oCnvN5GcNFewWFmgkChmjFVWIn7vjeydA9rsV7zotCQ=";
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit pname version src;
    hash = "sha256-XXXCEYUCw8UxJRwQ+I7zHY4ODWcXVMWBdmYEqwS02ds=";
  };

  nativeBuildInputs = [
    rustPlatform.cargoSetupHook
    rustPlatform.maturinBuildHook
    cargo
    rustc
    pkg-config
  ];

  # onig_sys links the system Oniguruma instead of building its own copy.
  buildInputs = [ oniguruma ];
  env.RUSTONIG_SYSTEM_LIBONIG = true;

  pythonImportsCheck = [ "pdf_inspector" ];

  # TulsiOS' weekly upkeep (ci/tulsi/engines.txt): newer PyPI releases and the
  # vendored crates' hash; the build's import check is its smoke test.
  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Fast PDF classification and text extraction (is it text, scanned or mixed?)";
    homepage = "https://github.com/firecrawl/pdf-inspector";
    license = lib.licenses.mit;
    maintainers = [ ];
  };
}
