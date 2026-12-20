{
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule rec {
  pname = "dux-icons";
  version = "2.2.0";

  src = fetchFromGitHub {
    owner = "duxlabs-dev";
    repo = "dux-icons";
    rev = "v${version}";
    hash = "sha256-zWdjF1x7T/Oz4GzOBOyqBpu+q7NYyIWInw1fzPGAZac=";
  };

  vendorHash = null;
  subPackages = ["cmd/dux-icons"];
}
