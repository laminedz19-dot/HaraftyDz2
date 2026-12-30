import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    required this.requestId,
    required this.title,
    required this.onLocaleChanged,
  });

  final String requestId;
  final String title;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _client = Supabase.instance.client;
  final _message = TextEditingController();
  final _scrollController = ScrollController();
  String? _conversationId;
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  RealtimeChannel? _messageChannel;
  String? _subscribedConversationId;
  StreamSubscription<AuthState>? _authSubscription;
  String? _sessionUserId;
  int _loadRevision = 0;
  bool get _fr => AppText.isFrench(context);

  bool _isSameSignedInUser(String userId) =>
      _client.auth.currentUser?.id == userId;

  Future<void> _clearForChangedSession() async {
    ++_loadRevision;
    final channel = _messageChannel;
    _messageChannel = null;
    _subscribedConversationId = null;
    if (channel != null) await _client.removeChannel(channel);
    if (!mounted) return;
    setState(() {
      _conversationId = null;
      _messages = [];
      _loading = false;
      _error = _fr
          ? 'Your session changed. Sign in again to access this conversation.'
          : 'تغيّرت جلسة الدخول. سجّل الدخول مجدداً للوصول إلى المحادثة.';
    });
  }

  @override
  void initState() {
    super.initState();
    _sessionUserId = _client.auth.currentUser?.id;
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      final nextUserId = state.session?.user.id;
      if (nextUserId == _sessionUserId) return;
      _sessionUserId = nextUserId;
      if (nextUserId == null) {
        _clearForChangedSession();
      } else {
        _clearForChangedSession().then((_) {
          if (mounted && _client.auth.currentUser?.id == nextUserId) {
            _load();
          }
        });
      }
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant ConversationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.requestId != widget.requestId) {
      final channel = _messageChannel;
      _messageChannel = null;
      _subscribedConversationId = null;
      if (channel != null) unawaited(_client.removeChannel(channel));
      setState(() {
        _conversationId = null;
        _messages = [];
        _loading = true;
        _error = null;
      });
      _load();
    }
  }

  @override
  void dispose() {
    final channel = _messageChannel;
    if (channel != null) {
      _client.removeChannel(channel);
    }
    _authSubscription?.cancel();
    _message.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _subscribeToMessages(
    String conversationId, {
    required String expectedRequestId,
  }) async {
    if (_subscribedConversationId == conversationId) return;

    final userId = _client.auth.currentUser?.id;
    if (!mounted ||
        userId == null ||
        userId != _sessionUserId ||
        widget.requestId != expectedRequestId) return;

    final previous = _messageChannel;
    _messageChannel = null;
    _subscribedConversationId = null;
    if (previous != null) {
      await _client.removeChannel(previous);
    }
    if (!mounted ||
        _client.auth.currentUser?.id != userId ||
        _sessionUserId != userId ||
        widget.requestId != expectedRequestId) return;
    _subscribedConversationId = conversationId;

    final subscribed = Completer<void>();
    final channel = _client
        .channel('conversation-$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) => _handleRealtimeMessage(
            payload,
            inserted: true,
            expectedUserId: userId,
            expectedRequestId: expectedRequestId,
            expectedConversationId: conversationId,
          ),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) => _handleRealtimeMessage(
            payload,
            inserted: false,
            expectedUserId: userId,
            expectedRequestId: expectedRequestId,
            expectedConversationId: conversationId,
          ),
        );
    final activeChannel = channel.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        if (!subscribed.isCompleted) subscribed.complete();
      } else if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut ||
          status == RealtimeSubscribeStatus.closed) {
        if (!subscribed.isCompleted) {
          subscribed.completeError(
            StateError('Realtime subscription failed: $status $error'),
          );
        }
      }
    });

    _messageChannel = activeChannel;

    try {
      await subscribed.future.timeout(const Duration(seconds: 12));
    } catch (_) {
      if (identical(_messageChannel, activeChannel)) {
        final failedChannel = _messageChannel;
        _messageChannel = null;
        _subscribedConversationId = null;
        if (failedChannel != null) await _client.removeChannel(failedChannel);
      }
      rethrow;
    }
  }

  void _handleRealtimeMessage(
    PostgresChangePayload payload, {
    required bool inserted,
    required String expectedUserId,
    required String expectedRequestId,
    required String expectedConversationId,
  }) {
    if (!mounted ||
        _client.auth.currentUser?.id != expectedUserId ||
        _sessionUserId != expectedUserId ||
        widget.requestId != expectedRequestId ||
        _subscribedConversationId != expectedConversationId) return;
    final row = Map<String, dynamic>.from(payload.newRecord);
    final messageId = row['id']?.toString();
    if (messageId == null || messageId.isEmpty) return;

    final index = _messages.indexWhere((message) => message['id'].toString() == messageId);
    if (inserted) {
      if (index == -1) {
        setState(() => _messages.add(row));
      }
      final senderId = row['sender_id']?.toString();
      final userId = _client.auth.currentUser?.id;
      if (senderId != null && senderId != userId && row['read_at'] == null) {
        final readAt = DateTime.now().toUtc().toIso8601String();
        _markMessageRead(
          messageId,
          readAt,
          expectedUserId,
          expectedRequestId,
          expectedConversationId,
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    } else if (index != -1) {
      setState(() => _messages[index]['read_at'] = row['read_at']);
    }
  }

  Future<void> _markMessageRead(
    String messageId,
    String readAt,
    String expectedUserId,
    String expectedRequestId,
    String expectedConversationId,
  ) async {
    if (!_isSameSignedInUser(expectedUserId) ||
        _sessionUserId != expectedUserId ||
        widget.requestId != expectedRequestId ||
        _subscribedConversationId != expectedConversationId) return;
    try {
      await _client
          .from('messages')
          .update({'read_at': readAt})
          .eq('id', messageId)
          .eq('conversation_id', expectedConversationId);
      if (!mounted ||
          !_isSameSignedInUser(expectedUserId) ||
          _sessionUserId != expectedUserId ||
          widget.requestId != expectedRequestId ||
          _subscribedConversationId != expectedConversationId) return;
      final currentIndex = _messages.indexWhere(
        (message) => message['id'].toString() == messageId,
      );
      if (currentIndex != -1 && _messages[currentIndex]['read_at'] == null) {
        setState(() => _messages[currentIndex]['read_at'] = readAt);
      }
    } catch (_) {
      // Keep the message unread locally if the server did not confirm the update.
    }
  }

  List<Map<String, dynamic>> _mergeMessages(
    List<Map<String, dynamic>> fetched,
    List<Map<String, dynamic>> realtime,
  ) {
    final merged = <String, Map<String, dynamic>>{};
    for (final row in fetched) {
      final id = row['id']?.toString();
      if (id != null && id.isNotEmpty) merged[id] = Map<String, dynamic>.from(row);
    }
    for (final row in realtime) {
      final id = row['id']?.toString();
      if (id == null || id.isEmpty) continue;
      final existing = merged[id];
      if (existing == null) {
        merged[id] = Map<String, dynamic>.from(row);
      } else if (existing['read_at'] == null && row['read_at'] != null) {
        existing['read_at'] = row['read_at'];
      }
    }
    final result = merged.values.toList()
      ..sort((a, b) {
        final left = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final right = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return left.compareTo(right);
      });
    return result;
  }

  bool _loadContextIsCurrent(String userId, String requestId, int revision) =>
      mounted &&
      _client.auth.currentUser?.id == userId &&
      _sessionUserId == userId &&
      widget.requestId == requestId &&
      _loadRevision == revision;

  Future<void> _load() async {
    final currentUser = _client.auth.currentUser;
    final requestId = widget.requestId;
    final revision = ++_loadRevision;
    if (currentUser == null) {
      final channel = _messageChannel;
      _messageChannel = null;
      _subscribedConversationId = null;
      if (channel != null) {
        await _client.removeChannel(channel);
      }
      if (mounted) {
        setState(() {
          _conversationId = null;
          _messages = [];
          _loading = false;
          _error = _fr
              ? 'Sign in to access your conversations.'
              : 'سجّل الدخول للوصول إلى محادثاتك.';
        });
      }
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final conversation = await _client
          .from('conversations')
          .select('id')
          .eq('request_id', requestId)
          .maybeSingle();
      if (conversation == null) {
        throw StateError('Conversation not available for this request.');
      }
      if (!_loadContextIsCurrent(currentUser.id, requestId, revision)) return;
      final id = conversation['id'].toString();

      // Start listening before the initial query so messages arriving during
      // loading are captured and can be merged with the fetched snapshot.
      await _subscribeToMessages(id, expectedRequestId: requestId);
      if (!_loadContextIsCurrent(currentUser.id, requestId, revision)) return;
      final rows = await _client
          .from('messages')
          .select('id,sender_id,body,created_at,read_at')
          .eq('conversation_id', id)
          .order('created_at');
      if (!_loadContextIsCurrent(currentUser.id, requestId, revision)) return;
      final userId = currentUser.id;
      final unread = rows
          .where((row) => row['sender_id'] != userId && row['read_at'] == null)
          .map((row) => row['id'])
          .toList();
      if (unread.isNotEmpty) {
        final readAt = DateTime.now().toUtc().toIso8601String();
        await _client
            .from('messages')
            .update({'read_at': readAt})
            .eq('conversation_id', id)
            .inFilter('id', unread);
        if (!_loadContextIsCurrent(currentUser.id, requestId, revision)) return;
        final unreadIds = unread.map((id) => id.toString()).toSet();
        for (final row in rows) {
          if (unreadIds.contains(row['id'].toString())) {
            row['read_at'] = readAt;
          }
        }
      }
      if (_loadContextIsCurrent(currentUser.id, requestId, revision)) {
        setState(() {
          _conversationId = id;
          _messages = _mergeMessages(
            rows.cast<Map<String, dynamic>>(),
            _messages,
          );
          _loading = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (_) {
      if (!_loadContextIsCurrent(currentUser.id, requestId, revision)) return;
      if (mounted) setState(() {
        _loading = false;
        _error = _fr ? 'Conversation unavailable. Refresh and try again.' : 'المحادثة غير متاحة. حدّث الصفحة وحاول مجدداً.';
      });
    }
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    final user = _client.auth.currentUser;
    final conversationId = _conversationId;
    final requestId = widget.requestId;
    if (text.isEmpty ||
        user == null ||
        user.id != _sessionUserId ||
        conversationId == null ||
        _sending) return;
    setState(() => _sending = true);
    try {
      await _client.from('messages').insert({
        'conversation_id': conversationId,
        'sender_id': user.id,
        'body': text,
      });
      if (!mounted ||
          _client.auth.currentUser?.id != user.id ||
          _sessionUserId != user.id ||
          widget.requestId != requestId ||
          _conversationId != conversationId) return;
      _message.clear();
      await _load();
    } catch (_) {
      if (mounted &&
          _client.auth.currentUser?.id == user.id &&
          _sessionUserId == user.id &&
          widget.requestId == requestId &&
          _conversationId == conversationId) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Message could not be sent.' : 'تعذّر إرسال الرسالة.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _time(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    final userId = _client.auth.currentUser?.id;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(widget.title),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            IconButton(onPressed: _load, tooltip: fr ? 'Refresh' : 'تحديث', icon: const Icon(Icons.refresh_rounded)),
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 10),
                            OutlinedButton(onPressed: _load, child: Text(fr ? 'Retry' : 'إعادة المحاولة')),
                          ]),
                        ))
                      : _messages.isEmpty
                          ? Center(child: Text(fr ? 'Start the conversation.' : 'ابدأ المحادثة بإرسال رسالة.'))
                          : ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(14),
                              itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final row = _messages[index];
                                final mine = row['sender_id'] == userId;
                                return Align(
                                  alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                                  child: Container(
                                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
                                    margin: const EdgeInsets.only(bottom: 9),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: mine ? const Color(0xFF193A63) : Colors.white,
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(row['body']?.toString() ?? '', style: TextStyle(color: mine ? Colors.white : Colors.black87, height: 1.4)),
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(_time(row['created_at']), style: TextStyle(color: mine ? Colors.white70 : Colors.black45, fontSize: 10)),
                                            if (mine) ...[
                                              const SizedBox(width: 4),
                                              Icon(
                                                row['read_at'] == null ? Icons.done_rounded : Icons.done_all_rounded,
                                                size: 14,
                                                color: row['read_at'] == null ? Colors.white70 : const Color(0xFFB8C9DE),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
            if (userId != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _message,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 2000,
                          textInputAction: TextInputAction.newline,
                          decoration: InputDecoration(
                            hintText: fr ? 'Write a message...' : 'اكتب رسالة...',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending || _conversationId == null ? null : _send,
                        style: IconButton.styleFrom(backgroundColor: const Color(0xFF193A63), foregroundColor: Colors.white),
                        icon: _sending
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
