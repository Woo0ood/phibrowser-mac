#!/bin/bash
# The temporary browser can present its original tab on handback. Keep
# the browser UI, but no URL handlers, updater configuration or login items.
set -euo pipefail
app="${1:?expected the built Phi application}"
identity="${2:?expected the signing identity}"
contents="$app/Contents"
info="$contents/Info.plist"
id=$(plutil -extract CFBundleIdentifier raw "$info")
case "$id" in com.phibrowser.canary.Mac|com.phibrowser.Mac) ;; *) exit 1 ;; esac
name="Phi Temporary Space"
guest="$contents/Helpers/$name.app"
mkdir -p "$guest/Contents/MacOS" "$guest/Contents/Resources"
plist="$guest/Contents/Info.plist"
plutil -create xml1 "$plist"
plutil -insert CFBundleIdentifier -string "$id.temporary-space" "$plist"
plutil -insert CFBundleExecutable -string "$name" "$plist"
plutil -insert CFBundleName -string "$name" "$plist"
plutil -insert CFBundlePackageType -string APPL "$plist"
plutil -insert CrProductDirName -string "$id.temporary-space" "$plist"
for key in CFBundleVersion CFBundleShortVersionString; do
    plutil -insert "$key" -string "$(plutil -extract "$key" raw "$info")" "$plist"
done
binary="$guest/Contents/MacOS/$name"
cp "$contents/MacOS/$(plutil -extract CFBundleExecutable raw "$info")" "$binary"
for item in "$contents/Resources/"{*.lproj,*.car,*.icns,Fonts,LottieFiles,*.bundle,PublicSuffixes.dat}; do
    if [[ -e "$item" ]]; then ditto "$item" "$guest/Contents/Resources/$(basename "$item")"; fi
done
old=$(otool -L "$binary" | awk -F' \\(compatibility' '/Phi Framework.framework/{sub(/^[ \t]+/,""); print $1}')
[[ "$old" == @executable_path/../Frameworks/* ]]
install_name_tool -change "$old" "@executable_path/../../../../Frameworks/${old#@executable_path/../Frameworks/}" \
    -add_rpath '@executable_path/../../../../Frameworks' "$binary"
timestamp=--timestamp=none
if [[ "${ACTION:-}" == install && "$identity" != "-" ]]; then timestamp=--timestamp; fi
codesign --force --options runtime "$timestamp" --sign "$identity" "$guest"
codesign --verify --strict "$guest"
