import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// رابط المتجر
const String kHomeUrl = 'https://almalekah-1999.com/';

/// لون المتجر
const Color kBrandColor = Color(0xFFAED8E0);

/// المواقع دي تفتح في تطبيقاتها برا (واتساب، انستجرام، ...)
const List<String> kExternalHosts = [
  'wa.me',
  'api.whatsapp.com',
  'web.whatsapp.com',
  'instagram.com',
  'www.instagram.com',
  'tiktok.com',
  'www.tiktok.com',
  'snapchat.com',
  'www.snapchat.com',
  'twitter.com',
  'x.com',
  'facebook.com',
  'www.facebook.com',
  'm.facebook.com',
  'youtube.com',
  'www.youtube.com',
  'maps.google.com',
  'goo.gl',
  'maps.app.goo.gl',
  't.me',
  'apps.apple.com',
  'play.google.com',
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: kBrandColor,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  ));
  runApp(const AlmalekahApp());
}

class AlmalekahApp extends StatelessWidget {
  const AlmalekahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'متجر الملكة',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: kBrandColor),
        useMaterial3: true,
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const StorePage(),
    );
  }
}

class StorePage extends StatefulWidget {
  const StorePage({super.key});

  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _hasError = false;
  bool _firstLoadDone = false;

  @override
  void initState() {
    super.initState();

    // إعدادات خاصة بكل منصة
    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) => setState(() => _progress = p),
          onPageStarted: (_) => setState(() => _hasError = false),
          onPageFinished: (_) => setState(() {
            _progress = 100;
            _firstLoadDone = true;
          }),
          onWebResourceError: (error) {
            // نعرض شاشة الخطأ بس لو الصفحة نفسها فشلت (مش صورة أو ملف صغير)
            if (error.isForMainFrame ?? true) {
              setState(() => _hasError = true);
            }
          },
          onNavigationRequest: _handleNavigation,
        ),
      )
      ..loadRequest(Uri.parse(kHomeUrl));

    // آيفون: السحب من طرف الشاشة للرجوع
    if (controller.platform is WebKitWebViewController) {
      (controller.platform as WebKitWebViewController)
          .setAllowsBackForwardNavigationGestures(true);
    }

    // أندرويد: منع التكبير بالضغط المزدوج وتشغيل الفيديو تلقائي
    if (controller.platform is AndroidWebViewController) {
      final android = controller.platform as AndroidWebViewController;
      android.setMediaPlaybackRequiresUserGesture(false);
    }

    _controller = controller;
  }

  /// يقرر اللينك يفتح جوه التطبيق ولا برا
  Future<NavigationDecision> _handleNavigation(NavigationRequest request) async {
    final uri = Uri.tryParse(request.url);
    if (uri == null) return NavigationDecision.prevent;

    // tel: mailto: whatsapp: intent: ... → تطبيق خارجي
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      await _openExternal(uri);
      return NavigationDecision.prevent;
    }

    // واتساب والسوشيال → تطبيقاتهم
    if (kExternalHosts.contains(uri.host.toLowerCase())) {
      await _openExternal(uri);
      return NavigationDecision.prevent;
    }

    // أي حاجة تانية (المتجر، سلة، بوابات الدفع) → جوه التطبيق
    return NavigationDecision.navigate;
  }

  Future<void> _openExternal(Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) _snack('مش قادر أفتح اللينك ده');
    } catch (_) {
      if (mounted) _snack('مش قادر أفتح اللينك ده');
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _reload() async {
    setState(() {
      _hasError = false;
      _progress = 0;
    });
    final current = await _controller.currentUrl();
    if (current == null || current == 'about:blank') {
      await _controller.loadRequest(Uri.parse(kHomeUrl));
    } else {
      await _controller.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      // زرار الرجوع في أندرويد: يرجع صفحة في الموقع بدل ما يقفل التطبيق
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: kBrandColor,
        body: SafeArea(
          bottom: false,
          child: Container(
            color: Colors.white,
            child: Stack(
              children: [
                WebViewWidget(controller: _controller),

                // شريط التحميل فوق
                if (_progress < 100 && !_hasError)
                  LinearProgressIndicator(
                    value: _progress / 100,
                    minHeight: 3,
                    backgroundColor: Colors.transparent,
                    color: const Color(0xFF5BA4B3),
                  ),

                // أول تحميل: شاشة بلون المتجر
                if (!_firstLoadDone && !_hasError)
                  Container(
                    color: kBrandColor,
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(color: Colors.white),
                  ),

                // مفيش نت أو الموقع مش راد
                if (_hasError) _OfflineView(onRetry: _reload),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OfflineView extends StatelessWidget {
  const _OfflineView({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(32),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 72, color: Color(0xFF5BA4B3)),
          const SizedBox(height: 20),
          const Text(
            'لا يوجد اتصال بالإنترنت',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'تأكدي من الاتصال وحاولي مرة أخرى',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.black54),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('إعادة المحاولة'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF5BA4B3),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}
