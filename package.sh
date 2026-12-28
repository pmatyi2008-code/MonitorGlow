set -eu
app="build/stage/MonitorGlow.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/MonitorGlow.iconset
swift icon.swift
python3 icns.py
clang -O2 -fobjc-arc -mmacosx-version-min=13 -framework Cocoa -framework Carbon -framework IOKit -framework ServiceManagement main.m -o "$app/Contents/MacOS/MonitorGlow"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MonitorGlow</string>
<key>CFBundleIdentifier</key><string>hu.local.feny.dell</string>
<key>CFBundleName</key><string>MonitorGlow</string>
<key>CFBundleIconFile</key><string>MonitorGlow.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.2</string>
<key>CFBundleVersion</key><string>3</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/MonitorGlow" --test
ln -sfn /Applications build/stage/Applications
hdiutil create -fs HFS+ -format UDZO -volname MonitorGlow -srcfolder build/stage -ov MonitorGlow-1.2.dmg
hdiutil verify MonitorGlow-1.2.dmg
