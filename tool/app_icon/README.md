# App-Icon (Leuchtturm)

Quelle: `tool/app_icon/generate_svgs.py` erzeugt die SVGs in `assets/icon/`:

- `icon.svg` – iOS-Icon und Logo (1024 × 1024, ohne Transparenz)
- `adaptive_background.svg`, `adaptive_foreground.svg`, `adaptive_monochrome.svg` – Android Adaptive Icon (108 dp, sichtbarer Bereich = mittlere 72 dp; Monochrom für Themed Icons ab Android 13)

Die PNGs unter `ios/Runner/Assets.xcassets/AppIcon.appiconset/` und `android/app/src/main/res/mipmap-*/` wurden daraus mit Playwright/Chromium gerendert (`render.js`, Jobliste mit `[svg, png, größe]`). iOS-PNGs danach mit ImageMagick ohne Alphakanal speichern:

```sh
python3 tool/app_icon/generate_svgs.py assets/icon
node tool/app_icon/render.js jobs.json
for f in ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png; do convert "$f" -background '#1F6F8B' -alpha remove -alpha off "$f"; done
```

Farben: Petrol `#1F6F8B` (Seed-Farbe der App), Rot `#E4572E`, Gelb `#FFD866`.
