import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Alt gezinme çubuğunu taşıyan iskelet. StatefulShellRoute her sekmenin
// kendi gezinme geçmişini ayrı tutar: Akış'ta aşağı kaydırıp Profil'e geçen
// kullanıcı geri döndüğünde Akış'ı bıraktığı yerde bulur.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(int index) {
    // Zaten açık olan sekmeye tekrar basılırsa o sekmenin ilk sayfasına döner
    // (Instagram ve benzeri uygulamalardaki alışkanlık).
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onTap,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Akış',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Keşfet',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Mesajlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
