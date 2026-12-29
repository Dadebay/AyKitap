import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/layout/adaptive_content_width.dart';
import '../../core/localization/strings/support_strings.dart';
import '../../core/models/support_conversation.dart';
import '../../core/navigation/app_navigator.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/support_api_service.dart';
import '../../core/services/support_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_back_button.dart';
import '../profile/report_problem_sheet.dart';
import 'support_conversation_screen.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen>
    with WidgetsBindingObserver {
  List<SupportConversation>? _items;
  String? _error;
  Future<void>? _loading;
  bool? _wasVisible;
  StreamSubscription<int>? _replies;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _replies = SupportService.instance.replies.listen((_) => _load());
    unawaited(_load());
  }

  Future<void> _load() =>
      _loading ??= _fetch().whenComplete(() => _loading = null);
  Future<void> _fetch() async {
    try {
      final items = await SupportApiService.list();
      if (mounted)
        setState(() {
          _items = items;
          _error = null;
        });
      unawaited(SupportService.instance.refreshUnread());
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (_wasVisible == false && visible) unawaited(_load());
    _wasVisible = visible;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _replies?.cancel();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push(SupportConversationScreen(problemId: id));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
            backgroundColor: AppColors.bg,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: const AppBackButton(size: 20),
            title: Text(SupportStrings.title,
                style: TextStyle(
                    color: AppColors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700))),
        floatingActionButton: FloatingActionButton(
            tooltip: SupportStrings.newProblem,
            onPressed: () async {
              await ReportProblemSheet.show(context);
              if (mounted) await _load();
            },
            child: const Icon(Icons.add)),
        body: AdaptiveContentWidth(
            child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                    padding: const EdgeInsets.all(20),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      if (_items == null && _error == null)
                        const Center(child: CircularProgressIndicator()),
                      if (_error != null) ...[
                        Text(_error!, style: TextStyle(color: AppColors.grey2)),
                        TextButton(
                            onPressed: _load,
                            child: Text(SupportStrings.retry)),
                      ],
                      if (_items?.isEmpty == true)
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Text(SupportStrings.empty,
                                style: TextStyle(color: AppColors.grey2))),
                      for (final item in _items ?? <SupportConversation>[])
                        Card(
                            color: AppColors.card,
                            child: ListTile(
                                onTap: () => _open(item.id),
                                title: Text(
                                    item.lastMessage?.body ?? '#${item.id}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                    '${SupportStrings.status(item.status)} · ${_date(item.lastMessageAt ?? item.createdAt)}'),
                                trailing: item.unreadCount > 0
                                    ? Badge(label: Text('${item.unreadCount}'))
                                    : const Icon(Icons.chevron_right))),
                      const SizedBox(height: 80),
                    ]))),
      );
  String _date(DateTime date) => '${date.day}.${date.month}.${date.year}';
}
