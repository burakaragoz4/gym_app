part of 'trainer_app.dart';

/// "Aralık 2026".
String _monthLabel(DateTime month) =>
    '${_monthNames[month.month - 1]} ${month.year}';

/// A member's fee and payments, month by month. Trainer only.
class _PaymentsTab extends StatefulWidget {
  const _PaymentsTab({super.key, required this.studio, required this.member});

  final _Studio studio;
  final _Member member;

  @override
  State<_PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<_PaymentsTab> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late Future<ApiMemberMonth> _data = _load();

  Future<ApiMemberMonth> _load() =>
      widget.studio.memberPayments(widget.member, _month);

  void _reload() {
    setState(() {
      _data = _load();
    });
  }

  void _shift(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
      _data = _load();
    });
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _month.year == now.year && _month.month == now.month;
  }

  Future<void> _editFee(int? current) async {
    final result = await _showFormSheet<({int? cents})>(
      context,
      _FeeSheet(initial: current, memberName: widget.member.name),
    );
    if (result == null || !mounted) return;
    final saved = await _guard(context, () async {
      await widget.studio.setMemberFee(widget.member, result.cents);
      return true;
    });
    if (saved == true && mounted) {
      _reload();
      _showSnack(
        context,
        result.cents == null
            ? _t('payments.fee_removed', 'Aylık ücret kaldırıldı.')
            : _t('payments.fee_saved', 'Aylık ücret kaydedildi.'),
      );
    }
  }

  Future<void> _addPayment(int? due) async {
    final today = _dateOnly(DateTime.now());
    final draft = await _showFormSheet<_PaymentDraft>(
      context,
      _PaymentSheet(
        suggestedCents: due != null && due > 0 ? due : null,
        // Inside the month shown, never in the future.
        initialDay: _isCurrentMonth
            ? today
            : DateTime(_month.year, _month.month + 1, 0).isAfter(today)
            ? today
            : DateTime(_month.year, _month.month + 1, 0),
      ),
    );
    if (draft == null || !mounted) return;
    final saved = await _guard(context, () async {
      await widget.studio.addPayment(
        widget.member,
        paidOn: draft.day,
        amountCents: draft.cents,
        note: draft.note,
      );
      return true;
    });
    if (saved == true && mounted) {
      _reload();
      _showSnack(
        context,
        _t(
          'payments.added',
          '{amount} ödeme kaydedildi.',
        ).replaceAll('{amount}', _money(draft.cents)),
      );
    }
  }

  Future<void> _deletePayment(ApiPayment payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('payments.delete_title', 'Ödeme silinsin mi?')),
        content: Text(
          '${_money(payment.amountCents)} · ${_longDate(payment.paidOn)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_t('common.cancel', 'Vazgeç')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _danger),
            child: Text(_t('common.delete', 'Sil')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final done = await _guard(context, () async {
      await widget.studio.deletePayment(payment);
      return true;
    });
    if (done == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ApiMemberMonth>(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                _WeekArrow(
                  icon: Icons.chevron_left_rounded,
                  tooltip: _t('payments.previous_month', 'Önceki ay'),
                  onTap: () => _shift(-1),
                ),
                Expanded(
                  child: Text(
                    _monthLabel(_month),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _WeekArrow(
                  icon: Icons.chevron_right_rounded,
                  tooltip: _t('payments.next_month', 'Sonraki ay'),
                  onTap: _isCurrentMonth ? () {} : () => _shift(1),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (snapshot.hasError)
              _DetailInfoCard(
                icon: Icons.cloud_off_rounded,
                title: _t('payments.load_failed', 'Ödemeler yüklenemedi'),
                detail: snapshot.error is ApiException
                    ? (snapshot.error! as ApiException).message
                    : '',
              )
            else if (data == null)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _PaymentSummaryCard(
                data: data,
                onEditFee: () => _editFee(data.monthlyCents),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _addPayment(data.dueCents),
                icon: const Icon(Icons.add_rounded),
                label: Text(_t('payments.add', 'Ödeme ekle')),
                style: FilledButton.styleFrom(
                  backgroundColor: _ink,
                  foregroundColor: _onInk,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: _radius(15)),
                ),
              ),
              const SizedBox(height: 20),
              _SectionHeader(title: _t('payments.history', 'Bu ayki ödemeler')),
              const SizedBox(height: 10),
              if (data.payments.isEmpty)
                _DetailInfoCard(
                  icon: Icons.payments_outlined,
                  title: _t('payments.empty_title', 'Ödeme yok'),
                  detail: _t(
                    'payments.empty_detail',
                    'Bu ay için kaydedilmiş ödeme bulunmuyor.',
                  ),
                )
              else
                for (final payment in data.payments.reversed)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: _radius(16),
                    ),
                    child: ListTile(
                      leading: Icon(
                        Icons.check_circle_outline_rounded,
                        color: _success,
                      ),
                      title: Text(
                        _money(payment.amountCents),
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        [
                          _longDate(payment.paidOn),
                          if (payment.note.isNotEmpty) payment.note,
                        ].join(' · '),
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                      trailing: IconButton(
                        onPressed: () => _deletePayment(payment),
                        tooltip: _t('payments.delete', 'Ödemeyi sil'),
                        icon: Icon(Icons.close_rounded, color: _muted),
                      ),
                    ),
                  ),
            ],
          ],
        );
      },
    );
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  const _PaymentSummaryCard({required this.data, required this.onEditFee});

  final ApiMemberMonth data;
  final VoidCallback onEditFee;

  @override
  Widget build(BuildContext context) {
    final fee = data.monthlyCents;
    final due = data.dueCents;
    Widget figure(String label, String value, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _surface, borderRadius: _radius(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              figure(
                _t('payments.fee', 'Aylık ücret'),
                fee == null ? '—' : _money(fee),
                _ink,
              ),
              figure(
                _t('payments.paid', 'Ödenen'),
                _money(data.paidCents),
                _success,
              ),
              figure(
                _t('payments.due', 'Kalan'),
                due == null ? '—' : _money(due),
                due != null && due > 0 ? _danger : _ink,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onEditFee,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(
                fee == null
                    ? _t('payments.set_fee', 'Aylık ücret belirle')
                    : _t('payments.edit_fee', 'Ücreti değiştir'),
              ),
              style: TextButton.styleFrom(foregroundColor: _ink),
            ),
          ),
          if (fee == null)
            Text(
              _t(
                'payments.no_fee_hint',
                'Ücret belirleyince kalan tutar otomatik hesaplanır.',
              ),
              style: TextStyle(color: _muted, fontSize: 12),
            )
          else if (due == 0)
            Text(
              _t('payments.paid_in_full', 'Bu ayın ödemesi tamamlandı. ✅'),
              style: TextStyle(color: _success, fontSize: 13),
            ),
        ],
      ),
    );
  }
}

/// Monthly fee input; pops `(cents: null)` to remove it.
class _FeeSheet extends StatefulWidget {
  const _FeeSheet({required this.initial, required this.memberName});

  final int? initial;
  final String memberName;

  @override
  State<_FeeSheet> createState() => _FeeSheetState();
}

class _FeeSheetState extends State<_FeeSheet> {
  late final _controller = TextEditingController(
    text: widget.initial == null
        ? ''
        : _money(widget.initial!).replaceAll(' ₺', ''),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final cents = _parseMoney(_controller.text);
    if (cents == null) {
      setState(() {
        _error = _t('payments.amount_invalid', 'Geçerli bir tutar gir.');
      });
      return;
    }
    Navigator.of(context).pop<({int? cents})>((cents: cents));
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: _t('payments.fee', 'Aylık ücret'),
      subtitle: widget.memberName,
      submitLabel: _t('common.save', 'Kaydet'),
      onSubmit: _submit,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: _t('payments.monthly_amount', 'Aylık tutar'),
            hintText: 'Örn. 4.000',
            suffixText: '₺',
            errorText: _error,
          ),
        ),
        if (widget.initial != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () =>
                  Navigator.of(context).pop<({int? cents})>((cents: null)),
              style: TextButton.styleFrom(foregroundColor: _danger),
              child: Text(_t('payments.remove_fee', 'Ücreti kaldır')),
            ),
          ),
      ],
    );
  }
}

typedef _PaymentDraft = ({int cents, DateTime day, String note});

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.suggestedCents, required this.initialDay});

  /// What is still due, offered as the amount.
  final int? suggestedCents;
  final DateTime initialDay;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  static const _notes = ['Nakit', 'Havale', 'Kart'];

  late final _amount = TextEditingController(
    text: widget.suggestedCents == null
        ? ''
        : _money(widget.suggestedCents!).replaceAll(' ₺', ''),
  );
  final _note = TextEditingController();
  late DateTime _day = widget.initialDay;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: _dateOnly(DateTime.now()),
    );
    if (picked != null) setState(() => _day = picked);
  }

  void _submit() {
    final cents = _parseMoney(_amount.text);
    if (cents == null || cents == 0) {
      setState(() {
        _error = _t('payments.amount_invalid', 'Geçerli bir tutar gir.');
      });
      return;
    }
    Navigator.of(
      context,
    ).pop<_PaymentDraft>((cents: cents, day: _day, note: _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: _t('payments.add', 'Ödeme ekle'),
      subtitle: widget.suggestedCents == null
          ? null
          : _t(
              'payments.due_hint',
              'Kalan: {amount}',
            ).replaceAll('{amount}', _money(widget.suggestedCents!)),
      submitLabel: _t('common.save', 'Kaydet'),
      onSubmit: _submit,
      children: [
        TextField(
          controller: _amount,
          autofocus: widget.suggestedCents == null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: _t('payments.amount', 'Tutar'),
            hintText: 'Örn. 1.500',
            suffixText: '₺',
            errorText: _error,
          ),
        ),
        _FieldLabel(_t('payments.date', 'Tarih')),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _pickDay,
            icon: const Icon(Icons.event_rounded),
            label: Text(_longDate(_day)),
            style: OutlinedButton.styleFrom(
              foregroundColor: _ink,
              side: BorderSide(color: _line),
            ),
          ),
        ),
        _FieldLabel(_t('payments.note', 'Not (isteğe bağlı)')),
        Wrap(
          spacing: 8,
          children: [
            for (final note in _notes)
              _PillChoice(
                label: note,
                selected: _note.text == note,
                onTap: () => setState(() => _note.text = note),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _note,
          maxLength: 200,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: _t('payments.note_hint', 'Örn. Ocak ayı peşin'),
            counterText: '',
          ),
        ),
      ],
    );
  }
}

/// The trainer's month at a glance, on the profile screen.
class _PaymentsOverviewCard extends StatelessWidget {
  const _PaymentsOverviewCard({required this.studio, required this.onOpen});

  final _Studio studio;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final summary = studio.payments;
    final unpaid = studio.unpaidMemberIds.length;
    return Material(
      color: _surface,
      borderRadius: _radius(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.payments_outlined, color: _ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${_t('payments.overview_title', 'Ödemeler')} · '
                      '${_monthLabel(DateTime.now())}',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: _muted),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _OverviewFigure(
                      label: _t('payments.collected', 'Tahsil edilen'),
                      value: _money(summary.collectedCents),
                      color: _success,
                    ),
                  ),
                  Expanded(
                    child: _OverviewFigure(
                      label: _t('payments.outstanding', 'Bekleyen'),
                      value: _money(summary.outstandingCents),
                      color: summary.outstandingCents > 0 ? _danger : _ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                summary.members.isEmpty
                    ? _t(
                        'payments.overview_empty',
                        'Üye profilinden aylık ücret belirleyince burada görünür.',
                      )
                    : unpaid == 0
                    ? _t('payments.all_paid', 'Bu ay herkes ödedi. 🎉')
                    : _t(
                        'payments.unpaid_count',
                        '{count} üyenin ödemesi eksik',
                      ).replaceAll('{count}', '$unpaid'),
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewFigure extends StatelessWidget {
  const _OverviewFigure({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

/// Asks to type the member's name before deleting them for good.
class _DeleteMemberDialog extends StatefulWidget {
  const _DeleteMemberDialog({required this.member});

  final _Member member;

  @override
  State<_DeleteMemberDialog> createState() => _DeleteMemberDialogState();
}

class _DeleteMemberDialogState extends State<_DeleteMemberDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _matches =>
      _searchKey(_controller.text.trim()) == _searchKey(widget.member.name);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _t(
          'member.delete.title',
          '{name} silinsin mi?',
        ).replaceAll('{name}', widget.member.name),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t(
              'member.delete.body',
              'Üyenin dersleri, planları, ölçümleri, fotoğrafları ve '
                  'ödemeleri kalıcı olarak silinir; uygulama hesabı da kapanır. '
                  'Bu işlem geri alınamaz. Geçici olarak gizlemek için '
                  '"Pasife al"ı kullan.',
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _t(
              'member.delete.confirm_hint',
              'Onaylamak için üyenin adını yaz:',
            ),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: widget.member.name),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(_t('common.cancel', 'Vazgeç')),
        ),
        FilledButton(
          onPressed: _matches ? () => Navigator.of(context).pop(true) : null,
          style: FilledButton.styleFrom(backgroundColor: _danger),
          child: Text(_t('member.delete.button', 'Kalıcı olarak sil')),
        ),
      ],
    );
  }
}
