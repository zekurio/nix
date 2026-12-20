{
  fetchFromGitHub,
  python3,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation rec {
  pname = "adwaita-for-steam";
  version = "5.0";

  src = fetchFromGitHub {
    owner = "tkashkin";
    repo = "Adwaita-for-Steam";
    rev = version;
    hash = "sha256-6d6LGoA2DACvMQAmN3T5Qy/fFCsKq7jGv90trTLgiQw=";
  };

  dontBuild = true;

  # Copying directly out of /nix/store leaves target files read-only, so
  # subsequent writes to config.css/custom.css and future reinstalls fail.
  postPatch = ''
    ${python3}/bin/python3 - scripts/installer/utils/fs.py <<'PY'
    import pathlib, sys
    path = pathlib.Path(sys.argv[1])
    src = path.read_text(encoding="utf-8")
    old = """def copy_dir(source: Path, target: Path):
        if not source.is_dir():
            critical(f"copy_dir: {source} is not a valid directory")
        if target.is_dir():
            shutil.rmtree(target)
        shutil.copytree(source, target)"""
    new = """import os

    def _make_writable(root: Path):
        for dirpath, _, filenames in os.walk(root):
            os.chmod(dirpath, 0o755)
            for name in filenames:
                os.chmod(Path(dirpath) / name, 0o644)

    def copy_dir(source: Path, target: Path):
        if not source.is_dir():
            critical(f"copy_dir: {source} is not a valid directory")
        if target.is_dir():
            _make_writable(target)
            shutil.rmtree(target)
        shutil.copytree(source, target)
        _make_writable(target)"""
    assert old in src, "unexpected copy_dir implementation in fs.py"
    path.write_text(src.replace(old, new, 1), encoding="utf-8")
    PY
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/adwaita-for-steam" "$out/bin"
    cp -r adwaita scripts install.py "$out/share/adwaita-for-steam/"
    cat > "$out/bin/adwaita-for-steam" <<EOF
    #!${stdenvNoCC.shell}
    set -eu
    cd "$out/share/adwaita-for-steam"
    exec ${python3}/bin/python3 install.py "\$@"
    EOF
    chmod +x "$out/bin/adwaita-for-steam"
    runHook postInstall
  '';
}
