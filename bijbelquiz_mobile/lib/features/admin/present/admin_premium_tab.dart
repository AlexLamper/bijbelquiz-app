import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/bq.dart';
import '../data/admin_repository.dart';
import 'widgets/admin_rows.dart';
import 'widgets/admin_ui.dart';

/// Premium: wie heeft het nu, hoe, en is er voor betaald?
///
/// The same answer as `/beheer/premium` on the website. The tiles at the top
/// count every account (test accounts left out) and never move when the list
/// below is filtered or searched; tapping one picks the bucket the list shows:
/// a charged subscription, a trial that has not paid yet, levenslang, a group
/// licence, Premium given by beheer, or everyone without Premium.
class AdminPremiumTab extends ConsumerStatefulWidget {
  const AdminPremiumTab({super.key});

  @override
  ConsumerState<AdminPremiumTab> createState() => _AdminPremiumTabState();
}

class _AdminPremiumTabState extends ConsumerState<AdminPremiumTab> {
  AdminPremiumQuery _query = const AdminPremiumQuery();
  final _search = TextEditingController();
  Timer? _debounce;

  final List<AdminUserRow> _users = [];
  AdminPremiumPage? _data;
  Object? _error;
  bool _loading = true;
  bool _loadingMore = false;

  /// Bumped on every new load so a slow, older answer is dropped.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) _reload();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final gen = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(adminRepositoryProvider)
          .getPremium(_query.copyWith(page: 1));
      if (!mounted || gen != _generation) return;
      setState(() {
        _users
          ..clear()
          ..addAll(result.page.users);
        _data = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final last = _data?.page;
    if (last == null || !last.hasMore || _loadingMore) return;
    final gen = _generation;
    setState(() => _loadingMore = true);
    try {
      final result = await ref
          .read(adminRepositoryProvider)
          .getPremium(_query.copyWith(page: last.page + 1));
      if (!mounted || gen != _generation) return;
      setState(() {
        _users.addAll(result.page.users);
        _data = result;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      showAdminError(context, e);
    }
  }

  void _setQuery(AdminPremiumQuery q) {
    if (q == _query) return;
    _query = q;
    _reload();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _setQuery(_query.copyWith(q: text, page: 1));
    });
  }

  /// The line under a bucket's number, as on the website.
  String _note(String filter, AdminPremiumPage d) {
    final k = d.byKind;
    return switch (filter) {
      'all' =>
        '${AdminFormat.percent(d.realAccounts == 0 ? 0 : d.withPremium / d.realAccounts * 100)} '
            'van de ${AdminFormat.number(d.realAccounts)} accounts',
      'paid' => [
        '${k.paidYearly} jaarlijks',
        '${k.paidMonthly} maandelijks',
        if (k.paidOther > 0) '${k.paidOther} onbekend plan',
        if (k.paidCancelled > 0) '${k.paidCancelled} opgezegd',
      ].join(' · '),
      'trial' =>
        k.trial == 0
            ? 'nog niets betaald'
            : 'nog niets betaald · ${k.trialRenews} gaat betalen'
                  '${k.trialCancelled > 0 ? ', ${k.trialCancelled} opgezegd' : ''}',
      'lifetime' => 'eenmalig gekocht, geen einddatum',
      'group' => 'betalen zelf niets',
      'manual' => 'er is niet voor betaald',
      'none' => 'gratis account, nu geen abonnement',
      _ => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;

    if (_loading && d == null && _error == null) {
      return const AdminSkeletonList(cards: 2, rows: 5);
    }
    if (_error != null && d == null) {
      return AdminErrorView(error: _error!, onRetry: _reload);
    }
    if (d == null) return const AdminSkeletonList(cards: 2, rows: 5);

    final channels = d.byKind.byChannel.where((c) => c.total > 0).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The bucket chips stay in view while the page scrolls.
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: kAdminPremiumFilters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final key = kAdminPremiumFilters[i];
              return AdminChip(
                label:
                    '${AdminLabels.premiumFilter(key)} ${AdminFormat.number(d.countOf(key))}',
                selected: _query.filter == key,
                onTap: () => _setQuery(_query.copyWith(filter: key, page: 1)),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.lapis,
            backgroundColor: AppTheme.paperRaised,
            onRefresh: _reload,
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.pixels > n.metrics.maxScrollExtent - 400) {
                  _loadMore();
                }
                return false;
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                children: [
                  Text(
                    [
                      '${AdminFormat.number(d.paying)} '
                          '${d.paying == 1 ? 'account heeft' : 'accounts hebben'} echt betaald',
                      '${AdminFormat.number(d.subscriptions)} '
                          '${d.subscriptions == 1 ? 'abonnement loopt' : 'abonnementen lopen'} nu',
                      if (d.internalExcluded > 0)
                        '${d.internalExcluded} testaccounts niet meegeteld',
                    ].join(' · '),
                    style: AppTheme.caption.copyWith(color: AppTheme.inkFaint),
                  ),
                  const SizedBox(height: 10),
                  AdminStatGrid(
                    stats: [
                      AdminStat(
                        'Met Premium',
                        AdminFormat.number(d.withPremium),
                        hint: _note('all', d),
                        accent: AppTheme.gold,
                      ),
                      AdminStat(
                        'Zonder Premium',
                        AdminFormat.number(d.withoutPremium),
                        hint: _note('none', d),
                      ),
                      AdminStat(
                        'Abonnement (betaald)',
                        AdminFormat.number(d.byKind.paid),
                        hint: _note('paid', d),
                      ),
                      AdminStat(
                        'Proefperiode',
                        AdminFormat.number(d.byKind.trial),
                        hint: _note('trial', d),
                      ),
                      AdminStat(
                        'Levenslang',
                        AdminFormat.number(d.byKind.lifetime),
                        hint: _note('lifetime', d),
                      ),
                      AdminStat(
                        'Groep / gegeven',
                        AdminFormat.number(d.byKind.group + d.byKind.manual),
                        hint:
                            '${d.byKind.group} groepslicentie · '
                            '${d.byKind.manual} door beheer',
                      ),
                    ],
                  ),

                  // ----------------------------------------------------------
                  const SizedBox(height: 28),
                  const AdminSectionTitle(
                    'Waar is Premium gekocht?',
                    caption:
                        'De website rekent via Stripe af, de app via de App '
                        'Store of Google Play',
                  ),
                  if (channels.isEmpty)
                    const AdminEmptyCard('Nog geen Premium-accounts.')
                  else
                    AdminKvCard(
                      rows: [
                        for (final c in channels)
                          (
                            AdminLabels.premiumChannel(c.key),
                            '${AdminFormat.number(c.total)}'
                                '${c.paying > 0 ? ' · ${AdminFormat.number(c.paying)} betaald' : ''}',
                          ),
                      ],
                    ),

                  // ----------------------------------------------------------
                  const SizedBox(height: 28),
                  AdminSectionTitle(
                    AdminLabels.premiumFilterLong(_query.filter),
                    caption: _query.filter == 'none'
                        ? 'Nu geen abonnement, geen levenslang en geen licentie'
                        : 'Hoe ze Premium hebben, via welk kanaal en wat er '
                              'echt binnenkwam',
                    trailing: _loading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : null,
                  ),
                  _SearchRow(
                    controller: _search,
                    onChanged: _onSearch,
                    test: _query.test,
                    onTest: (v) => _setQuery(_query.copyWith(test: v, page: 1)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${AdminFormat.number(d.page.total)} '
                    '${d.page.total == 1 ? 'account' : 'accounts'} in deze lijst',
                    style: AppTheme.caption,
                  ),
                  const SizedBox(height: 8),
                  if (_users.isEmpty)
                    const AdminEmptyCard('Niemand gevonden in deze groep.')
                  else
                    BqListCard(
                      children: [
                        for (final u in _users)
                          AdminPremiumTile(
                            user: u,
                            onTap: () async {
                              await context.push('/beheer/gebruikers/${u.id}');
                              // A grant made in the detail shows up here.
                              if (mounted) _reload();
                            },
                          ),
                      ],
                    ),
                  if (d.page.hasMore) ...[
                    const SizedBox(height: 12),
                    BqButton(
                      label: 'Meer laden',
                      style: BqButtonStyle.secondary,
                      height: 46,
                      loading: _loadingMore,
                      onPressed: _loadMore,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Search box plus the test-account switch.
class _SearchRow extends StatefulWidget {
  const _SearchRow({
    required this.controller,
    required this.onChanged,
    required this.test,
    required this.onTest,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String test;
  final ValueChanged<String> onTest;

  @override
  State<_SearchRow> createState() => _SearchRowState();
}

class _SearchRowState extends State<_SearchRow> {
  Future<void> _pickTest() async {
    final picked = await showModalBottomSheet<(String,)>(
      context: context,
      backgroundColor: AppTheme.paper,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AdminChoiceSheet<String>(
        title: 'Testaccounts',
        current: widget.test,
        options: const [
          ('include', 'Meetellen'),
          ('exclude', 'Verbergen'),
          ('only', 'Alleen testaccounts'),
        ],
      ),
    );
    if (picked != null) widget.onTest(picked.$1);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
            controller: widget.controller,
            onChanged: widget.onChanged,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: 'Zoek op naam of e-mail',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              prefixIcon: const Padding(
                padding: EdgeInsets.all(12),
                child: BqIcon(
                  BqIcons.search,
                  size: 18,
                  color: AppTheme.inkFaint,
                ),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 42,
                minHeight: 42,
              ),
              suffixIcon: widget.controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Wissen',
                      icon: const BqIcon(BqIcons.close, size: 16),
                      onPressed: () {
                        widget.controller.clear();
                        widget.onChanged('');
                        setState(() {});
                      },
                    ),
            ),
          ),
        const SizedBox(height: 8),
        AdminChip(
          compact: true,
          label: switch (widget.test) {
            'exclude' => 'Testaccounts verborgen',
            'only' => 'Alleen testaccounts',
            _ => 'Testaccounts meegeteld',
          },
          selected: widget.test != 'include',
          onTap: _pickTest,
        ),
      ],
    );
  }
}
