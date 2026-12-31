import 'package:flutter/material.dart';

import '../../core/i18n/tr.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/common.dart';
import '../../data/driver_store.dart';
import 'earnings_data.dart';
import 'earnings_widgets.dart';

/// Wallet flows: E6 add payout method → E7 add bank account → E8 added, and
/// E10 cash out sent.

// ── E6 · Add payout method ─────────────────────────────────────────────────
class AddPayoutMethodScreen extends StatefulWidget {
  const AddPayoutMethodScreen({super.key});

  @override
  State<AddPayoutMethodScreen> createState() => _AddPayoutMethodScreenState();
}

class _AddPayoutMethodScreenState extends State<AddPayoutMethodScreen> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final list = bankOptions.where((b) => q.isEmpty || b.name.toLowerCase().contains(q) || b.code.toLowerCase().contains(q)).toList();
    final banks = list.where((b) => !b.wallet).toList();
    final wallets = list.where((b) => b.wallet).toList();
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: const AppTopBar('Add payout method'),
      body: ListenableBuilder(
        listenable: EarningsState.instance,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            T('Where should we send your earnings? The account must be in your own name.', style: AppText.body.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              style: AppText.bodyLarge.copyWith(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: tr(context, 'Search bank or wallet'),
                prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.textSecondary),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
            if (banks.isNotEmpty) ...[const Overline('Bank account', padding: EdgeInsets.fromLTRB(2, 16, 2, 8)), _group(context, banks)],
            if (wallets.isNotEmpty) ...[const Overline('Mobile wallet', padding: EdgeInsets.fromLTRB(2, 16, 2, 8)), _group(context, wallets)],
            if (list.isEmpty) const EmptyState(icon: Icons.search_off_rounded, title: 'No banks or wallets found'),
          ],
        ),
      ),
    );
  }

  Widget _group(BuildContext context, List<BankOption> items) {
    final st = EarningsState.instance;
    return AppCard(
      padding: EdgeInsets.zero,
      radius: 16,
      child: Column(
        children: [
          for (final (i, b) in items.indexed) ...[
            if (i > 0) Divider(height: 1, color: AppColors.borderDefault),
            () {
              final added = st.isAdded(b);
              final m = added ? st.methods.firstWhere((x) => x.bank.name == b.name) : null;
              return InkWell(
                onTap: added
                    ? null
                    : () {
                        if (b.wallet) {
                          comingSoon(context);
                        } else {
                          Navigator.push(context, flowRoute<void>(AddBankAccountScreen(bank: b)));
                        }
                      },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      BankLogo(b, faded: added),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(b.name, style: AppText.title.copyWith(color: added ? AppColors.textSecondary : null)),
                            Text(
                              added
                                  ? trn(context, 'Already added · {account}', {'account': m!.masked.replaceAll(RegExp(r'^.*?•••'), '•••')})
                                  : tr(context, b.sub),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption,
                            ),
                          ],
                        ),
                      ),
                      if (added)
                        Pill.neutral('ADDED')
                      else ...[
                        if (b.isNew) Pill.info('NEW'),
                        Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                      ],
                    ],
                  ),
                ),
              );
            }(),
          ],
        ],
      ),
    );
  }
}

// ── E7 · Add bank account ──────────────────────────────────────────────────
class AddBankAccountScreen extends StatefulWidget {
  const AddBankAccountScreen({super.key, required this.bank});
  final BankOption bank;

  @override
  State<AddBankAccountScreen> createState() => _AddBankAccountScreenState();
}

class _AddBankAccountScreenState extends State<AddBankAccountScreen> {
  // Account fields are always empty when the screen opens.
  final _name = TextEditingController();
  final _number = TextEditingController();
  int _currency = 0;
  bool _makeDefault = true;
  bool _busy = false;
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  String get _digits => _number.text.replaceAll(RegExp(r'\D'), '');
  String? get _nameError => _name.text.trim().length < 2 ? 'Enter the name on the account' : null;
  String? get _numberError => _digits.length < 8 || _digits.length > 16 ? 'Enter an 8–16 digit account number' : null;

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (_nameError != null || _numberError != null) return;
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    final m = PayoutMethod(bank: widget.bank, masked: maskAccount(_digits), holder: _name.text.trim(), currency: _currency == 0 ? 'USD' : 'KHR');
    EarningsState.instance.addMethod(m, makeDefault: _makeDefault);
    Navigator.pushReplacement(context, flowRoute<void>(PayoutMethodAddedScreen(method: m, isDefault: _makeDefault)));
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bank;
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: const AppTopBar('Add bank account'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          AppCard(
            radius: 16,
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
            child: Row(
              children: [
                BankLogo(b, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.name, style: AppText.title),
                      T(
                        b.instant ? 'Payouts arrive instantly · no fee' : 'Arrives next business day · no fee',
                        style: AppText.caption.copyWith(color: AppColors.success),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: T(
                    'Change',
                    style: AppText.label.copyWith(color: AppColors.textLink, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Account holder name',
            controller: _name,
            icon: Icons.person_outline_rounded,
            helper: 'Must match the name on your ID',
            error: _tried ? _nameError : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Account number',
            controller: _number,
            icon: Icons.tag_rounded,
            keyboard: TextInputType.number,
            error: _tried ? _numberError : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: T('Currency', style: AppText.label.copyWith(color: AppColors.textBody)),
          ),
          Segmented(labels: const ['USD \$', 'KHR ៛'], selected: _currency, onSelected: (i) => setState(() => _currency = i)),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => setState(() => _makeDefault = !_makeDefault),
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: [
                Checkbox(value: _makeDefault, onChanged: (v) => setState(() => _makeDefault = v ?? false)),
                Expanded(
                  child: T('Make this my default payout method', style: AppText.body.copyWith(color: AppColors.textPrimary)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          InfoAlert(tr(context, 'We’ll send \$0.01 to check the account. It usually takes under a minute.')),
        ],
      ),
      bottomNavigationBar: BottomActions(
        children: [AppButton(label: 'Verify & add account', loading: _busy, onPressed: _busy ? null : _submit)],
      ),
    );
  }
}

// ── E8 · Payout method added ───────────────────────────────────────────────
class PayoutMethodAddedScreen extends StatelessWidget {
  const PayoutMethodAddedScreen({super.key, required this.method, required this.isDefault});
  final PayoutMethod method;
  final bool isDefault;

  @override
  Widget build(BuildContext context) {
    final b = method.bank;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) popFlow(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.bgSubtle,
        appBar: const AppTopBar('', showBack: false),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 40, 16, 24),
          children: [
            ResultHeader(
              title: trn(context, '{bank} added', {'bank': b.name}),
              body: b.instant
                  ? trn(context, 'We sent \$0.01 to {account} and it arrived. Your next payout on {date} will go here.', {
                      'account': method.masked,
                      'date': nextPayoutDate,
                    })
                  : trn(context, 'We sent \$0.01 to {account} and it arrived. Your next payout on {date} will arrive here on {arrive}.', {
                      'account': method.masked,
                      'date': nextPayoutDate,
                      'arrive': 'Wed 30 Sep',
                    }),
            ),
            const SizedBox(height: 16),
            KVCard([
              KV('Bank', b.name),
              KV('Account', '${method.holder} · ${method.masked}'),
              KV('Currency', method.currency),
              KV(
                'Status',
                isDefault ? 'Default payout method' : 'Backup payout method',
                translateValue: true,
                color: isDefault ? AppColors.success : AppColors.textSecondary,
              ),
            ]),
          ],
        ),
        bottomNavigationBar: BottomActions(
          children: [
            AppButton(label: 'Back to payouts', onPressed: () => popFlow(context)),
            AppButton(label: 'Add another method', type: ButtonType.secondary, onPressed: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

// ── E10 · Cash out sent ────────────────────────────────────────────────────
class CashOutSentScreen extends StatelessWidget {
  const CashOutSentScreen({super.key, required this.amount, required this.method, required this.reference, required this.requestedAt});
  final double amount;
  final PayoutMethod method;
  final String reference, requestedAt;

  String _plus(int m) {
    final p = requestedAt.split(':');
    final t = int.parse(p[0]) * 60 + int.parse(p[1]) + m;
    return '${(t ~/ 60 % 24).toString().padLeft(2, '0')}:${(t % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final receive = amount - instantFee;
    final bankShort = method.bank.name.split(' ').first;
    return Scaffold(
      backgroundColor: AppColors.bgSubtle,
      appBar: AppTopBar('Cash out', onBack: () => popFlow(context)),
      body: ListenableBuilder(
        listenable: earningsListenable,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
          children: [
            ResultHeader(
              title: trn(context, '{amount} is on its way', {'amount': money(receive)}),
              body: trn(context, 'Sent to {account}. Most cash-outs arrive in under 5 minutes.', {'account': method.long}),
            ),
            const SizedBox(height: 18),
            AppCard(
              child: Column(
                children: [
                  _Step(state: 2, title: tr(context, 'Requested'), sub: trn(context, 'Today, {time}', {'time': requestedAt})),
                  _Step(
                    state: 1,
                    title: trn(context, 'Processing by {bank}', {'bank': bankShort}),
                    sub: trn(context, '{time} · usually 1–5 min', {'time': requestedAt}),
                  ),
                  _Step(state: 0, title: tr(context, 'Arrived in your account'), sub: trn(context, 'Expected by {time}', {'time': _plus(5)}), last: true),
                ],
              ),
            ),
            const SizedBox(height: 12),
            KVCard([KV('Reference', reference), KV('Fee', money(instantFee)), KV('Remaining this week', money(nextPayout))]),
          ],
        ),
      ),
      bottomNavigationBar: BottomActions(
        children: [AppButton(label: 'Done', onPressed: () => popFlow(context))],
      ),
    );
  }
}

/// Timeline step: 2 done · 1 in progress · 0 pending.
class _Step extends StatelessWidget {
  const _Step({required this.state, required this.title, required this.sub, this.last = false});
  final int state;
  final String title, sub;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final Widget dot = switch (state) {
      2 => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
      ),
      1 => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: AppColors.infoBg,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.info, width: 2),
        ),
      ),
      _ => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(color: AppColors.bgMuted, shape: BoxShape.circle),
      ),
    };
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          dot,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700, color: state == 0 ? AppColors.textSecondary : null),
                ),
                Text(sub, style: AppText.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
