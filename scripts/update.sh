#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

packages=(
  "XTLS/Xray-core|pkgs/xray.nix|https://github.com/XTLS/Xray-core/releases/download/{TAG}/Xray-linux-64.zip"
  "SagerNet/sing-box|pkgs/sing-box.nix|https://github.com/SagerNet/sing-box/releases/download/{TAG}/sing-box-{VERSION}-linux-amd64-glibc.tar.gz"
  "MetaCubeX/mihomo|pkgs/mihomo.nix|https://github.com/MetaCubeX/mihomo/releases/download/{TAG}/mihomo-linux-amd64-{TAG}.gz"
)

curl_args=(-sS)
[[ -n "${GITHUB_TOKEN:-}" ]] && curl_args+=(-H "Authorization: Bearer $GITHUB_TOKEN")

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

for entry in "${packages[@]}"; do
  IFS='|' read -r repo file url_template <<< "$entry"
  name="$(basename "$file" .nix)"

  cur_version="$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$file")"
  tag="$(curl "${curl_args[@]}" "https://api.github.com/repos/$repo/releases/latest" | jq -r .tag_name)"

  if [[ -z "$tag" || "$tag" == "null" ]]; then
    echo "::warning::could not determine latest release for $repo"
    continue
  fi

  new_version="${tag#v}"
  if [[ "$new_version" == "$cur_version" ]]; then
    continue
  fi

  url="${url_template//\{TAG\}/$tag}"
  url="${url//\{VERSION\}/$new_version}"
  hash="$(nix store prefetch-file --json --hash-type sha256 "$url" | jq -r .hash)"

  sed -i 's|^  version = ".*";$|  version = "'"$new_version"'";|' "$file"
  sed -i 's|^    hash = "sha256-[^"]*";$|    hash = "'"$hash"'";|' "$file"

  echo "[$name] $cur_version -> $new_version"
  git add "$file"
  git commit -m "$name: $cur_version -> $new_version"
done

git push origin HEAD
