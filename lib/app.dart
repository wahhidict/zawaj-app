import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth_screen.dart';
import 'screens/chats_screen.dart';
import 'screens/discovery_screen.dart';
import 'screens/activity_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'utils/chat_helpers.dart';

final supabase = Supabase.instance.client;

class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.hasData
            ? snapshot.data?.session
            : supabase.auth.currentSession;
        if (session == null) return const AuthScreen();
        return ProfileGate(key: ValueKey(session.user.id), userId: session.user.id);
      },
    );
  }
}

class ProfileGate extends StatefulWidget {
  const ProfileGate({super.key, required this.userId});
  final String userId;

  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  late Future<Map<String, dynamic>?> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<Map<String, dynamic>?> _loadProfile() async {
    return supabase
        .from('profiles')
        .select('id,name,age,gender,avatar_url,city,education,marital_status,photo_blurred,created_at,updated_at')
        .eq('id', widget.userId)
        .maybeSingle();
  }

  void _reload() => setState(() => _profileFuture = _loadProfile());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _LoadingScreen();
        }
        if (snapshot.hasError) {
          return _SetupErrorScreen(message: _friendlyError(snapshot.error));
        }
        final profile = snapshot.data;
        if (profile == null) {
          return ProfileSetupScreen(userId: widget.userId, onSaved: _reload);
        }
        return MainShell(profile: profile);
      },
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.profile});
  final Map<String, dynamic> profile;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  late final Stream<List<Map<String, dynamic>>> _incomingLikes;
  late final Stream<List<Map<String, dynamic>>> _myChats;
  late final Stream<List<Map<String, dynamic>>> _unreadMessages;
  late final Stream<List<Map<String, dynamic>>> _notifications;
  StreamSubscription<List<Map<String, dynamic>>>? _notificationSubscription;
  final Set<String> _knownNotificationIds = {};
  bool _hasInitialNotificationsSnapshot = false;
  StreamSubscription<List<Map<String, dynamic>>>? _likesNotificationSubscription;
  final Set<String> _knownIncomingLikes = {};
  bool _hasInitialLikesSnapshot = false;

  @override
  void initState() {
    super.initState();
    final uid = supabase.auth.currentUser!.id;
    _incomingLikes = supabase
        .from('likes')
        .stream(primaryKey: ['actor_id', 'target_id'])
        .eq('target_id', uid)
        .asBroadcastStream();
    _myChats = supabase
        .from('chats')
        .stream(primaryKey: ['id'])
        .asBroadcastStream();
    _unreadMessages = supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('is_read', false)
        .asBroadcastStream();
    _notifications = supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .asBroadcastStream();
    _notificationSubscription = _notifications.listen(_handleNotifications, onError: (_) {});

    _likesNotificationSubscription = _incomingLikes.listen(
      _handleIncomingLikes,
      onError: (_) {},
    );
  }

  void _handleIncomingLikes(List<Map<String, dynamic>> rows) {
    final newLikes = <Map<String, dynamic>>[];
    for (final row in rows) {
      final actorId = row['actor_id'];
      final targetId = row['target_id'];
      if (actorId is! String || targetId is! String) continue;
      final key = '$actorId:$targetId';
      if (!_hasInitialLikesSnapshot) {
        _knownIncomingLikes.add(key);
      } else if (_knownIncomingLikes.add(key)) {
        newLikes.add(row);
      }
    }

    if (!_hasInitialLikesSnapshot) {
      _hasInitialLikesSnapshot = true;
      return;
    }
    if (!mounted || newLikes.isEmpty) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(newLikes.length == 1
                ? 'وصلك إعجاب جديد 💚'
                : 'وصلك ${newLikes.length} إعجابات جديدة 💚'),
            action: SnackBarAction(
              label: 'عرض',
              textColor: const Color(0xFFFFE6A6),
              onPressed: () => setState(() => _index = 1),
            ),
          ),
        );
    });
  }

  void _handleNotifications(List<Map<String, dynamic>> rows) {
    final fresh = <Map<String, dynamic>>[];
    for (final row in rows) {
      final id = row['id'];
      if (id is! String) continue;
      if (!_hasInitialNotificationsSnapshot) {
        _knownNotificationIds.add(id);
      } else if (_knownNotificationIds.add(id) && row['is_read'] != true) {
        fresh.add(row);
      }
    }
    if (!_hasInitialNotificationsSnapshot) {
      _hasInitialNotificationsSnapshot = true;
      return;
    }
    if (!mounted || fresh.isEmpty) return;
    final first = fresh.first;
    final title = first['title'] as String? ?? 'لديك إشعار جديد';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(fresh.length == 1 ? title : 'لديك ${fresh.length} إشعارات جديدة'),
          action: SnackBarAction(
            label: 'عرض',
            textColor: const Color(0xFFFFE6A6),
            onPressed: () => setState(() => _index = 3),
          ),
        ));
    });
  }

  @override
  void dispose() {
    _likesNotificationSubscription?.cancel();
    _notificationSubscription?.cancel();
    super.dispose();
  }

  Widget _likesIcon({required bool selected}) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _incomingLikes,
      builder: (context, likesSnapshot) {
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: _myChats,
          builder: (context, chatsSnapshot) {
            final count = pendingIncomingLikeCount(
              incomingLikes: likesSnapshot.data ?? const [],
              chats: chatsSnapshot.data ?? const [],
              userId: supabase.auth.currentUser!.id,
            );
            final icon = Icon(selected ? Icons.favorite_rounded : Icons.favorite_border_rounded);
            if (count == 0) return icon;
            return Badge(
              label: Text(count > 99 ? '99+' : '$count'),
              child: icon,
            );
          },
        );
      },
    );
  }

  Widget _chatsIcon({required bool selected}) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _unreadMessages,
      builder: (context, snapshot) {
        final count = unreadMessageCount(
          snapshot.data ?? const [],
          supabase.auth.currentUser!.id,
        );
        final icon = Icon(selected ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded);
        if (count == 0) return icon;
        return Badge(
          label: Text(count > 99 ? '99+' : '$count'),
          child: icon,
        );
      },
    );
  }

  Widget _notificationsIcon({required bool selected}) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _notifications,
      builder: (context, snapshot) {
        final count = (snapshot.data ?? const [])
            .where((row) => row['is_read'] != true).length;
        final icon = Icon(selected ? Icons.notifications_rounded : Icons.notifications_none_rounded);
        if (count == 0) return icon;
        return Badge(label: Text(count > 99 ? '99+' : '$count'), child: icon);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DiscoveryScreen(myProfile: widget.profile),
      ActivityScreen(onOpenChats: () => setState(() => _index = 2)),
      const ChatsScreen(),
      NotificationsScreen(onNavigate: (index) => setState(() => _index = index)),
      ProfileScreen(profile: widget.profile),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE7F0EA),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'اكتشف',
          ),
          NavigationDestination(
            icon: _likesIcon(selected: false),
            selectedIcon: _likesIcon(selected: true),
            label: 'نشاطي',
          ),
          NavigationDestination(
            icon: _chatsIcon(selected: false),
            selectedIcon: _chatsIcon(selected: true),
            label: 'محادثاتي',
          ),
          NavigationDestination(
            icon: _notificationsIcon(selected: false),
            selectedIcon: _notificationsIcon(selected: true),
            label: 'الإشعارات',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'حسابي',
          ),
        ],
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
}

class _SetupErrorScreen extends StatelessWidget {
  const _SetupErrorScreen({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded, size: 48, color: Color(0xFFBD5B5B)),
              const SizedBox(height: 16),
              const Text('تعذر تحميل ملفك الشخصي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(onPressed: () => supabase.auth.signOut(), child: const Text('تسجيل الخروج')),
            ]),
          ),
        ),
      );
}

String _friendlyError(Object? error) {
  if (error is PostgrestException && error.code == 'PGRST106') {
    return 'تعذر الوصول إلى واجهة قاعدة البيانات. تحقق من إعدادات Data API.';
  }
  return error?.toString() ?? 'حدث خطأ غير متوقع.';
}
