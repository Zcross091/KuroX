## 2.1.25

* **Brand Refresh**: Replaced the old ShonenX "S" splash logo with a new two-arm KuroX-style orange swirl mark.
* Regenerated the app icon (`assets/images/app_icon.png`), Discord Rich Presence image (`assets/images/app_icon_rpc.png`) and Inno Setup installer icon (`assets/images/installer.ico`) from the same new mark.
* Regenerated Android, iOS, macOS and Windows launcher icons via `flutter_launcher_icons`.
* Added the missing `flutter: assets:` declaration so the app icon resolves for the About and Onboarding screens.
* Fixed two stale subtitle parser test expectations that failed the CI quality gate and blocked this release build.
