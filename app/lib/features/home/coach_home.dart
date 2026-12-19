import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) => _TraineeTile(trainee: list[i]),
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
    return ListTile(
      onTap: () => context.push('/coach/trainees/${trainee.traineeId}'),
      // A green tick on the avatar: trained today.
      leading: Badge(
        isLabelVisible: trainee.trainedToday,
        backgroundColor: trainedGreen,
        padding: EdgeInsets.zero,
        largeSize: 18,
        offset: const Offset(4, -4),
        label: const Icon(Icons.check, size: 14, color: Colors.white),
        child: CircleAvatar(child: Text(trainee.fullName.characters.firstOrNull ?? '?')),
      ),
      title: Text(trainee.fullName),
      subtitle: Text(status.join(' · '), style: needsAttention ? TextStyle(color: theme.colorScheme.error) : null),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department, color: theme.colorScheme.tertiary),
          Text('${trainee.streak}'),
        ],
      ),
    );
  }
}
