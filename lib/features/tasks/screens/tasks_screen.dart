import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/providers/task_provider.dart';
import '../../../core/widgets/desktop_layout.dart';
import '../../../models/task_model.dart';
import '../widgets/task_deadline_label.dart';
import '../widgets/task_form_dialog.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final _taskController = TextEditingController();

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  void _addTask() {
    final title = _taskController.text.trim();
    if (title.isEmpty) {
      _openTaskForm();
      return;
    }

    final newTask = TaskModel(
      id: const Uuid().v4(),
      title: title,
    );

    Provider.of<TaskProvider>(context, listen: false).addTask(newTask);
    _taskController.clear();
  }


  String _two(int n) => n.toString().padLeft(2, '0');
  String _fmtDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

  /// Abre o formulário de nova tarefa (compartilhado com a home).
  Future<void> _openTaskForm() => showTaskFormDialog(context);

  @override
  Widget build(BuildContext context) {
    if (isDesktop(context)) return _buildDesktop(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tarefas'),
      ),
      body: Consumer<TaskProvider>(
        builder: (context, provider, child) {
          final pendingTasks = provider.pendingTasks;
          final completedTasks = provider.completedTasks;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _taskController,
                        decoration: const InputDecoration(
                          hintText: 'Adicionar nova tarefa...',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                        onSubmitted: (_) => _addTask(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _addTask,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    if (pendingTasks.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Text('Pendentes', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                      ),
                      ...pendingTasks.map((task) => _buildTaskTile(task, provider)),
                    ],
                    if (completedTasks.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Text('Concluídas', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                      ),
                      ...completedTasks.map((task) => _buildTaskTile(task, provider)),
                    ],
                    if (pendingTasks.isEmpty && completedTasks.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Center(
                          child: Text('Nenhuma tarefa ainda.', style: TextStyle(color: Colors.grey)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTaskTile(TaskModel task, TaskProvider provider) {
    return ListTile(
      leading: Checkbox(
        value: task.isCompleted,
        onChanged: (_) => provider.toggleTaskCompletion(task),
      ),
      title: Text(
        task.title,
        style: TextStyle(
          decoration: task.isCompleted ? TextDecoration.lineThrough : null,
          color: task.isCompleted ? Colors.grey : null,
        ),
      ),
      subtitle: task.deadline == null
          ? null
          : Align(
              alignment: Alignment.centerLeft,
              child: TaskDeadlineLabel(task: task),
            ),
      onTap: () => showTaskFormDialog(context, task: task),
      trailing: IconButton(
        tooltip: 'Excluir',
        icon: const Icon(Icons.delete_outline, color: Colors.red),
        onPressed: () async {
          if (await confirmDelete(context, itemType: 'tarefa', itemName: task.title)) {
            provider.deleteTask(task.id);
          }
        },
      ),
    );
  }

  // ===================================================================
  // DESKTOP
  // ===================================================================

  Widget _buildDesktop(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: Consumer<TaskProvider>(
        builder: (context, provider, _) {
          final pending = provider.pendingTasks;
          final completed = provider.completedTasks;
          final total = pending.length + completed.length;
          final progress = total == 0 ? 0.0 : completed.length / total;

          return SingleChildScrollView(
            child: DesktopContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DesktopPageHeader(
                    title: 'Tarefas',
                    subtitle: total == 0
                        ? 'Organize o que precisa ser feito.'
                        : '${completed.length} de $total concluídas',
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: DesktopPanel(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _taskController,
                                  decoration: InputDecoration(
                                    hintText: 'Adicionar nova tarefa e pressionar Enter...',
                                    prefixIcon: const Icon(Icons.add_task),
                                    filled: true,
                                    fillColor: scheme.surface,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onSubmitted: (_) => _addTask(),
                                ),
                              ),
                              const SizedBox(width: 12),
                              OutlinedButton.icon(
                                onPressed: _openTaskForm,
                                icon: const Icon(Icons.tune),
                                label: const Text('Com prazo'),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 20),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              FilledButton.icon(
                                onPressed: _addTask,
                                icon: const Icon(Icons.add),
                                label: const Text('Adicionar'),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 22, vertical: 20),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (total > 0) ...[
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(value: progress, minHeight: 8),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: DesktopPanel(
                            title: 'Pendentes (${pending.length})',
                            child: pending.isEmpty
                                ? const DesktopEmptyState(
                                    icon: Icons.check_circle_outline,
                                    message: 'Nenhuma tarefa pendente.',
                                  )
                                : Column(
                                    children: [
                                      for (final t in pending) _desktopTaskRow(t, provider),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: DesktopPanel(
                            title: 'Concluídas (${completed.length})',
                            child: completed.isEmpty
                                ? const DesktopEmptyState(
                                    icon: Icons.inbox_outlined,
                                    message: 'Nada concluído ainda.',
                                  )
                                : Column(
                                    children: [
                                      for (final t in completed) _desktopTaskRow(t, provider),
                                    ],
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

  Widget _desktopTaskRow(TaskModel task, TaskProvider provider) {
    final scheme = Theme.of(context).colorScheme;
    return HoverTile(
      onTap: () => provider.toggleTaskCompletion(task),
      child: Row(
        children: [
          Checkbox(
            value: task.isCompleted,
            onChanged: (_) => provider.toggleTaskCompletion(task),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: TextStyle(
                    decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                    color: task.isCompleted ? scheme.onSurfaceVariant : null,
                  ),
                ),
                if (task.deadline != null)
                  Text(
                    'Prazo: ${_fmtDate(task.deadline!)}',
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showTaskFormDialog(context, task: task),
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: Icon(Icons.delete_outline, color: scheme.error),
            onPressed: () async {
          if (await confirmDelete(context, itemType: 'tarefa', itemName: task.title)) {
            provider.deleteTask(task.id);
          }
        },
          ),
        ],
      ),
    );
  }
}
