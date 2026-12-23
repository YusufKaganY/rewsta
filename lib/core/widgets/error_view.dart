import 'package:material_ui/material_ui.dart';

// Liste ekranlarının "hata" durumu. İnternet kopması gibi geçici hatalarda
// kullanıcı uygulamayı kapatıp açmak yerine "Tekrar dene"ye basabilsin diye
// onRetry verilir.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    this.message = 'Bir şeyler ters gitti.',
    this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
