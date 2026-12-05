import 'package:material_ui/material_ui.dart';

import 'screens/main_shell.dart';
import 'screens/start_screen.dart';
import 'state/app_state.dart';
import 'state/demo_ui_state.dart';
import 'theme/app_theme.dart';
import 'widgets/common_widgets.dart';

void main() {
  runApp(const ProZApp());
}

class ProZApp extends StatefulWidget {
  const ProZApp({
    super.key,
    AppState? appState,
    DemoUiState? demoState,
  })  : _externalAppState = appState,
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
    _appState = widget._externalAppState ?? AppState();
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
      builder: (context, child) =>
          MobileViewportFrame(child: child ?? const SizedBox.shrink()),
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
          return StartScreen(
            appState: _appState,
            demoState: _demoState,
          );
        },
      ),
    );
  }
}
