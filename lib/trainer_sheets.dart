part of 'trainer_app.dart';

/// Remotely editable lists fall back to these built-in ones.
List<String> get _memberGoals => _ui.list('member_goals', _defaultMemberGoals);

const _defaultMemberGoals = [
  'Güç kazanımı',
  'Yağ yakımı',
  'Kas gelişimi',
  'Genel kondisyon',
];

Map<String, Color> get _lessonTypes => switch (_ui.lessonTypes) {
  final types? => {for (final type in types) type.name: type.color},
  null => _defaultLessonTypes,
};

const _defaultLessonTypes = {
  'Özel ders': Color(0xFF86A956),
  'Üst vücut': Color(0xFF86A956),
  'Alt vücut': Color(0xFFD69973),
  'Kondisyon': Color(0xFF7B92C8),
  'Tanışma': Color(0xFFB88CC4),
};

/// What the new-member form collects.
typedef _MemberDraft = ({String name, String phone, String? goal});

void _showAppointmentDetails(
  BuildContext context,
  _Appointment appointment, {
  List<_Exercise> exercises = const [],
  VoidCallback? onDelete,
  VoidCallback? onEdit,
  String deleteLabel = 'Dersi sil',
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.9,
      child: _AppointmentDetailsSheet(
        appointment: appointment,
        exercises: exercises,
        onDelete: onDelete,
        onEdit: onEdit,
        deleteLabel: deleteLabel,
      ),
    ),
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        decoration: BoxDecoration(color: _line, borderRadius: _radius(99)),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          color: _muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AppointmentDetailsSheet extends StatelessWidget {
  const _AppointmentDetailsSheet({
    required this.appointment,
    required this.exercises,
    this.onDelete,
    this.onEdit,
    this.deleteLabel = 'Dersi sil',
  });

  /// Opens the lesson form to change it (trainer only).
  final VoidCallback? onEdit;
  final String deleteLabel;
  final _Appointment appointment;

  /// Exercises of the training day linked to the lesson; empty if none.
  final List<_Exercise> exercises;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 11),
            child: _SheetHandle(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 15, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Ders detayları',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Kapat',
                  icon: const Icon(Icons.close_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: _canvas,
                    foregroundColor: _ink,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _ink,
                      borderRadius: _radius(20),
                    ),
                    child: Row(
                      children: [
                        _Avatar(
                          name: appointment.memberName,
                          size: 46,
                          color: appointment.color,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                appointment.memberName,
                                style: TextStyle(
                                  color: _onInk,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                appointment.title,
                                style: TextStyle(
                                  color: _onInk.withValues(alpha: 0.75),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: _onInk.withValues(alpha: 0.1),
                            borderRadius: _radius(12),
                          ),
                          child: Text(
                            appointment.time,
                            style: TextStyle(
                              color: _accentOnInk,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 19),
                  Text(
                    'DERS AKIŞI',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (exercises.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: _InfoStrip(
                        icon: Icons.info_outline_rounded,
                        text:
                            'Bu derse antrenman planı bağlanmadı. Ders '
                            'planlarken üyenin antrenman günlerinden birini '
                            'seçebilirsin.',
                      ),
                    )
                  else
                    _SessionSectionCard(
                      section: _SessionSection(
                        title: appointment.workoutTitle ?? 'Antrenman',
                        icon: Icons.fitness_center_rounded,
                        items: [
                          for (final exercise in exercises)
                            _SessionItem(
                              title: exercise.name,
                              detail: exercise.detail,
                            ),
                        ],
                      ),
                    ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: _tintGreen,
                      borderRadius: _radius(18),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.sticky_note_2_outlined,
                          color: _ink,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Antrenör notu',
                                style: TextStyle(
                                  color: _ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                appointment.note,
                                style: TextStyle(
                                  color: _ink,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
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
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onEdit case final edit?) ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          edit();
                        },
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        label: Text(_t('lesson.edit.button', 'Dersi düzenle')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _ink,
                          side: BorderSide(color: _line),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: _radius(15),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      if (onDelete != null) ...[
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            onDelete!();
                          },
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                          ),
                          label: Text(deleteLabel),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _danger,
                            side: BorderSide(color: _line),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: _radius(15),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: FilledButton.styleFrom(
                            backgroundColor: _ink,
                            foregroundColor: _onInk,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: _radius(15),
                            ),
                          ),
                          child: const Text('Tamam'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddMemberSheet extends StatefulWidget {
  const _AddMemberSheet({required this.existingNames, this.initial});

  final List<String> existingNames;

  /// Editing this member instead of adding one.
  final _Member? initial;

  @override
  State<_AddMemberSheet> createState() => _AddMemberSheetState();
}

class _AddAppointmentSheet extends StatefulWidget {
  const _AddAppointmentSheet({
    required this.studio,
    required this.initialDay,
    this.initialMember,
    this.editing,
  });

  final _Studio studio;
  final DateTime initialDay;
  final _Member? initialMember;

  /// The lesson being changed; its values fill the form.
  final _Appointment? editing;

  @override
  State<_AddAppointmentSheet> createState() => _AddAppointmentSheetState();
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _canvas,
      borderRadius: _radius(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 20, color: _muted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(color: _muted, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Records a measurement session; every field is optional but at least one
/// must be filled. Pops a [_Measurement].
class _MeasurementSheet extends StatefulWidget {
  const _MeasurementSheet();

  @override
  State<_MeasurementSheet> createState() => _MeasurementSheetState();
}

class _MeasurementSheetState extends State<_MeasurementSheet> {
  final _formKey = GlobalKey<FormState>();

  /// Read once, so a settings change while the form is open cannot drop
  /// what was typed.
  final _fields = _measureFields;
  late final _controllers = {
    for (final field in _fields) field.key: TextEditingController(),
  };
  DateTime _date = _dateOnly(DateTime.now());
  bool _showEmptyError = false;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  static double? _parse(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final today = _dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _addDays(today, -365 * 5),
      lastDate: today,
    );
    if (picked == null) return;
    setState(() {
      _date = _dateOnly(picked);
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final values = {
      for (final field in _fields)
        field.key: ?_parse(_controllers[field.key]!.text),
    };
    if (values.isEmpty) {
      setState(() {
        _showEmptyError = true;
      });
      return;
    }
    Navigator.of(context).pop(_Measurement(date: _date, values: values));
  }

  Widget _field(_MeasureField field, {bool autofocus = false}) {
    return TextFormField(
      controller: _controllers[field.key],
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      scrollPadding: const EdgeInsets.all(28),
      onChanged: (_) {
        if (_showEmptyError) setState(() => _showEmptyError = false);
      },
      decoration: InputDecoration(
        labelText: field.label,
        suffixText: field.unit,
      ),
      validator: (text) {
        if ((text ?? '').trim().isEmpty) return null;
        final value = _parse(text);
        if (value == null) return 'Sayı gir';
        if (value < field.min || value > field.max) {
          return '${_formatNumber(field.min)}–${_formatNumber(field.max)}';
        }
        return null;
      },
    );
  }

  /// Two fields side by side.
  Widget _pair(_MeasureField left, _MeasureField? right) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _field(left, autofocus: identical(left, _fields.first)),
          ),
          const SizedBox(width: 10),
          Expanded(child: right == null ? const SizedBox() : _field(right)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = [
      for (final field in _fields)
        if (!field.girth) field,
    ];
    final girth = [
      for (final field in _fields)
        if (field.girth) field,
    ];

    List<Widget> pairs(List<_MeasureField> fields) => [
      for (var index = 0; index < fields.length; index += 2)
        _pair(
          fields[index],
          index + 1 < fields.length ? fields[index + 1] : null,
        ),
    ];

    return Form(
      key: _formKey,
      child: _FormSheet(
        title: 'Ölçüm ekle',
        subtitle: 'Yalnızca ölçtüğün alanları doldur.',
        submitLabel: 'Kaydet',
        onSubmit: _submit,
        children: [
          _PickerField(
            icon: Icons.event_rounded,
            label: 'Ölçüm tarihi',
            value: _relativeDay(_date) == _longDate(_date)
                ? _longDate(_date)
                : '${_relativeDay(_date)}, ${_shortDate(_date)}',
            onTap: _pickDate,
          ),
          if (body.isNotEmpty) ...[const _FieldLabel('Genel'), ...pairs(body)],
          if (girth.isNotEmpty) ...[
            const _FieldLabel('Çevre ölçüleri'),
            ...pairs(girth),
          ],
          if (_showEmptyError)
            Text(
              'En az bir alan doldur.',
              style: TextStyle(
                color: _danger,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

class _RemindersSheet extends StatelessWidget {
  const _RemindersSheet({
    required this.agenda,
    required this.onOpenAgenda,
    required this.lessons,
    required this.members,
    required this.onOpenLesson,
    required this.onOpenMember,
    this.requestCount = 0,
    this.onOpenRequests,
  });

  final int requestCount;
  final VoidCallback? onOpenRequests;
  final List<_AgendaItem> agenda;
  final ValueChanged<_AgendaItem> onOpenAgenda;
  final List<_Appointment> lessons;
  final List<_Member> members;
  final ValueChanged<_Appointment> onOpenLesson;
  final ValueChanged<_Member> onOpenMember;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SheetHandle(),
            const SizedBox(height: 20),
            Text(
              'Hatırlatmalar',
              style: TextStyle(
                color: _ink,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            if (lessons.isEmpty &&
                members.isEmpty &&
                agenda.isEmpty &&
                requestCount == 0)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text(
                    'Şimdilik hatırlatma yok. Her şey yolunda.',
                    style: TextStyle(color: _muted, fontSize: 14),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (requestCount > 0)
                      _ReminderTile(
                        icon: Icons.event_available_rounded,
                        title: requestCount == 1
                            ? 'Yeni ders talebi'
                            : '$requestCount ders talebi',
                        detail: 'Onay bekliyor',
                        onTap: onOpenRequests ?? () {},
                      ),
                    for (final item in agenda)
                      _ReminderTile(
                        icon: Icons.check_box_outline_blank_rounded,
                        title: item.time == null
                            ? item.title
                            : '${item.time} · ${item.title}',
                        detail: 'Bugün yapılacak',
                        onTap: () => onOpenAgenda(item),
                      ),
                    for (final lesson in lessons)
                      _ReminderTile(
                        icon: Icons.schedule_rounded,
                        title: '${lesson.time} · ${lesson.memberName}',
                        detail: 'Bugünkü ders · ${lesson.title}',
                        onTap: () => onOpenLesson(lesson),
                      ),
                    if (members.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                        child: Text(
                          'Önümüzdeki haftalarda dersi olmayanlar',
                          style: TextStyle(
                            color: _muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    for (final member in members)
                      _ReminderTile(
                        icon: Icons.event_busy_outlined,
                        title: member.name,
                        detail: 'Planlanmış dersi yok',
                        onTap: () => onOpenMember(member),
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

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: _canvas,
        borderRadius: _radius(17),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: _ink, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: _ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        detail,
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: _muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle get _sheetTitleStyle =>
    TextStyle(color: _ink, fontSize: 21, fontWeight: FontWeight.w800);

/// Shared frame for every form sheet: a fixed header with a close button, a
/// scrolling body and a submit button that stays above the keyboard. Tapping an
/// empty area or dragging the body closes the keyboard.
class _FormSheet extends StatelessWidget {
  const _FormSheet({
    required this.title,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final String submitLabel;

  /// Null disables the submit button.
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 11),
            const _SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(title, style: _sheetTitleStyle),
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            style: TextStyle(color: _muted, fontSize: 13),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Kapat',
                    icon: const Icon(Icons.close_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: _canvas,
                      foregroundColor: _ink,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
              ),
            ),
            Divider(height: 1, color: _line),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: FilledButton(
                  onPressed: onSubmit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _ink,
                    foregroundColor: _onInk,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: _radius(15)),
                  ),
                  child: Text(submitLabel),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddMemberSheetState extends State<_AddMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.initial?.name,
  );
  late final _phoneController = TextEditingController(
    text: widget.initial?.phone,
  );
  late String? _goal = switch (widget.initial?.plan) {
    null || _noPlan => null,
    final plan => plan,
  };

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Ad soyad gerekli';
    final key = _searchKey(name);
    if (widget.existingNames.any((existing) => _searchKey(existing) == key)) {
      return 'Bu isimde bir üye zaten var';
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final _MemberDraft draft = (
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      goal: _goal,
    );
    Navigator.of(context).pop(draft);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: _FormSheet(
        title: widget.initial == null ? 'Yeni üye' : 'Üyeyi düzenle',
        submitLabel: widget.initial == null ? 'Üyeyi ekle' : 'Kaydet',
        onSubmit: _submit,
        children: [
          TextFormField(
            controller: _nameController,
            autofocus: widget.initial == null,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Ad soyad',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
            validator: _validateName,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Telefon (isteğe bağlı)',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const _FieldLabel('Hedef (isteğe bağlı)'),
          Wrap(
            spacing: 8,
            children: [
              for (final goal in _memberGoals)
                _PillChoice(
                  label: goal,
                  selected: _goal == goal,
                  onTap: () => setState(() {
                    _goal = _goal == goal ? null : goal;
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddAppointmentSheetState extends State<_AddAppointmentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _noteController = TextEditingController(
    text: widget.editing?.note,
  );
  late _Member? _member = switch (widget.editing) {
    final editing? => widget.studio.memberById(editing.memberId),
    null => widget.initialMember,
  };
  late DateTime _day = _dateOnly(widget.editing?.startsAt ?? widget.initialDay);
  late TimeOfDay _time = switch (widget.editing) {
    final editing? => TimeOfDay.fromDateTime(editing.startsAt),
    null => _suggestTime(),
  };
  late String _type = widget.editing?.lessonType ?? _lessonTypes.keys.first;
  late int _duration =
      widget.editing?.durationMinutes ??
      (widget.studio.lessonDurations.contains(45)
          ? 45
          : widget.studio.lessonDurations.first);

  /// A day of the member's own training plan to run in this lesson.
  late _WorkoutDay? _workout = switch (widget.editing?.workoutDayId) {
    final id? => _member?.workout.where((day) => day.id == id).firstOrNull,
    null => null,
  };

  bool get _slotTaken => widget.studio.isSlotTaken(
    _day,
    _timeLabel(_time),
    except: widget.editing?.id,
  );

  bool get _outsideHours =>
      widget.studio.isOutsideWorkingHours(_day, _time, _duration);

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  /// The next full hour today (16:00 on other days), moved forward past any
  /// hour that already has a lesson.
  TimeOfDay _suggestTime() {
    final now = DateTime.now();
    var hour = _day == _dateOnly(now) && now.hour >= 15 ? now.hour + 1 : 16;
    while (hour < 23 &&
        widget.studio.isSlotTaken(
          _day,
          _timeLabel(TimeOfDay(hour: hour, minute: 0)),
        )) {
      hour++;
    }
    return TimeOfDay(hour: hour.clamp(0, 23), minute: 0);
  }

  Future<void> _pickDay() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final today = _dateOnly(DateTime.now());
    final first = _addDays(today, -365);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day.isBefore(first) ? first : _day,
      firstDate: first,
      lastDate: _addDays(today, 365),
    );
    if (picked == null) return;
    setState(() {
      _day = _dateOnly(picked);
    });
  }

  Future<void> _pickTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _time = picked;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate() || _slotTaken) return;
    final _LessonDraft draft = (
      member: _member!,
      startsAt: DateTime(
        _day.year,
        _day.month,
        _day.day,
        _time.hour,
        _time.minute,
      ),
      durationMinutes: _duration,
      lessonType: _type,
      note: _noteController.text.trim(),
      workout: _workout,
    );
    Navigator.of(context).pop(draft);
  }

  @override
  Widget build(BuildContext context) {
    final workoutDays = (_member?.workout ?? const <_WorkoutDay>[])
        .where((day) => day.exercises.isNotEmpty)
        .toList();

    return Form(
      key: _formKey,
      child: _FormSheet(
        title: widget.editing == null
            ? 'Ders planla'
            : _t('lesson.edit.title', 'Dersi düzenle'),
        submitLabel: widget.editing == null
            ? 'Dersi ekle'
            : _t('common.save', 'Kaydet'),
        onSubmit: _slotTaken ? null : _submit,
        children: [
          DropdownButtonFormField<_Member>(
            initialValue: _member,
            isExpanded: true,
            borderRadius: _radius(16),
            decoration: const InputDecoration(
              labelText: 'Üye',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
            items: [
              for (final member in widget.studio.activeMembers)
                DropdownMenuItem(value: member, child: Text(member.name)),
            ],
            onChanged: (member) => setState(() {
              _member = member;
              _workout = null;
            }),
            validator: (member) => member == null ? 'Bir üye seç' : null,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _PickerField(
                  icon: Icons.event_rounded,
                  label: 'Gün',
                  value: _relativeDay(_day) == _longDate(_day)
                      ? '${_shortDate(_day)} ${_weekdayShort[_day.weekday - 1]}'
                      : '${_relativeDay(_day)}, ${_shortDate(_day)}',
                  onTap: _pickDay,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _PickerField(
                  icon: Icons.schedule_rounded,
                  label: 'Saat',
                  value: _timeLabel(_time),
                  onTap: _pickTime,
                ),
              ),
            ],
          ),
          if (_outsideHours && !_slotTaken)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Text(
                switch (widget.studio.hoursOn(_day)) {
                  null =>
                    'Bu gün çalışma saatlerin dışında; yine de '
                        'ekleyebilirsin.',
                  final hours =>
                    'Çalışma saatlerin (${hours.start}–${hours.end}) dışında; '
                        'yine de ekleyebilirsin.',
                },
                style: TextStyle(
                  color: _warning,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (_slotTaken)
            Padding(
              padding: EdgeInsets.only(top: 8, left: 4),
              child: Text(
                'Bu gün ve saatte başka bir ders var. Farklı bir saat seç.',
                style: TextStyle(
                  color: _danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const _FieldLabel('Ders türü'),
          Wrap(
            spacing: 8,
            children: [
              for (final type in _lessonTypes.keys)
                _PillChoice(
                  label: type,
                  selected: _type == type,
                  onTap: () => setState(() {
                    _type = type;
                  }),
                ),
            ],
          ),
          const _FieldLabel('Süre'),
          Wrap(
            spacing: 8,
            children: [
              for (final duration in widget.studio.lessonDurations)
                _PillChoice(
                  label: '$duration dk',
                  selected: _duration == duration,
                  onTap: () => setState(() {
                    _duration = duration;
                  }),
                ),
            ],
          ),
          if (_member != null) ...[
            const _FieldLabel('Antrenman planı (isteğe bağlı)'),
            if (workoutDays.isEmpty)
              Text(
                'Bu üyenin antrenman planı yok. Profilindeki Antrenman '
                'sekmesinden hareket ekleyebilirsin.',
                style: TextStyle(color: _muted, fontSize: 12, height: 1.35),
              )
            else
              Wrap(
                spacing: 8,
                children: [
                  for (final day in workoutDays)
                    _PillChoice(
                      label: '${day.title} · ${day.exercises.length} hareket',
                      selected: _workout == day,
                      onTap: () => setState(() {
                        _workout = _workout == day ? null : day;
                      }),
                    ),
                ],
              ),
          ],
          const SizedBox(height: 16),
          TextFormField(
            controller: _noteController,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            minLines: 1,
            maxLines: 3,
            scrollPadding: const EdgeInsets.all(28),
            decoration: const InputDecoration(
              labelText: 'Not (isteğe bağlı)',
              prefixIcon: Icon(Icons.notes_rounded),
            ),
          ),
        ],
      ),
    );
  }
}

List<String> get _workoutDaySuggestions =>
    _ui.list('workout_day_suggestions', _defaultWorkoutDaySuggestions);

const _defaultWorkoutDaySuggestions = [
  'Üst vücut',
  'Alt vücut',
  'Tüm vücut',
  'İtiş',
  'Çekiş',
  'Bacak',
  'Core',
  'Kondisyon',
];

List<String> get _exerciseSuggestions =>
    _ui.list('exercise_suggestions', _defaultExerciseSuggestions);

const _defaultExerciseSuggestions = [
  'Bench press',
  'Göğüs press',
  'Lat pulldown',
  'Omuz press',
  'Dumbbell row',
  'Biceps curl',
  'Triceps pushdown',
  'Squat',
  'Leg press',
  'Deadlift',
  'Lunge',
  'Plank',
];

/// Asks for the name of a new training day and pops it as a [String].
class _WorkoutDaySheet extends StatefulWidget {
  const _WorkoutDaySheet({
    required this.existingTitles,
    this.title = 'Antrenman günü ekle',
    this.subtitle = 'Günü adlandır, ardından hareketlerini ekle.',
    this.hint = 'Örn. Pazartesi · Üst vücut',
    List<String>? suggestions,
    this.initial,
    this.submitLabel = 'Günü ekle',
  }) : _suggestions = suggestions;

  /// The current name when renaming.
  final String? initial;
  final String submitLabel;
  final List<String> existingTitles;
  final String title;
  final String subtitle;
  final String hint;
  final List<String>? _suggestions;

  List<String> get suggestions => _suggestions ?? _workoutDaySuggestions;

  @override
  State<_WorkoutDaySheet> createState() => _WorkoutDaySheetState();
}

class _WorkoutDaySheetState extends State<_WorkoutDaySheet> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: _FormSheet(
        title: widget.title,
        subtitle: widget.subtitle,
        submitLabel: widget.submitLabel,
        onSubmit: _submit,
        children: [
          TextFormField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Gün adı',
              hintText: widget.hint,
              prefixIcon: const Icon(Icons.calendar_view_day_rounded),
            ),
            validator: (value) {
              final title = value?.trim() ?? '';
              if (title.isEmpty) return 'Gün adı gerekli';
              final key = _searchKey(title);
              if (widget.existingTitles.any(
                (existing) => _searchKey(existing) == key,
              )) {
                return 'Bu adla bir gün zaten var';
              }
              return null;
            },
          ),
          const _FieldLabel('Hızlı seç'),
          Wrap(
            spacing: 8,
            children: [
              for (final suggestion in widget.suggestions)
                _PillChoice(
                  label: suggestion,
                  selected: _controller.text.trim() == suggestion,
                  onTap: () => setState(() {
                    _controller.text = suggestion;
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Suggestions that are held for a time rather than repeated.
Set<String> get _timedSuggestions =>
    _ui.list('timed_exercises', const ['Plank']).toSet();

/// Creates or edits an exercise and pops it as an [_Exercise].
class _ExerciseSheet extends StatefulWidget {
  const _ExerciseSheet({required this.dayTitle, this.initial});

  final String dayTitle;
  final _Exercise? initial;

  @override
  State<_ExerciseSheet> createState() => _ExerciseSheetState();
}

class _ExerciseSheetState extends State<_ExerciseSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(text: widget.initial?.name);
  late int _sets = widget.initial?.sets ?? 3;
  late int _reps = widget.initial?.reps ?? 10;
  late int _rest = widget.initial?.restSeconds ?? 60;
  late bool _timed = widget.initial?.durationSeconds != null;
  late int _seconds = widget.initial?.durationSeconds ?? 30;

  /// Bigger steps for longer holds.
  int get _secondsStep => _seconds < 60 ? 5 : (_seconds < 300 ? 15 : 60);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _Exercise(
        name: _controller.text.trim(),
        sets: _sets,
        reps: _timed ? 1 : _reps,
        restSeconds: _rest,
        durationSeconds: _timed ? _seconds : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;

    return Form(
      key: _formKey,
      child: _FormSheet(
        title: editing ? 'Hareketi düzenle' : 'Hareket ekle',
        subtitle: widget.dayTitle,
        submitLabel: editing ? 'Kaydet' : 'Hareketi ekle',
        onSubmit: _submit,
        children: [
          TextFormField(
            controller: _controller,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Hareket adı',
              hintText: 'Örn. Göğüs press',
              prefixIcon: Icon(Icons.fitness_center_rounded),
            ),
            validator: (value) =>
                (value?.trim() ?? '').isEmpty ? 'Hareket adı gerekli' : null,
          ),
          const _FieldLabel('Hızlı seç'),
          Wrap(
            spacing: 8,
            children: [
              for (final suggestion in _exerciseSuggestions)
                _PillChoice(
                  label: suggestion,
                  selected: _controller.text.trim() == suggestion,
                  onTap: () => setState(() {
                    FocusManager.instance.primaryFocus?.unfocus();
                    _controller.text = suggestion;
                    // Holds are timed.
                    _timed = _timedSuggestions.contains(suggestion);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _StepperRow(
            label: 'Set',
            value: '$_sets',
            onDecrease: _sets > 1 ? () => setState(() => _sets--) : null,
            onIncrease: _sets < 10 ? () => setState(() => _sets++) : null,
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Tekrar'),
                  icon: Icon(Icons.repeat_rounded),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Süre'),
                  icon: Icon(Icons.timer_outlined),
                ),
              ],
              selected: {_timed},
              onSelectionChanged: (value) =>
                  setState(() => _timed = value.single),
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: _ink,
                selectedForegroundColor: _onInk,
                foregroundColor: _ink,
              ),
            ),
          ),
          if (_timed)
            _StepperRow(
              label: 'Süre (her set)',
              value: _Exercise(
                name: '',
                sets: 1,
                reps: 1,
                restSeconds: 0,
                durationSeconds: _seconds,
              ).perSet,
              onDecrease: _seconds > 5
                  ? () => setState(() {
                      _seconds -= _seconds <= 60
                          ? 5
                          : (_seconds <= 300 ? 15 : 60);
                    })
                  : null,
              onIncrease: _seconds < 3600
                  ? () => setState(() => _seconds += _secondsStep)
                  : null,
            )
          else
            _StepperRow(
              label: 'Tekrar',
              value: '$_reps',
              onDecrease: _reps > 1 ? () => setState(() => _reps--) : null,
              onIncrease: _reps < 50 ? () => setState(() => _reps++) : null,
            ),
          _StepperRow(
            label: 'Dinlenme',
            value: _rest == 0 ? 'Yok' : '$_rest sn',
            onDecrease: _rest > 0 ? () => setState(() => _rest -= 15) : null,
            onIncrease: _rest < 300 ? () => setState(() => _rest += 15) : null,
          ),
        ],
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
  });

  final String label;
  final String value;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  @override
  Widget build(BuildContext context) {
    final buttonStyle = IconButton.styleFrom(
      backgroundColor: _surface,
      foregroundColor: _ink,
      disabledBackgroundColor: _surface.withValues(alpha: 0.5),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      decoration: BoxDecoration(color: _canvas, borderRadius: _radius(16)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: _ink,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: onDecrease,
            tooltip: '$label azalt',
            style: buttonStyle,
            icon: const Icon(Icons.remove_rounded),
          ),
          SizedBox(
            width: 64,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            onPressed: onIncrease,
            tooltip: '$label artır',
            style: buttonStyle,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

const _dietDaySuggestions = [
  'Her gün',
  'Antrenman günü',
  'Dinlenme günü',
  'Hafta içi',
  'Hafta sonu',
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

/// Common meals with the time suggested when one is picked.
const _mealSuggestions = {
  'Kahvaltı': TimeOfDay(hour: 8, minute: 0),
  'Ara öğün': TimeOfDay(hour: 10, minute: 30),
  'Öğle yemeği': TimeOfDay(hour: 12, minute: 30),
  'Antrenman öncesi': TimeOfDay(hour: 17, minute: 0),
  'Antrenman sonrası': TimeOfDay(hour: 19, minute: 0),
  'Akşam yemeği': TimeOfDay(hour: 19, minute: 30),
};

/// Creates or edits a meal and pops it as a [_Meal].
class _MealSheet extends StatefulWidget {
  const _MealSheet({required this.dayTitle, this.initial});

  final String dayTitle;
  final _Meal? initial;

  @override
  State<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends State<_MealSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(
    text: widget.initial?.title,
  );
  late final _descriptionController = TextEditingController(
    text: widget.initial?.description,
  );
  late TimeOfDay? _time = _parseTime(widget.initial?.time);

  static TimeOfDay? _parseTime(String? value) {
    if (value == null) return null;
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _time = picked;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final time = _time;
    Navigator.of(context).pop(
      _Meal(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        time: time == null ? null : _timeLabel(time),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    final time = _time;

    return Form(
      key: _formKey,
      child: _FormSheet(
        title: editing ? 'Öğünü düzenle' : 'Öğün ekle',
        subtitle: widget.dayTitle,
        submitLabel: editing ? 'Kaydet' : 'Öğünü ekle',
        onSubmit: _submit,
        children: [
          TextFormField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Öğün adı',
              hintText: 'Örn. Kahvaltı',
              prefixIcon: Icon(Icons.restaurant_menu_rounded),
            ),
            validator: (value) =>
                (value?.trim() ?? '').isEmpty ? 'Öğün adı gerekli' : null,
          ),
          const _FieldLabel('Hızlı seç'),
          Wrap(
            spacing: 8,
            children: [
              for (final suggestion in _mealSuggestions.entries)
                _PillChoice(
                  label: suggestion.key,
                  selected: _titleController.text.trim() == suggestion.key,
                  onTap: () => setState(() {
                    _titleController.text = suggestion.key;
                    _time ??= suggestion.value;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _PickerField(
                  icon: Icons.schedule_rounded,
                  label: 'Saat (isteğe bağlı)',
                  value: time == null ? 'Belirtilmedi' : _timeLabel(time),
                  onTap: _pickTime,
                ),
              ),
              if (time != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => setState(() {
                    _time = null;
                  }),
                  tooltip: 'Saati kaldır',
                  icon: const Icon(Icons.close_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: _canvas,
                    foregroundColor: _ink,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _descriptionController,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 5,
            maxLength: 1000,
            scrollPadding: const EdgeInsets.all(28),
            decoration: const InputDecoration(
              labelText: 'İçerik (isteğe bağlı)',
              hintText: 'Örn. Yulaf, yoğurt ve mevsim meyvesi',
              alignLabelWithHint: true,
              counterText: '',
            ),
          ),
        ],
      ),
    );
  }
}

/// Edits the member's allergy / nutrition notes and pops the new text.
class _NutritionNotesSheet extends StatefulWidget {
  const _NutritionNotesSheet({required this.initial});

  final String initial;

  @override
  State<_NutritionNotesSheet> createState() => _NutritionNotesSheetState();
}

class _NutritionNotesSheetState extends State<_NutritionNotesSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: 'Alerji ve beslenme notları',
      subtitle: 'Plan hazırlarken dikkat edilecekler.',
      submitLabel: 'Kaydet',
      onSubmit: () => Navigator.of(context).pop(_controller.text.trim()),
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          minLines: 3,
          maxLines: 8,
          maxLength: 2000,
          scrollPadding: const EdgeInsets.all(28),
          decoration: const InputDecoration(
            hintText: 'Örn. Fıstık alerjisi, laktoz hassasiyeti',
            counterText: '',
          ),
        ),
      ],
    );
  }
}

/// What the agenda form returns: an item to save, or a request to delete.
typedef _AgendaResult = ({bool delete, _AgendaItem? item});

/// Creates or edits a to-do / note on [date].
class _AgendaSheet extends StatefulWidget {
  const _AgendaSheet({required this.date, this.initial});

  final DateTime date;
  final _AgendaItem? initial;

  @override
  State<_AgendaSheet> createState() => _AgendaSheetState();
}

class _AgendaSheetState extends State<_AgendaSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(
    text: widget.initial?.title,
  );
  late final _noteController = TextEditingController(
    text: widget.initial?.note,
  );
  late DateTime _date = widget.initial?.date ?? widget.date;
  late TimeOfDay? _time = _MealSheetState._parseTime(widget.initial?.time);

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final today = _dateOnly(DateTime.now());
    final first = _addDays(today, -365);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(first) ? first : _date,
      firstDate: first,
      lastDate: _addDays(today, 365),
    );
    if (picked == null) return;
    setState(() {
      _date = _dateOnly(picked);
    });
  }

  Future<void> _pickTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 12, minute: 0),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _time = picked;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final time = _time;
    final _AgendaResult result = (
      delete: false,
      item: _AgendaItem(
        date: _date,
        title: _titleController.text.trim(),
        note: _noteController.text.trim(),
        time: time == null ? null : _timeLabel(time),
        done: widget.initial?.done ?? false,
      ),
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    final time = _time;

    return Form(
      key: _formKey,
      child: _FormSheet(
        title: editing ? 'Yapılacağı düzenle' : 'Yapılacak ya da not ekle',
        submitLabel: editing ? 'Kaydet' : 'Ekle',
        onSubmit: _submit,
        children: [
          TextFormField(
            controller: _titleController,
            autofocus: !editing,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Başlık',
              hintText: 'Örn. Ekipman siparişi ver',
              prefixIcon: Icon(Icons.task_alt_rounded),
            ),
            validator: (value) =>
                (value?.trim() ?? '').isEmpty ? 'Başlık gerekli' : null,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _PickerField(
                  icon: Icons.event_rounded,
                  label: 'Gün',
                  value: _relativeDay(_date) == _longDate(_date)
                      ? '${_shortDate(_date)} ${_weekdayShort[_date.weekday - 1]}'
                      : '${_relativeDay(_date)}, ${_shortDate(_date)}',
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _PickerField(
                  icon: Icons.schedule_rounded,
                  label: 'Saat',
                  value: time == null ? 'Yok' : _timeLabel(time),
                  onTap: _pickTime,
                ),
              ),
            ],
          ),
          if (time != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() {
                  _time = null;
                }),
                style: TextButton.styleFrom(foregroundColor: _muted),
                child: const Text('Saati kaldır'),
              ),
            ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _noteController,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 6,
            maxLength: 2000,
            scrollPadding: const EdgeInsets.all(28),
            decoration: const InputDecoration(
              labelText: 'Not (isteğe bağlı)',
              alignLabelWithHint: true,
              counterText: '',
            ),
          ),
          if (editing)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  const _AgendaResult result = (delete: true, item: null);
                  Navigator.of(context).pop(result);
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 19),
                label: const Text('Sil'),
                style: TextButton.styleFrom(foregroundColor: _danger),
              ),
            ),
        ],
      ),
    );
  }
}

/// Edits the weekly working hours and pops the new week.
class _WorkingHoursSheet extends StatefulWidget {
  const _WorkingHoursSheet({required this.initial});

  final Map<int, _Hours> initial;

  @override
  State<_WorkingHoursSheet> createState() => _WorkingHoursSheetState();
}

class _WorkingHoursSheetState extends State<_WorkingHoursSheet> {
  static const _defaultWeekday = (start: '09:00', end: '18:00');
  static const _defaultWeekend = (start: '10:00', end: '14:00');

  /// Every weekday keeps its last hours even while switched off, so turning a
  /// day back on restores them.
  late final Map<int, _Hours> _hours = {
    for (var weekday = 1; weekday <= 7; weekday++)
      weekday:
          widget.initial[weekday] ??
          (weekday <= 5 ? _defaultWeekday : _defaultWeekend),
  };
  late final Set<int> _working = widget.initial.isEmpty
      ? {1, 2, 3, 4, 5}
      : widget.initial.keys.toSet();

  bool _valid(_Hours hours) => hours.end.compareTo(hours.start) > 0;

  bool get _allValid => _working.every((weekday) => _valid(_hours[weekday]!));

  Future<void> _pick(int weekday, {required bool start}) async {
    final hours = _hours[weekday]!;
    final current = _MealSheetState._parseTime(
      start ? hours.start : hours.end,
    )!;
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    final label = _timeLabel(picked);
    setState(() {
      _hours[weekday] = start
          ? (start: label, end: hours.end)
          : (start: hours.start, end: label);
    });
  }

  /// Copies [weekday]'s hours to the other days of the same group
  /// (weekdays or weekend) and switches them on.
  void _copyToGroup(int weekday) {
    final group = weekday <= 5 ? [1, 2, 3, 4, 5] : [6, 7];
    setState(() {
      for (final day in group) {
        _hours[day] = _hours[weekday]!;
        _working.add(day);
      }
    });
  }

  void _submit() {
    if (!_allValid) return;
    Navigator.of(context).pop({
      for (final weekday in _working.toList()..sort())
        weekday: _hours[weekday]!,
    });
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: 'Çalışma saatleri',
      subtitle: 'Kapalı günler programda soluk görünür.',
      submitLabel: 'Kaydet',
      onSubmit: _allValid ? _submit : null,
      children: [
        for (var weekday = 1; weekday <= 7; weekday++) ...[
          if (weekday == 6) const _FieldLabel('Hafta sonu'),
          if (weekday == 1) const _FieldLabel('Hafta içi'),
          _WorkingDayRow(
            name: _weekdayNames[weekday - 1],
            hours: _hours[weekday]!,
            working: _working.contains(weekday),
            valid: _valid(_hours[weekday]!),
            onToggle: (on) => setState(() {
              on ? _working.add(weekday) : _working.remove(weekday);
            }),
            onPickStart: () => _pick(weekday, start: true),
            onPickEnd: () => _pick(weekday, start: false),
            onCopy: () => _copyToGroup(weekday),
            copyLabel: weekday <= 5
                ? 'Hafta içi tüm günlere uygula'
                : 'Hafta sonuna uygula',
          ),
        ],
      ],
    );
  }
}

class _WorkingDayRow extends StatelessWidget {
  const _WorkingDayRow({
    required this.name,
    required this.hours,
    required this.working,
    required this.valid,
    required this.onToggle,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onCopy,
    required this.copyLabel,
  });

  final String name;
  final _Hours hours;
  final bool working;
  final bool valid;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback onCopy;
  final String copyLabel;

  @override
  Widget build(BuildContext context) {
    final timeStyle = TextButton.styleFrom(
      foregroundColor: valid ? _ink : _danger,
      backgroundColor: _surface,
      visualDensity: VisualDensity.compact,
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(color: _canvas, borderRadius: _radius(16)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: TextStyle(
                color: working ? _ink : _muted,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (working) ...[
            TextButton(
              onPressed: onPickStart,
              style: timeStyle,
              child: Text(hours.start),
            ),
            Text('–', style: TextStyle(color: _muted)),
            TextButton(
              onPressed: onPickEnd,
              style: timeStyle,
              child: Text(hours.end),
            ),
            PopupMenuButton<void>(
              tooltip: 'Kopyala',
              icon: Icon(Icons.more_vert_rounded, color: _muted),
              itemBuilder: (context) => [
                PopupMenuItem(onTap: onCopy, child: Text(copyLabel)),
              ],
            ),
          ] else
            Padding(
              padding: EdgeInsets.only(right: 4),
              child: Text(
                'Kapalı',
                style: TextStyle(color: _muted, fontSize: 13),
              ),
            ),
          Switch(value: working, onChanged: onToggle, activeTrackColor: _ink),
        ],
      ),
    );
  }
}

/// Edits the lesson lengths offered when planning.
class _LessonDurationsSheet extends StatefulWidget {
  const _LessonDurationsSheet({required this.initial});

  final List<int> initial;

  @override
  State<_LessonDurationsSheet> createState() => _LessonDurationsSheetState();
}

class _LessonDurationsSheetState extends State<_LessonDurationsSheet> {
  static const _max = 8;

  late final List<int> _minutes = [...widget.initial]..sort();
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    final value = int.tryParse(_controller.text.trim());
    String? error;
    if (value == null || value < 15 || value > 240 || value % 5 != 0) {
      error = '15–240 arası, 5\'in katı bir dakika gir.';
    } else if (_minutes.contains(value)) {
      error = '$value dk zaten listede.';
    } else if (_minutes.length >= _max) {
      error = 'En fazla $_max süre olabilir.';
    }
    setState(() {
      _error = error;
      if (error == null) {
        _minutes
          ..add(value!)
          ..sort();
        _controller.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: 'Ders süreleri',
      subtitle: 'Ders planlarken bu süreler arasından seçersin.',
      submitLabel: 'Kaydet',
      onSubmit: _minutes.isEmpty
          ? null
          : () => Navigator.of(context).pop([..._minutes]),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final minutes in _minutes)
              InputChip(
                label: Text('$minutes dk'),
                onDeleted: _minutes.length == 1
                    ? null
                    : () => setState(() => _minutes.remove(minutes)),
                deleteButtonTooltipMessage: 'Kaldır',
                backgroundColor: _canvas,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                labelStyle: TextStyle(
                  color: _ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                deleteIconColor: _muted,
              ),
          ],
        ),
        const _FieldLabel('Yeni süre ekle'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                decoration: InputDecoration(
                  hintText: 'Örn. 75',
                  suffixText: 'dk',
                  errorText: _error,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: FilledButton(
                onPressed: _add,
                style: FilledButton.styleFrom(
                  backgroundColor: _ink,
                  foregroundColor: _onInk,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                ),
                child: const Text('Ekle'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Member requests with approve and reject; stays open while answering.
class _LessonRequestsSheet extends StatefulWidget {
  const _LessonRequestsSheet({required this.studio});

  final _Studio studio;

  @override
  State<_LessonRequestsSheet> createState() => _LessonRequestsSheetState();
}

class _LessonRequestsSheetState extends State<_LessonRequestsSheet> {
  final Set<String> _busy = {};

  Future<void> _answer(
    ApiLessonRequest request, {
    required bool approve,
  }) async {
    setState(() => _busy.add(request.id));
    final done = await _guard(context, () async {
      await widget.studio.answerRequest(request, approve: approve);
      return true;
    });
    if (!mounted) return;
    setState(() => _busy.remove(request.id));
    if (done == true) {
      _showSnack(
        context,
        approve
            ? '${request.memberName} için ders takvime eklendi.'
            : 'Talep reddedildi, üyeye bildirildi.',
      );
      if (widget.studio.lessonRequests.isEmpty) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.studio,
      builder: (context, _) {
        final requests = widget.studio.lessonRequests;
        return _FormSheet(
          title: 'Ders talepleri',
          subtitle: 'Onayladığın talepler takvime eklenir, üyeye bildirilir.',
          submitLabel: 'Kapat',
          onSubmit: () => Navigator.of(context).pop(),
          children: [
            if (requests.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Bekleyen talep yok.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted),
                ),
              ),
            for (final request in requests)
              _LessonRequestTile(
                request: request,
                conflict: widget.studio.isSlotBusy(
                  request.startsAt,
                  request.endsAt,
                ),
                busy: _busy.contains(request.id),
                onApprove: () => _answer(request, approve: true),
                onReject: () => _answer(request, approve: false),
              ),
          ],
        );
      },
    );
  }
}

class _LessonRequestTile extends StatelessWidget {
  const _LessonRequestTile({
    required this.request,
    required this.conflict,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final ApiLessonRequest request;
  final bool conflict;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final day = _dateOnly(request.startsAt);
    final time = _timeLabel(TimeOfDay.fromDateTime(request.startsAt));
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: _canvas, borderRadius: _radius(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(name: request.memberName, size: 36, color: _lime),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.memberName,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${_relativeDay(day)} · $time · ${request.minutes} dk',
                      style: TextStyle(color: _muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (request.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '“${request.note}”',
              style: TextStyle(color: _ink, fontSize: 13),
            ),
          ],
          if (conflict) ...[
            const SizedBox(height: 8),
            Text(
              'Bu saatte başka bir dersin var.',
              style: TextStyle(color: _danger, fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _danger,
                    side: BorderSide(color: _line),
                  ),
                  child: const Text('Reddet'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: busy || conflict ? null : onApprove,
                  style: FilledButton.styleFrom(
                    backgroundColor: _ink,
                    foregroundColor: _onInk,
                  ),
                  child: busy
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _onInk,
                          ),
                        )
                      : const Text('Onayla'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.initial});

  final String initial;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: 'Adın',
      subtitle: 'Üyelerin uygulamada antrenörleri olarak bu adı görür.',
      submitLabel: 'Kaydet',
      onSubmit: _submit,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          maxLength: 60,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: const InputDecoration(hintText: 'Örn. Ahmet Yücel'),
        ),
      ],
    );
  }
}
