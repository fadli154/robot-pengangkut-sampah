---
name: flutter-state-navigation-pro
description: Advanced Flutter state management, declarative routing, and networking guide. Enforces Riverpod/Bloc patterns, Dart 3 sealed class state modeling, GoRouter with deep linking and auth guards, and resilient Dio HTTP client architecture. Use when designing application state, setting up navigation, configuring API layers, or refactoring Flutter business logic.
---

# Flutter State, Navigation & Networking Pro Guide

Panduan arsitektur tingkat lanjut untuk aplikasi Flutter produksi. Menggabungkan standar terbaik dari *MiniMax-AI* (`flutter-dev`) dan *Jeffallan* (`flutter-expert`) untuk manajemen state reaktif, *exhaustive state matching* dengan Dart 3, navigasi deklaratif GoRouter dengan penjaga autentikasi (*Auth Guards*), serta lapisan jaringan Dio yang tangguh.

---

## 1. Pemodelan State UI dengan Dart 3 Sealed Classes

Gunakan `sealed class` untuk memastikan seluruh kemungkinan kondisi UI tertangani secara lengkap (*exhaustive*) saat proses kompilasi tanpa membutuhkan blok `default:` yang berisiko menyembunyikan bug:

```dart
// lib/features/feed/domain/feed_state.dart
import 'package:flutter/foundation.dart';

@immutable
sealed class FeedState {
  const FeedState();
}

final class FeedInitial extends FeedState {
  const FeedInitial();
}

final class FeedLoading extends FeedState {
  const FeedLoading();
}

final class FeedSuccess extends FeedState {
  final List<Post> items;
  final bool hasReachedMax;
  const FeedSuccess({required this.items, this.hasReachedMax = false});
}

final class FeedEmpty extends FeedState {
  final String message;
  const FeedEmpty({this.message = 'Belum ada konten tersedia.'});
}

final class FeedError extends FeedState {
  final String errorMessage;
  const FeedError(this.errorMessage);
}
```

### Rendering UI dengan Pattern Matching:
```dart
Widget build(BuildContext context, FeedState state) {
  return switch (state) {
    FeedInitial() || FeedLoading() => const Center(child: CircularProgressIndicator.adaptive()),
    FeedEmpty(:final message) => EmptyView(message: message),
    FeedSuccess(:final items) => ListView.builder(
        itemCount: items.length,
        itemBuilder: (context, i) => PostCard(post: items[i]),
      ),
    FeedError(:final errorMessage) => ErrorRetryView(
        message: errorMessage,
        onRetry: () => ref.read(feedProvider.notifier).fetch(),
      ),
  };
}
```

---

## 2. Matriks Keputusan State Management

| Kompleksitas Fitur | Rekomendasi Driver | Karakteristik Utama |
|---|---|---|
| **CRUD Sederhana & Form** | **Riverpod (AsyncNotifier)** | Minimal boilerplate, dependency injection otomatis, auto-dispose cache. |
| **Enterprise / Finite State Machine** | **BLoC (Bloc / Cubit)** | Event-driven ketat, audit log alur aksi via `BlocObserver`, pengujian time-travel. |
| **Local Widget State** | `ValueNotifier` / `useState` | Hindari global state untuk state lokal (misal: toggle password visibility). |

---

## 3. Implementasi Modern State Management

### A. Pola Riverpod (AsyncNotifierProvider)
```dart
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final feedNotifierProvider = AsyncNotifierProvider<FeedNotifier, List<Post>>(FeedNotifier.new);

class FeedNotifier extends AsyncNotifier<List<Post>> {
  @override
  FutureOr<List<Post>> build() async {
    return _fetchFromRepository();
  }

  Future<List<Post>> _fetchFromRepository() async {
    final repository = ref.read(postRepositoryProvider);
    return repository.getRecentPosts();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _fetchFromRepository());
  }
}
```

### B. Pola BLoC / Cubit
```dart
import 'package:flutter_bloc/flutter_bloc.dart';

class FeedCubit extends Cubit<FeedState> {
  final PostRepository _repository;

  FeedCubit(this._repository) : super(const FeedInitial());

  Future<void> loadPosts() async {
    emit(const FeedLoading());
    try {
      final posts = await _repository.getRecentPosts();
      if (posts.isEmpty) {
        emit(const FeedEmpty());
      } else {
        emit(FeedSuccess(items: posts));
      }
    } catch (e) {
      emit(FeedError(e.toString()));
    }
  }
}
```

---

## 4. GoRouter: Deep Linking & Asynchronous Auth Guards

Struktur routing deklaratif yang aman dari navigasi tidak sah:

```dart
// lib/core/routing/app_router.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authNotifier = ref.watch(authNotifierProvider);

  return GoRouter(
    initialLocation: '/feed',
    refreshListenable: authNotifier, // Re-evaluasi route saat status login berubah
    redirect: (BuildContext context, GoRouterState state) {
      final isLoggedIn = authNotifier.isAuthenticated;
      final isLoggingIn = state.matchedLocation == '/login';

      if (!isLoggedIn && !isLoggingIn) {
        return '/login?redirect=${state.matchedLocation}';
      }
      if (isLoggedIn && isLoggingIn) {
        return '/feed';
      }
      return null; // Tetap di rute tujuan
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/feed',
        builder: (context, state) => const FeedScreen(),
        routes: [
          GoRoute(
            path: 'details/:id', // Mendukung deep link: /feed/details/42
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return DetailsScreen(postId: id);
            },
          ),
        ],
      ),
    ],
  );
});
```

---

## 5. Resilient Networking dengan Dio Interceptors

Konfigurasi HTTP client standar industri dengan penanganan token otomatis dan retry logic:

```dart
// lib/core/network/api_client.dart
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  late final Dio dio;
  final FlutterSecureStorage _storage;

  ApiClient(this._storage) {
    dio = Dio(
      BaseOptions(
        baseUrl: 'https://api.example.com/v1',
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: {'Accept': 'application/json'},
      ),
    );

    dio.interceptors.addAll([
      // 1. Auth & Refresh Token Interceptor
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'auth_token');
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          if (error.response?.statusCode == 401) {
            final refreshed = await _refreshToken();
            if (refreshed) {
              final retryResponse = await _retry(error.requestOptions);
              return handler.resolve(retryResponse);
            }
          }
          return handler.next(error);
        },
      ),
      // 2. Logging Interceptor (Hanya aktif pada development)
      LogInterceptor(requestBody: true, responseBody: true),
    ]);
  }

  Future<bool> _refreshToken() async {
    // Logika request refresh token ke backend
    return false;
  }

  Future<Response<dynamic>> _retry(RequestOptions requestOptions) {
    final options = Options(
      method: requestOptions.method,
      headers: requestOptions.headers,
    );
    return dio.request<dynamic>(
      requestOptions.path,
      data: requestOptions.data,
      queryParameters: requestOptions.queryParameters,
      options: options,
    );
  }
}
```

---

## 6. Anti-Patterns yang Wajib Dihindari

1. ❌ **Menyimpan `BuildContext` di State Holder:** Jangan oper `context` ke dalam class Notifier/Cubit/ViewModel. Gunakan callback event atau stream.
2. ❌ **Tidak Menggunakan `refreshListenable` di GoRouter:** Menyebabkan pengguna harus me-reload aplikasi secara manual setelah proses login berhasil.
3. ❌ **Parsing JSON di Main UI Thread:** Data JSON dengan ukuran $> 100\text{KB}$ wajib diparsing menggunakan `compute(parseJsonFunction, jsonString)` agar tidak terjadi stutter pada animasi UI.
