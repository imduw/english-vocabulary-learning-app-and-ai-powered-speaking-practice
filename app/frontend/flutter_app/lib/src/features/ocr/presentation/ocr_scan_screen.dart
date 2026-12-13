import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../application/ocr_controller.dart';

/// 05 · OCR Scan Screen (opens the device camera automatically on mobile)
class OcrScanScreen extends ConsumerStatefulWidget {
  const OcrScanScreen({super.key});

  @override
  ConsumerState<OcrScanScreen> createState() => _OcrScanScreenState();
}

class _OcrScanScreenState extends ConsumerState<OcrScanScreen> {
  CameraController? _cameraController;
  bool _cameraReady = false;
  bool _cameraInitializing = false;
  String? _cameraError;

  bool get _supportsCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    if (_supportsCamera) {
      _initializeCamera();
    } else {
      _cameraError = 'Camera chỉ khả dụng trên ứng dụng Android hoặc iOS.';
    }
  }

  Future<void> _initializeCamera() async {
    if (!_supportsCamera || _cameraInitializing) return;
    _cameraInitializing = true;
    if (mounted) {
      setState(() {
        _cameraError = null;
      });
    }
    CameraController? candidate;
    try {
      final granted = await ref
          .read(ocrCaptureServiceProvider)
          .requestCameraPermission();
      if (!granted) {
        await _setCameraError(
          'Chưa có quyền dùng camera. Hãy cấp quyền Camera trong cài đặt ứng dụng rồi thử lại.',
        );
        return;
      }
      if (!mounted) return;

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _setCameraError('Không tìm thấy camera trên thiết bị này.');
        return;
      }
      if (!mounted) return;

      final camera = cameras.firstWhere(
        (description) => description.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      candidate = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await candidate.initialize();
      if (!mounted) return;
      setState(() {
        _cameraController = candidate;
        _cameraReady = true;
        _cameraInitializing = false;
        _cameraError = null;
      });
      candidate = null;
    } on CameraException catch (error) {
      await _setCameraError(
        'Không thể mở camera (${error.code}). Hãy thử lại.',
      );
    } on Exception {
      await _setCameraError(
        'Không thể mở camera. Kiểm tra quyền Camera rồi thử lại.',
      );
    } finally {
      await candidate?.dispose();
      if (mounted && _cameraInitializing) {
        setState(() => _cameraInitializing = false);
      }
    }
  }

  Future<void> _setCameraError(String message) async {
    final controller = _cameraController;
    _cameraController = null;
    if (mounted) {
      setState(() {
        _cameraReady = false;
        _cameraInitializing = false;
        _cameraError = message;
      });
    }
    await controller?.dispose();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    if (!_cameraReady || _cameraController == null) return;
    final ctrl = ref.read(ocrControllerProvider.notifier);
    ctrl.toggleFlash();
    final nextOn = ref.read(ocrControllerProvider).flashOn;
    try {
      await _cameraController!.setFlashMode(
        nextOn ? FlashMode.torch : FlashMode.off,
      );
    } on CameraException catch (error) {
      await _setCameraError('Không thể bật đèn flash (${error.code}).');
    }
  }

  Future<void> _capture() async {
    final controller = _cameraController;
    if (!_cameraReady || controller == null) return;
    try {
      ref.read(ocrControllerProvider.notifier).resetForNewImage();
      final file = await controller.takePicture();
      final ok = await ref
          .read(ocrControllerProvider.notifier)
          .processImagePath(file.path);
      if (ok && mounted) {
        context.push(AppRoutes.ocrResult);
      }
    } on CameraException catch (error) {
      await _setCameraError('Không thể chụp ảnh (${error.code}). Hãy thử lại.');
    } on Exception {
      await _setCameraError('Không thể chụp ảnh. Hãy thử lại.');
    }
  }

  Future<void> _openCameraSettings() async {
    final opened = await openAppSettings();
    if (!opened && mounted) {
      await _setCameraError('Không thể mở cài đặt ứng dụng trên thiết bị này.');
    }
  }

  Future<void> _pickFromGallery() async {
    if (!_supportsCamera) {
      if (mounted) {
        await _setCameraError(
          'Chọn ảnh và nhận diện OCR hiện chỉ khả dụng trên Android hoặc iOS.',
        );
      }
      return;
    }
    ref.read(ocrControllerProvider.notifier).resetForNewImage();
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
                  gradient: AppColors.flashcardGradient(context),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.of(context).line),
                ),
                child: Stack(
                  children: [
                    if (_cameraReady && _cameraController != null)
                      Positioned.fill(child: CameraPreview(_cameraController!))
                    else
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_cameraInitializing)
                                CircularProgressIndicator(
                                  color: AppColors.of(context).primary,
                                )
                              else
                                Icon(
                                  Icons.no_photography_outlined,
                                  color: AppColors.of(context).textSecondary,
                                  size: 38,
                                ),
                              const SizedBox(height: 12),
                              Text(
                                _cameraInitializing
                                    ? 'Đang mở camera…'
                                    : _cameraError ?? 'Camera chưa sẵn sàng.',
                                textAlign: TextAlign.center,
                                style: AppTypography.kicker.copyWith(
                                  color: AppColors.of(context).ink,
                                ),
                              ),
                              if (!_cameraInitializing && _supportsCamera) ...[
                                const SizedBox(height: 10),
                                LexiButton(
                                  label: 'Thử lại',
                                  icon: Icons.refresh_rounded,
                                  variant: LexiButtonVariant.soft,
                                  small: true,
                                  onPressed: _initializeCamera,
                                ),
                                if (_cameraError?.contains(
                                      'quyền dùng camera',
                                    ) ??
                                    false)
                                  TextButton(
                                    onPressed: _openCameraSettings,
                                    child: const Text('Mở cài đặt ứng dụng'),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (_cameraReady)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Container(
                            margin: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: AppColors.of(context).primary,
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(
                                AppRadius.iconBox,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (ocr.isProcessing)
                      Positioned.fill(
                        child: ColoredBox(
                          color: Color(0x99000000),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.of(context).primary,
                            ),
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
                  style: AppTypography.note.copyWith(
                    color: AppColors.of(context).red,
                  ),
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
                  IgnorePointer(
                    ignoring: !_cameraReady,
                    child: Opacity(
                      opacity: _cameraReady ? 1 : 0.5,
                      child: LexiFilterChip(
                        label: ocr.flashOn ? 'Flash Bật' : 'Flash Tắt',
                        icon: ocr.flashOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        selected: ocr.flashOn,
                        onTap: _toggleFlash,
                      ),
                    ),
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
                      color: AppColors.of(context).primary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: !ocr.isProcessing && _cameraReady
                            ? _capture
                            : null,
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
                      color: AppColors.of(context).surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        side: BorderSide(color: AppColors.of(context).line),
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
                              ? AppColors.of(context).primary
                              : AppColors.of(context).ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Camera sẽ tự mở khi vào màn hình. Ảnh được nhận diện trực tiếp trên thiết bị.',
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
