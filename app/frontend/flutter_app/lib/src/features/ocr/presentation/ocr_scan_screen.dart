import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/ocr_controller.dart';

/// 05 · OCR Scan Screen (Real Camera + ML Kit on mobile, graceful fallback on desktop/test)
class OcrScanScreen extends ConsumerStatefulWidget {
  const OcrScanScreen({super.key});

  @override
  ConsumerState<OcrScanScreen> createState() => _OcrScanScreenState();
}

class _OcrScanScreenState extends ConsumerState<OcrScanScreen> {
  CameraController? _cameraController;
  bool _cameraReady = false;

  @override
  void initState() {
    super.initState();
    _initCameraIfMobile();
  }

  Future<void> _initCameraIfMobile() async {
    final isMobile = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (!isMobile) return;

    try {
      final granted = await ref
          .read(ocrCaptureServiceProvider)
          .requestCameraPermission();
      if (!granted || !mounted) return;

      final cameras = await availableCameras();
      if (cameras.isEmpty || !mounted) return;

      final controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _cameraReady = true;
      });
    } catch (_) {
      // Fallback to sample preview when camera is unavailable
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    final ctrl = ref.read(ocrControllerProvider.notifier);
    ctrl.toggleFlash();
    final nextOn = ref.read(ocrControllerProvider).flashOn;
    if (_cameraReady && _cameraController != null) {
      try {
        await _cameraController!.setFlashMode(
          nextOn ? FlashMode.torch : FlashMode.off,
        );
      } catch (_) {}
    }
  }

  Future<void> _capture() async {
    if (_cameraReady && _cameraController != null) {
      try {
        final file = await _cameraController!.takePicture();
        final ok = await ref
            .read(ocrControllerProvider.notifier)
            .processImagePath(file.path);
        if (ok && mounted) {
          context.push(AppRoutes.ocrResult);
        }
        return;
      } catch (_) {}
    }
    if (mounted) {
      context.push(AppRoutes.ocrResult);
    }
  }

  Future<void> _pickFromGallery() async {
    final isMobile = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (!isMobile) {
      if (mounted) context.push(AppRoutes.ocrResult);
      return;
    }
    final ok = await ref.read(ocrControllerProvider.notifier).pickFromGallery();
    if (ok && mounted) {
      context.push(AppRoutes.ocrResult);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ocr = ref.watch(ocrControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Quét văn bản',
                subtitle: 'Đặt văn bản vào khung hình',
                showBack: true,
                onBack: () => context.pop(),
              ),
              Container(
                height: 300,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFDCE8E2), Color(0xFFF5EAD9)],
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Stack(
                  children: [
                    if (_cameraReady && _cameraController != null)
                      Positioned.fill(
                        child: CameraPreview(_cameraController!),
                      )
                    else
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Transform.rotate(
                            angle: -2 * math.pi / 180,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 22,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFFDF7),
                                borderRadius: BorderRadius.circular(AppRadius.xs),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x2039483A),
                                    blurRadius: 22,
                                    offset: Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Text(
                                'The best way to learn is to stay curious. Every small discovery can lead to a new opportunity. Be consistent and enjoy the journey.',
                                style: AppTypography.serifContext.copyWith(
                                  fontSize: 13,
                                  color: const Color(0xFF34443E),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          margin: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white, width: 2),
                            borderRadius: BorderRadius.circular(AppRadius.iconBox),
                          ),
                        ),
                      ),
                    ),
                    if (ocr.isProcessing)
                      const Positioned.fill(
                        child: ColoredBox(
                          color: Color(0x66000000),
                          child: Center(
                            child: CircularProgressIndicator(color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (ocr.errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  ocr.errorMessage!,
                  style: AppTypography.note.copyWith(color: AppColors.red),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Giữ văn bản nằm trong khung hình',
                    style: AppTypography.note,
                  ),
                  LexiFilterChip(
                    label: ocr.flashOn ? 'Flash Bật' : 'Flash Tắt',
                    icon: ocr.flashOn
                        ? Icons.flash_on_rounded
                        : Icons.flash_off_rounded,
                    selected: ocr.flashOn,
                    onTap: _toggleFlash,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  LexiButton(
                    label: 'Thư viện ảnh',
                    icon: Icons.photo_library_rounded,
                    variant: LexiButtonVariant.outline,
                    onPressed: ocr.isProcessing ? null : _pickFromGallery,
                  ),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 66,
                    height: 66,
                    child: Material(
                      color: AppColors.primary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: ocr.isProcessing ? null : _capture,
                        child: const Icon(
                          Icons.photo_camera_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: AppSpacing.minTouchTarget,
                    height: AppSpacing.minTouchTarget,
                    child: Material(
                      color: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        side: const BorderSide(color: AppColors.line),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        onTap: _toggleFlash,
                        child: Icon(
                          ocr.flashOn
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                          size: 20,
                          color: ocr.flashOn
                              ? AppColors.primary
                              : AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Tích hợp Camera + ML Kit Text Recognition trực tiếp trên thiết bị.',
                style: AppTypography.note,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
