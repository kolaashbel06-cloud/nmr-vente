import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'home_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _i, children: [
        HomeScreen(onGoTo: (i) => setState(() => _i = i)),
        const _Soon(Icons.explore, 'Explorer', 'Catalogue, recherche et filtres'),
        const _Soon(Icons.favorite, 'Favoris', 'Vos coups de cœur synchronisés'),
        const _Soon(Icons.download_for_offline, 'Bibliothèque', 'Vos achats et téléchargements'),
        const _ProfileTab(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (i) => setState(() => _i = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.explore), label: 'Explorer'),
          NavigationDestination(icon: Icon(Icons.favorite), label: 'Favoris'),
          NavigationDestination(icon: Icon(Icons.download_for_offline), label: 'Bibliothèque'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}

class _Soon extends StatelessWidget {
  const _Soon(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ShaderMask(
              shaderCallback: (r) => Brand.hero.createShader(r),
              child: Icon(icon, size: 80, color: Colors.white),
            ),
            const SizedBox(height: 14),
            Text(title,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(subtitle),
            const SizedBox(height: 6),
            const Text('Arrive à l\'étape suivante',
                style: TextStyle(color: Brand.orange, fontWeight: FontWeight.w800)),
          ]),
        ),
      );
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab();

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(padding: const EdgeInsets.all(18), children: [
          const GradientText('Profil',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: themeMode,
            builder: (_, mode, __) => Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Brand.violet, width: 2),
              ),
              child: SwitchListTile(
                secondary: const Icon(Icons.dark_mode, color: Brand.yellow),
                title: const Text('Mode sombre',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                value: mode == ThemeMode.dark,
                onChanged: (v) =>
                    setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
              ),
            ),
          ),
        ]),
      );
}
