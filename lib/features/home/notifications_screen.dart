import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_text.dart';
import 'artisan_requests_screen.dart';
import 'conversation_screen.dart';
import 'customer_requests_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.onLocaleChanged});

  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _client = Supabase.instance.client;
  late Future<List<dynamic>> _future;
  static const int _pageSize = 50;
  bool _hasMore = true;
  bool _loadingMore = false;
  RealtimeChannel? _notificationChannel;
  StreamSubscription<AuthState>? _authSubscription;
  String? _sessionUserId;
  int _loadRevision = 0;
  bool get _fr => AppText.isFrench(context);

  @override
  void initState() {
    super.initState();
    _sessionUserId = _client.auth.currentUser?.id;
    _future = _load();
    _subscribeToNotifications();
    _authSubscription = _client.auth.onAuthStateChange.listen((state) {
      final nextUserId = state.session?.user.id;
      if (nextUserId == _sessionUserId) return;
      _sessionUserId = nextUserId;
      _handleSessionChanged(nextUserId);
    });
  }

  @override
  void dispose() {
    final channel = _notificationChannel;
    if (channel != null) {
      _client.removeChannel(channel);
    }
    _authSubscription?.cancel();
    super.dispose();
  }

  bool _sessionContextIsCurrent(String userId, int revision) =>
      mounted &&
      _client.auth.currentUser?.id == userId &&
      _sessionUserId == userId &&
      _loadRevision == revision;

  Future<void> _handleSessionChanged(String? userId) async {
    ++_loadRevision;
    final oldChannel = _notificationChannel;
    _notificationChannel = null;
    if (oldChannel != null) await _client.removeChannel(oldChannel);
    if (!mounted ||
        _client.auth.currentUser?.id != userId ||
        _sessionUserId != userId) return;
    setState(() {
      _hasMore = userId != null;
      _loadingMore = false;
      _future = _loadForUser(userId);
    });
    if (userId != null) _subscribeToNotifications();
  }

  Future<void> _subscribeToNotifications() async {
    final user = _client.auth.currentUser;
    if (user == null || !mounted) return;
    final userId = user.id;
    _notificationChannel = _client
        .channel('notifications-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (payload) {
            if (_client.auth.currentUser?.id == userId) {
              _handleNotificationChange(payload, inserted: true);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (payload) {
            if (_client.auth.currentUser?.id == userId) {
              _handleNotificationChange(payload, inserted: false);
            }
          },
        )
        .subscribe();
  }

  Future<void> _handleNotificationChange(
    PostgresChangePayload payload, {
    required bool inserted,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (!mounted || userId == null || userId != _sessionUserId) return;
    final revision = _loadRevision;
    final row = Map<String, dynamic>.from(payload.newRecord);
    final notificationId = row['id']?.toString();
    if (notificationId == null || notificationId.isEmpty) return;

    try {
      final currentRows = await _future;
      if (!_sessionContextIsCurrent(userId, revision)) return;
      final index = currentRows.indexWhere(
        (item) => item['id'].toString() == notificationId,
      );

      if (inserted) {
        if (index != -1) return;
        // A new row at the top shifts offset-based pages. Refresh the loaded
        // prefix so the next "load more" request cannot skip or duplicate rows.
        final visibleCount =
            currentRows.length < _pageSize ? _pageSize : currentRows.length;
        final refreshedRows = await _client
            .from('notifications')
            .select('id,title,body,kind,data,read_at,created_at')
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .order('id', ascending: false)
            .range(0, visibleCount - 1);
        if (!_sessionContextIsCurrent(userId, revision)) return;
        _hasMore = refreshedRows.length == visibleCount;
        setState(() => _future = Future.value(refreshedRows));
      } else if (index != -1) {
        final updatedRows = [...currentRows];
        updatedRows[index] = row;
        setState(() => _future = Future.value(updatedRows));
      }
    } catch (_) {
      // A later refresh will recover if the list is currently unavailable.
    }
  }

  Future<List<dynamic>> _load() =>
      _loadForUser(_client.auth.currentUser?.id);

  Future<List<dynamic>> _loadForUser(String? userId) async {
    final revision = ++_loadRevision;
    if (userId == null) {
      _hasMore = false;
      return [];
    }
    final rows = await _client
        .from('notifications')
        .select('id,title,body,kind,data,read_at,created_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .range(0, _pageSize - 1);
    if (!_sessionContextIsCurrent(userId, revision)) return [];
    _hasMore = rows.length == _pageSize;
    return rows;
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    final revision = _loadRevision;
    setState(() => _loadingMore = true);
    try {
      final user = _client.auth.currentUser;
      if (user == null || user.id != _sessionUserId) return;
      final userId = user.id;
      final currentRows = await _future;
      if (!_sessionContextIsCurrent(userId, revision)) return;
      final nextRows = await _client
          .from('notifications')
          .select('id,title,body,kind,data,read_at,created_at')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(currentRows.length, currentRows.length + _pageSize - 1);
      if (!_sessionContextIsCurrent(userId, revision)) return;
      // Re-read the complete loaded prefix instead of appending the page
      // snapshot. A realtime INSERT may have shifted offset-based pages while
      // this request was in flight; appending would then drop the new row or
      // leave a gap/duplicate in the list.
      final loadedCount = currentRows.length + nextRows.length;
      final refreshedRows = loadedCount == 0
          ? <dynamic>[]
          : await _client
              .from('notifications')
              .select('id,title,body,kind,data,read_at,created_at')
              .eq('user_id', userId)
              .order('created_at', ascending: false)
              .order('id', ascending: false)
              .range(0, loadedCount - 1);
      if (!_sessionContextIsCurrent(userId, revision)) return;
      _hasMore = nextRows.length == _pageSize;
      setState(() => _future = Future.value(refreshedRows));
    } catch (_) {
      if (_sessionContextIsCurrent(userId, revision)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Could not load older notifications.' : 'تعذّر تحميل الإشعارات الأقدم.'),
        ));
      }
    } finally {
      if (mounted && revision == _loadRevision) {
        setState(() => _loadingMore = false);
      }
    }
  }

  Future<void> _markRead(Map<String, dynamic> row) async {
    if (row['read_at'] != null) return;
    try {
      final user = _client.auth.currentUser;
      if (user == null || user.id != _sessionUserId) return;
      final revision = _loadRevision;
      final readAt = DateTime.now().toUtc().toIso8601String();
      await _client
          .from('notifications')
          .update({'read_at': readAt})
          .eq('id', row['id'])
          .eq('user_id', user.id);
      if (!_sessionContextIsCurrent(user.id, revision)) return;
      final rows = await _future;
      if (!_sessionContextIsCurrent(user.id, revision)) return;
      final index = rows.indexWhere(
        (item) => item['id'].toString() == row['id'].toString(),
      );
      if (index != -1) {
        final updatedRows = [...rows];
        updatedRows[index] = {...updatedRows[index], 'read_at': readAt};
        setState(() => _future = Future.value(updatedRows));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Could not update notification.' : 'تعذّر تحديث الإشعار.'),
        ));
      }
    }
  }

  Future<void> _openNotification(Map<String, dynamic> row) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId != _sessionUserId) return;
    await _markRead(row);
    if (!mounted || _client.auth.currentUser?.id != userId) return;

    final kind = row['kind']?.toString();
    if (kind == 'new_service_request') {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ArtisanRequestsScreen(
          onLocaleChanged: widget.onLocaleChanged,
        ),
      ));
      return;
    }
    if (kind == 'request_status_changed') {
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CustomerRequestsScreen(
          onLocaleChanged: widget.onLocaleChanged,
        ),
      ));
      return;
    }
    if (kind != 'new_message') return;

    final data = row['data'];
    final conversationId = data is Map
        ? data['conversation_id']?.toString()
        : null;
    if (conversationId == null || conversationId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_fr
            ? 'This conversation link is no longer available.'
            : 'رابط المحادثة غير متوفر حالياً.'),
      ));
      return;
    }

    try {
      final conversation = await _client
          .from('conversations')
          .select('request_id')
          .eq('id', conversationId)
          .maybeSingle();
      final requestId = conversation?['request_id']?.toString();
      if (!mounted || _client.auth.currentUser?.id != userId) return;
      if (requestId == null || requestId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'You do not have access to this conversation.'
              : 'لا تملك صلاحية الوصول إلى هذه المحادثة.'),
        ));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ConversationScreen(
          requestId: requestId,
          title: _fr ? 'Conversation' : 'المحادثة',
          onLocaleChanged: widget.onLocaleChanged,
        ),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_fr
            ? 'Unable to open this conversation.'
            : 'تعذّر فتح المحادثة.'),
      ));
    }
  }

  Future<void> _markAllRead() async {
    final user = _client.auth.currentUser;
    if (user == null || user.id != _sessionUserId) return;
    try {
      final readAt = DateTime.now().toUtc().toIso8601String();
      await _client
          .from('notifications')
          .update({'read_at': readAt})
          .eq('user_id', user.id)
          .isFilter('read_at', null);
      if (!mounted || _client.auth.currentUser?.id != user.id) return;
      final rows = await _future;
      final updatedRows = rows
          .map((row) => {...row, if (row['read_at'] == null) 'read_at': readAt})
          .toList();
      setState(() => _future = Future.value(updatedRows));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Could not mark notifications as read.' : 'تعذّر تحديد الإشعارات كمقروءة.'),
        ));
      }
    }
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(fr ? 'Notifications' : 'الإشعارات'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: fr ? 'Mark all as read' : 'تحديد الكل كمقروء',
              onPressed: _markAllRead,
              icon: const Icon(Icons.done_all_rounded),
            ),
            IconButton(
              tooltip: fr ? 'Refresh' : 'تحديث',
              onPressed: () => setState(() => _future = _load()),
              icon: const Icon(Icons.refresh_rounded),
            ),
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: FutureBuilder<List<dynamic>>(
          key: ValueKey(_sessionUserId),
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(fr ? 'Unable to load notifications.' : 'تعذّر تحميل الإشعارات.'),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => setState(() => _future = _load()), child: Text(fr ? 'Retry' : 'إعادة المحاولة')),
              ]));
            }
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final rows = snapshot.data!;
            if (rows.isEmpty) {
              return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.notifications_none_rounded, size: 60, color: Color(0xFF193A63)),
                const SizedBox(height: 12),
                Text(fr ? 'You have no notifications yet.' : 'لا توجد إشعارات حالياً.'),
              ]));
            }
            return RefreshIndicator(
              onRefresh: () async => setState(() => _future = _load()),
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: rows.length + (_hasMore ? 1 : 0),
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  if (index == rows.length) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: _loadingMore
                            ? const CircularProgressIndicator()
                            : OutlinedButton.icon(
                                onPressed: _loadMore,
                                icon: const Icon(Icons.expand_more_rounded),
                                label: Text(fr ? 'Load older notifications' : 'عرض الإشعارات الأقدم'),
                              ),
                      ),
                    );
                  }
                  final row = rows[index] as Map<String, dynamic>;
                  final unread = row['read_at'] == null;
                  return Card(
                    color: unread ? const Color(0xFFF0F4F9) : Colors.white,
                    child: ListTile(
                      onTap: () => _openNotification(row),
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFEAF1F8),
                        child: Icon(
                          row['kind'] == 'new_message' ? Icons.chat_bubble_outline_rounded : Icons.notifications_outlined,
                          color: const Color(0xFF193A63),
                        ),
                      ),
                      title: Text(row['title']?.toString() ?? '', style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.w500)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(row['body']?.toString() ?? '', style: const TextStyle(height: 1.4)),
                          const SizedBox(height: 5),
                          Text(_date(row['created_at']), style: const TextStyle(fontSize: 11, color: Colors.black45)),
                        ]),
                      ),
                      trailing: unread ? const Icon(Icons.circle, size: 9, color: Color(0xFF245B91)) : const Icon(Icons.done_all_rounded, size: 18, color: Colors.black38),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
