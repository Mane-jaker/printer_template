import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_thermal_printer_plus/flutter_thermal_printer_plus.dart';
import 'package:flutter_thermal_printer_plus/models/paper_size.dart';
import 'package:flutter_thermal_printer_plus/models/printer_info.dart';
import 'package:flutter_thermal_printer_plus/commands/print_builder.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:pdfx/pdfx.dart';
import 'package:permission_handler/permission_handler.dart';

class PrinterController extends GetxController {
  // ─── Reactive state ────────────────────────────────────────────────
  final isConnected = false.obs;
  final isFileLoaded = false.obs;
  final isPrinting = false.obs;
  final isScanning = false.obs;
  final isPdf = false.obs;
  final isBluetoothOn = false.obs;

  final selectedPaperSize = PaperSize.mm58.obs;

  // Permissions status (individual)
  final permBluetooth = PermissionStatus.denied.obs;
  final permBluetoothScan = PermissionStatus.denied.obs;
  final permBluetoothConnect = PermissionStatus.denied.obs;
  final permLocation = PermissionStatus.denied.obs;

  final printerName = ''.obs;
  final printerAddress = ''.obs;
  final fileName = ''.obs;

  final previewBytes = Rxn<Uint8List>();
  final devices = <PrinterInfo>[].obs;

  // ─── Non-reactive state ────────────────────────────────────────────
  Uint8List? _fileBytes;
  PdfDocument? _pdfDoc;

  @override
  void onInit() {
    super.onInit();
    _checkPermissionsStatus();
  }

  @override
  void onClose() {
    _pdfDoc?.close();
    FlutterThermalPrinterPlus.disconnectBluetooth();
    super.onClose();
  }

  // ─── Paper size ────────────────────────────────────────────────────
  void setPaperSize(PaperSize size) {
    selectedPaperSize.value = size;
    debugPrint('[PAPER] Size set to ${size.name} (${size.width}px)');
  }

  // ─── Permission status check (non-intrusive) ─────────────────────
  Future<void> _checkPermissionsStatus() async {
    permBluetooth.value = await Permission.bluetooth.status;
    permBluetoothScan.value = await Permission.bluetoothScan.status;
    permBluetoothConnect.value = await Permission.bluetoothConnect.status;
    permLocation.value = await Permission.location.status;
  }

  bool get arePermissionsGranted =>
      permBluetooth.value.isGranted &&
      permBluetoothScan.value.isGranted &&
      permBluetoothConnect.value.isGranted &&
      permLocation.value.isGranted;

  // ─── Permissions request ─────────────────────────────────────────
  Future<bool> requestBluetoothPermissions() async {
    try {
      final statuses = await [
        Permission.bluetooth,
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();

      permBluetooth.value =
          statuses[Permission.bluetooth] ?? PermissionStatus.denied;
      permBluetoothScan.value =
          statuses[Permission.bluetoothScan] ?? PermissionStatus.denied;
      permBluetoothConnect.value =
          statuses[Permission.bluetoothConnect] ?? PermissionStatus.denied;
      permLocation.value =
          statuses[Permission.location] ?? PermissionStatus.denied;

      debugPrint('[PERM] Bluetooth: ${permBluetooth.value}');
      debugPrint('[PERM] BluetoothScan: ${permBluetoothScan.value}');
      debugPrint('[PERM] BluetoothConnect: ${permBluetoothConnect.value}');
      debugPrint('[PERM] Location: ${permLocation.value}');

      return arePermissionsGranted;
    } catch (e) {
      debugPrint('[PERM] Error requesting permissions: $e');
      return false;
    }
  }

  // ─── Scanning ──────────────────────────────────────────────────────
  Future<void> scanDevices() async {
    final granted = await requestBluetoothPermissions();
    if (!granted) {
      final denied = [
        if (!permBluetooth.value.isGranted) 'Bluetooth',
        if (!permBluetoothScan.value.isGranted) 'Bluetooth Scan',
        if (!permBluetoothConnect.value.isGranted) 'Bluetooth Connect',
        if (!permLocation.value.isGranted) 'Ubicación',
      ];
      Get.snackbar(
        '🔒 Permisos denegados',
        'Los siguientes permisos son necesarios:\n${denied.join(', ')}',
        backgroundColor: Colors.orange.shade700,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 5),
        icon: const Icon(Icons.security, color: Colors.white),
      );
      return;
    }

    isScanning.value = true;
    devices.clear();
    debugPrint('[SCAN] Starting Bluetooth scan...');

    try {
      final results = await FlutterThermalPrinterPlus.scanBluetoothDevices();
      debugPrint(
        '[SCAN] Native returned ${results.length} device(s): ${results.map((d) => "${d.name} (${d.address})").join(", ")}',
      );
      devices.assignAll(results);

      if (results.isEmpty) {
        debugPrint(
          '[SCAN] bondedDevices is empty. '
          'Check: (1) printer is paired in Android Settings, '
          '(2) BLUETOOTH_CONNECT permission was granted, '
          '(3) Bluetooth is ON',
        );
      }
    } on PlatformException catch (e) {
      final code = e.code;
      final message = e.message ?? 'Error desconocido';
      debugPrint('[SCAN] PlatformException: [$code] $message');

      String userMsg;
      switch (code) {
        case 'PERMISSION_DENIED':
          userMsg = 'Permiso Bluetooth denegado. Revisá la configuración.';
          break;
        case 'BLUETOOTH_NOT_AVAILABLE':
          userMsg = 'Bluetooth no disponible en este dispositivo.';
          break;
        case 'BLUETOOTH_DISABLED':
          userMsg = 'Bluetooth está apagado. Activálo e intentá de nuevo.';
          isBluetoothOn.value = false;
          break;
        default:
          userMsg = message;
      }

      Get.snackbar(
        '❌ Error de escaneo',
        userMsg,
        backgroundColor: Colors.red.shade700,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 5),
        icon: const Icon(Icons.error_outline, color: Colors.white),
      );
    } catch (e) {
      debugPrint('[SCAN] Unexpected error: $e');
      Get.snackbar(
        '❌ Error inesperado',
        '$e',
        backgroundColor: Colors.red.shade700,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 5),
      );
    } finally {
      try {
        await FlutterThermalPrinterPlus.stopBluetoothScan();
      } catch (_) {}
      isScanning.value = false;
      debugPrint('[SCAN] Scan finished.');
    }
  }

  // ─── Quick connection attempt via known address ──────────────────
  Future<void> tryConnectToAddress(String address) async {
    if (address.isEmpty) return;

    isScanning.value = true;
    debugPrint('[CONNECT] Attempting direct connection to $address...');

    try {
      final results = await FlutterThermalPrinterPlus.scanBluetoothDevices();
      final match = results.where((d) => d.address == address).toList();

      if (match.isNotEmpty) {
        debugPrint('[CONNECT] Found in bonded list, connecting...');
        await connectToPrinter(match.first);
      } else {
        debugPrint('[CONNECT] Not in bonded list, trying direct connect...');
        final success = await FlutterThermalPrinterPlus.connectBluetooth(
          address,
        );
        if (success) {
          isConnected.value = true;
          printerAddress.value = address;
          printerName.value = 'Impresora ($address)';
        }
      }
    } catch (e) {
      debugPrint('[CONNECT] Error: $e');
    } finally {
      isScanning.value = false;
    }
  }

  // ─── Connection ────────────────────────────────────────────────────
  Future<void> connectToPrinter(PrinterInfo printer) async {
    try {
      debugPrint(
        '[CONNECT] Connecting to ${printer.name} (${printer.address})...',
      );
      final success = await FlutterThermalPrinterPlus.connectBluetooth(
        printer.address,
      );

      if (success) {
        isConnected.value = true;
        printerName.value = printer.name;
        printerAddress.value = printer.address;
        debugPrint('[CONNECT] Connected successfully.');
      } else {
        debugPrint('[CONNECT] Connection returned false.');
        Get.snackbar(
          'Error',
          'No se pudo conectar a ${printer.name}',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      debugPrint('[CONNECT] Connection error: $e');
      Get.snackbar(
        'Error de conexión',
        '$e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Future<void> disconnect() async {
    try {
      await FlutterThermalPrinterPlus.disconnectBluetooth();
    } catch (_) {}
    isConnected.value = false;
    printerName.value = '';
    printerAddress.value = '';
  }

  // ─── File loading ──────────────────────────────────────────────────
  Future<void> loadFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      final name = file.name;

      Uint8List? bytes = file.bytes;

      if (bytes == null && file.path != null) {
        debugPrint('[FILE] bytes null, reading from path: ${file.path}');
        final ioFile = File(file.path!);
        if (await ioFile.exists()) {
          bytes = await ioFile.readAsBytes();
          debugPrint('[FILE] read ${bytes.length} bytes from path');
        }
      }

      if (bytes == null || bytes.isEmpty) {
        Get.snackbar(
          'Error',
          'No se pudieron leer los bytes del archivo',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      clearFile();

      _fileBytes = bytes;
      fileName.value = name;
      isFileLoaded.value = true;

      if (name.toLowerCase().endsWith('.pdf')) {
        await _processPdf(bytes);
      } else {
        await _processImage(bytes);
      }
    } catch (e) {
      debugPrint('[FILE] Load error: $e');
      Get.snackbar(
        'Error',
        'Error al cargar archivo: $e',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  Future<void> _processPdf(Uint8List bytes) async {
    isPdf.value = true;
    _pdfDoc = await PdfDocument.openData(bytes);

    if (_pdfDoc == null || _pdfDoc!.pagesCount == 0) {
      Get.snackbar(
        'Error',
        'El PDF está vacío o no se pudo abrir',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    final page = await _pdfDoc!.getPage(1);
    final render = await page.render(
      width: page.width * 2,
      height: page.height * 2,
      format: PdfPageImageFormat.png,
      backgroundColor: '#FFFFFF',
    );
    await page.close();

    if (render != null) {
      previewBytes.value = render.bytes;
    }
  }

  Future<void> _processImage(Uint8List bytes) async {
    isPdf.value = false;
    previewBytes.value = bytes;
  }

  void clearFile() {
    _fileBytes = null;
    _pdfDoc?.close();
    _pdfDoc = null;
    fileName.value = '';
    isFileLoaded.value = false;
    isPdf.value = false;
    previewBytes.value = null;
  }

  // ─── Printing ──────────────────────────────────────────────────────
  Future<void> printFile() async {
    if (_fileBytes == null) {
      Get.snackbar(
        'Error',
        'No hay archivo cargado',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    if (!isConnected.value) {
      Get.snackbar(
        'Error',
        'No hay impresora conectada',
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    isPrinting.value = true;

    try {
      final success = isPdf.value && _pdfDoc != null
          ? await _printPdf()
          : await _printImage();

      isPrinting.value = false;

      if (success) {
        Get.snackbar(
          '✅ Impresión exitosa',
          'El archivo se imprimió correctamente',
          backgroundColor: Colors.green,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 4),
          icon: const Icon(Icons.check_circle, color: Colors.white),
        );
      } else {
        Get.snackbar(
          '❌ Error de impresión',
          'La impresora no respondió',
          backgroundColor: Colors.red.shade700,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 5),
          icon: const Icon(Icons.error_outline, color: Colors.white),
        );
      }
    } catch (e) {
      isPrinting.value = false;
      debugPrint('Print error: $e');
      Get.snackbar(
        '❌ Error de impresión',
        '$e',
        backgroundColor: Colors.red.shade700,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 5),
        icon: const Icon(Icons.error_outline, color: Colors.white),
      );
    }
  }

  /// Process raw image bytes (PNG/JPG) into a full ESC/POS raster command.
  /// * Stretches image to full paper width
  /// * Auto-crops trailing whitespace
  /// * Adds a configurable bottom margin
  Uint8List _imageToEscPosRaster(
    Uint8List imageBytes, {
    required int paperWidth,
  }) {
    // 1. Decode
    final original = img.decodeImage(imageBytes);
    if (original == null) {
      debugPrint('[IMG] decodeImage returned null');
      return Uint8List(0);
    }

    // 2. Always stretch/shrink to FULL paper width
    final image = img.copyResize(original, width: paperWidth);

    // 3. Convert to grayscale
    final grey = img.grayscale(image);

    final w = grey.width;
    final h = grey.height;
    final rowBytes = (w + 7) ~/ 8;

    // We'll build the raster and track which rows have content in one pass
    final rasterData = Uint8List(rowBytes * h);
    final hasContent = List.filled(h, false);

    // 4. Threshold each pixel → 1-bit raster (MSB first, 1 = black)
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final pixel = grey.getPixel(x, y);
        if (pixel.r < 128) {
          // Black dot
          final byteIdx = y * rowBytes + (x >> 3);
          final bitIdx = 7 - (x & 7);
          rasterData[byteIdx] |= (1 << bitIdx);
          hasContent[y] = true;
        }
      }
    }

    // 5. Auto-crop: find last row that has any black pixel
    int lastContentRow = -1;
    for (int y = h - 1; y >= 0; y--) {
      if (hasContent[y]) {
        lastContentRow = y;
        break;
      }
    }

    // 6. Compute cropped height with bottom margin
    final croppedHeight = lastContentRow >= 0
        ? (lastContentRow + 1)
        : h; // fallback: uncropped if all-white image

    final safeHeight = croppedHeight.clamp(0, h);
    final croppedSize = rowBytes * safeHeight;

    debugPrint(
      '[IMG] ${w}x$h → crop to ${safeHeight}rows (last content: $lastContentRow) '
      '→ ${rowBytes}b/row × ${safeHeight}rows = ${croppedSize}B',
    );

    // 7. Build GS v 0 m command with cropped data
    final cmd = <int>[];
    cmd.addAll([0x1D, 0x76, 0x30, 0x00]); // GS v 0, m = 0 (normal)
    cmd.addAll([rowBytes & 0xFF, (rowBytes >> 8) & 0xFF]); // xL xH
    cmd.addAll([safeHeight & 0xFF, (safeHeight >> 8) & 0xFF]); // yL yH
    cmd.addAll(rasterData.sublist(0, croppedSize));

    return Uint8List.fromList(cmd);
  }

  Future<bool> _printPdf() async {
    final doc = _pdfDoc!;
    final paperWidth = selectedPaperSize.value.width;
    final builder = PrintBuilder(selectedPaperSize.value);

    for (int i = 1; i <= doc.pagesCount; i++) {
      final page = await doc.getPage(i);
      final render = await page.render(
        width: page.width * 4,
        height: page.height * 4,
        format: PdfPageImageFormat.png,
        backgroundColor: '#FFFFFF',
      );
      await page.close();

      if (render != null) {
        final raster = _imageToEscPosRaster(
          render.bytes,
          paperWidth: paperWidth,
        );
        if (raster.isNotEmpty) {
          builder.addRawBytes(raster);
        }
      }

      builder.feed(2);
    }

    builder.cut();
    return FlutterThermalPrinterPlus.print(builder);
  }

  Future<bool> _printImage() async {
    final paperWidth = selectedPaperSize.value.width;
    final builder = PrintBuilder(selectedPaperSize.value);
    final raster = _imageToEscPosRaster(_fileBytes!, paperWidth: paperWidth);

    if (raster.isEmpty) {
      throw Exception('No se pudo procesar la imagen');
    }

    builder.addRawBytes(raster);
    builder.feed(2).cut();
    return FlutterThermalPrinterPlus.print(builder);
  }
}
