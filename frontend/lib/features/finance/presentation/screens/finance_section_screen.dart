import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class FinanceSectionScreen extends StatelessWidget {
  const FinanceSectionScreen({
    required this.title,
    required this.icon,
    super.key,
  });

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title.toUpperCase()),
        leading: IconButton(
          tooltip: 'Voltar ao resumo financeiro',
          onPressed: () => context.go('/finance'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48),
              const SizedBox(height: 16),
              Text(
                'A área de $title será disponibilizada em uma próxima etapa.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
