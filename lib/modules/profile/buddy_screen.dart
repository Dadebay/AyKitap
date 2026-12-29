import 'package:hugeicons/hugeicons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/layout/adaptive_content_width.dart';
import '../../core/localization/strings/buddy_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_back_button.dart';
import '../../core/widgets/app_buddy.dart';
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
            listenable: Listenable.merge([buddyEnabled, buddyKind]),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
