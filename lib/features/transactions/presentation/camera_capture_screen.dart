import 'dart:async';
import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Camera preview dùng được trên thiết bị thật, Android emulator và trình duyệt.
class CameraCaptureScreen extends StatefulWidget {
  const CameraCaptureScreen({
    super.key,
    this.showSkip = false,
    this.currentStep = 1,
    this.maxSteps = 3,
  });

  static const skipResult = '__skip_photo__';
  final bool showSkip;
  final int currentStep;
  final int maxSteps;

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _selectedCamera = 0;
  Object? _error;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initializeCamera());
  }

  Future<void> _initializeCamera([int cameraIndex = 0]) async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('Không tìm thấy camera khả dụng.');

      final safeIndex = cameraIndex.clamp(0, cameras.length - 1);
      final oldController = _controller;
      final controller = CameraController(
        cameras[safeIndex],
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      _controller = controller;
      await oldController?.dispose();
      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameras = cameras;
        _selectedCamera = safeIndex;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      unawaited(controller.dispose());
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_initializeCamera(_selectedCamera));
    }
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }
    setState(() => _capturing = true);
    try {
      final photo = await controller.takePicture();
      var result = photo.path;
      if (kIsWeb) {
        final bytes = await photo.readAsBytes();
        result = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      }
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    await _initializeCamera((_selectedCamera + 1) % _cameras.length);
  }

  Future<void> _pickFromGallery() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1440,
    );
    if (photo != null && mounted) Navigator.pop(context, photo.path);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;

    return Scaffold(
      backgroundColor: const Color(0xFF101011),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Row(
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Hủy'),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF202834),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.edit_square,
                            size: 17, color: Color(0xFF6EADE5)),
                        const SizedBox(width: 6),
                        Text('${widget.currentStep}/${widget.maxSteps}',
                            style: const TextStyle(
                                color: Color(0xFF6EADE5),
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(34),
                  child: Container(
                    color: const Color(0xFF1D1D21),
                    child: _error != null
                        ? _CameraError(
                            error: _error!, onRetry: _initializeCamera)
                        : !ready
                            ? const Center(child: CircularProgressIndicator())
                            : Stack(
                                fit: StackFit.expand,
                                children: [
                                  CameraPreview(controller),
                                  Positioned(
                                    left: 16,
                                    top: 16,
                                    child: IconButton.filled(
                                      tooltip: 'Đèn flash',
                                      onPressed: () async {
                                        final mode =
                                            controller.value.flashMode ==
                                                    FlashMode.off
                                                ? FlashMode.auto
                                                : FlashMode.off;
                                        await controller.setFlashMode(mode);
                                        if (mounted) setState(() {});
                                      },
                                      style: IconButton.styleFrom(
                                          backgroundColor: Colors.black54),
                                      icon: Icon(
                                        controller.value.flashMode ==
                                                FlashMode.off
                                            ? Icons.flash_off_rounded
                                            : Icons.flash_auto_rounded,
                                      ),
                                    ),
                                  ),
                                  if (_cameras.length > 1)
                                    Positioned(
                                      right: 16,
                                      top: 16,
                                      child: IconButton.filled(
                                        tooltip: 'Đổi camera',
                                        onPressed: _switchCamera,
                                        style: IconButton.styleFrom(
                                            backgroundColor: Colors.black54),
                                        icon: const Icon(
                                            Icons.cameraswitch_rounded),
                                      ),
                                    ),
                                ],
                              ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: ready && !_capturing ? _takePicture : null,
              child: Container(
                width: 88,
                height: 88,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C5CFF), Color(0xFFFF3CAC)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF3CAC).withValues(alpha: .28),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black, width: 4),
                  ),
                  child: _capturing
                      ? const Padding(
                          padding: EdgeInsets.all(18),
                          child: CircularProgressIndicator(),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.tonalIcon(
              onPressed: _pickFromGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Chọn từ thư viện'),
              style: FilledButton.styleFrom(
                foregroundColor: const Color(0xFFFF52E1),
                backgroundColor: const Color(0xFF3A1640),
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
            ),
            if (widget.showSkip)
              TextButton(
                onPressed: () =>
                    Navigator.pop(context, CameraCaptureScreen.skipResult),
                child: const Text('Bỏ qua ảnh'),
              )
            else
              const SizedBox(height: 14),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error, required this.onRetry});

  final Object error;
  final Future<void> Function([int]) onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined,
                  color: Colors.white70, size: 54),
              const SizedBox(height: 16),
              const Text(
                'Không mở được camera',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text('$error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => onRetry(),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
}
