# PDF World — Android Flutter Project

**Package:** `com.pdfworld.app`  
**Version:** `1.0.0+1`  
**Default UI:** English · Premium dark theme  
**Processing:** Offline-first; selected PDF/image files are processed locally on the device.

## Included working tools

- Images/JPG to PDF (multiple images)
- Camera scan to PDF (one captured page per scan)
- Text to PDF
- Merge PDF files
- Split PDF by page range
- Delete a page range
- Reorder all pages using a comma-separated page order
- Rotate all pages by 90°
- Re-save PDF (does not guarantee a smaller file)
- Add text watermark
- Add page numbers
- Password-protect PDF (AES-256)
- Unlock a PDF when the user knows its password
- Extract selectable PDF text to a new PDF
- Render PDF pages to PNG images
- OCR scanned PDF pages and images (Latin-script recognition)
- Add a typed signature / add text overlay
- PDF viewer, print, share, recent-file list
- Settings: dark/light theme, language preference, privacy and ad information
- AdMob banner, interstitial (frequency-limited) and rewarded ad placements

## AdMob configuration

The Android manifest contains the App ID supplied by the owner. The app uses Google's official **test ad unit IDs by default**. Your supplied live unit IDs are compiled into `lib/admob_service.dart` and are selected only when building with:

```bash
flutter build apk --release --dart-define=LIVE_ADS=true
```

For a safe development build, omit the define:

```bash
flutter build apk --release
```

Live ad delivery is controlled by Google AdMob and is not guaranteed merely because IDs are present. Verify the app and ad units in the AdMob console, follow policy, and never click your own ads. Do not use live ads while testing.

## Build APK using GitHub from an Android phone

This repository includes `.github/workflows/build-apk.yml`. The workflow generates the Android Gradle wrapper/platform scaffold in GitHub Actions, applies the PDF World Android manifest and Kotlin activity, and builds the APK in the cloud.

1. Create a GitHub repository named `PDF-World`.
2. Upload all files and folders from this project to the repository root (keep `.github/workflows/build-apk.yml`).
3. Open the repository's **Actions** tab and enable workflows if GitHub asks.
4. Select **Build PDF World APK** → **Run workflow**.
5. Choose `live_ads=false` for testing. Only choose `true` after the app/ad units are eligible and you are preparing a real release.
6. When the workflow finishes, open the run and download the `PDF-World-APK` artifact.

## Build locally

Install Flutter stable and Android SDK, then run:

```bash
flutter pub get
flutter create --platforms=android --org com.pdfworld --project-name app .
```

After scaffold generation, re-apply this project's `android/app/src/main/AndroidManifest.xml` and `MainActivity.kt` if Flutter regenerated them, then build using one of the commands above.

## Important feature boundaries

This is a substantial **offline-first functional release**, not a claim that every PDF format conversion is perfect. In particular:

- “Re-save PDF” is not a guaranteed compression engine; many PDFs may not become smaller.
- The signature tool inserts a typed visual signature. It is not a certificate-based cryptographic digital signature.
- “Edit / Add Text” overlays new text; it does not rewrite existing PDF text objects.
- OCR uses Google ML Kit's Latin recognizer; Bengali OCR is not included in this build.
- Camera scan captures a page image; automatic edge detection, perspective correction and multi-page scan sessions are not included.
- PDF-to-JPG/PNG output is saved in the app-private `PDF_World` folder and the generated image batch is offered to Android Share Sheet immediately.
- Cloud/online conversion is intentionally not enabled. It needs a separately deployed secure backend/API. Never put private API keys in Flutter code or a public GitHub repository.
- The language selector stores a preference, but full translated UI strings are not yet implemented.

## Privacy and storage

Generated PDFs are stored under the app-private documents directory in `PDF_World`. Selected source files are read locally. Nothing is uploaded to a PDF conversion server by this project. Sharing or printing occurs only after the user chooses that action. AdMob may process ad-related data under Google's policies.

## Dependencies and licensing

This project uses Syncfusion Flutter PDF/PDF Viewer. Check the current Syncfusion license terms and confirm that your use qualifies for the Community License or obtain a commercial license before publishing. Review all dependency licenses before distribution.
