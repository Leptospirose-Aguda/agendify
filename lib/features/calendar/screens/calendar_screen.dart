import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/providers/event_provider.dart';
import '../../../core/providers/task_provider.dart';
import '../../../core/widgets/desktop_event_tile.dart';
import '../../../core/widgets/desktop_layout.dart';
import '../../../models/event_model.dart';
import '../../../models/task_model.dart';
import '../../tasks/widgets/task_form_dialog.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedDay = DateTime.now();

  /// Dia selecionado. `null` = mostra os compromissos do mês inteiro.
  DateTime? _selectedDay;

  static const _taskColor = Color(0xFFF9A825);

  static const _diasSemana = ['segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo'];
  static const _mesesNome = [
    'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
    'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
  ];

  String _two(int n) => n.toString().padLeft(2, '0');

  String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  String _dayLabel(DateTime d) {
    final label = '${_diasSemana[d.weekday - 1]}, ${d.day} de ${_mesesNome[d.month - 1]}';
    return isSameDay(d, DateTime.now()) ? 'Hoje · $label' : _capitalize(label);
  }

  String _monthLabel(DateTime d) => '${_capitalize(_mesesNome[d.month - 1])} de ${d.year}';

  String _countLabel(int events, int tasks) {
    final parts = [
      if (events > 0) '$events ${events == 1 ? 'evento' : 'eventos'}',
      if (tasks > 0) '$tasks ${tasks == 1 ? 'prazo' : 'prazos'}',
    ];
    return parts.isEmpty ? 'Livre' : parts.join(' · ');
  }

  // ------------------------------------------------------------------
  // Dados
  // ------------------------------------------------------------------

  /// Itens do dia para o calendário: eventos + tarefas com prazo naquele dia.
  List<Object> _itemsForDay(EventProvider events, TaskProvider tasks, DateTime day) =>
      [...events.getEventsForDay(day), ...tasks.getTasksForDay(day)];

  /// Eventos do dia ordenados pelo horário (vale também para recorrentes).
  List<EventModel> _eventsForDay(EventProvider provider, DateTime day) =>
      provider.getEventsForDay(day)
        ..sort((a, b) =>
            (a.start.hour * 60 + a.start.minute).compareTo(b.start.hour * 60 + b.start.minute));

  /// Dias do mês em foco que têm algum evento ou prazo.
  List<_DayAgenda> _monthAgenda(EventProvider events, TaskProvider tasks) {
    final first = DateTime(_focusedDay.year, _focusedDay.month, 1);
    final daysInMonth = DateTime(_focusedDay.year, _focusedDay.month + 1, 0).day;
    final result = <_DayAgenda>[];
    for (var i = 0; i < daysInMonth; i++) {
      final day = DateTime(first.year, first.month, first.day + i);
      final dayEvents = _eventsForDay(events, day);
      final dayTasks = tasks.getTasksForDay(day);
      if (dayEvents.isNotEmpty || dayTasks.isNotEmpty) {
        result.add(_DayAgenda(day, dayEvents, dayTasks));
      }
    }
    return result;
  }

  // ------------------------------------------------------------------
  // Ações
  // ------------------------------------------------------------------

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    setState(() {
      // Clicar de novo no dia selecionado volta para o mês inteiro.
      _selectedDay = isSameDay(_selectedDay, selectedDay) ? null : selectedDay;
      _focusedDay = focusedDay;
    });
  }

  void _onPageChanged(DateTime focusedDay) {
    setState(() {
      _focusedDay = focusedDay;
      _selectedDay = null;
    });
  }

  void _showMonth() => setState(() => _selectedDay = null);

  void _goToday() => setState(() {
        _focusedDay = DateTime.now();
        _selectedDay = DateTime.now();
      });

  void _openEvent(EventModel event) =>
      Navigator.of(context).pushNamed(AppRoutes.eventDetails, arguments: event);

  Future<void> _deleteEvent(EventModel event, EventProvider provider) async {
    if (await confirmDelete(context, itemType: 'evento', itemName: event.title)) {
      provider.deleteEvent(event.id);
    }
  }

  // ------------------------------------------------------------------
  // Widgets compartilhados
  // ------------------------------------------------------------------

  /// Marcadores: bolinha da cor do tema para eventos, amarela para prazos de tarefas.
  Widget? _markerBuilder(BuildContext context, DateTime day, List<Object> items) {
    if (items.isEmpty) return null;
    final eventColor = Theme.of(context).colorScheme.tertiary;
    return Positioned(
      bottom: 6,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final item in items.take(3))
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item is TaskModel ? _taskColor : eventColor,
              ),
            ),
        ],
      ),
    );
  }

  Widget _eventWidget(EventModel event, EventProvider provider, {required bool desktop}) {
    if (desktop) {
      return DesktopEventTile(
        event: event,
        showDate: false,
        onTap: () => _openEvent(event),
        onDelete: () => _deleteEvent(event, provider),
      );
    }
    final time = '${_two(event.start.hour)}:${_two(event.start.minute)}';
    return Card(
      child: ListTile(
        leading: const Icon(Icons.schedule),
        title: Text(event.title),
        subtitle: Text('$time · ${event.category ?? 'Sem categoria'}'),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          onPressed: () => _deleteEvent(event, provider),
        ),
        onTap: () => _openEvent(event),
      ),
    );
  }

  Widget _taskWidget(TaskModel task, TaskProvider provider, {required bool desktop}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = task.isCompleted;
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      decoration: done ? TextDecoration.lineThrough : null,
      color: done ? scheme.onSurfaceVariant : null,
    );
    final subtitle = done ? 'Tarefa · concluída' : 'Tarefa · prazo neste dia';
    final checkbox = Tooltip(
      message: done ? 'Marcar como pendente' : 'Marcar como concluída',
      child: Checkbox(
        value: done,
        onChanged: (_) => provider.toggleTaskCompletion(task),
      ),
    );
    final badge = Container(
      width: 52,
      height: 44,
      decoration: BoxDecoration(
        color: _taskColor.withValues(alpha: done ? 0.12 : 0.22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        done ? Icons.task_alt : Icons.assignment_outlined,
        color: const Color(0xFF8D6E00),
      ),
    );

    if (!desktop) {
      return Card(
        child: ListTile(
          leading: badge,
          title: Text(task.title, style: titleStyle),
          subtitle: Text(subtitle),
          trailing: checkbox,
          onTap: () => showTaskFormDialog(context, task: task),
        ),
      );
    }
    return HoverTile(
      onTap: () => showTaskFormDialog(context, task: task),
      child: Row(
        children: [
          badge,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          checkbox,
        ],
      ),
    );
  }

  /// Legenda das bolinhas do calendário.
  Widget _legend() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget item(Color color, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        );
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 20,
        children: [
          item(scheme.tertiary, 'Evento'),
          item(_taskColor, 'Prazo de tarefa'),
        ],
      ),
    );
  }

  /// Cabeçalho de um dia dentro da lista do mês (clicável: abre o resumo do dia).
  Widget _monthDayHeader(_DayAgenda d) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isToday = isSameDay(d.day, DateTime.now());
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() {
        _selectedDay = d.day;
        _focusedDay = d.day;
      }),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _dayLabel(d.day),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isToday ? scheme.primary : null,
                ),
              ),
            ),
            Text(
              _countLabel(d.events.length, d.tasks.length),
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            Icon(Icons.chevron_right, size: 18, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  /// Conteúdo da visão "mês inteiro": dias com compromissos, em ordem.
  List<Widget> _monthItems(
    List<_DayAgenda> month,
    EventProvider provider,
    TaskProvider taskProvider, {
    required bool desktop,
  }) {
    if (month.isEmpty) {
      return [
        const DesktopEmptyState(
          icon: Icons.event_available,
          message: 'Nenhum compromisso neste mês.',
        ),
      ];
    }
    return [
      for (final d in month) ...[
        _monthDayHeader(d),
        for (final task in d.tasks) _taskWidget(task, taskProvider, desktop: desktop),
        for (final event in d.events) _eventWidget(event, provider, desktop: desktop),
      ],
    ];
  }

  /// Conteúdo da visão "resumo do dia".
  List<Widget> _dayItems(
    DateTime day,
    EventProvider provider,
    TaskProvider taskProvider, {
    required bool desktop,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final events = _eventsForDay(provider, day);
    final tasks = taskProvider.getTasksForDay(day);
    if (events.isEmpty && tasks.isEmpty) {
      return [
        const DesktopEmptyState(
          icon: Icons.event_busy,
          message: 'Nenhum evento ou prazo neste dia.',
        ),
      ];
    }
    final pendingTasks = tasks.where((t) => !t.isCompleted).length;
    final summary = [
      _countLabel(events.length, tasks.length),
      if (events.isNotEmpty)
        'primeiro às ${_two(events.first.start.hour)}:${_two(events.first.start.minute)}',
      if (tasks.isNotEmpty && pendingTasks == 0) 'tarefas concluídas',
    ].join(' · ');
    return [
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.primaryContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.insights_outlined, size: 18, color: scheme.onPrimaryContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(summary, style: TextStyle(color: scheme.onPrimaryContainer)),
            ),
          ],
        ),
      ),
      for (final task in tasks) _taskWidget(task, taskProvider, desktop: desktop),
      for (final event in events) _eventWidget(event, provider, desktop: desktop),
    ];
  }

  Widget _backToMonthButton() => TextButton.icon(
        onPressed: _showMonth,
        icon: const Icon(Icons.calendar_view_month, size: 18),
        label: const Text('Ver mês'),
      );

  // ------------------------------------------------------------------
  // MOBILE
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (isDesktop(context)) return _buildDesktop(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda'),
        actions: [
          IconButton(
            tooltip: 'Hoje',
            icon: const Icon(Icons.today),
            onPressed: _goToday,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.newEvent),
        child: const Icon(Icons.add),
      ),
      body: Consumer2<EventProvider, TaskProvider>(
        builder: (context, provider, taskProvider, _) {
          final theme = Theme.of(context);
          final day = _selectedDay;
          final month = _monthAgenda(provider, taskProvider);
          final items = day == null
              ? _monthItems(month, provider, taskProvider, desktop: false)
              : _dayItems(day, provider, taskProvider, desktop: false);
          final monthEvents = month.fold<int>(0, (n, d) => n + d.events.length);
          final monthTasks = month.fold<int>(0, (n, d) => n + d.tasks.length);

          return Column(
            children: [
              Card(
                margin: const EdgeInsets.all(16.0),
                child: TableCalendar<Object>(
                  firstDay: DateTime.utc(2020, 10, 16),
                  lastDay: DateTime.utc(2035, 3, 14),
                  focusedDay: _focusedDay,
                  selectedDayPredicate: (d) => isSameDay(_selectedDay, d),
                  onDaySelected: _onDaySelected,
                  onPageChanged: _onPageChanged,
                  eventLoader: (d) => _itemsForDay(provider, taskProvider, d),
                  calendarBuilders: CalendarBuilders(markerBuilder: _markerBuilder),
                  calendarFormat: CalendarFormat.month,
                  availableCalendarFormats: const {CalendarFormat.month: 'Mês'},
                  headerStyle: const HeaderStyle(
                    titleCentered: true,
                    formatButtonVisible: false,
                  ),
                ),
              ),
              _legend(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        day == null ? _monthLabel(_focusedDay) : _dayLabel(day),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (day == null)
                      Text(
                        _countLabel(monthEvents, monthTasks),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      )
                    else
                      _backToMonthButton(),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  children: items,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------------
  // DESKTOP
  // ------------------------------------------------------------------

  Widget _buildDesktop(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: Consumer2<EventProvider, TaskProvider>(
        builder: (context, provider, taskProvider, _) {
          final day = _selectedDay;
          final month = _monthAgenda(provider, taskProvider);
          final monthEvents = month.fold<int>(0, (n, d) => n + d.events.length);
          final monthTasks = month.fold<int>(0, (n, d) => n + d.tasks.length);

          return SingleChildScrollView(
            child: DesktopContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DesktopPageHeader(
                    title: 'Agenda',
                    subtitle: 'Veja o mês inteiro ou clique em um dia para ver o resumo.',
                    actions: [
                      OutlinedButton.icon(
                        onPressed: _goToday,
                        icon: const Icon(Icons.today, size: 18),
                        label: const Text('Hoje'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.newEvent),
                        icon: const Icon(Icons.add),
                        label: const Text('Novo evento'),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: DesktopPanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TableCalendar<Object>(
                              firstDay: DateTime.utc(2020, 10, 16),
                              lastDay: DateTime.utc(2035, 3, 14),
                              focusedDay: _focusedDay,
                              selectedDayPredicate: (d) => isSameDay(_selectedDay, d),
                              onDaySelected: _onDaySelected,
                              onPageChanged: _onPageChanged,
                              eventLoader: (d) => _itemsForDay(provider, taskProvider, d),
                              calendarBuilders:
                                  CalendarBuilders(markerBuilder: _markerBuilder),
                              startingDayOfWeek: StartingDayOfWeek.sunday,
                              rowHeight: 64,
                              daysOfWeekHeight: 28,
                              availableCalendarFormats: const {CalendarFormat.month: 'Mês'},
                              headerStyle: HeaderStyle(
                                titleCentered: true,
                                formatButtonVisible: false,
                                titleTextStyle: theme.textTheme.titleLarge!
                                    .copyWith(fontWeight: FontWeight.w700),
                              ),
                              calendarStyle: CalendarStyle(
                                outsideDaysVisible: false,
                                todayDecoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                ),
                                todayTextStyle: TextStyle(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                                selectedDecoration: BoxDecoration(
                                  color: scheme.primary,
                                  shape: BoxShape.circle,
                                ),
                                selectedTextStyle: TextStyle(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                                _legend(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 2,
                          child: DesktopPanel(
                            title: day == null ? _monthLabel(_focusedDay) : _dayLabel(day),
                            action: day == null
                                ? Text(
                                    _countLabel(monthEvents, monthTasks),
                                    style: theme.textTheme.bodySmall
                                        ?.copyWith(color: scheme.onSurfaceVariant),
                                  )
                                : _backToMonthButton(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: day == null
                                  ? _monthItems(month, provider, taskProvider, desktop: true)
                                  : _dayItems(day, provider, taskProvider, desktop: true),
                            ),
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

/// Compromissos de um dia (usado na lista do mês).
class _DayAgenda {
  const _DayAgenda(this.day, this.events, this.tasks);
  final DateTime day;
  final List<EventModel> events;
  final List<TaskModel> tasks;
}
