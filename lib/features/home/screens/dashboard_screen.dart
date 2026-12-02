import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/section_title.dart';
import '../../../core/providers/event_provider.dart';
import '../../../core/providers/task_provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/widgets/desktop_event_tile.dart';
import '../../../core/widgets/desktop_layout.dart';
import '../../tasks/widgets/task_deadline_label.dart';
import '../../tasks/widgets/task_form_dialog.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (isDesktop(context)) return const _DesktopDashboard();
    return Scaffold(
      appBar: AppBar(
        title: Consumer<AuthProvider>(
          builder: (context, auth, _) => Text('Olá, ${auth.username ?? 'Agendify'}'),
        ),
        actions: [
          IconButton(
            onPressed: () {
              Provider.of<AuthProvider>(context, listen: false).logout();
              Navigator.of(context).pushReplacementNamed(AppRoutes.login);
            },
            icon: const Icon(Icons.logout),
            tooltip: 'Sair',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.newEvent),
        icon: const Icon(Icons.add),
        label: const Text('Novo evento'),
      ),
      body: Consumer2<EventProvider, TaskProvider>(
        builder: (context, eventProvider, taskProvider, child) {
          final events = eventProvider.events;
          final tasks = sortByDeadline(taskProvider.pendingTasks);
          final todayEvents = eventProvider.getEventsForDay(DateTime.now());

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Resumo da agenda',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Veja seus próximos compromissos e tarefas.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final columns = width >= 900 ? 3 : width >= 600 ? 2 : 1;
                  return GridView.count(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: columns == 1 ? 3.4 : 2.2,
                    children: [
                      _SummaryCard(
                        icon: Icons.event_available,
                        title: 'Eventos hoje',
                        value: '${todayEvents.length}',
                      ),
                      _SummaryCard(
                        icon: Icons.task_alt,
                        title: 'Tarefas pendentes',
                        value: '${tasks.length}',
                      ),
                      _SummaryCard(
                        icon: Icons.access_time,
                        title: 'Total de eventos',
                        value: '${events.length}',
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),
              const SectionTitle('Próximos eventos'),
              const SizedBox(height: 12),
              if (events.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text('Nenhum evento agendado.'),
                ),
              ...events.take(3).map(
                (event) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.event),
                    ),
                    title: Text(event.title),
                    subtitle: Text(
                      event.location ?? 'Sem localização',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        if (await confirmDelete(context, itemType: 'evento', itemName: event.title)) {
                          eventProvider.deleteEvent(event.id);
                        }
                      },
                    ),
                    onTap: () => Navigator.of(context).pushNamed(
                      AppRoutes.eventDetails,
                      arguments: event,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              const SectionTitle('Tarefas recentes'),
              const SizedBox(height: 12),
              if (tasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text('Nenhuma tarefa pendente.'),
                ),
              ...tasks.take(3).map(
                (task) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: task.isCompleted,
                  onChanged: (_) => taskProvider.toggleTaskCompletion(task),
                  title: Text(task.title),
                  subtitle: task.deadline == null
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: TaskDeadlineLabel(task: task),
                        ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(child: Icon(icon)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// DESKTOP
// =====================================================================

class _DesktopDashboard extends StatelessWidget {
  const _DesktopDashboard();

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Bom dia';
    if (h < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  @override
  Widget build(BuildContext context) {
    final name = context.watch<AuthProvider>().username ?? 'Agendify';

    return Scaffold(
      body: Consumer2<EventProvider, TaskProvider>(
        builder: (context, eventProvider, taskProvider, _) {
          final now = DateTime.now();
          final events = [...eventProvider.events]..sort((a, b) => a.start.compareTo(b.start));
          final upcoming = events.where((e) => !e.end.isBefore(now)).toList();
          final pending = sortByDeadline(taskProvider.pendingTasks);
          final completed = taskProvider.completedTasks;
          final todayEvents = eventProvider.getEventsForDay(now);

          return SingleChildScrollView(
            child: DesktopContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DesktopPageHeader(
                    title: '${_greeting()}, $name',
                    subtitle: 'Veja seus próximos compromissos e tarefas.',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Row(
                      children: [
                        Expanded(
                          child: _DesktopStatCard(
                            icon: Icons.event_available,
                            title: 'Eventos hoje',
                            value: '${todayEvents.length}',
                            color: const Color(0xFF31B8C6),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _DesktopStatCard(
                            icon: Icons.task_alt,
                            title: 'Tarefas pendentes',
                            value: '${pending.length}',
                            color: const Color(0xFFF9A825),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _DesktopStatCard(
                            icon: Icons.access_time,
                            title: 'Total de eventos',
                            value: '${events.length}',
                            color: const Color(0xFF7C6CF2),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _DesktopStatCard(
                            icon: Icons.done_all,
                            title: 'Tarefas concluídas',
                            value: '${completed.length}',
                            color: const Color(0xFF2E9D5B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: DesktopPanel(
                            title: 'Próximos eventos',
                            action: TextButton.icon(
                              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.newEvent),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Novo'),
                            ),
                            child: upcoming.isEmpty
                                ? const DesktopEmptyState(
                                    icon: Icons.event_busy,
                                    message: 'Nenhum evento agendado.',
                                  )
                                : Column(
                                    children: [
                                      for (final event in upcoming.take(6))
                                        DesktopEventTile(
                                          event: event,
                                          onTap: () => Navigator.of(context).pushNamed(
                                            AppRoutes.eventDetails,
                                            arguments: event,
                                          ),
                                          onDelete: () async {
                                            if (await confirmDelete(context, itemType: 'evento', itemName: event.title)) {
                                              eventProvider.deleteEvent(event.id);
                                            }
                                          },
                                        ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 2,
                          child: DesktopPanel(
                            title: 'Tarefas pendentes',
                            child: pending.isEmpty
                                ? const DesktopEmptyState(
                                    icon: Icons.check_circle_outline,
                                    message: 'Tudo em dia!',
                                  )
                                : Column(
                                    children: [
                                      for (final task in pending.take(8))
                                        HoverTile(
                                          onTap: () => taskProvider.toggleTaskCompletion(task),
                                          child: Row(
                                            children: [
                                              Checkbox(
                                                value: task.isCompleted,
                                                onChanged: (_) =>
                                                    taskProvider.toggleTaskCompletion(task),
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      task.title,
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                    if (task.deadline != null)
                                                      TaskDeadlineLabel(task: task),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 0, 32, 40),
                    child: Row(
                      children: [
                        Expanded(
                          child: _QuickActionCard(
                            icon: Icons.event,
                            title: 'Novo evento',
                            subtitle: 'Agende um compromisso com data, horário e local.',
                            color: Theme.of(context).colorScheme.primary,
                            onTap: () => Navigator.of(context).pushNamed(AppRoutes.newEvent),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _QuickActionCard(
                            icon: Icons.add_task,
                            title: 'Nova tarefa',
                            subtitle: 'Anote algo a fazer, com prazo opcional.',
                            color: const Color(0xFFF9A825),
                            onTap: () => showTaskFormDialog(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuickActionCard extends StatefulWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_QuickActionCard> createState() => _QuickActionCardState();
}

class _QuickActionCardState extends State<_QuickActionCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.color;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: _hover
                ? color.withValues(alpha: 0.12)
                : theme.colorScheme.surfaceContainerLow,
            border: Border.all(
              color: _hover ? color : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              width: _hover ? 1.5 : 1,
            ),
            boxShadow: _hover
                ? [BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))]
                : null,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(widget.icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward, color: _hover ? color : theme.colorScheme.outline),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopStatCard extends StatelessWidget {
  const _DesktopStatCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0.02)],
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
