import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/di/injection.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../domain/entities/book.dart';
import 'isbn_lookup_cubit.dart';

/// Неделя 11: сканер ISBN через камеру устройства (mobile_scanner / CameraX + ML Kit).
/// Найденная книга открывается в форме добавления, иначе форма заполняется только ISBN.
class IsbnScannerPage extends StatelessWidget {
  const IsbnScannerPage({super.key, this.scannerBuilder});

  /// Подмена превью камеры в widget-тестах (в тестах нет камеры).
  @visibleForTesting
  final Widget Function(BuildContext context, void Function(String? code) onCode)? scannerBuilder;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<IsbnLookupCubit>(
      create: (_) => getIt<IsbnLookupCubit>(),
      child: _ScannerView(scannerBuilder: scannerBuilder),
    );
  }
}

class _ScannerView extends StatefulWidget {
  const _ScannerView({this.scannerBuilder});

  final Widget Function(BuildContext context, void Function(String? code) onCode)? scannerBuilder;

  @override
  State<_ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<_ScannerView> {
  MobileScannerController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.scannerBuilder == null) {
      _controller = MobileScannerController(
        // ISBN печатается как EAN-13 (978/979…); ISBN-10 встречается в старых кодах EAN-8/UPC.
        formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onCode(String? code) => context.read<IsbnLookupCubit>().lookup(code);

  void _onDetect(BarcodeCapture capture) {
    for (final b in capture.barcodes) {
      if (b.rawValue != null) {
        _onCode(b.rawValue);
        return;
      }
    }
  }

  void _openForm(Book book) => context.pushReplacementNamed(AppRoutes.add, extra: book);

  void _onState(BuildContext context, IsbnLookupState state) {
    final s = context.s;
    final messenger = ScaffoldMessenger.of(context);
    switch (state.status) {
      case IsbnLookupStatus.found:
        _openForm(state.book!);
      case IsbnLookupStatus.notFound:
        messenger.showSnackBar(SnackBar(content: Text(s.isbnNotFound(state.isbn!))));
        final now = DateTime.now();
        _openForm(Book(
          id: now.microsecondsSinceEpoch.toString(),
          title: '',
          author: '',
          isbn: state.isbn,
          addedAt: now,
          updatedAt: now,
        ));
      case IsbnLookupStatus.invalid:
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(s.isbnNotValid)));
        context.read<IsbnLookupCubit>().reset();
      case IsbnLookupStatus.failure:
        messenger.showSnackBar(SnackBar(
          content: Text(s.failureMessage(state.failure)),
          action: SnackBarAction(label: s.retry, onPressed: () => _onCode(state.isbn)),
        ));
      case IsbnLookupStatus.idle:
      case IsbnLookupStatus.loading:
        break;
    }
  }

  Future<void> _enterManually() async {
    final code = await showDialog<String>(context: context, builder: (_) => const _IsbnDialog());
    if (code != null && mounted) _onCode(code);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final controller = _controller;
    return BlocListener<IsbnLookupCubit, IsbnLookupState>(
      listener: _onState,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.scanIsbn),
          actions: [
            if (controller != null) ...[
              IconButton(
                tooltip: s.toggleTorch,
                icon: const Icon(Icons.flash_on),
                onPressed: controller.toggleTorch,
              ),
              IconButton(
                tooltip: s.switchCamera,
                icon: const Icon(Icons.cameraswitch_outlined),
                onPressed: controller.switchCamera,
              ),
            ],
          ],
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.scannerBuilder != null)
              widget.scannerBuilder!(context, _onCode)
            else
              MobileScanner(
                controller: controller,
                onDetect: _onDetect,
                errorBuilder: (context, error, _) => _ScannerError(error: error),
              ),
            const _ScanFrame(),
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BlocBuilder<IsbnLookupCubit, IsbnLookupState>(
                      builder: (context, state) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              if (state.status == IsbnLookupStatus.loading)
                                const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              else
                                const Icon(Icons.qr_code_scanner),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  state.status == IsbnLookupStatus.loading
                                      ? '${s.lookingUpIsbn} ${state.isbn}'
                                      : s.scanIsbnHint,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: _enterManually,
                      icon: const Icon(Icons.keyboard),
                      label: Text(s.enterIsbnManually),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Container(
          width: 280,
          height: 150,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white, width: 3),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

class _ScannerError extends StatelessWidget {
  const _ScannerError({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final text = error.errorCode == MobileScannerErrorCode.permissionDenied
        ? s.cameraPermissionDenied
        : s.scannerUnavailable;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, size: 48),
              const SizedBox(height: 12),
              Text(text, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _IsbnDialog extends StatefulWidget {
  const _IsbnDialog();

  @override
  State<_IsbnDialog> createState() => _IsbnDialogState();
}

class _IsbnDialogState extends State<_IsbnDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AlertDialog(
      title: Text(s.enterIsbnManually),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\dXx\- ]'))],
        decoration: InputDecoration(labelText: s.isbnField, border: const OutlineInputBorder()),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text), child: Text(s.find)),
      ],
    );
  }
}
