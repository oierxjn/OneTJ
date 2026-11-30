import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:onetj/app/constant/site_constant.dart';
import 'package:onetj/app/session/session_controller.dart';
import 'package:onetj/features/login/application/login_data_service.dart';
import 'package:onetj/features/login/models/login_model.dart';
import 'package:onetj/features/login/view_models/login_view_model.dart';
import 'package:onetj/features/login/views/login_view.dart';
import 'package:onetj/features/settings/application/logout_service.dart';
import 'package:onetj/l10n/app_localizations.dart';
import 'package:onetj/repo/token_repository.dart';
import 'package:onetj/services/auth_token_provider.dart';

/// 登录页测试不触发登出清理，LogoutService 用空实现占位。
class _FakeLogoutService implements LogoutService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 测试环境无 WebView 平台实现，注入只渲染占位框的桩件，
/// 让登录页其余部分正常构建。
class _FakeInAppWebViewPlatform extends InAppWebViewPlatform {
  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) {
    return _FakePlatformInAppWebViewWidget(params);
  }
}

class _FakePlatformInAppWebViewWidget extends PlatformInAppWebViewWidget {
  _FakePlatformInAppWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) {
    throw UnimplementedError();
  }

  @override
  void dispose() {}
}

LoginViewModel _buildViewModel({AuthHttpPost? httpPost}) {
  return LoginViewModel(
    dataService: LoginDataService(
      model: LoginModel(state: 'test-state'),
      authTokenProvider: AuthTokenProvider(
        repository: TokenRepository(storage: InMemoryTokenStorage()),
        httpPost: httpPost,
      ),
    ),
    sessionController: SessionController()..completeBoot(AuthStatus.expired),
    logoutService: _FakeLogoutService(),
  );
}

/// 令牌端点成功响应；字段与 [Code2TokenData] 的 JSON key 对齐。
http.Response _tokenResponse() {
  return http.Response(
    jsonEncode(<String, Object>{
      'access_token': 'access-token',
      'token_type': 'Bearer',
      'expires_in': 3600,
      'refresh_token': 'refresh-token',
      'refresh_expires_in': 7200,
      'id_token': 'id-token',
      'scope': 'openid',
      'session_state': 'session-state',
    }),
    200,
  );
}

void main() {
  setUpAll(() {
    InAppWebViewPlatform.instance = _FakeInAppWebViewPlatform();
  });

  testWidgets('进入登录页清掉上一页遗留的 SnackBar 队列', (tester) async {
    final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
    final LoginViewModel loginViewModel = _buildViewModel();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LoginView(viewModel: loginViewModel),
                    ),
                  );
                },
                child: const Text('去登录'),
              ),
            ),
          ),
        ),
      ),
    );

    // 模拟仪表盘遗留的应用级提示队列：两条排队展示。
    final ScaffoldMessengerState messenger =
        ScaffoldMessenger.of(navigatorKey.currentContext!);
    messenger.showSnackBar(const SnackBar(content: Text('遗留提示一')));
    messenger.showSnackBar(const SnackBar(content: Text('遗留提示二')));
    await tester.pump();
    expect(find.text('遗留提示一'), findsOneWidget);

    await tester.tap(find.text('去登录'));
    await tester.pumpAndSettle();

    // 登录页已展示，遗留提示（含排队中的第二条）全部被清掉。
    expect(find.text('以游客身份继续'), findsOneWidget);
    expect(find.text('遗留提示一'), findsNothing);
    expect(find.text('遗留提示二'), findsNothing);
  });

  testWidgets('登录成功后从 push 的登录页回到首页', (tester) async {
    final LoginViewModel loginViewModel = _buildViewModel(
      httpPost: (
        Uri uri, {
        Map<String, String>? headers,
        Object? body,
        Encoding? encoding,
        String loggerName = 'Http',
      }) async =>
          _tokenResponse(),
    );

    final GoRouter router = GoRouter(
      initialLocation: '/home',
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          builder: (context, state) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => context.push('/login'),
                child: const Text('首页'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => LoginView(viewModel: loginViewModel),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('首页'));
    await tester.pumpAndSettle();
    expect(find.text('以游客身份继续'), findsOneWidget);

    await loginViewModel.handleRedirectUri(
      WebUri('$oneTJredirectUri?code=test-code&state=test-state'),
    );
    await tester.pumpAndSettle();

    expect(find.text('首页'), findsOneWidget);
    expect(find.text('以游客身份继续'), findsNothing);
  });
}