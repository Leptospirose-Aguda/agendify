import 'package:flutter/material.dart';

import '../../../models/task_model.dart';

String _two(int n) => n.toString().padLeft(2, '0');

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Texto do prazo: "Atrasada (01/12)", "Vence hoje", "Vence amanhã" ou "Prazo: 05/12/2026".
String taskDeadlineText(DateTime deadline) {
  final today = _dateOnly(DateTime.now());
  final d = _dateOnly(deadline);
  final diff = d.difference(today).inDays;
  final short = '${_two(d.day)}/${_two(d.month)}';
  if (diff < 0) return 'Atrasada ($short)';
  if (diff == 0) return 'Vence hoje';
  if (diff == 1) return 'Vence amanhã';
  return 'Prazo: $short/${d.year}';
}

/// Cor do prazo: erro se atrasada, laranja se vence hoje, neutra nos demais casos.
Color taskDeadlineColor(BuildContext context, TaskModel task) {
  final scheme = Theme.of(context).colorScheme;
  final deadline = task.deadline;
  if (deadline == null || task.isCompleted) return scheme.onSurfaceVariant;
  final diff = _dateOnly(deadline).difference(_dateOnly(DateTime.now())).inDays;
  if (diff < 0) return scheme.error;
  if (diff == 0) return const Color(0xFFE65100);
  return scheme.onSurfaceVariant;
}

/// Linha pequena com ícone + prazo da tarefa. Não mostra nada se não houver prazo.
class TaskDeadlineLabel extends StatelessWidget {
  const TaskDeadlineLabel({super.key, required this.task, this.fontSize = 12});

  final TaskModel task;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final deadline = task.deadline;
    if (deadline == null) return const SizedBox.shrink();
    final color = taskDeadlineColor(context, task);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.flag_outlined, size: fontSize + 2, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            taskDeadlineText(deadline),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: fontSize, color: color),
          ),
        ),
      ],
    );
  }
}

/// Ordena tarefas: com prazo primeiro (mais próximo antes), depois sem prazo.
List<TaskModel> sortByDeadline(List<TaskModel> tasks) {
  final sorted = [...tasks];
  sorted.sort((a, b) {
    if (a.deadline == null && b.deadline == null) return 0;
    if (a.deadline == null) return 1;
    if (b.deadline == null) return -1;
    return a.deadline!.compareTo(b.deadline!);
  });
  return sorted;
}
