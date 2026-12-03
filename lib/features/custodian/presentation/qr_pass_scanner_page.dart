import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/theme/app_theme.dart';

class QrPassScannerPage extends StatefulWidget {
  const QrPassScannerPage({super.key});

  @override
  State<QrPassScannerPage> createState() => _QrPassScannerPageState();
}

class _QrPassScannerPageState extends State<QrPassScannerPage> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  final TextEditingController _manualCodeController = TextEditingController();
  bool _hasScanned = false;

  @override
  void dispose() {
    _scannerController.dispose();
    _manualCodeController.dispose();
    super.dispose();
  }

  void _submitCode(String rawCode) {
    final clean = rawCode.trim();
    if (_hasScanned || clean.isEmpty) return;
    _hasScanned = true;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(clean);
  }

  Future<void> _showManualEntrySheet() async {
    final entered = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter Booking Pass Code'),
        content: TextField(
          controller: _manualCodeController,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Pass Code',
            hintText: 'e.g., LS-9697-PC01',
          ),
          onSubmitted: (value) => Navigator.of(ctx).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(ctx).pop(_manualCodeController.text.trim()),
            child: const Text('Use Code'),
          ),
        ],
      ),
    );
    if (!mounted || entered == null || entered.isEmpty) return;
    _submitCode(entered);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Scan Booking Pass QR',
          style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
        ),
        actions: [
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _scannerController,
            builder: (context, scannerState, _) {
              final torchAvailable =
                  scannerState.torchState != TorchState.unavailable;
              final torchOn = scannerState.torchState == TorchState.on;
              return IconButton(
                tooltip: 'Toggle Flashlight',
                onPressed: torchAvailable ? _scannerController.toggleTorch : null,
                icon: Icon(
                  torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  color: torchOn ? AppTheme.warningAmber : Colors.white,
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Switch Camera',
            onPressed: _scannerController.switchCamera,
            icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              controller: _scannerController,
              onDetect: (BarcodeCapture capture) {
                for (final barcode in capture.barcodes) {
                  final raw = barcode.rawValue?.trim() ?? '';
                  if (raw.isNotEmpty) {
                    _submitCode(raw);
                    break;
                  }
                }
              },
              overlayBuilder: (context, constraints) {
                final side = (constraints.biggest.shortestSide * 0.66).clamp(
                  190.0,
                  290.0,
                );
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: side,
                        height: side,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppTheme.primaryBlue,
                            width: 3,
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Align Student QR Booking Pass inside frame',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
              errorBuilder: (context, error) {
                final String reason =
                    error.errorCode == MobileScannerErrorCode.permissionDenied
                    ? 'Camera permission was denied. Allow camera access in your phone or browser settings, or enter the code manually below.'
                    : 'Camera unavailable (${error.errorCode.message}). Note: mobile browsers require HTTPS or localhost for camera access; install the Android APK or enter the Pass Code manually.';
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.videocam_off_rounded,
                              color: AppTheme.warningAmber,
                              size: 42,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              reason,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _manualCodeController,
                              style: const TextStyle(color: Colors.white),
                              decoration: const InputDecoration(
                                labelText: 'Manual Pass Code',
                                labelStyle: TextStyle(color: Colors.white70),
                                hintText: 'e.g., LS-9697-PC01',
                                hintStyle: TextStyle(color: Colors.white38),
                                filled: true,
                                fillColor: Color(0xFF0F172A),
                              ),
                              onSubmitted: _submitCode,
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    _submitCode(_manualCodeController.text),
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('Apply Pass Code'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              color: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Trouble scanning? Enter pass code manually.',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _showManualEntrySheet,
                    icon: const Icon(
                      Icons.keyboard_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'Type Code',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
