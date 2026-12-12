import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:app_links/app_links.dart';
import 'package:window_manager/window_manager.dart';
import 'providers/magnet_provider.dart';
import 'screens/home_screen.dart';

/// 창 옵션을 적용해 창을 띄운 뒤 앱을 시작한다.
/// macOS는 플러그인의 center가 다중 모니터에서 커서 좌표를 잘못 변환해 창을 화면 밖에 둘 수 있어,
/// 위치 결정을 네이티브(MainFlutterWindow.swift)에 맡기고 여기서는 center를 끈다.
/// 투명 배경·타이틀바 스타일 옵션은 macOS 창을 불투명하지 않게 만들어 타이틀바가 비치므로 지정하지 않는다.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await windowManager.ensureInitialized();

  final windowOptions = WindowOptions(
    size: const Size(650, 450),
    minimumSize: const Size(500, 350),
    center: !Platform.isMacOS,
    skipTaskbar: false,
    title: 'MagnetCopy',
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  runApp(const MagnetCopyApp());
}

class MagnetCopyApp extends StatefulWidget {
  const MagnetCopyApp({super.key});

  @override
  State<MagnetCopyApp> createState() => _MagnetCopyAppState();
}

class _MagnetCopyAppState extends State<MagnetCopyApp> {
  final _magnetProvider = MagnetProvider();
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _appLinks = AppLinks();
    _initDeepLinks();
  }

  Future<void> _initDeepLinks() async {
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _handleIncomingLink(initialUri);
      }
    } catch (e) {
      debugPrint('Failed to get initial link: $e');
    }

    _linkSubscription = _appLinks.uriLinkStream.listen(
      _handleIncomingLink,
      onError: (err) {
        debugPrint('Error receiving deep link: $err');
      },
    );
  }

  void _handleIncomingLink(Uri uri) {
    final magnetLink = uri.toString();
    debugPrint('Received magnet link: $magnetLink');

    final result = _magnetProvider.addLink(magnetLink);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      switch (result) {
        case AddLinkResult.added:
          _showToast('링크가 수집되었습니다');
          break;
        case AddLinkResult.duplicate:
          _showToast('이미 수집된 링크입니다', isWarning: true);
          break;
        case AddLinkResult.invalid:
          _showToast('유효하지 않은 링크입니다', isError: true);
          break;
      }
    });
  }

  void _showToast(String message, {bool isWarning = false, bool isError = false}) {
    final messenger = _scaffoldMessengerKey.currentState;
    if (messenger == null) return;

    Color backgroundColor;
    if (isError) {
      backgroundColor = Colors.red.shade600;
    } else if (isWarning) {
      backgroundColor = Colors.orange.shade600;
    } else {
      backgroundColor = Colors.green.shade600;
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    _magnetProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _magnetProvider,
      child: MaterialApp(
        title: 'MagnetCopy',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _scaffoldMessengerKey,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
