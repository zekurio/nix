{
  buildNpmPackage,
  fetchFromGitHub,
}:
buildNpmPackage {
  pname = "mcp-imap";
  version = "0.5.0";
  src = fetchFromGitHub {
    owner = "unikinCK";
    repo = "mcp-imap";
    rev = "010667452647d83c425a58433b576435ff59da34";
    hash = "sha256-u5LixsrgEgRbxYYN0JsWfRkvd3y8NedyMoteAj+aFFw=";
  };
  npmDepsHash = "sha256-gaMf3BZl+DtQ/joyVoMaNTeaIlN/FrwaH+FDyHC8AWI=";
}
