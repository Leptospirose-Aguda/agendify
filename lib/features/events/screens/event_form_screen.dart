// lib/features/events/screens/event_form_screen.dart
//
// Formulário de criação de eventos do Agendify.
//
// Relatório 11/11: GPS automático — botão detecta localização atual (mobile + web).
// Relatório 24/11: Salva evento de verdade via EventProvider (online + offline).

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/event_provider.dart';
import '../../../core/widgets/desktop_layout.dart';
import '../../../models/event_model.dart';
import '../../../services/location_service.dart';
import '../../../services/place_search_service.dart';
import '../widgets/location_field.dart';

class EventFormScreen extends StatefulWidget {
  const EventFormScreen({super.key, this.initialEvent});

  /// Quando informado, o formulário abre em modo de edição.
  final EventModel? initialEvent;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _notesController = TextEditingController();

  final _locationService = LocationService();

  DateTime _date = DateTime.now();
  TimeOfDay _startTime = TimeOfDay.now();
  TimeOfDay _endTime = TimeOfDay.now();
  bool _recurring = false;
  Recurrence _recurrence = Recurrence.weekly;
  bool _loadingLocation = false;
  bool _saving = false;
  double? _latitude;
  double? _longitude;
  String? _timeError;

  bool get _isEditing => widget.initialEvent != null;

  @override
  void initState() {
    super.initState();
    final e = widget.initialEvent;
    if (e != null) {
      _titleController.text = e.title;
      _locationController.text = e.location ?? '';
      _notesController.text = e.notes ?? '';
      _date = DateTime(e.start.year, e.start.month, e.start.day);
      _startTime = TimeOfDay.fromDateTime(e.start);
      _endTime = TimeOfDay.fromDateTime(e.end);
      _recurring = e.isRecurring;
      _recurrence = e.recurrence ?? Recurrence.weekly;
      _latitude = e.latitude;
      _longitude = e.longitude;
    } else {
      // Novo evento: fim 1 hora depois do início.
      final now = TimeOfDay.now();
      _endTime = TimeOfDay(hour: (now.hour + 1) % 24, minute: now.minute);
    }
  }

  int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  /// Valida se o horário final é depois do inicial.
  bool _validateTimes() {
    final ok = _minutes(_endTime) > _minutes(_startTime);
    setState(() => _timeError =
        ok ? null : 'O horário final precisa ser depois do horário inicial.');
    return ok;
  }

  void _onPlaceSelected(PlaceSuggestion place) {
    setState(() {
      _locationController.text = place.label;
      _latitude = place.latitude;
      _longitude = place.longitude;
    });
  }

  void _onLocationEdited() {
    if (_latitude != null || _longitude != null) {
      setState(() {
        _latitude = null;
        _longitude = null;
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDate: _date,
    );
    if (selected != null) setState(() => _date = selected);
  }

  Future<void> _pickStartTime() async {
    final selected = await showTimePicker(context: context, initialTime: _startTime);
    if (selected != null) {
      setState(() => _startTime = selected);
      if (_timeError != null) _validateTimes();
    }
  }

  Future<void> _pickEndTime() async {
    final selected = await showTimePicker(context: context, initialTime: _endTime);
    if (selected != null) {
      setState(() => _endTime = selected);
      if (_timeError != null) _validateTimes();
    }
  }

  /// GPS: obtém localização e preenche o campo (com diálogo de confirmação).
  Future<void> _fetchCurrentLocation() async {
    setState(() => _loadingLocation = true);
    try {
      final place = await _locationService.getCurrentPlace();
      final address = place.name;
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Localização detectada'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Deseja usar o endereço abaixo como localização do evento?'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        address,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Usar este endereço'),
            ),
          ],
        ),
      );

      if (confirmed == true && mounted) {
        _onPlaceSelected(place);
        PlaceSearchService().saveRecent(place);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Não foi possível obter a localização: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }

  /// Salva o evento via EventProvider (online: Firebase; offline: SQLite local).
  Future<void> _save() async {
    final formOk = _formKey.currentState?.validate() ?? false;
    final timesOk = _validateTimes();
    if (!formOk || !timesOk) return;

    setState(() => _saving = true);

    final startDt = DateTime(
      _date.year, _date.month, _date.day,
      _startTime.hour, _startTime.minute,
    );
    final endDt = DateTime(
      _date.year, _date.month, _date.day,
      _endTime.hour, _endTime.minute,
    );

    final event = EventModel(
      id: widget.initialEvent?.id ?? const Uuid().v4(),
      title: _titleController.text.trim(),
      start: startDt,
      end: endDt,
      description: widget.initialEvent?.description,
      category: widget.initialEvent?.category,
      location: _locationController.text.trim().isEmpty
          ? null
          : _locationController.text.trim(),
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      isRecurring: _recurring,
      recurrence: _recurring ? _recurrence : null,
      latitude: _latitude,
      longitude: _longitude,
    );

    try {
      final provider = context.read<EventProvider>();
      if (_isEditing) {
        await provider.updateEvent(event);
      } else {
        await provider.addEvent(event);
      }

      if (!mounted) return;
      final offline = provider.isOffline;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            offline
                ? 'Evento salvo localmente. Será sincronizado ao reconectar.'
                : (_isEditing ? 'Evento atualizado!' : 'Evento salvo com sucesso!'),
          ),
          backgroundColor: offline
              ? Theme.of(context).colorScheme.tertiary
              : Theme.of(context).colorScheme.primary,
        ),
      );
      Navigator.of(context).pop(event);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao salvar evento: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }


  /// Seletor de frequência (aparece quando "Evento recorrente" está ligado).
  Widget _recurrencePicker() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final r in Recurrence.values)
            ChoiceChip(
              label: Text(r.label),
              selected: _recurrence == r,
              onSelected: (_) => setState(() => _recurrence = r),
            ),
        ],
      ),
    );
  }

  String _recurrenceHint() {
    const dias = ['segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo'];
    switch (_recurrence) {
      case Recurrence.daily:
        return 'Repete todos os dias.';
      case Recurrence.weekly:
        return 'Repete toda ${dias[_date.weekday - 1]}.';
      case Recurrence.biweekly:
        return 'Repete a cada 2 semanas, na ${dias[_date.weekday - 1]}.';
      case Recurrence.monthly:
        return 'Repete todo dia ${_date.day} de cada mês.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOffline = context.watch<EventProvider>().isOffline;

    if (isDesktop(context)) return _buildDesktop(context, isOffline);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar evento' : 'Novo evento'),
        actions: [
          if (isOffline)
            Tooltip(
              message: 'Sem conexão — evento será salvo localmente',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Icon(
                  Icons.cloud_off,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Banner offline
            if (isOffline)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.wifi_off,
                        color: Theme.of(context).colorScheme.onErrorContainer, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Sem conexão. O evento será salvo localmente e sincronizado quando a internet retornar.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Título
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Título',
                prefixIcon: Icon(Icons.title),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Informe o título do evento.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Data
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: const Text('Data'),
              subtitle: Text(
                '${_date.day.toString().padLeft(2, '0')}/'
                '${_date.month.toString().padLeft(2, '0')}/'
                '${_date.year}',
              ),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickDate,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: const Text('Horário inicial'),
              subtitle: Text(_fmtTime(_startTime)),
              onTap: _pickStartTime,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: const Text('Horário final'),
              subtitle: Text(_fmtTime(_endTime)),
              onTap: _pickEndTime,
            ),
            const SizedBox(height: 8),

            if (_timeError != null) _timeErrorText(),
            const SizedBox(height: 8),

            // ─── Localização: sugestões do OpenStreetMap + GPS ───────────
            LocationField(
              controller: _locationController,
              isOffline: isOffline,
              onPlaceSelected: _onPlaceSelected,
              onTextEdited: _onLocationEdited,
              decoration: InputDecoration(
                labelText: 'Localização',
                hintText: 'Ex.: Itaipu Binacional',
                prefixIcon: Icon(_latitude != null
                    ? Icons.location_on
                    : Icons.location_on_outlined),
                suffixIcon: _gpsButton(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notesController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Observações',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.notes),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _recurring,
              onChanged: (value) => setState(() => _recurring = value),
              title: const Text('Evento recorrente'),
              subtitle: Text(_recurring
                  ? _recurrenceHint()
                  : 'Escolha se repete diariamente, semanal, quinzenal ou mensal.'),
            ),
            if (_recurring) _recurrencePicker(),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save),
              label: Text(_saving
                  ? 'Salvando...'
                  : (_isEditing ? 'Salvar alterações' : 'Salvar evento')),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================================
  // DESKTOP
  // ===================================================================

  Widget _gpsButton() {
    if (_loadingLocation) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return IconButton(
      tooltip: 'Usar minha localização atual',
      icon: const Icon(Icons.my_location),
      onPressed: _fetchCurrentLocation,
    );
  }

  Widget _timeErrorText() {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 4),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 16, color: scheme.error),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _timeError!,
              style: TextStyle(color: scheme.error, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  String _two(int n) => n.toString().padLeft(2, '0');
  String _fmtDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';
  String _fmtTime(TimeOfDay t) => '${_two(t.hour)}:${_two(t.minute)}';

  InputDecoration _deco(String label, IconData icon, {Widget? suffix, String? hint}) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      suffixIcon: suffix,
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    );
  }

  Widget _pickerField({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: _deco(label, icon),
          child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 8),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildDesktop(BuildContext context, bool isOffline) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SingleChildScrollView(
        child: DesktopContent(
          maxWidth: 820,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 24, 32, 40),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Voltar
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Voltar'),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Cabeçalho
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.event, color: scheme.onPrimaryContainer, size: 28),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isEditing ? 'Editar evento' : 'Novo evento',
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              _isEditing
                                  ? 'Altere os detalhes do compromisso.'
                                  : 'Preencha os detalhes do compromisso.',
                              style: theme.textTheme.bodyLarge
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  if (isOffline)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.wifi_off, color: scheme.onErrorContainer, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Sem conexão. O evento será salvo localmente e sincronizado quando a internet retornar.',
                              style: TextStyle(color: scheme.onErrorContainer),
                            ),
                          ),
                        ],
                      ),
                    ),

                  DesktopPanel(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _sectionLabel('Informações'),
                        TextFormField(
                          controller: _titleController,
                          autofocus: true,
                          style: theme.textTheme.titleMedium,
                          decoration: _deco('Título', Icons.title,
                              hint: 'Ex.: Reunião com a equipe'),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Informe o título do evento.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        _sectionLabel('Quando'),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: _pickerField(
                                label: 'Data',
                                value: _fmtDate(_date),
                                icon: Icons.calendar_today,
                                onTap: _pickDate,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _pickerField(
                                label: 'Início',
                                value: _fmtTime(_startTime),
                                icon: Icons.schedule,
                                onTap: _pickStartTime,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _pickerField(
                                label: 'Fim',
                                value: _fmtTime(_endTime),
                                icon: Icons.schedule_outlined,
                                onTap: _pickEndTime,
                              ),
                            ),
                          ],
                        ),
                        if (_timeError != null) _timeErrorText(),
                        const SizedBox(height: 20),

                        _sectionLabel('Onde'),
                        LocationField(
                          controller: _locationController,
                          isOffline: isOffline,
                          onPlaceSelected: _onPlaceSelected,
                          onTextEdited: _onLocationEdited,
                          decoration: _deco(
                            'Localização',
                            _latitude != null ? Icons.location_on : Icons.location_on_outlined,
                            hint: 'Ex.: Itaipu Binacional, UTFPR Medianeira...',
                            suffix: _loadingLocation
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  )
                                : Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: TextButton.icon(
                                      onPressed: _fetchCurrentLocation,
                                      icon: const Icon(Icons.my_location, size: 18),
                                      label: const Text('Minha localização'),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        _sectionLabel('Detalhes'),
                        TextField(
                          controller: _notesController,
                          maxLines: 4,
                          decoration: _deco('Observações', Icons.notes,
                                  hint: 'Anotações, pauta, links...')
                              .copyWith(alignLabelWithHint: true),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          decoration: BoxDecoration(
                            color: scheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: SwitchListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            secondary: const Icon(Icons.repeat),
                            value: _recurring,
                            onChanged: (value) => setState(() => _recurring = value),
                            title: const Text('Evento recorrente'),
                            subtitle: Text(_recurring
                                ? _recurrenceHint()
                                : 'Escolha se repete diariamente, semanal, quinzenal ou mensal.'),
                          ),
                        ),
                        if (_recurring) _recurrencePicker(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Ações
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: _saving ? null : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                        ),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.save),
                        label: Text(_saving
                  ? 'Salvando...'
                  : (_isEditing ? 'Salvar alterações' : 'Salvar evento')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
