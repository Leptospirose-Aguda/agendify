import 'package:flutter/material.dart';

/// Pergunta "Tem certeza?" antes de excluir. Retorna true se confirmado.
Future<bool> confirmDelete(
  BuildContext context, {
  required String itemType,
  required String itemName,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: Icon(Icons.delete_outline, color: scheme.error, size: 32),
        title: Text('Excluir $itemType?'),
        content: Text(
          '"$itemName" será excluído. Essa ação não pode ser desfeita.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
