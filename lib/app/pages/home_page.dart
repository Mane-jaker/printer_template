import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_thermal_printer_plus/models/paper_size.dart';

import '../controllers/printer_controller.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(PrinterController());

    return Scaffold(
      appBar: AppBar(title: const Text('Impresora ESC/POS')),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Status cards ───────────────────────────────────
            _buildStatusCard(
              context,
              icon: Icons.bluetooth,
              label: 'Impresora',
              isActive: controller.isConnected,
              onTap: () => _showPrinterDialog(context, controller),
              value: Obx(
                () => Text(
                  controller.printerName.value.isEmpty
                      ? 'No conectada'
                      : controller.printerName.value,
                  style: TextStyle(
                    color: controller.isConnected.value
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _buildStatusCard(
              context,
              icon: Icons.description_outlined,
              label: 'Archivo',
              isActive: controller.isFileLoaded,
              onTap: controller.isPrinting.value ? null : controller.loadFile,
              value: Obx(
                () => Text(
                  controller.fileName.value.isEmpty
                      ? 'Ninguno'
                      : controller.fileName.value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(height: 8),
            // ── Permission indicator ───────────────────────────
            _PermissionIndicator(controller: controller),
            const SizedBox(height: 10),
            // ── Paper size selector ────────────────────────────
            _PaperSizeSelector(controller: controller),
            const SizedBox(height: 16),

            // ── Preview area ───────────────────────────────────
            Expanded(child: _PreviewSection(controller: controller)),
            const SizedBox(height: 20),

            // ── Action buttons ─────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _ActionButton(
                    icon: Icons.bluetooth,
                    label: 'Conectar',
                    onTap: () => _showPrinterDialog(context, controller),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionButton(
                    icon: Icons.folder_open,
                    label: 'Cargar',
                    onTap: controller.isPrinting.value
                        ? null
                        : controller.loadFile,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Print button ───────────────────────────────────
            Obx(
              () => SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed:
                      (controller.isConnected.value &&
                          controller.isFileLoaded.value &&
                          !controller.isPrinting.value)
                      ? controller.printFile
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    disabledBackgroundColor: Theme.of(
                      context,
                    ).disabledColor.withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 2,
                    shadowColor: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.4),
                  ),
                  child: controller.isPrinting.value
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Text(
                          'IMPRIMIR',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Status card widget ─────────────────────────────────────────
  Widget _buildStatusCard(
    BuildContext context, {
    required IconData icon,
    required String label,
    required RxBool isActive,
    required Widget value,
    VoidCallback? onTap,
  }) {
    return Obx(
      () => InkWell(
        onTap: onTap,
        child: Card(
          color: isActive.value
              ? Theme.of(
                  context,
                ).colorScheme.primaryContainer.withValues(alpha: 0.4)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: isActive.value
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey,
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    value,
                  ],
                ),
                const Spacer(),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isActive.value ? Colors.green : Colors.grey.shade400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Printer selection dialog ──────────────────────────────────
  void _showPrinterDialog(BuildContext context, PrinterController controller) {
    // Trigger scan when opening dialog
    controller.scanDevices();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dispositivos Bluetooth'),
        content: SizedBox(
          width: double.maxFinite,
          child: Obx(() {
            if (controller.isScanning.value) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Buscando dispositivos...'),
                    ],
                  ),
                ),
              );
            }

            if (controller.devices.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    'No se encontraron dispositivos',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              );
            }

            return SizedBox(
              height: 300,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: controller.devices.length,
                itemBuilder: (_, i) {
                  final device = controller.devices[i];
                  return ListTile(
                    leading: const Icon(Icons.print, color: Colors.green),
                    title: Text(
                      device.name.isNotEmpty ? device.name : 'Sin nombre',
                    ),
                    subtitle: Text(device.address),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      controller.connectToPrinter(device);
                      Get.back();
                    },
                  );
                },
              ),
            );
          }),
        ),
        actions: [
          TextButton.icon(
            onPressed: controller.isScanning.value
                ? null
                : controller.scanDevices,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Buscar'),
          ),
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }
}

// ─── Preview section ──────────────────────────────────────────────
class _PreviewSection extends StatelessWidget {
  final PrinterController controller;

  const _PreviewSection({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final bytes = controller.previewBytes.value;

      if (bytes != null) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.memory(
            bytes,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                const Center(child: Text('Error al cargar la vista previa')),
          ),
        );
      }

      // Empty state
      return Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_upload_outlined,
                size: 48,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 12),
              Text(
                'Carga un PDF o imagen',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                'JPG, PNG, PDF',
                style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    });
  }
}

// ─── Action button ────────────────────────────────────────────────
// ─── Permission indicator ────────────────────────────────────────
class _PermissionIndicator extends StatelessWidget {
  final PrinterController controller;
  const _PermissionIndicator({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final allGranted = controller.arePermissionsGranted;
      return GestureDetector(
        onTap: () => controller.requestBluetoothPermissions(),
        child: Row(
          children: [
            Icon(
              allGranted ? Icons.check_circle : Icons.warning_amber_rounded,
              size: 14,
              color: allGranted ? Colors.green : Colors.orange,
            ),
            const SizedBox(width: 6),
            Text(
              allGranted ? 'Permisos OK' : 'Permisos pendientes — tocar',
              style: TextStyle(
                fontSize: 11,
                color: allGranted ? Colors.green.shade700 : Colors.orange,
              ),
            ),
          ],
        ),
      );
    });
  }
}

// ─── Paper size selector ─────────────────────────────────────────
class _PaperSizeSelector extends StatelessWidget {
  final PrinterController controller;
  const _PaperSizeSelector({required this.controller});

  static const _options = <PaperSize, String>{
    PaperSize.mm58: '58 mm',
    PaperSize.mm80: '80 mm',
    PaperSize.mm110: '110 mm',
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final current = controller.selectedPaperSize.value;
      return Row(
        children: [
          Icon(Icons.straighten, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Text(
            'Papel:',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
          const SizedBox(width: 8),
          DropdownButton<PaperSize>(
            value: current,
            isDense: true,
            underline: const SizedBox(),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
            items: _options.entries.map((e) {
              return DropdownMenuItem(value: e.key, child: Text(e.value));
            }).toList(),
            onChanged: (size) {
              if (size != null) controller.setPaperSize(size);
            },
          ),
        ],
      );
    });
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          side: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }
}
