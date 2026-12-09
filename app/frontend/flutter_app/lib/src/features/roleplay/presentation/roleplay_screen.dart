import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';

class ChatMessage {
  const ChatMessage({required this.text, required this.isUser});

  final String text;
  final bool isUser;
}

class RoleplayController extends Notifier<List<ChatMessage>> {
  @override
  List<ChatMessage> build() => const [
        ChatMessage(
          text: 'Hi! Welcome in. What can I get for you today?',
          isUser: false,
        ),
        ChatMessage(
          text: "I'd like a latte, please.",
          isUser: true,
        ),
        ChatMessage(
          text: 'Of course! Would you like it hot or iced?',
          isUser: false,
        ),
      ];

  void sendMessage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    state = [
      ...state,
      ChatMessage(text: trimmed, isUser: true),
      const ChatMessage(
        text: 'That sounds great! Can you tell me a little more?',
        isUser: false,
      ),
    ];
  }
}

final roleplayControllerProvider =
    NotifierProvider<RoleplayController, List<ChatMessage>>(
  RoleplayController.new,
);

/// 15 · AI Roleplay Chat Screen
class AiRoleplayScreen extends ConsumerStatefulWidget {
  const AiRoleplayScreen({super.key});

  @override
  ConsumerState<AiRoleplayScreen> createState() => _AiRoleplayScreenState();
}

class _AiRoleplayScreenState extends ConsumerState<AiRoleplayScreen> {
  final _inputController = TextEditingController();

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _send([String? quickText]) {
    final text = quickText ?? _inputController.text;
    if (text.trim().isEmpty) return;
    ref.read(roleplayControllerProvider.notifier).sendMessage(text);
    if (quickText == null) _inputController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(roleplayControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Luyện hội thoại với AI',
                subtitle: 'Luyện giao tiếp trong tình huống thực tế',
                showBack: true,
                onBack: () => context.pop(),
              ),
              LexiCard(
                child: Row(
                  children: [
                    const LexiIconBox(icon: Icons.local_cafe_rounded),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tại quán cà phê',
                            style: AppTypography.sectionTitle,
                          ),
                          Text(
                            'Gọi đồ uống · Cơ bản',
                            style: AppTypography.kicker,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    return Align(
                      alignment: msg.isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 11,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                        ),
                        decoration: BoxDecoration(
                          color: msg.isUser
                              ? AppColors.primary
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.stat),
                          border: msg.isUser
                              ? null
                              : Border.all(color: AppColors.line),
                        ),
                        child: Text(
                          msg.text,
                          style: AppTypography.meaning.copyWith(
                            color: msg.isUser ? Colors.white : AppColors.ink,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    LexiFilterChip(
                      label: 'Iced, please',
                      selected: false,
                      onTap: () => _send('I would like it iced.'),
                    ),
                    const SizedBox(width: 7),
                    LexiFilterChip(
                      label: 'Ask the price',
                      selected: false,
                      onTap: () => _send('How much is it?'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: LexiTextField(
                      controller: _inputController,
                      hintText: 'Nhập câu trả lời...',
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LexiButton(
                    label: 'Gửi',
                    icon: Icons.send_rounded,
                    onPressed: _send,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Luyện hội thoại với AI yêu cầu Internet và gọi qua backend / Edge Function bảo mật.',
                style: AppTypography.note,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

