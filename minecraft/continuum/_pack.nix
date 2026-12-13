{
  stdenvNoCC,
  curl,
  jq,
  cacert,
}:
stdenvNoCC.mkDerivation {
  pname = "ftb-continuum-2";
  version = "1.0.4";
  release = "100677";
  passthru = {
    minecraft = "1.21.1";
    neoforge = "21.1.268";
  };

  nativeBuildInputs = [curl jq cacert];
  # The API includes live install counts. Pin the extracted files instead.
  outputHashMode = "recursive";
  outputHash = "sha256-cP6iwaDuba6yc8VP1hSIa3pBstRKY+E6OSl1sbwRFA8=";
  buildCommand = builtins.readFile ./fetch.sh;
}
