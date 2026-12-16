{
  fetchurl,
  coreutils,
  androidenv,
  jdk17,
  writeShellApplication,
  fetchzip,
  gnumake,
  unzip,
  patch,
}: let
  sdk =
    (androidenv.composeAndroidPackages {
      toolsVersion = null;
      includeCmake = false;
      includeNDK = true;
      ndkVersions = ["29.0.14206865"];
      platformVersions = ["36"];
      buildToolsVersions = ["35.0.0"];
    }).androidsdk;
  src = fetchzip {
    url = "https://codeload.github.com/termux/termux-app/tar.gz/29e2f153cbc2434c7a448b16125cd800889ccf15";
    extension = "tar.gz";
    hash = "sha256-HYLaZ3luXFIi8iPFhK1+1zQ1vAEo+cX5bbqB9vaZpfU=";
  };
  bootstrap = fetchurl {
    url = "https://github.com/termux/termux-packages/releases/download/bootstrap-2026.02.12-r1%2Bapt.android-7/bootstrap-aarch64.zip";
    sha256 = "ea2aeba8819e517db711f8c32369e89e7c52cee73e07930ff91185e1ab93f4f3";
  };
in
  writeShellApplication {
    name = "termux";
    runtimeInputs = [jdk17 gnumake unzip patch coreutils];
    text =
      ''
        export ANDROID_HOME=${sdk}/libexec/android-sdk
        export JAVA_HOME=${jdk17}
        export PATH="$ANDROID_HOME/build-tools/35.0.0:$PATH"
        src=${src}
        bootstrap=${bootstrap}
        theme=${./material-you.patch}
      ''
      + builtins.readFile ./build.sh;
  }
