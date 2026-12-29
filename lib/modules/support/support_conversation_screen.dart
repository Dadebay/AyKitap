import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/layout/adaptive_content_width.dart';
import '../../core/localization/strings/support_strings.dart';
import '../../core/models/support_conversation.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/support_api_service.dart';
import '../../core/services/support_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_back_button.dart';
import '../../core/widgets/app_snackbar.dart';

class SupportConversationScreen extends StatefulWidget {
  const SupportConversationScreen({super.key, required this.problemId});
  final int problemId;
  @override
  State<SupportConversationScreen> createState() =>
      _SupportConversationScreenState();
}

class _SupportConversationScreenState extends State<SupportConversationScreen>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  SupportConversation? _conversation;
  String? _error;
  bool _sending = false;
  Future<void>? _loading;
  bool? _wasVisible;
  bool _reloadRequested = false;
  StreamSubscription<int>? _replies;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _replies = SupportService.instance.replies.listen((id) {
      if (id == widget.problemId &&
          mounted &&
          ModalRoute.of(context)?.isCurrent == true) {
        unawaited(_load());
      }
    });
    unawaited(_load());
  }

  Future<void> _load() {
    if (_loading != null) {
      _reloadRequested = true;
      return _loading!;
    }
    return _loading = _fetch().whenComplete(() {
      _loading = null;
      if (_reloadRequested &&
          mounted &&
          ModalRoute.of(context)?.isCurrent == true) {
        _reloadRequested = false;
        unawaited(_load());
      }
    });
  }

  Future<void> _fetch() async {
    try {
      final value = await SupportApiService.get(widget.problemId);
      if (mounted)
        setState(() {
          _conversation = value;
          _error = null;
        });
      await SupportService.instance.refreshAfterRead();
    } on ApiException catch (e) {
      if (mounted)
        setState(() => _error =
            e.statusCode == 404 ? SupportStrings.unavailable : e.message);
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
    if (state == AppLifecycleState.resumed &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _replies?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (_sending || text.isEmpty || text.length > 5000) return;
    setState(() => _sending = true);
    try {
      final value = await SupportApiService.send(widget.problemId, text);
      if (!mounted) return;
      _text.clear();
      setState(() => _conversation = value);
      await _load();
    } on ApiException catch (e) {
      if (mounted) context.showAppSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
            backgroundColor: AppColors.bg,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: const AppBackButton(size: 20),
            title: Text(SupportStrings.team,
                style: TextStyle(
                    color: AppColors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700))),
        body: SafeArea(
            child: AdaptiveContentWidth(
                child: Column(children: [
          if (_conversation != null)
            Padding(
                padding: const EdgeInsets.all(8),
                child: Text(SupportStrings.status(_conversation!.status),
                    style: TextStyle(color: AppColors.grey2))),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text(_error!, style: TextStyle(color: AppColors.grey2)),
                  TextButton(
                      onPressed: _load, child: Text(SupportStrings.retry)),
                ])),
          Expanded(
              child: _conversation == null && _error == null
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.all(16),
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: _conversation?.messages.length ?? 0,
                          itemBuilder: (_, index) {
                            final messages = _conversation!.messages;
                            return _bubble(
                                messages[messages.length - 1 - index]);
                          }))),
          if (_conversation != null)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
                child:
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                      child: TextField(
                          controller: _text,
                          minLines: 1,
                          maxLines: 5,
                          maxLength: 5000,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                              hintText: SupportStrings.write,
                              filled: true,
                              fillColor: AppColors.card,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none)))),
                  IconButton(
                      tooltip: SupportStrings.send,
                      onPressed: !_sending &&
                              _text.text.trim().isNotEmpty &&
                              _text.text.trim().length <= 5000
                          ? _send
                          : null,
                      icon: _sending
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Icon(Icons.send_rounded, color: AppColors.primary)),
                ])),
        ]))),
      );
  Widget _bubble(SupportMessage message) => Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: message.isUser
                  ? AppColors.primary.withValues(alpha: 0.18)
                  : AppColors.card,
              borderRadius: BorderRadius.circular(16)),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!message.isUser)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(SupportStrings.team,
                          style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600))),
                SelectableText(message.body,
                    style: TextStyle(color: AppColors.white, height: 1.4)),
                const SizedBox(height: 6),
                Text(
                    '${message.createdAt.day}.${message.createdAt.month} '
                    '${message.createdAt.hour.toString().padLeft(2, '0')}:${message.createdAt.minute.toString().padLeft(2, '0')}',
                    style: TextStyle(color: AppColors.grey2, fontSize: 11)),
              ])));
}
