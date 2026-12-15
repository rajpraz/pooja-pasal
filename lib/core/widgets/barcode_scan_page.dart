import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';

/// Opens the camera and returns the first barcode it reads, or null if the
/// seller backs out.
Future<String?> scanBarcode(BuildContext context) =>
    Navigator.of(context).push<String>(MaterialPageRoute(
        fullscreenDialog: true, builder: (_) => const BarcodeScanPage()));

class BarcodeScanPage extends StatefulWidget {
  const BarcodeScanPage({super.key});

  @override
  State<BarcodeScanPage> createState() => _BarcodeScanPageState();
}

class _BarcodeScanPageState extends State<BarcodeScanPage> {
  bool _done = false;

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final code in capture.barcodes) {
      final value = code.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        _done = true;
        Navigator.of(context).pop(value);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          title: Text(tr('Scan barcode')),
          backgroundColor: Colors.black,
          foregroundColor: Colors.white),
      body: Stack(alignment: Alignment.center, children: [
        MobileScanner(
          onDetect: _onDetect,
          errorBuilder: (context, error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                  tr('The camera could not start. Allow camera access in Settings, or type the code instead.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white)),
            ),
          ),
        ),
        IgnorePointer(
          child: Container(
            width: 260,
            height: 150,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 2),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        Positioned(
          bottom: 48,
          child: Text(tr('Point the camera at the barcode'),
              style: const TextStyle(color: Colors.white)),
        ),
      ]),
    );
  }
}
