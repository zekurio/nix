{
  fetchurl,
  stdenvNoCC,
  unzip,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "tunnel-client";
  version = "0.0.23";
  src = fetchurl {
    url = "https://github.com/openai/tunnel-client/releases/download/v${finalAttrs.version}/tunnel-client-v${finalAttrs.version}-linux-amd64.zip";
    hash = "sha256-7+yUFcSlZfVp2Ty1NXgkKL9T0OyVZq+7gKNS6FJcGS8=";
  };
  nativeBuildInputs = [unzip];
  sourceRoot = ".";
  installPhase = ''
    install -Dm755 tunnel-client "$out/bin/tunnel-client"
  '';
  meta.platforms = ["x86_64-linux"];
})
