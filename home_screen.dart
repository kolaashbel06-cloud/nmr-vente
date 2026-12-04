import 'package:flutter/material.dart';
import '../data/explore_service.dart';
import '../data/notification_service.dart';
import '../data/push_service.dart';
import '../data/repository.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'login_gate_screen.dart';
import 'notifications_screen.dart';

const _icons = {
  'logos': Icons.auto_awesome,
  'affiches': Icons.campaign,
  'flyers': Icons.description,
  'cv': Icons.badge,
  'invitations': Icons.celebration,
  'reseaux-sociaux': Icons.share,
  'presentations': Icons.slideshow,
  'templates': Icons.dashboard_customize,
  'illustrations': Icons.brush,
  'autres': Icons.apps,
};

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onGoTo});
  final void Function(int) onGoTo;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Category>> _cats;
  late Future<List<Product>> _new;
  late Future<List<Product>> _best;
  late Future<List<Product>> _free;

  void _load() {
    _cats = Repo.categories();
    _new = Repo.products();
    _best = Repo.products(order: 'sales_count');
    _free = Repo.products(free: true);
  }

  @override
  void initState() {
    super.initState();
    NotificationService.watch();
    PushService.start();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          setState(_load);
          await Future.delayed(const Duration(milliseconds: 600));
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            _topBar(),
            _search(),
            _hero(),
            _categories(),
            _section('Nouveautés', Brand.magenta, _new,
                'Les premières créations arrivent bientôt. Revenez vite !'),
            _section('Meilleures ventes', Brand.orange, _best,
                'Aucune vente pour le moment.'),
            _section('Produits gratuits', Brand.cyan, _free,
                'Pas encore de ressource gratuite.'),
          ],
        ),
      ),
    );
  }

  Widget _topBar() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 8, 6),
        child: Row(children: [
          Image.asset('assets/logo.png', height: 38),
          const SizedBox(width: 10),
          const GradientText('NMR VENTE',
              style: TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
          const Spacer(),
          ValueListenableBuilder<int>(
            valueListenable: unreadCount,
            builder: (_, n, __) => IconButton(
              icon: Badge(
                isLabelVisible: n > 0,
                label: Text('$n'),
                child: const Icon(Icons.notifications_active, color: Brand.yellow),
              ),
              onPressed: () async {
                if (!await requireLogin(context) || !mounted) return;
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const NotificationsScreen()));
              },
            ),
          ),
        ]),
      );

  Widget _search() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            exploreFocusTick.value++;
            widget.onGoTo(1);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Brand.violet, width: 2),
            ),
            child: const Row(children: [
              Icon(Icons.search, color: Brand.magenta),
              SizedBox(width: 10),
              Text('Rechercher logos, CV, affiches…',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );

  Widget _hero() => Container(
        margin: const EdgeInsets.fromLTRB(18, 18, 18, 0),
        height: 200,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            gradient: Brand.hero, borderRadius: BorderRadius.circular(30)),
        child: Stack(children: [
          Positioned(
              right: -40,
              top: -40,
              child: _circle(150, Brand.yellow.withAlpha(120))),
          Positioned(
              right: 50,
              bottom: -50,
              child: _circle(120, Brand.cyan.withAlpha(130))),
          Positioned(
              left: -30,
              bottom: -30,
              child: _circle(90, Colors.white.withAlpha(60))),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Des créations\nqui font vendre ✨',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        height: 1.1,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Brand.violet),
                  onPressed: () => widget.onGoTo(1),
                  child: const Text('Explorer',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),
        ]),
      );

  Widget _circle(double s, Color c) => Container(
      width: s,
      height: s,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle));

  Widget _categories() => Padding(
        padding: const EdgeInsets.only(top: 24),
        child: SizedBox(
          height: 52,
          child: FutureBuilder<List<Category>>(
            future: _cats,
            builder: (c, s) {
              final cats = s.data ?? [];
              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: cats.length,
                itemBuilder: (_, i) {
                  final color = Brand.accents[i % Brand.accents.length];
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: ActionChip(
                      backgroundColor: color.withAlpha(60),
                      side: BorderSide(color: color, width: 2),
                      avatar: Icon(_icons[cats[i].slug] ?? Icons.apps,
                          size: 20, color: color),
                      label: Text(cats[i].name,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      onPressed: () {
                        exploreCategory.value = cats[i].id;
                        widget.onGoTo(1);
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      );

  Widget _section(String title, Color color, Future<List<Product>> f, String empty) {
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: SectionTitle(title, color),
        ),
        const SizedBox(height: 14),
        FutureBuilder<List<Product>>(
          future: f,
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) {
              return const SizedBox(
                  height: 120, child: Center(child: CircularProgressIndicator()));
            }
            if (s.hasError) {
              return const EmptyState(
                  icon: Icons.wifi_off,
                  message: 'Connexion impossible. Tirez vers le bas pour réessayer.');
            }
            final items = s.data ?? [];
            if (items.isEmpty) {
              return EmptyState(icon: Icons.inventory_2_outlined, message: empty);
            }
            return SizedBox(
              height: 262,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: items.length,
                itemBuilder: (_, i) => ProductCard(items[i]),
              ),
            );
          },
        ),
      ]),
    );
  }
}
