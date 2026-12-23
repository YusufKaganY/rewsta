import 'package:material_ui/material_ui.dart';

// Liste ekranlarının "yükleniyor" durumu. Her ekran kendi göstergesini
// yazmasın, hepsi aynı görünsün diye ortak.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}
