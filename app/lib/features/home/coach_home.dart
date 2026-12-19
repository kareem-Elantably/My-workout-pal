import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/motion.dart';
import '../../core/providers.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../../data/home_repository.dart';
import '../shared/notifications_button.dart';

final coachDashboardProvider = FutureProvider.autoDispose<List<CoachTrainee>>(
  (ref) => ref.watch(homeRepositoryProvider).coachDashboard(),
);

/// Coach home = who needs attention: trainees sorted by missed days, due
/// check-ins and unread messages (sorted by the database).
class CoachHome extends ConsumerWidget {
  const CoachHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final trainees = ref.watch(coachDashboardProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.coachHome),
        actions: const [NotificationsButton(), ProfileButton()],
      ),
      body: trainees.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorRetry(error: error, onRetry: () => ref.invalidate(coachDashboardProvider)),
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.refresh(coachDashboardProvider.future),
          child: list.isEmpty
              ? ListView(children: [MessageView(icon: Icons.groups_outlined, title: l10n.noTraineesYet)])
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  itemCount: list.length,
                  itemBuilder: (context, i) => EntranceAnimation(
                    index: i,
                    child: Card(margin: const EdgeInsets.only(bottom: 8), child: _TraineeTile(trainee: list[i])),
                  ),
                ),
        ),
      ),
    );
  }
}

class _TraineeTile extends StatelessWidget {
  const _TraineeTile({required this.trainee});

  final CoachTrainee trainee;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final status = [
      trainee.trainedToday ? l10n.trainedToday : l10n.notTrainedToday,
      if (trainee.mealsTotalToday > 0) l10n.mealsDone(trainee.mealsDoneToday, trainee.mealsTotalToday),
      if (trainee.missedDays7 > 0) l10n.missedDays(trainee.missedDays7),
      if (trainee.milestonesDue > 0) l10n.milestonesDue(trainee.milestonesDue),
      if (trainee.unreadMessages > 0) l10n.unreadMessages(trainee.unreadMessages),
    ];
    final needsAttention = trainee.missedDays7 > 0 || trainee.milestonesDue > 0 || trainee.unreadMessages > 0;
    // A steady colour per person, so the list is easy to scan.
    final hue = (trainee.traineeId.hashCode % 360).toDouble();
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 12, 6),
      onTap: () => context.push('/coach/trainees/${trainee.traineeId}'),
      // A green tick on the avatar: trained today.
      leading: Badge(
        isLabelVisible: trainee.trainedToday,
        backgroundColor: trainedGreen,
        padding: EdgeInsets.zero,
        largeSize: 18,
        offset: const Offset(4, -4),
        label: const Icon(Icons.check, size: 14, color: Colors.white),
        child: CircleAvatar(
          backgroundColor: HSLColor.fromAHSL(1, hue, 0.45, theme.brightness == Brightness.light ? 0.88 : 0.3).toColor(),
          foregroundColor: theme.colorScheme.onSurface,
          child: Text(trainee.fullName.characters.firstOrNull ?? '?', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ),
      title: Text(trainee.fullName, style: theme.textTheme.titleMedium),
      subtitle: Text(status.join(' · '), style: needsAttention ? TextStyle(color: theme.colorScheme.error) : null),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFF8A00).withValues(alpha: trainee.streak > 0 ? 0.15 : 0.06),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_fire_department, size: 20, color: trainee.streak > 0 ? const Color(0xFFE5482E) : theme.colorScheme.outline),
            Text('${trainee.streak}', style: theme.textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}
