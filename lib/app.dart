import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth_screen.dart';
import 'screens/chats_screen.dart';
import 'screens/discovery_screen.dart';
import 'screens/likes_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/profile_setup_screen.dart';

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

  @override
  void initState() {
    super.initState();
    _incomingLikes = supabase
        .from('likes')
        .stream(primaryKey: ['actor_id', 'target_id'])
        .eq('target_id', supabase.auth.currentUser!.id);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DiscoveryScreen(myProfile: widget.profile),
      const LikesScreen(),
      const ChatsScreen(),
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
            icon: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _incomingLikes,
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return count == 0
                    ? const Icon(Icons.favorite_border_rounded)
                    : Badge(
                        label: Text(count > 99 ? '99+' : '$count'),
                        child: const Icon(Icons.favorite_border_rounded),
                      );
              },
            ),
            selectedIcon: const Icon(Icons.favorite_rounded),
            label: 'الإعجابات',
          ),
          const NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'محادثاتي',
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
