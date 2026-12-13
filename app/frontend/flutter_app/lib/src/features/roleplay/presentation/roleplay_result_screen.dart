import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/local/app_database.dart';
import '../application/roleplay_controller.dart';

class AiRoleplayResultScreen extends ConsumerWidget {
  const AiRoleplayResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(roleplayControllerProvider).session;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Kết quả luyện hội thoại',
                showBack: true,
                onBack: () => context.pop(),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppColors.heroGradient,
                  borderRadius: BorderRadius.circular(AppRadius.stat),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.celebration_rounded,
                      color: Colors.white,
                      size: 40,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Bạn đã hoàn thành',
                      style: AppTypography.screenTitle.copyWith(
                        color: Colors.white,
                        fontSize: 23,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      session == null
                          ? 'Cùng xem lại phần nhận xét của bạn.'
                          : '${_personaTitle(session.persona)} · ${session.level ?? 'Thông dụng'} · ${session.exchanges} lượt hội thoại',
                      style: AppTypography.note.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (session?.report case final report?)
                _RoleplayReport(report: report)
              else
                const LexiCard(
                  child: Text(
                    'Phiên này chưa có nhận xét. Bạn có thể quay lại hội thoại hoặc bắt đầu phiên mới.',
                  ),
                ),
              const SizedBox(height: 12),
              const SizedBox(height: 10),
              Text(
                'Đánh giá dựa trên nội dung chữ; hệ thống không phân tích phát âm.',
                style: AppTypography.note,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            8,
            AppSpacing.screenHorizontal,
            8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LexiButton(
                label: 'Luyện phiên mới',
                icon: Icons.replay_rounded,
                fullWidth: true,
                onPressed: () {
                  ref.read(roleplayControllerProvider.notifier).resetSession();
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.aiRoleplay);
                  }
                },
              ),
              const SizedBox(height: 8),
              LexiButton(
                label: 'Quay lại hội thoại',
                variant: LexiButtonVariant.outline,
                fullWidth: true,
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleplayReport extends StatelessWidget {
  const _RoleplayReport({required this.report});

  final Map<String, dynamic> report;

  @override
  Widget build(BuildContext context) {
    final nextSteps = report['next_steps'];
    final steps = nextSteps is List
        ? nextSteps.whereType<String>().toList()
        : const <String>[];
    final encouragement = report['encouragement'];
    final mistakes = report['grammar_mistakes'];
    final alternatives = report['natural_alternatives'];

    return LexiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nhận xét buổi luyện', style: AppTypography.sectionTitle),
          const SizedBox(height: 4),
          for (final category in ['grammar', 'vocabulary', 'coherence'])
            if (report[category] is Map)
              _AssessmentRow(
                label: switch (category) {
                  'grammar' => 'Ngữ pháp',
                  'vocabulary' => 'Từ vựng',
                  _ => 'Mạch hội thoại',
                },
                assessment: Json.from(report[category] as Map),
              ),
          if (mistakes is List && mistakes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Một số điểm cần luyện', style: AppTypography.button),
            for (final item in mistakes.whereType<Map>())
              _CorrectionItem(
                original: item['original'],
                suggestion: item['correction'],
                explanation: item['explanation'],
              ),
          ],
          if (alternatives is List && alternatives.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Cách diễn đạt tự nhiên hơn', style: AppTypography.button),
            for (final item in alternatives.whereType<Map>())
              _CorrectionItem(
                original: item['original'],
                suggestion: item['suggestion'],
                explanation: item['explanation'],
              ),
          ],
          if (encouragement is String && encouragement.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.of(context).primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Text(encouragement, style: AppTypography.meaning),
            ),
          ],
          if (steps.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Bước tiếp theo', style: AppTypography.button),
            const SizedBox(height: 4),
            for (final step in steps)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.arrow_right_alt_rounded,
                      color: AppColors.of(context).primary,
                      size: 20,
                    ),
                    const SizedBox(width: 4),
                    Expanded(child: Text(step, style: AppTypography.note)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AssessmentRow extends StatelessWidget {
  const _AssessmentRow({required this.label, required this.assessment});

  final String label;
  final Map<String, dynamic> assessment;

  @override
  Widget build(BuildContext context) {
    final rating = assessment['rating'];
    final comment = assessment['comment'];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            color: AppColors.of(context).primary,
            size: 20,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(label, style: AppTypography.button),
                    if (rating is String)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).primarySoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _ratingLabel(rating),
                          style: AppTypography.kicker.copyWith(
                            color: AppColors.of(context).primary,
                          ),
                        ),
                      ),
                  ],
                ),
                if (comment is String && comment.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(comment, style: AppTypography.note),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CorrectionItem extends StatelessWidget {
  const _CorrectionItem({
    required this.original,
    required this.suggestion,
    required this.explanation,
  });

  final dynamic original;
  final dynamic suggestion;
  final dynamic explanation;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.of(context).background,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (original is String)
              Text(original as String, style: AppTypography.note),
            if (suggestion is String) ...[
              const SizedBox(height: 3),
              Text(
                '→ ${suggestion as String}',
                style: AppTypography.button.copyWith(
                  color: AppColors.of(context).primary,
                ),
              ),
            ],
            if (explanation is String &&
                (explanation as String).isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(explanation as String, style: AppTypography.note),
            ],
          ],
        ),
      ),
    );
  }
}

String _personaTitle(String persona) => switch (persona) {
  'barista' => 'Tại quán cà phê',
  'airport_staff' => 'Tại sân bay',
  'job_interviewer' => 'Phỏng vấn xin việc',
  'friend' => 'Trò chuyện cùng bạn',
  _ => persona.replaceAll('_', ' '),
};

String _ratingLabel(String value) => switch (value) {
  'needs_practice' => 'Cần luyện thêm',
  'developing' => 'Đang tiến bộ',
  'good' => 'Tốt',
  'strong' => 'Rất tốt',
  _ => value,
};
