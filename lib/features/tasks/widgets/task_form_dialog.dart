import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/task_provider.dart';
import '../../../models/task_model.dart';

/// Abre o formulário de tarefa (título + prazo opcional) e salva.
/// Sem [task]: cria uma nova. Com [task]: edita a existente.
/// Usado pela tela de Tarefas e pelo atalho da home.
Future<void> showTaskFormDialog(BuildContext context, {TaskModel? task}) async {
  final provider = context.read<TaskProvider>();

  final result = await showDialog<TaskModel>(
    context: context,
    builder: (_) => _TaskFormDialog(task: task),
  );

  if (result == null) return;
  if (task != null) {
    await provider.updateTask(result);
  } else {
    await provider.addTask(result);
  }
}

/// O diálogo é um StatefulWidget para que o TextEditingController seja
/// descartado só quando o diálogo sai da tela (depois da animação).
class _TaskFormDialog extends StatefulWidget {
  const _TaskFormDialog({this.task});

  final TaskModel? task;

  @override
  State<_TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<_TaskFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl =
      TextEditingController(text: widget.task?.title ?? '');
  late DateTime? _deadline = widget.task?.deadline;

  bool get _isEditing => widget.task != null;

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');
  String _fmtDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final t = widget.task;
    Navigator.of(context).pop(
      TaskModel(
        id: t?.id ?? const Uuid().v4(),
        title: _titleCtrl.text.trim(),
        deadline: _deadline,
        isCompleted: t?.isCompleted ?? false,
        createdAt: t?.createdAt,
      ),
    );
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDate: _deadline ?? DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _deadline = picked);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _isEditing ? Icons.edit : Icons.add_task,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 12),
          Text(_isEditing ? 'Editar tarefa' : 'Nova tarefa'),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _titleCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Título',
                  hintText: 'Ex.: Entregar relatório',
                  prefixIcon: const Icon(Icons.title),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Informe o título da tarefa.'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pickDeadline,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Prazo (opcional)',
                    prefixIcon: const Icon(Icons.event),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    suffixIcon: _deadline == null
                        ? null
                        : IconButton(
                            tooltip: 'Remover prazo',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => _deadline = null),
                          ),
                  ),
                  child: Text(
                    _deadline == null ? 'Sem prazo' : _fmtDate(_deadline!),
                    style: TextStyle(
                      color: _deadline == null ? scheme.onSurfaceVariant : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.check),
          label: Text(_isEditing ? 'Salvar' : 'Criar tarefa'),
        ),
      ],
    );
  }
}
