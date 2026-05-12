# Printer Template — ESC/POS Bluetooth Thermal Printer App

## Stack

| Layer | Package |
|---|---|
| State | `get` (GetX) — controller + reactive vars |
| Bluetooth + ESC/POS | `flutter_thermal_printer_plus: ^0.0.2` |
| PDF rendering | `pdfx: ^2.8.0` |
| Image processing | `image: ^4.2.0` |
| File picker | `file_picker: ^8.1.6` |
| Permissions | `permission_handler: ^11.3.1` |

## Architecture

```
lib/
  main.dart
  app/
    theme/app_theme.dart        — Material 3 green theme
    controllers/printer_controller.dart  — ALL logic here
    pages/home_page.dart        — UI only, calls controller
```

## PrinterController — Key Reactive Variables

| Variable | Type | Purpose |
|---|---|---|
| `isConnected` | `RxBool` | Printer Bluetooth connection |
| `isFileLoaded` | `RxBool` | File has been selected |
| `isPrinting` | `RxBool` | Print in progress (shows loader) |
| `isScanning` | `RxBool` | Bluetooth scan in progress |
| `isPdf` | `RxBool` | Loaded file is a PDF |
| `selectedPaperSize` | `Rx<PaperSize>` | 58mm / 80mm / 110mm |
| `printerName` | `RxString` | Connected printer name |
| `fileName` | `RxString` | Loaded file name |
| `previewBytes` | `Rxn<Uint8List>` | PNG bytes for preview Image |
| `devices` | `RxList<PrinterInfo>` | Scanned Bluetooth devices |

## PrinterController — Key Methods

| Method | Description |
|---|---|
| `scanDevices()` | Requests permissions → scans bonded BT devices |
| `connectToPrinter(PrinterInfo)` | Connects to selected printer via address |
| `disconnect()` | Disconnects Bluetooth |
| `loadFile()` | Opens file picker (PDF/JPG/PNG), loads bytes, generates preview |
| `printFile()` | Processes PDF/images → generates ESC/POS raster → sends via Bluetooth |
| `setPaperSize(PaperSize)` | Changes paper size (58/80/110mm) |
| `requestBluetoothPermissions()` | Requests BT + location permissions, updates status vars |

## Gotchas & Decisions

### ImageProcessor is a stub
`flutter_thermal_printer_plus 0.0.2` has an empty `ImageProcessor.processImageForPrinting()` that returns zero bytes. We bypass it: process images manually in `_imageToEscPosRaster()` and inject raw ESC/POS bytes via `PrintBuilder.addRawBytes()`.

### Raster image format
The method `_imageToEscPosRaster(imageBytes, {required int paperWidth})`:
1. Decodes PNG/JPG with `img.decodeImage()`
2. Always resizes to `paperWidth` (stretch to fill)
3. Converts to grayscale
4. Thresholds at `< 128` → 1-bit raster (MSB first, 1 = black)
5. Auto-crops trailing white rows
6. Adds 40-dot bottom margin
7. Builds `GS v 0 m` command manually

### Paper sizes
| Name | Width (px) | Typical use |
|---|---|---|
| `PaperSize.mm58` | 384 | 58mm thermal (most common cheap Chinese) |
| `PaperSize.mm80` | 576 | 80mm thermal |
| `PaperSize.mm110` | 832 | 110mm label |

### File bytes null on Android
When picking from content:// URI (gallery, Drive), `file.bytes` can be null. Fallback reads from `file.path` using `dart:io File`.

### Permissions
Android 12+ requires `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT`, and `ACCESS_FINE_LOCATION`. The controller tracks each permission individually via reactive vars (`permBluetooth`, `permBluetoothScan`, etc.).

### PrintBuilder.imageFromBytes() is broken
Do NOT use `PrintBuilder.imageFromBytes()` — it calls the stub `ImageProcessor`. Use `builder.addRawBytes(raster)` with the output of `_imageToEscPosRaster()` instead.

## Build Requirements
- `minSdk = 24` (required by flutter_thermal_printer_plus)
- Bluetooth + location permissions in `AndroidManifest.xml`
- `GetMaterialApp` in `main.dart` (NOT `MaterialApp`)
