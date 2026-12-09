import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

abstract interface class OcrCaptureService {
  Future<bool> requestCameraPermission();
  Future<String?> pickAndRecognizeFromGallery();
  Future<String> recognizeFromFile(String filePath);
  Future<void> dispose();
}

class DeviceOcrCaptureService implements OcrCaptureService {
  DeviceOcrCaptureService({
    ImagePicker? picker,
    TextRecognizer? recognizer,
  })  : _picker = picker ?? ImagePicker(),
        _recognizer =
            recognizer ?? TextRecognizer(script: TextRecognitionScript.latin);

  final ImagePicker _picker;
  final TextRecognizer _recognizer;

  @override
  Future<bool> requestCameraPermission() async {
    final status = await Permission.camera.request();
    return status.isGranted || status.isLimited;
  }

  @override
  Future<String?> pickAndRecognizeFromGallery() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return null;
    return recognizeFromFile(picked.path);
  }

  @override
  Future<String> recognizeFromFile(String filePath) async {
    final inputImage = InputImage.fromFilePath(filePath);
    final recognized = await _recognizer.processImage(inputImage);
    return recognized.text.trim();
  }

  @override
  Future<void> dispose() => _recognizer.close();
}
