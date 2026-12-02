import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/event_provider.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/desktop_layout.dart';
import '../../../models/event_model.dart';

class EventDetailsScreen extends StatelessWidget {
  const EventDetailsScreen({
    super.key,
    required this.event,
  });

  final EventModel? event;

  static const _dias = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo'];
  static const _meses = [
    'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
    'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
  ];

  String _two(int n) => n.toString().padLeft(2, '0');
  String _time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
  String _date(DateTime d) =>
      '${_dias[d.weekday - 1]}, ${d.day} de ${_meses[d.month - 1]} de ${d.year}';

  Future<void> _openMap(BuildContext context, EventModel e) async {
    final query = e.hasCoordinates
        ? '${e.latitude},${e.longitude}'
        : (e.location ?? '');
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o mapa.')),
      );
    }
  }

  Future<void> _delete(BuildContext context, EventModel e) async {
    final ok = await confirmDelete(context, itemType: 'evento', itemName: e.title);
    if (!ok || !context.mounted) return;
    await context.read<EventProvider>().deleteEvent(e.id);
    if (context.mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Evento excluído.')),
      );
    }
  }

  void _edit(BuildContext context, EventModel e) {
    Navigator.of(context).pushNamed(AppRoutes.editEvent, arguments: e);
  }

  @override
  Widget build(BuildContext context) {
    // Busca a versão mais recente no provider (reflete edições).
    final events = context.watch<EventProvider>().events;
    final EventModel? currentEvent = event == null
        ? null
        : events.firstWhere((e) => e.id == event!.id, orElse: () => event!);

    if (currentEvent == null) {
      return const Scaffold(
        body: Center(child: Text('Evento não encontrado.')),
      );
    }

    if (isDesktop(context)) return _buildDesktop(context, currentEvent);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasLocation = (currentEvent.location ?? '').isNotEmpty;

    final content = ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          currentEvent.title,
          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (currentEvent.isRecurring) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              avatar: const Icon(Icons.repeat, size: 16),
              label: Text(currentEvent.effectiveRecurrence!.label),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
        const SizedBox(height: 20),
        _InfoTile(
          icon: Icons.calendar_today,
          title: 'Data',
          value: _date(currentEvent.start),
        ),
        _InfoTile(
          icon: Icons.schedule,
          title: 'Horário',
          value: '${_time(currentEvent.start)} – ${_time(currentEvent.end)}',
        ),
        _InfoTile(
          icon: currentEvent.hasCoordinates ? Icons.location_on : Icons.location_on_outlined,
          title: 'Local',
          value: hasLocation ? currentEvent.location! : 'Não informado',
          trailing: hasLocation
              ? TextButton.icon(
                  onPressed: () => _openMap(context, currentEvent),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('Abrir no mapa'),
                )
              : null,
        ),
        _InfoTile(
          icon: Icons.repeat,
          title: 'Repetição',
          value: currentEvent.effectiveRecurrence?.label ?? 'Não se repete',
        ),
        if ((currentEvent.category ?? '').isNotEmpty)
          _InfoTile(
            icon: Icons.category_outlined,
            title: 'Categoria',
            value: currentEvent.category!,
          ),
        if ((currentEvent.notes ?? '').isNotEmpty)
          _InfoTile(
            icon: Icons.notes,
            title: 'Observações',
            value: currentEvent.notes!,
          ),
        if ((currentEvent.description ?? '').isNotEmpty)
          _InfoTile(
            icon: Icons.description_outlined,
            title: 'Descrição',
            value: currentEvent.description!,
          ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _delete(context, currentEvent),
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.error,
                  side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                ),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Excluir'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _edit(context, currentEvent),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                ),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar'),
              ),
            ),
          ],
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes do evento'),
        actions: [
          IconButton(
            tooltip: 'Editar',
            onPressed: () => _edit(context, currentEvent),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Excluir',
            onPressed: () => _delete(context, currentEvent),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: content,
    );
  }

  // ===================================================================
  // DESKTOP
  // ===================================================================

  static const _mesesCurto = ['JAN', 'FEV', 'MAR', 'ABR', 'MAI', 'JUN', 'JUL', 'AGO', 'SET', 'OUT', 'NOV', 'DEZ'];
  static const _diasCurto = ['SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB', 'DOM'];

  String _duration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h == 0) return '$m min';
    if (m == 0) return '${h}h';
    return '${h}h${_two(m)}';
  }

  Widget _buildDesktop(BuildContext context, EventModel e) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasLocation = (e.location ?? '').isNotEmpty;
    final hasCategory = (e.category ?? '').isNotEmpty;
    final timeRange = '${_time(e.start)} – ${_time(e.end)}';

    Widget chip(IconData icon, String label) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Text(label, style: theme.textTheme.labelLarge),
            ],
          ),
        );

    // ---- Cabeçalho: bloco de data + título + ações ----
    final header = DesktopPanel(
      padding: const EdgeInsets.all(24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 84,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  _diasCurto[e.start.weekday - 1],
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${e.start.day}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                Text(
                  _mesesCurto[e.start.month - 1],
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    chip(Icons.schedule, '$timeRange  ·  ${_duration(e.duration)}'),
                    if (e.isRecurring) chip(Icons.repeat, e.effectiveRecurrence!.label),
                    if (hasCategory) chip(Icons.label_outline, e.category!),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          OutlinedButton.icon(
            onPressed: () => _delete(context, e),
            style: OutlinedButton.styleFrom(
              foregroundColor: scheme.error,
              side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            ),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Excluir'),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: () => _edit(context, e),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            ),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar'),
          ),
        ],
      ),
    );

    // ---- Quando ----
    final whenPanel = DesktopPanel(
      title: 'Quando',
      child: Column(
        children: [
          _DetailRow(icon: Icons.calendar_today, label: 'Data', value: _date(e.start)),
          _DetailRow(
            icon: Icons.schedule,
            label: 'Horário',
            value: '$timeRange  (${_duration(e.duration)})',
          ),
          _DetailRow(
            icon: Icons.repeat,
            label: 'Repetição',
            value: e.effectiveRecurrence?.label ?? 'Não se repete',
            last: true,
          ),
        ],
      ),
    );

    // ---- Onde ----
    final wherePanel = DesktopPanel(
      title: 'Onde',
      action: hasLocation
          ? TextButton.icon(
              onPressed: () => _openMap(context, e),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Abrir no mapa'),
            )
          : null,
      child: hasLocation
          ? _DetailRow(
              icon: e.hasCoordinates ? Icons.location_on : Icons.location_on_outlined,
              label: 'Local',
              value: e.location!,
              last: true,
            )
          : const DesktopEmptyState(
              icon: Icons.location_off_outlined,
              message: 'Nenhum local informado.',
            ),
    );

    final extras = [
      if ((e.description ?? '').isNotEmpty) ('Descrição', e.description!),
      if ((e.notes ?? '').isNotEmpty) ('Observações', e.notes!),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Detalhes do evento')),
      body: SingleChildScrollView(
        child: DesktopContent(
          maxWidth: 1000,
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 20),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: whenPanel),
                      const SizedBox(width: 20),
                      Expanded(child: wherePanel),
                    ],
                  ),
                ),
                for (final (title, text) in extras) ...[
                  const SizedBox(height: 20),
                  DesktopPanel(
                    title: title,
                    child: SelectableText(text, style: theme.textTheme.bodyLarge),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha "ícone + rótulo + valor" usada nos painéis de detalhes do desktop.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: scheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                Text(value, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.value,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(value),
        trailing: trailing,
      ),
    );
  }
}
