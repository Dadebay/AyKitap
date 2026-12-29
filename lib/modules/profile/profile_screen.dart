import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../core/layout/adaptive_content_width.dart';
import '../../core/localization/strings/gift_strings.dart';
import '../../core/localization/strings/payment_strings.dart';
import '../../core/localization/strings/profile_feedback_strings.dart';
import '../../core/localization/strings/profile_strings.dart';
import '../../core/navigation/app_navigator.dart';
import '../../core/network/api_config.dart';
import '../../core/services/account_service.dart';
import '../../core/services/auth_session.dart';
import '../../core/services/premium_access_service.dart';
import '../../core/services/streak_service.dart';
import '../../core/services/support_service.dart';
import '../../core/services/deep_link_service.dart';
import '../../core/localization/strings/support_strings.dart';
import '../support/support_screen.dart';
import '../../core/services/subscription_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/streak_flame.dart';
import '../../core/widgets/streak_week_row.dart';
import '../auth/phone_login_screen.dart';
import '../main_nav/widgets/wheel_nav_bar.dart';
import '../payment/open_subscription_screen.dart';
import '../streak/streak_screen.dart';
import '../../core/localization/strings/buddy_strings.dart';
import '../../core/services/device_tier.dart';
import '../../core/widgets/app_buddy.dart';
import 'balance_screen.dart';
import 'buddy_screen.dart';
import 'book_suggestions_screen.dart';
import 'edit_profile_screen.dart';
import 'notes_screen.dart';
import 'report_problem_sheet.dart';
import 'settings_screen.dart';
import 'widgets/active_subscription_card.dart';
import 'widgets/profile_entry_card.dart';
import 'widgets/profile_header.dart';
import 'widgets/send_gift_sheet.dart';

part 'profile_screen_entries.dart';
part 'profile_screen_session.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.isActive = true});

  /// The wheel keeps visited tabs mounted; being mounted does not mean the
  /// profile is currently visible and should refresh its account statistics.
  final bool isActive;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  bool _isLoggedIn = false;
  String _phone = '';
  String _name = ProfileStrings.defaultReaderName;
  int _avatarIndex = -1;
  String? _avatarImage;
  // Backend-sourced (`/users/me`) — null until a sync succeeds at least
  // once, so the UI falls back to the local/mock values below until then.
  String? _backendAvatarUrl;

  void _setState(VoidCallback fn) => setState(fn);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshSession();
    if (widget.isActive) _refreshStreak();
    SubscriptionService.instance.load();
  }

  void _refreshStreak() {
    unawaited(StreakService.instance.load(forceRefresh: true));
    unawaited(SupportService.instance.refreshUnread());
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _refreshStreak();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isActive) {
      _refreshStreak();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final balance = context.watch<AccountService>().balanceManat;
    // [PremiumAccessService], not [SubscriptionService] — the latter only
    // knows the legacy wallet subscription, so a reader whose Plus came from
    // the App Store/Play Store ([RevenueCatService]) saw this screen keep
    // offering them a subscription they already had.
    final premium = context.watch<PremiumAccessService>();
    return Scaffold(
      // journeyMist rather than the app-wide AppColors.bg (TZ S5) — its dark
      // build is deliberately near-identical to AppColors.bg's own dark value
      // (#14131B vs #13131A), so this is a real but practically invisible
      // dark-mode choice: the airier tone only actually shows up in light
      // mode, and dark mode's existing contrast carries over unchanged.
      backgroundColor: AppColors.journeyMist,
      appBar: AppBar(
        backgroundColor: AppColors.journeyMist,
        scrolledUnderElevation: 0.0,
        centerTitle: true,
        title: Text(ProfileStrings.profileTitle,
            style: TextStyle(
                color: AppColors.journeyInk,
                fontSize: 22,
                fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        bottom: false,
        child: _isLoggedIn && MediaQuery.sizeOf(context).width >= 700
            ? _buildTabletBody(context, balance, premium)
            : AdaptiveContentWidth(
                child: ListView(
                // Extra bottom padding so the last card clears the floating nav
                // bar's dome — otherwise its solid card color shows through
                // behind the bar, unlike the plain background on other tabs.
                padding: EdgeInsets.fromLTRB(
                    20, 16, 20, WheelNavBar.clearance(context) + 16),
                children: _isLoggedIn
                    ? [
                        ProfileTopSection(
                            name: _name,
                            maskedPhone: _maskedPhone,
                            avatarIndex: _avatarIndex,
                            avatarImage: _avatarImage,
                            avatarUrl: _backendAvatarUrl,
                            onTap: _openEditProfile),
                        const SizedBox(height: 24),
                        _buildBalanceEntry(context, balance),
                        // Gifting moves TMT between Turkmen phone numbers, so it
                        // is not offered to Google/Apple/email accounts.
                        if (!AuthSession.isInternational) ...[
                          const SizedBox(height: 12),
                          _buildSendGiftButton(context),
                        ],
                        const SizedBox(height: 12),
                        _buildSubscriptionEntry(context, premium),
                        const SizedBox(height: 12),
                        _buildStreakSection(context),
                        const SizedBox(height: 12),
                        _buildSettingsEntry(context),
                        ..._buildBuddyEntry(context),
                        const SizedBox(height: 12),
                        _buildNotesButton(context),
                        const SizedBox(height: 12),
                        _buildBookRequestButton(context),
                        const SizedBox(height: 12),
                        _buildSupportEntry(context),
                        const SizedBox(height: 12),
                        _buildReportProblemButton(context),
                      ]
                    : [
                        LoggedOutSection(onLogin: _startLogin),
                        const SizedBox(height: 24),
                        _buildSettingsEntry(context),
                        ..._buildBuddyEntry(context),
                      ],
              )),
      ),
    );
  }

  /// iPad layout: the reader's identity and money on the left, everything
  /// else on the right — instead of one phone-width column of ten full-width
  /// bars floating in the middle of a wide screen.
  Widget _buildTabletBody(
      BuildContext context, int? balance, PremiumAccessService premium) {
    final bottomPad = WheelNavBar.clearance(context) + 16;
    final listPadding = EdgeInsets.fromLTRB(0, 16, 0, bottomPad);
    Widget pair(Widget a, Widget b) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: a),
            const SizedBox(width: 12),
            Expanded(child: b),
          ],
        );
    return AdaptiveContentWidth(
      maxWidth: 1100,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: who you are, and your balance.
            SizedBox(
              width: 340,
              child: ListView(
                padding: listPadding,
                children: [
                  ProfileTopSection(
                      name: _name,
                      maskedPhone: _maskedPhone,
                      avatarIndex: _avatarIndex,
                      avatarImage: _avatarImage,
                      avatarUrl: _backendAvatarUrl,
                      onTap: _openEditProfile),
                  const SizedBox(height: 28),
                  _buildBalanceEntry(context, balance),
                  // Gifting moves TMT between Turkmen phone numbers, so it
                  // is not offered to Google/Apple/email accounts.
                  if (!AuthSession.isInternational) ...[
                    const SizedBox(height: 12),
                    _buildSendGiftButton(context),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 32),
            // Right: subscription, streak, then the rest as a two-up grid.
            Expanded(
              child: ListView(
                padding: listPadding,
                children: [
                  _buildSubscriptionEntry(context, premium),
                  const SizedBox(height: 12),
                  _buildStreakSection(context),
                  const SizedBox(height: 12),
                  pair(
                      _buildSettingsEntry(context), _buildNotesButton(context)),
                  ..._buildBuddyEntry(context),
                  const SizedBox(height: 12),
                  pair(_buildBookRequestButton(context),
                      _buildSupportEntry(context)),
                  const SizedBox(height: 12),
                  _buildReportProblemButton(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
