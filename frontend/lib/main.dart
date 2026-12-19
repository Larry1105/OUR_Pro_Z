import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';

import 'preview/preview_backend.dart';
import 'screens/main_shell.dart';
import 'services/api_client.dart';
import 'screens/sanction_notice.dart';
import 'screens/start_screen.dart';
import 'state/app_state.dart';
import 'state/demo_ui_state.dart';
import 'theme/app_theme.dart';
import 'widgets/common_widgets.dart';

void main() {
  runApp(const ProZApp());
}

class ProZApp extends StatefulWidget {
  const ProZApp({super.key, AppState? appState, DemoUiState? demoState})
    : _externalAppState = appState,
      _externalDemoState = demoState;

  final AppState? _externalAppState;
  final DemoUiState? _externalDemoState;

  @override
  State<ProZApp> createState() => _ProZAppState();
}

class _ProZAppState extends State<ProZApp> {
  late final AppState _appState;
  late final DemoUiState _demoState;
  late final bool _ownsAppState;
  late final bool _ownsDemoState;

  @override
  void initState() {
    super.initState();
    _ownsAppState = widget._externalAppState == null;
    _ownsDemoState = widget._externalDemoState == null;
    _appState =
        widget._externalAppState ??
        AppState(
          apiClient: PreviewBackend.enabled
              ? ApiClient(httpClient: PreviewBackend.client())
              : null,
        );
    _demoState = widget._externalDemoState ?? DemoUiState();
  }

  @override
  void dispose() {
    if (_ownsAppState) _appState.dispose();
    if (_ownsDemoState) _demoState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PRO Z',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // 모든 화면 공통: iOS처럼 부드럽게 튕기는 스크롤, 마우스·트랙패드 드래그도 허용.
      scrollBehavior: const ProzScrollBehavior(),
      builder: (context, child) => MobileViewportFrame(
        child: AnimatedBuilder(
          animation: _appState,
          child: child,
          builder: (context, navigator) {
            final blocked = _appState.restriction;
            final warning = _appState.warning;
            return Stack(
              fit: StackFit.expand,
              children: [
                ?navigator,
                if (blocked != null || warning != null)
                  SanctionNotice(
                    key: ValueKey(blocked ?? warning?['sanction_id']),
                    detail: blocked ?? warning!,
                    blocked: blocked != null,
                    onConfirm: () async {
                      if (blocked == null) return _appState.confirmWarning();
                      _navigator.currentState?.popUntil(
                        (route) => route.isFirst,
                      );
                      _appState.logout();
                    },
                  ),
              ],
            );
          },
        ),
      ),
      navigatorKey: _navigator,
      home: AnimatedBuilder(
        animation: _appState,
        builder: (context, _) {
          if (_appState.isAuthenticated) {
            return MainShell(
              key: ValueKey(_appState.me?.userId),
              appState: _appState,
              demoState: _demoState,
            );
          }
          return StartScreen(appState: _appState, demoState: _demoState);
        },
      ),
    );
  }

  final _navigator = GlobalKey<NavigatorState>();
}


/// 앱 전체 스크롤 동작: 모든 기기에서 iOS식 감속·바운스.
class ProzScrollBehavior extends MaterialScrollBehavior {
  const ProzScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(
        decelerationRate: ScrollDecelerationRate.normal,
        parent: AlwaysScrollableScrollPhysics(),
      );

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}
