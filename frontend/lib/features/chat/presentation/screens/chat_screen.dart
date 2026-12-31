import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

class _ChatMessage {
  final String text;
  final bool isUser;
  final DateTime time;

  _ChatMessage({required this.text, required this.isUser, required this.time});
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  final List<_ChatMessage> _messages = [
    _ChatMessage(
      text: 'Olá! Sou o assistente do DayHub. Em breve poderei te ajudar com suas finanças, tarefas e muito mais.',
      isUser: false,
      time: DateTime.now(),
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(
        _ChatMessage(text: text, isUser: true, time: DateTime.now()),
      );
      // Resposta simulada — será substituída pela integração real com a LLM.
      _messages.add(
        _ChatMessage(
          text: 'Ainda não estou conectado a um modelo de verdade — essa parte chega em uma sprint futura.',
          isUser: false,
          time: DateTime.now(),
        ),
      );
    });

    _controller.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('CHAT')),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                return _MessageBubble(message: message, isDark: isDark);
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: 'Digite uma mensagem...',
                      ),
                      onSubmitted: (_) => _send(),
                      textInputAction: TextInputAction.send,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final _ChatMessage message;
  final bool isDark;

  const _MessageBubble({required this.message, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final align = message.isUser ? Alignment.centerRight : Alignment.centerLeft;

    final bubbleColor = message.isUser
        ? (isDark ? AppColors.accentRed : AppColors.accentRedLight)
        : (isDark ? AppColors.blackSurface : Colors.grey.shade200);

    final textColor = message.isUser
        ? (isDark ? AppColors.black : AppColors.white)
        : (isDark ? AppColors.lightText : AppColors.darkText);

    return Align(
      alignment: align,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: bubbleColor,
          border: message.isUser
              ? null
              : Border.all(
                  color: isDark
                      ? AppColors.accentRedMuted
                      : Colors.grey.shade400,
                ),
        ),
        child: Text(
          message.text,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontSize: 14, color: textColor),
        ),
      ),
    );
  }
}
