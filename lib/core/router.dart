import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/login_screen.dart';
import '../features/chat/chat_room_screen.dart';
import '../features/items/create_item_screen.dart';
import '../features/items/item_detail_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/profile/public_profile_screen.dart';
import '../models/chat.dart';
import '../models/item.dart';
import 'auth_session.dart';
import 'home_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final session = ref.read(authSessionProvider);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: session,
    redirect: (context, state) {
      final signedIn = session.isSignedIn;
      final onLogin = state.matchedLocation == '/login';
      if (!signedIn) return onLogin ? null : '/login';
      if (signedIn && onLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/', builder: (context, state) => const HomeShell()),
      GoRoute(
        path: '/items/new',
        builder: (context, state) => const CreateItemScreen(),
      ),
      GoRoute(
        path: '/items/:id/edit',
        builder: (context, state) =>
            CreateItemScreen(item: state.extra as Item?),
      ),
      GoRoute(
        path: '/items/:id',
        builder: (context, state) =>
            ItemDetailScreen(itemId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/chats/:id',
        builder: (context, state) {
          final room = state.extra as ChatRoom?;
          return ChatRoomScreen(
            roomId: state.pathParameters['id']!,
            room: room,
            attachListing: state.uri.queryParameters['attachListing'] == '1',
          );
        },
      ),
      GoRoute(
        path: '/profile/:userId',
        builder: (context, state) =>
            PublicProfileScreen(userId: state.pathParameters['userId']!),
      ),
      GoRoute(
        path: '/favorites',
        builder: (context, state) => const FavoritesScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
