import 'package:flutter/material.dart';

import '../../models/event_model.dart';
import 'desktop_layout.dart';

const _meses = ['JAN', 'FEV', 'MAR', 'ABR', 'MAI', 'JUN', 'JUL', 'AGO', 'SET', 'OUT', 'NOV', 'DEZ'];

String _two(int n) => n.toString().padLeft(2, '0');

String formatHour(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

/// Linha de evento para o desktop: bloco de data, título, horário/local e ação de excluir.
class DesktopEventTile extends StatelessWidget {
  const DesktopEventTile({
    super.key,
    required this.event,
    required this.onTap,
    required this.onDelete,
    this.showDate = true,
  });

  final EventModel event;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final details = [
      '${formatHour(event.start)} – ${formatHour(event.end)}',
      if (event.location != null && event.location!.isNotEmpty) event.location!,
      if (event.category != null && event.category!.isNotEmpty) event.category!,
    ].join('  •  ');

    return HoverTile(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: showDate
                ? Column(
                    children: [
                      Text(
                        _meses[event.start.month - 1],
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${event.start.day}',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ],
                  )
                : Text(
                    formatHour(event.start),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: Icon(Icons.delete_outline, color: scheme.error),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
