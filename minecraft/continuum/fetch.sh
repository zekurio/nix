set -euo pipefail

curl -fsSL --retry 3 "https://api.feed-the-beast.com/v1/modpacks/public/modpack/136/$release" -o manifest.json
# Keep client-only mods outside the shared tree so Adam never loads them.
jq -er '
  .files[] |
  ((if .clientonly then "client" else "common" end) + "/" + .path + "/" + .name) as $file |
  if .serveronly or .optional or ($file | split("/") | index("..")) then error($file)
  else [.hashes.sha256, $file, .url] | @tsv end
' manifest.json > files.tsv
mkdir -p "$out"
jq -Rr 'split("\t") | "url = \(.[2] | @json)\noutput = \(.[1] | @json)"' files.tsv > downloads
cut -f1,2 files.tsv | sed 's/\t/  /' > checksums
cd "$out"
curl --fail --silent --show-error --location --proto '=https' --globoff --create-dirs \
  --retry 3 --parallel --parallel-max 10 --config - < "$OLDPWD/downloads"
sha256sum --quiet -c "$OLDPWD/checksums"
