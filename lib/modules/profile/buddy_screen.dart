import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/layout/adaptive_content_width.dart';
import '../../core/localization/strings/buddy_strings.dart';
import '../../core/services/buddy_care.dart';
import '../../core/services/daily_reading_goal_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_back_button.dart';
import '../../core/widgets/app_buddy.dart';
import '../../core/widgets/buddy_painter.dart';
import '../../core/widgets/buddy_picker.dart';
import 'widgets/settings_tiles.dart';

/// Picks which [BuddyKind] wanders over the main tabs, or hides it.
class BuddyScreen extends StatelessWidget {
  const BuddyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: const AppBackButton(size: 20),
        title: Text(BuddyStrings.settingsLabel,
            style: TextStyle(
                color: AppColors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        top: false,
        child: AdaptiveContentWidth(
          child: ListenableBuilder(
            listenable:
                Listenable.merge([buddyEnabled, buddyKind, BuddyCare.instance]),
            builder: (context, _) => ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SettingsGroup(children: [
                  SwitchTile(
                    icon: HugeIcons.strokeRoundedSmile,
                    iconColor: AppColors.primary,
                    label: BuddyStrings.show,
                    value: buddyEnabled.value
                        ? BuddyStrings.name(buddyKind.value)
                        : BuddyStrings.hidden,
                    switchValue: buddyEnabled.value,
                    onChanged: setBuddyEnabled,
                    control: AppSwitch(
                        value: buddyEnabled.value, onChanged: setBuddyEnabled),
                  ),
                ]),
                const SizedBox(height: 24),
                Text(BuddyStrings.choose,
                    style: TextStyle(
                        color: AppColors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                BuddyPicker(
                    columns: MediaQuery.sizeOf(context).width >= 700 ? 3 : 2),
                const SizedBox(height: 24),
                Text(BuddyStrings.outfits,
                    style: TextStyle(
                        color: AppColors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                    BuddyStrings.careHelp(
                        DailyReadingGoalService.targetSeconds ~/ 60),
                    style: TextStyle(
                        color: AppColors.grey2, fontSize: 13.5, height: 1.5)),
                const SizedBox(height: 14),
                SettingsGroup(children: [
                  for (final outfit in BuddyOutfit.values)
                    _outfit(outfit,
                        earned: outfit.index < BuddyCare.instance.outfits),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _outfit(BuddyOutfit outfit, {required bool earned}) => ListTile(
        leading: Icon(earned ? Icons.check_circle : Icons.lock_outline,
            color: earned ? AppColors.primary : AppColors.grey2),
        title: Text(BuddyStrings.outfit(outfit),
            style: TextStyle(
                color: earned ? AppColors.white : AppColors.grey2,
                fontSize: 15,
                fontWeight: FontWeight.w600)),
        trailing: Text(BuddyStrings.days(BuddyCare.outfitDays[outfit.index]),
            style: TextStyle(color: AppColors.grey2, fontSize: 13.5)),
      );
}
