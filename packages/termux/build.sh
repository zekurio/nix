umask 077
state="${XDG_DATA_HOME:-$HOME/.local/share}/pixel-termux"
mkdir -p "$state"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R "$src/." "$work/"
cd "$work"
chmod -R u+w .
patch -p1 < "$theme"
# Native compilation can run before Gradle's all-architecture download task.
cp "$bootstrap" app/src/main/cpp/bootstrap-aarch64.zip
bash gradlew :app:assembleRelease -x downloadBootstraps \
  -Pandroid.injected.build.abi=arm64-v8a -Pandroid.injected.testOnly=false \
  -Pandroid.aapt2FromMavenOverride="$ANDROID_HOME/build-tools/35.0.0/aapt2"

# Keep a stable private signing identity for subsequent in-place updates.
if [[ ! -e "$state/release.p12" && ! -e "$state/password" ]]; then
  head -c 36 /dev/urandom | base64 > "$state/password"
  keytool -genkeypair -storetype PKCS12 -keystore "$state/release.p12" \
    -storepass:file "$state/password" -alias termux -keyalg RSA -keysize 4096 \
    -validity 12000 -dname "CN=Pixel Termux"
fi
apksigner sign --ks "$state/release.p12" --ks-pass "file:$state/password" \
  --out signed.apk app/build/intermediates/apk/release/*.apk
apksigner verify --verbose --print-certs signed.apk
install -m 600 signed.apk "$state/termux.apk"
echo "$state/termux.apk"
