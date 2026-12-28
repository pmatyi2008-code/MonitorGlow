set -eu
app="build/stage/Feny.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/Feny.iconset
swift icon.swift
python3 icns.py
clang -O2 -fobjc-arc -mmacosx-version-min=13 -framework Cocoa -framework Carbon -framework IOKit -framework ServiceManagement main.m -o "$app/Contents/MacOS/Feny"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Feny</string>
<key>CFBundleIdentifier</key><string>hu.local.feny.dell</string>
<key>CFBundleName</key><string>Feny</string>
<key>CFBundleIconFile</key><string>Feny.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.1</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/Feny" --test
ln -sfn /Applications build/stage/Applications
hdiutil create -fs HFS+ -format UDZO -volname Feny -srcfolder build/stage -ov Feny-1.1.dmg
hdiutil verify Feny-1.1.dmg
