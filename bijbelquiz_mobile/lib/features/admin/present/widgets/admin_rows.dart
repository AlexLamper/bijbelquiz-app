import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/bq.dart';
import '../../data/admin_models.dart';
import 'admin_ui.dart';

/// One account in a list: avatar, name with a crown for Premium, e-mail, and
/// where/when it signed up and was last active.
class AdminUserTile extends StatelessWidget {
  const AdminUserTile({super.key, required this.user, this.onTap, this.now});

  final AdminUserRow user;
  final VoidCallback? onTap;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final premium = user.premium;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BqAvatar(name: user.displayName, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStrong,
                      ),
                    ),
                    if (premium.active) ...[
                      const SizedBox(width: 6),
                      const BqIcon(BqIcons.crown, size: 15),
                    ],
                    if (user.isAdmin) ...[
                      const SizedBox(width: 6),
                      const BqIcon(
                        BqIcons.shield,
                        size: 14,
                        color: AppTheme.lapis,
                      ),
                    ],
                  ],
                ),
                Text(
                  user.email.isEmpty ? '-' : user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.caption,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AdminPlatformPill(platform: user.signupPlatform),
                    if (premium.active && premium.status != null)
                      AdminPremiumKindPill(status: premium.status!)
                    else if (premium.active && premium.source != null)
                      BqPill(
                        label: AdminLabels.premiumSource(premium.source!),
                        background: AppTheme.goldTint,
                        foreground: AppTheme.goldText,
                        height: 22,
                        fontSize: 11,
                      ),
                    if (user.isInternal)
                      const BqPill(
                        label: 'Testaccount',
                        background: AppTheme.paperSunken,
                        foreground: AppTheme.inkMuted,
                        height: 22,
                        fontSize: 11,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Aangemeld ${AdminFormat.date(user.createdAt)} · '
                  'actief ${AdminFormat.relative(user.lastActiveAt, now: now)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.caption.copyWith(
                    fontSize: 12,
                    color: AppTheme.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: BqIcon(
                BqIcons.chevronRight,
                size: 18,
                color: AppTheme.inkFaint,
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

/// Small pill with a coloured dot: where an account came from.
class AdminPlatformPill extends StatelessWidget {
  const AdminPlatformPill({super.key, required this.platform});

  final String? platform;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.paperSunken,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: adminPlatformColor(platform),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            AdminLabels.platformShort(platform),
            style: const TextStyle(
              fontFamily: AppTheme.sansFontName,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkSoft,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// One payment: buyer, channel and plan, amount and status.
class AdminPaymentTile extends StatelessWidget {
  const AdminPaymentTile({super.key, required this.payment, this.onTap});

  final AdminPaymentRow payment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    final flags = <String>[
      if (p.isRenewal) 'verlenging',
      if (p.isTest) 'test',
      if (p.isInternal) 'intern',
      if (!p.counted) 'niet geteld',
      if (p.userDeleted) 'account verwijderd',
    ];
    final plan = p.planType.isEmpty ? null : _plan(p.planType);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BqIconTile(
            size: 36,
            radius: 10,
            background: AppTheme.paperSunken,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: adminSourceColor(p.channel),
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStrong,
                ),
                Text(
                  [
                    AdminLabels.provider(p.channel),
                    ?plan,
                    AdminFormat.date(p.createdAt),
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.caption,
                ),
                if (flags.isNotEmpty)
                  Text(
                    flags.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.caption.copyWith(
                      fontSize: 12,
                      color: AppTheme.inkFaint,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                AdminFormat.money(p.amountCents, p.currency),
                style: AppTheme.bodyStrong.copyWith(
                  fontSize: 14,
                  decoration: p.counted ? null : TextDecoration.lineThrough,
                  color: p.counted ? AppTheme.ink : AppTheme.inkMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              AdminStatusPill(
                label: AdminLabels.paymentStatus(p.status),
                status: p.status,
              ),
              if (p.refundedCents > 0 && p.status != 'refunded') ...[
                const SizedBox(height: 2),
                Text(
                  '-${AdminFormat.money(p.refundedCents, p.currency)}',
                  style: AppTheme.caption.copyWith(
                    fontSize: 12,
                    color: AppTheme.vermilion,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }

  static String _plan(String plan) => switch (plan) {
    'monthly' => 'maand',
    'yearly' => 'jaar',
    'lifetime' => 'levenslang',
    _ => plan,
  };
}

/// The betaal-pijplijn verdict: overall status, the 30-day click->pay
/// funnel when known, any "paid but no access" count and every non-OK check.
class AdminHealthCard extends StatelessWidget {
  const AdminHealthCard({super.key, required this.health, this.onTap});

  final AdminHealth health;
  final VoidCallback? onTap;

  (Color, Color, String, IconData) get _look => switch (health.overall) {
    'ok' => (
      AppTheme.positiveTint,
      AppTheme.positiveText,
      'Alles staat goed',
      Icons.check_circle_outline,
    ),
    'fail' => (
      AppTheme.coralTint,
      AppTheme.vermilion,
      'Er is iets kapot',
      Icons.error_outline,
    ),
    _ => (
      AppTheme.goldTint,
      AppTheme.goldText,
      'Werkt, met aandachtspunten',
      Icons.warning_amber_outlined,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (tint, fg, label, icon) = _look;
    final fails = health.issues.where((i) => i.status == 'fail').length;
    final warns = health.issues.length - fails;
    return BqCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                BqIconTile(
                  size: 40,
                  background: tint,
                  child: Icon(icon, color: fg, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: AppTheme.displayBase.copyWith(color: fg),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${health.okCount} checks goed'
                        '${fails > 0 ? ' · $fails kapot' : ''}'
                        '${warns > 0 ? ' · $warns let op' : ''}',
                        style: AppTheme.caption,
                      ),
                      if (health.checkedAt != null)
                        Text(
                          'Gecontroleerd ${AdminFormat.dateTime(health.checkedAt)}',
                          style: AppTheme.caption.copyWith(
                            fontSize: 12,
                            color: AppTheme.inkFaint,
                          ),
                        ),
                    ],
                  ),
                ),
                if (onTap != null)
                  const BqIcon(
                    BqIcons.chevronRight,
                    size: 18,
                    color: AppTheme.inkFaint,
                  ),
              ],
            ),
          ),
          if (health.hasFunnel) ...[
            const Divider(height: 1, color: AppTheme.ruleSoft),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                '30 dagen: ${AdminFormat.number(health.paywallShown)} paywall · '
                '${AdminFormat.number(health.checkoutStarted)} klikten betalen · '
                '${AdminFormat.number(health.purchaseCompleted)} betaald',
                style: AppTheme.caption.copyWith(color: AppTheme.inkSoft),
              ),
            ),
            const Divider(height: 1, color: AppTheme.ruleSoft),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                'Stripe-sleutel: ${health.stripeKeyMode} · app-aankopen: '
                '${health.revenuecatConfigured ? 'ingesteld' : 'niet ingesteld'}',
                style: AppTheme.caption.copyWith(color: AppTheme.inkSoft),
              ),
            ),
          ],
          if (health.accessGapCount > 0) ...[
            const Divider(height: 1, color: AppTheme.ruleSoft),
            Container(
              color: AppTheme.coralTint,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                '${health.accessGapCount} account(s) hebben betaald maar zijn '
                'niet Premium. Controleer de webhook en geef tijdelijk '
                'handmatig Premium.',
                style: AppTheme.caption.copyWith(color: AppTheme.vermilion),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The checks that are not OK, each with what to do about it.
class AdminHealthIssues extends StatelessWidget {
  const AdminHealthIssues({super.key, required this.issues});

  final List<AdminHealthIssue> issues;

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) {
      return const AdminEmptyCard('Geen configuratieproblemen gevonden.');
    }
    return BqListCard(
      children: [
        for (final issue in issues)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(issue.label, style: AppTheme.bodyStrong),
                    ),
                    const SizedBox(width: 8),
                    AdminStatusPill(
                      label: issue.status == 'fail' ? 'Kapot' : 'Let op',
                      status: issue.status,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(issue.detail, style: AppTheme.caption),
                if (issue.action != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    issue.action!,
                    style: AppTheme.caption.copyWith(
                      color: AppTheme.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Free trials
// ---------------------------------------------------------------------------

/// Label and colours of a trial's status, shared by the list and the user page.
(String, Color, Color) adminTrialStatusStyle(AdminTrialStatus status) =>
    switch (status) {
      AdminTrialStatus.running => ('Loopt', AppTheme.lapisTint, AppTheme.lapis),
      AdminTrialStatus.cancelled => (
        'Opgezegd',
        AppTheme.coralTint,
        AppTheme.coralDeep,
      ),
      AdminTrialStatus.converted => (
        'Betaalt nu',
        AppTheme.positiveTint,
        AppTheme.positiveText,
      ),
      AdminTrialStatus.ended => (
        'Gestopt',
        AppTheme.paperSunken,
        AppTheme.inkMuted,
      ),
    };

String _trialPlan(String? plan) => switch (plan) {
  'yearly' => 'Jaarlijks',
  'monthly' => 'Maandelijks',
  'lifetime' => 'Levenslang',
  _ => 'Abonnement',
};

/// "nog 6 dagen" / "laatste dag" while open; null once over.
String? adminTrialDaysLeft(AdminTrial trial) {
  final days = trial.daysLeft;
  if (days == null) return null;
  if (days == 0) return 'laatste dag';
  return days == 1 ? 'nog 1 dag' : 'nog $days dagen';
}

/// One sentence on a trial: what it is, until when, and what happens next.
String adminTrialSentence(AdminTrial trial) {
  final plan = _trialPlan(trial.plan).toLowerCase();
  final via = trial.provider == 'stripe' ? 'website' : 'app';
  final until = AdminFormat.date(trial.endsAt);
  final left = adminTrialDaysLeft(trial);
  final leftPart = left == null ? '' : ', $left';
  return switch (trial.status) {
    AdminTrialStatus.running =>
      'Gratis proefweek ($plan, via $via) tot $until$leftPart. Daarna gaat '
          'het betaalde abonnement automatisch in.',
    AdminTrialStatus.cancelled =>
      'Gratis proefweek ($plan, via $via) tot $until$leftPart, maar '
          'opgezegd: stopt daarna zonder te betalen.',
    AdminTrialStatus.converted =>
      'Proefweek ($plan, via $via) gestart '
          '${AdminFormat.date(trial.startedAt)} en omgezet: betaalt nu.',
    AdminTrialStatus.ended =>
      'Proefweek ($plan, via $via) liep tot $until en is niet omgezet.',
  };
}

/// A trial in the overview list: who, status, when it ends.
class AdminTrialTile extends StatelessWidget {
  const AdminTrialTile({super.key, required this.trial, this.onTap});

  final AdminTrial trial;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = adminTrialStatusStyle(trial.status);
    final who = (trial.name?.trim().isNotEmpty ?? false)
        ? trial.name!
        : (trial.email ?? 'Onbekend');
    final left = adminTrialDaysLeft(trial);
    final when = trial.isOpen
        ? 'Tot ${AdminFormat.date(trial.endsAt)}'
              '${left == null ? '' : ' · $left'}'
        : trial.status == AdminTrialStatus.converted
        ? 'Gestart ${AdminFormat.date(trial.startedAt)} · omgezet'
        : 'Liep tot ${AdminFormat.date(trial.endsAt)}';
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          BqAvatar(name: who, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  who,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStrong,
                ),
                Text(
                  when,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.caption,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    BqPill(
                      label: label,
                      background: bg,
                      foreground: fg,
                      height: 22,
                      fontSize: 11,
                    ),
                    BqPill(
                      label:
                          '${_trialPlan(trial.plan)} · '
                          '${trial.provider == 'stripe' ? 'Website' : AdminLabels.platformShort(trial.platform)}',
                      background: AppTheme.paperSunken,
                      foreground: AppTheme.inkMuted,
                      height: 22,
                      fontSize: 11,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            const BqIcon(
              BqIcons.chevronRight,
              size: 18,
              color: AppTheme.inkFaint,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

/// "Proefperiode", "Betaald", "Levenslang", "Gegeven" or "Groepslicentie";
/// "opgezegd" added when it will not renew.
class AdminPremiumKindPill extends StatelessWidget {
  const AdminPremiumKindPill({super.key, required this.status});

  final AdminPremiumStatus status;

  @override
  Widget build(BuildContext context) {
    final (String text, Color bg, Color fg) = switch (status.kind) {
      'trial' => ('Proefperiode', AppTheme.lapisTint, AppTheme.lapis),
      'paid' => ('Betaald', AppTheme.positiveTint, AppTheme.positiveText),
      'lifetime' => ('Levenslang', AppTheme.goldTint, AppTheme.goldText),
      'group' => ('Groepslicentie', AppTheme.paperSunken, AppTheme.inkMuted),
      _ => ('Gegeven', AppTheme.paperSunken, AppTheme.inkMuted),
    };
    final cancelled =
        status.renews == false &&
        (status.kind == 'trial' || status.kind == 'paid');
    return BqPill(
      label: cancelled ? '$text · opgezegd' : text,
      background: bg,
      foreground: fg,
      height: 22,
      fontSize: 11,
    );
  }
}

/// One account on the Premium screen: how they have Premium, through which
/// channel and on which plan, what really came in, and when it renews or stops.
///
/// Sister of [AdminUserTile], which answers "who is this account"; this one
/// answers "what is their Premium", so the same list can be read down the
/// Premium column without opening every account.
class AdminPremiumTile extends StatelessWidget {
  const AdminPremiumTile({super.key, required this.user, this.onTap});

  final AdminUserRow user;
  final VoidCallback? onTap;

  /// "Verlengt 3 mrt", "Opgezegd, stopt 3 mrt", "Geen einddatum".
  static (String, Color) endLine(AdminUserRow user) {
    final status = user.premium.status;
    if (status == null) return ('Geen Premium', AppTheme.inkFaint);
    if (status.kind == 'lifetime') return ('Geen einddatum', AppTheme.inkMuted);
    final end = status.endsAt;
    if (end == null) {
      return (
        status.kind == 'manual' ? 'Geen einddatum' : 'Einddatum onbekend',
        AppTheme.inkMuted,
      );
    }
    final date = AdminFormat.date(end);
    if (status.renews == false) {
      return ('Opgezegd, stopt $date', AppTheme.vermilion);
    }
    if (status.kind == 'trial') return ('Betaalt vanaf $date', AppTheme.inkMuted);
    if (status.renews == true) return ('Verlengt $date', AppTheme.inkMuted);
    return ('Tot $date', AppTheme.inkMuted);
  }

  /// "€ 29,99 (2x)", or why nothing was paid.
  static String paidLine(AdminUserRow user) {
    final paid = user.premium.paid;
    if (paid.count > 0) {
      final total = paid.totalCents > 0
          ? AdminFormat.money(paid.totalCents)
          : '${paid.count}x';
      return paid.count > 1 ? '$total (${paid.count}x)' : total;
    }
    return switch (user.premium.status?.kind) {
      'trial' => 'Nog niets betaald',
      'group' => 'Betaalt via de groep',
      'manual' => 'Niet betaald',
      null => 'Gratis account',
      _ => 'Geen betaling gevonden',
    };
  }

  @override
  Widget build(BuildContext context) {
    final status = user.premium.status;
    final (endText, endColor) = endLine(user);
    final how = [
      if (status?.plan != null) AdminLabels.premiumPlan(status!.plan),
      if (status?.channel != null)
        AdminLabels.premiumChannel(status!.channel),
    ].join(' · ');

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BqAvatar(name: user.displayName, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStrong,
                ),
                Text(
                  user.email.isEmpty ? '-' : user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.caption,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (status != null)
                      AdminPremiumKindPill(status: status)
                    else
                      const BqPill(
                        label: 'Gratis',
                        background: AppTheme.paperSunken,
                        foreground: AppTheme.inkMuted,
                        height: 22,
                        fontSize: 11,
                      ),
                    if (user.isInternal)
                      const BqPill(
                        label: 'Testaccount',
                        background: AppTheme.paperSunken,
                        foreground: AppTheme.inkMuted,
                        height: 22,
                        fontSize: 11,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                if (how.isNotEmpty)
                  Text(
                    how,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.caption.copyWith(fontSize: 12),
                  ),
                Text(
                  '${paidLine(user)} · $endText',
                  maxLines: 2,
                  style: AppTheme.caption.copyWith(
                    fontSize: 12,
                    color: endColor,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: BqIcon(
                BqIcons.chevronRight,
                size: 18,
                color: AppTheme.inkFaint,
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}
