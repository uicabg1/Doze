# ADR-007: Build the App Icon as an Icon Composer Document

* **Status:** Accepted
* **Date:** 2026-12-14
* **Author:** Gadiel Uicab

## 1. Context and Problem Statement
`AppIcon.appiconset` held only its `Contents.json`, with no image. Without a 1024×1024 icon, validation and upload to App Store Connect fail. Doze also needs dark, clear and tinted versions of the icon, and the artwork should stay vector so it never loses quality.

## 2. Considered Options
* **Option A:** Fill `AppIcon.appiconset` with one 1024×1024 PNG, plus a PNG for each dark and tinted variant.
* **Option B:** An Icon Composer document (`AppIcon.icon`) with SVG layers. Xcode compiles it into the asset catalog.

## 3. Decision Outcome
* **Decision:** Selected **Option B**. `Doze/Resources/AppIcon.icon` sits next to `Assets.xcassets`, and the empty `AppIcon.appiconset` is removed so the two `AppIcon` names don't clash. `ASSETCATALOG_COMPILER_APPICON_NAME` stays `AppIcon`.

## 4. Rationale
* **Vector source:** the two layers (`letter.svg`: the "d" bowl and stem; `moon.svg`: the crescent inside the bowl) are plain SVG paths, so the icon scales to any size without a raster master.
* **One file, every appearance:** Xcode derives the 1024 marketing icon, the dark and tintable icons, and the PNG fallbacks (`AppIcon60x60@2x`, `AppIcon76x76@2x~ipad`) at build time. The system applies the mask, glass, specular highlights and shadows, so none of them are baked into the artwork.
* **Native to the deployment target:** Doze targets iOS 26.5, where layered icons are the standard format.
* **Design:** the lowercase "d" of Doze whose bowl holds a solid crescent moon, in `dozeGold` and `dozeGoldLight` over a night gradient (`dozeSkyNightTop` → `dozeCanvas`). It was chosen over about 30 concepts after five rounds of blind first-impression tests. Testers read it as "a sleep app" and as a "d", and the solid moon stays visible at home-screen size. A moon cut out as a hole did not.

## 5. Consequences (Trade-offs)
* **Positive Consequences:**
    * No hand-exported PNGs to keep in sync, and the artwork can be edited as text.
    * Dark, clear and tinted appearances come from a single source.
* **Negative Consequences (Accepted Risks):**
    * The format depends on Xcode 26 or later and Icon Composer. Older Xcode versions can't open `AppIcon.icon`.
    * `icon.json` is written by hand here. Icon Composer can open and rewrite it, which may reorder its keys.

## 6. Mitigation Strategies
* After any change, render the six appearances with `ictool` (inside `Icon Composer.app/Contents/Executables`) and check that the build's `Assets.car` still lists the 1024×1024 `AppIcon` (`xcrun assetutil --info`).

## 7. References
* [Creating your app icon using Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)
* [Human Interface Guidelines: App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)
* [WWDC25: Create icons with Icon Composer](https://developer.apple.com/videos/play/wwdc2025/361)
