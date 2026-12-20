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
  # Also add a lightweight live-reload module in SharedJSContext so Steam
  # repaints when matugen updates custom.css without restarting Steam.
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

    cat > adwaita/js/shared/live-custom-css.js <<'JS'
    import { waitForPopupManager } from "../utils/utils.js";

    const STYLE_ID = "adw-live-custom-css";
    const CUSTOM_CSS_URL = new URL("../../custom.css", import.meta.url);

    let currentCss = "";
    let popupManager = null;

    function applyToDoc(doc) {
        if (!doc?.head || !currentCss) return;
        try {
            let style = doc.getElementById(STYLE_ID);
            if (!style) {
                style = doc.createElement("style");
                style.id = STYLE_ID;
                doc.head.append(style);
            } else if (style !== doc.head.lastElementChild) {
                doc.head.append(style);
            }
            if (style.textContent !== currentCss) {
                style.textContent = currentCss;
            }
        } catch {}
    }

    function applyAll() {
        applyToDoc(document);
        if (!popupManager) return;
        for (const popup of popupManager.GetPopups()) {
            applyToDoc(popup?.m_popup?.document);
        }
    }

    async function refresh() {
        try {
            const url = new URL(CUSTOM_CSS_URL);
            url.searchParams.set("t", String(Date.now()));
            const res = await fetch(url, { cache: "no-store" });
            if (!res.ok) return;
            const text = await res.text();
            if (!text || text === currentCss) return;
            currentCss = text;
            applyAll();
        } catch {}
    }

    waitForPopupManager(pm => {
        popupManager = pm;
        pm.AddPopupCreatedCallback(popup => applyToDoc(popup?.m_popup?.document));
        refresh();
        setInterval(refresh, 2000);
    });
    JS

    printf '\nimport("./shared/live-custom-css.js");\n' >> adwaita/js/shared.js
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
