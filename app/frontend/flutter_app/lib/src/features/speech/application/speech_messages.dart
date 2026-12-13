import '../domain/speech_models.dart';

/// User-facing Vietnamese guidance.
String speechFailureMessage(SpeechFailureCode code) => switch (code) {
  SpeechFailureCode.permissionDenied => 'Ứng dụng cần quyền micro để nghe bạn nói. Nhấn “Bắt đầu nói” lại và chọn Cho phép.',
  SpeechFailureCode.permissionPermanentlyDenied => 'Quyền micro đang bị chặn. Mở Cài đặt ứng dụng › Quyền › Micro và chọn Cho phép.',
  SpeechFailureCode.unsupported =>
    'Thiết bị hoặc nền tảng này chưa hỗ trợ nhận diện giọng nói.',
  SpeechFailureCode.recorderUnavailable =>
    'Không ghi âm được. Hãy đóng ứng dụng khác đang dùng micro rồi thử lại.',
  SpeechFailureCode.interrupted =>
    'Ghi âm bị gián đoạn (ví dụ có cuộc gọi). Hãy thử lại.',
  SpeechFailureCode.unsupportedFormat =>
    'Định dạng âm thanh của thiết bị chưa được hỗ trợ.',
  SpeechFailureCode.emptyAudio =>
    'Không nhận được âm thanh từ micro. Kiểm tra micro rồi thử lại.',
  SpeechFailureCode.noSpeech =>
    'Chưa nghe thấy giọng nói. Hãy đưa micro lại gần và nói rõ hơn.',
  SpeechFailureCode.network =>
    'Mất kết nối mạng. Nhận diện giọng nói cần Internet.',
  SpeechFailureCode.timeout => 'Máy chủ phản hồi quá lâu. Hãy thử lại.',
  SpeechFailureCode.unauthenticated =>
    'Hãy đăng nhập để dùng nhận diện giọng nói.',
  SpeechFailureCode.rateLimited =>
    'Bạn thử quá nhiều lần. Đợi một phút rồi thử lại.',
  SpeechFailureCode.notConfigured => 'Hệ thống nhận diện giọng nói chưa được cấu hình. Vui lòng liên hệ quản trị viên.',
  SpeechFailureCode.credentialsRejected => 'Cấu hình nhận diện giọng nói trên máy chủ bị nhà cung cấp từ chối. Hãy kiểm tra khóa và quyền dịch vụ trong môi trường chạy backend.',
  SpeechFailureCode.providerNetwork => 'Máy chủ ứng dụng không kết nối được với dịch vụ nhận diện. Kiểm tra mạng/DNS đi ra của backend.',
  SpeechFailureCode.providerRateLimited => 'Nhà cung cấp giới hạn yêu cầu nhận diện. Kiểm tra hạn mức hoặc đợi rồi thử lại.',
  SpeechFailureCode.providerInvalidResponse => 'Nhà cung cấp không chấp nhận yêu cầu nhận diện. Kiểm tra cấu hình model/ngôn ngữ ở backend.',
  SpeechFailureCode.providerUnavailable =>
    'Nhà cung cấp nhận diện hiện không khả dụng. Hãy thử lại sau.',
  SpeechFailureCode.serviceUnavailable || SpeechFailureCode.invalidResponse =>
    'Hệ thống nhận diện giọng nói đang tạm gián đoạn. Hãy thử lại sau.',
};

String audioIssueMessage(AudioIssue issue) => switch (issue) {
  AudioIssue.backgroundNoise => 'Âm nền đang khá lớn. Hãy chuyển tới nơi yên tĩnh hơn hoặc nói gần micro hơn.',
  AudioIssue.tooQuiet => 'Âm lượng thấp. Hãy nói to hơn hoặc gần micro hơn.',
  AudioIssue.clipping =>
    'Âm thanh bị vỡ tiếng. Hãy đưa micro ra xa miệng một chút.',
};
