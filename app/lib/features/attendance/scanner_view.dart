import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../l10n/app_localizations.dart';

/// Kamera görünümü; testlerde sahte bir görünümle değiştirilir.
typedef ScannerViewBuilder = Widget Function(ValueChanged<String> onCode);

final scannerViewProvider = Provider<ScannerViewBuilder>(
  (ref) =>
      (onCode) => CameraScannerView(onCode: onCode),
);

/// ML Kit / Apple Vision tabanlı QR tarayıcı (FR-60).
class CameraScannerView extends StatefulWidget {
  const CameraScannerView({super.key, required this.onCode});

  final ValueChanged<String> onCode;

  @override
  State<CameraScannerView> createState() => _CameraScannerViewState();
}

class _CameraScannerViewState extends State<CameraScannerView> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            for (final code in capture.barcodes) {
              final raw = code.rawValue;
              if (raw != null && raw.isNotEmpty) {
                widget.onCode(raw);
                return;
              }
            }
          },
          errorBuilder: (context, error) => _CameraError(error: error),
        ),
        const _ScanFrame(),
        Positioned(
          bottom: 32,
          left: 0,
          right: 0,
          child: Center(
            child: ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, state, _) => IconButton.filledTonal(
                iconSize: 28,
                tooltip: l10n.torch,
                icon: Icon(state.torchState == TorchState.on ? Icons.flash_on : Icons.flash_off),
                onPressed: state.torchState == TorchState.unavailable
                    ? null
                    : _controller.toggleTorch,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.biggest.shortestSide * 0.7;
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: side,
                height: side,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 3),
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              Positioned(
                top: (constraints.maxHeight - side) / 2 - 48,
                left: 24,
                right: 24,
                child: Text(
                  l10n.scanHint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    shadows: [Shadow(blurRadius: 6)],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, color: Colors.white, size: 56),
              const SizedBox(height: 16),
              Text(
                denied ? l10n.cameraDenied : l10n.cameraError,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              if (denied) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: openAppSettings, child: Text(l10n.openSettings)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
