// lib/features/events/widgets/location_field.dart
//
// Campo de localização com sugestões do OpenStreetMap.
// Online: busca enquanto digita (ex.: "Itaipu Binacional").
// Offline: sugere os locais usados recentemente; o texto livre também é aceito.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../services/place_search_service.dart';

class LocationField extends StatefulWidget {
  const LocationField({
    super.key,
    required this.controller,
    required this.decoration,
    required this.isOffline,
    required this.onPlaceSelected,
    required this.onTextEdited,
    this.searchService,
  });

  final TextEditingController controller;
  final InputDecoration decoration;
  final bool isOffline;

  /// Chamado quando o usuário escolhe uma sugestão (com coordenadas).
  final ValueChanged<PlaceSuggestion> onPlaceSelected;

  /// Chamado quando o texto é alterado à mão (as coordenadas deixam de valer).
  final VoidCallback onTextEdited;
  final PlaceSearchService? searchService;

  @override
  State<LocationField> createState() => _LocationFieldState();
}

class _LocationFieldState extends State<LocationField> {
  late final PlaceSearchService _service = widget.searchService ?? PlaceSearchService();
  final _focusNode = FocusNode();
  int _requestId = 0;
  bool _loading = false;
  bool _lastSearchFailed = false;
  String _selectedLabel = '';

  @override
  void initState() {
    super.initState();
    _selectedLabel = widget.controller.text;
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (widget.controller.text != _selectedLabel) {
      _selectedLabel = widget.controller.text;
      widget.onTextEdited();
    }
  }

  /// Chamado de fora quando o GPS preenche o campo.
  void markSelected(String label) => _selectedLabel = label;

  Future<Iterable<PlaceSuggestion>> _buildOptions(TextEditingValue value) async {
    final query = value.text.trim();
    final id = ++_requestId;

    final recent = await _service.getRecent(filter: query);

    if (query.length < 3 || widget.isOffline) {
      _lastSearchFailed = false;
      return recent.take(6);
    }

    // Espera o usuário parar de digitar (evita uma requisição por letra).
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (id != _requestId) return const [];

    if (mounted) setState(() => _loading = true);
    try {
      final results = await _service.search(query);
      _lastSearchFailed = false;
      final labels = results.map((r) => r.label).toSet();
      return [
        ...recent.where((r) => !labels.contains(r.label)).take(2),
        ...results,
      ];
    } catch (_) {
      _lastSearchFailed = true;
      return recent.take(6);
    } finally {
      if (mounted && id == _requestId) setState(() => _loading = false);
    }
  }

  void _select(PlaceSuggestion place) {
    _selectedLabel = place.label;
    widget.onPlaceSelected(place);
    _service.saveRecent(place);
  }

  @override
  Widget build(BuildContext context) {
    final decoration = widget.decoration.copyWith(
      helperText: widget.isOffline
          ? 'Sem internet: digite o local ou escolha um recente. '
              'A localização no mapa é buscada ao reconectar.'
          : 'Digite pelo menos 3 letras para ver sugestões.',
      helperMaxLines: 2,
      suffixIcon: _loading
          ? const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : widget.decoration.suffixIcon,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return RawAutocomplete<PlaceSuggestion>(
          textEditingController: widget.controller,
          focusNode: _focusNode,
          displayStringForOption: (p) => p.label,
          optionsBuilder: _buildOptions,
          onSelected: _select,
          fieldViewBuilder: (context, controller, focusNode, onSubmit) {
            return TextField(
              controller: controller,
              focusNode: focusNode,
              decoration: decoration,
              onSubmitted: (_) => onSubmit(),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return _OptionsView(
              width: width,
              options: options.toList(),
              onSelected: onSelected,
              offline: widget.isOffline || _lastSearchFailed,
            );
          },
        );
      },
    );
  }
}

class _OptionsView extends StatelessWidget {
  const _OptionsView({
    required this.width,
    required this.options,
    required this.onSelected,
    required this.offline,
  });

  final double width;
  final List<PlaceSuggestion> options;
  final ValueChanged<PlaceSuggestion> onSelected;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        color: scheme.surfaceContainerHigh,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width, maxHeight: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (offline)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: scheme.tertiaryContainer,
                  child: Row(
                    children: [
                      Icon(Icons.cloud_off, size: 16, color: scheme.onTertiaryContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Offline — mostrando locais recentes',
                          style: TextStyle(fontSize: 12, color: scheme.onTertiaryContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              Flexible(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (context, i) {
                    final p = options[i];
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        p.isRecent ? Icons.history : Icons.place_outlined,
                        color: p.isRecent ? scheme.onSurfaceVariant : scheme.primary,
                      ),
                      title: Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: p.address.isEmpty
                          ? null
                          : Text(p.address, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => onSelected(p),
                    );
                  },
                ),
              ),
              if (!offline)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  child: Text(
                    '© colaboradores do OpenStreetMap',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
