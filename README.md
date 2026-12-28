# MonitorGlow

Adjust a compatible external monitor from the macOS menu bar. MonitorGlow sends brightness commands over DDC/CI. A monitor, adapter or dock that blocks DDC/CI can prevent the display from responding.

## Use

1. [Download MonitorGlow 1.2](https://github.com/pmatyi2008-code/MonitorGlow/releases/download/v1.2/MonitorGlow-1.2-English.dmg) on an Apple Silicon Mac running macOS 13 or later. Open the disk image and drag MonitorGlow into Applications.
2. Enable DDC/CI in your monitor's own menu. Open MonitorGlow and use the brightness control in the menu bar.
3. To use the brightness keys, enable F1 and F2 in MonitorGlow and review the permission request. If the screen does not respond, try a direct display connection.

## Build locally

Install Xcode command line tools and Python 3, then run `sh package.sh` from this directory. The script creates the icon, builds and locally signs the app, runs its self-test and verifies `MonitorGlow-1.2.dmg`. The downloaded image is locally signed without Apple notarization.

## Feedback and support

[Report an issue](https://github.com/pmatyi2008-code/MonitorGlow/issues) with your app version, operating system and steps to reproduce it. Remove personal data and credentials from screenshots and logs.

You can support the project by sharing feedback or starring the repository. The Sponsor button will appear once GitHub Sponsors is active.

[Browse all applications](https://github.com/pmatyi2008-code/Applications)
