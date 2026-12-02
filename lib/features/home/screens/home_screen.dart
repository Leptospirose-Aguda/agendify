import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/desktop_layout.dart';
import '../../calendar/screens/calendar_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../search/screens/search_screen.dart';
import '../../settings/screens/settings_screen.dart';
import '../../tasks/screens/tasks_screen.dart';
import 'dashboard_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onThemeChanged,
    required this.currentThemeMode,
  });

  final ValueChanged<ThemeMode> onThemeChanged;
  final ThemeMode currentThemeMode;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _NavItem {
  const _NavItem(this.icon, this.selectedIcon, this.label, this.shortLabel);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String shortLabel;
}

const _navItems = [
  _NavItem(Icons.home_outlined, Icons.home, 'Início', 'Início'),
  _NavItem(Icons.calendar_month_outlined, Icons.calendar_month, 'Agenda', 'Agenda'),
  _NavItem(Icons.task_alt_outlined, Icons.task_alt, 'Tarefas', 'Tarefas'),
  _NavItem(Icons.search, Icons.manage_search, 'Buscar', 'Buscar'),
  _NavItem(Icons.settings_outlined, Icons.settings, 'Configurações', 'Config.'),
  _NavItem(Icons.person_outline, Icons.person, 'Perfil', 'Perfil'),
];

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  void _select(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    final pages = [
      const DashboardScreen(),
      const CalendarScreen(),
      const TasksScreen(),
      const SearchScreen(),
      SettingsScreen(
        currentThemeMode: widget.currentThemeMode,
        onThemeChanged: widget.onThemeChanged,
      ),
      const ProfileScreen(),
    ];

    // ---------------- DESKTOP ----------------
    if (isDesktop(context)) {
      final compact = MediaQuery.sizeOf(context).width < 1180;
      return Scaffold(
        body: Row(
          children: [
            _DesktopSidebar(
              compact: compact,
              selectedIndex: _selectedIndex,
              onSelect: _select,
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: KeyedSubtree(
                  key: ValueKey(_selectedIndex),
                  // Telas simples (Buscar, Config., Perfil) ficam centralizadas
                  child: _selectedIndex >= 3
                      ? DesktopContent(maxWidth: 900, child: pages[_selectedIndex])
                      : pages[_selectedIndex],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // ---------------- MOBILE (inalterado) ----------------
    return Scaffold(
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _select,
        destinations: [
          for (final item in _navItems)
            NavigationDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.selectedIcon),
              label: item.shortLabel,
            ),
        ],
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.compact,
    required this.selectedIndex,
    required this.onSelect,
  });

  final bool compact;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final auth = context.watch<AuthProvider>();
    final name = auth.username ?? 'Usuário';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: compact ? 84 : 260,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(right: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5))),
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: 20),
          child: Column(
            crossAxisAlignment: compact ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
            children: [
              // Logo
              Row(
                mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/agendify_logo.png',
                      width: 40,
                      height: 40,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.calendar_month, size: 36, color: scheme.primary),
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 12),
                    Text(
                      'Agendify',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 28),

              // Itens de navegação
              for (var i = 0; i < _navItems.length; i++)
                _SidebarItem(
                  item: _navItems[i],
                  selected: i == selectedIndex,
                  compact: compact,
                  onTap: () => onSelect(i),
                ),

              const Spacer(),
              Divider(color: scheme.outlineVariant.withValues(alpha: 0.5)),
              const SizedBox(height: 8),

              // Usuário + sair
              Row(
                mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [
                  if (!compact) ...[
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: scheme.primaryContainer,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: TextStyle(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          if (auth.email != null)
                            Text(
                              auth.email!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                        ],
                      ),
                    ),
                  ],
                  IconButton(
                    tooltip: 'Sair',
                    icon: const Icon(Icons.logout),
                    onPressed: () {
                      context.read<AuthProvider>().logout();
                      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  const _SidebarItem({
    required this.item,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = widget.selected;
    final bg = selected
        ? scheme.primaryContainer
        : _hover
            ? scheme.onSurface.withValues(alpha: 0.06)
            : Colors.transparent;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      margin: const EdgeInsets.only(bottom: 4),
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 0 : 14,
        vertical: 12,
      ),
      width: widget.compact ? 56 : double.infinity,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisAlignment: widget.compact ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          Icon(selected ? widget.item.selectedIcon : widget.item.icon, color: fg, size: 22),
          if (!widget.compact) ...[
            const SizedBox(width: 14),
            Text(
              widget.item.label,
              style: TextStyle(
                color: fg,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: widget.compact
            ? Tooltip(message: widget.item.label, child: content)
            : content,
      ),
    );
  }
}
