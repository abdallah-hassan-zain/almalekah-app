import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

// ================== إعدادات التطبيق ==================
// لو بتعمل التطبيق من GitHub (Run workflow) مش محتاج تغيّر حاجة هنا:
// القيم بتتبعت أوتوماتيك من الفورم.
// لو بتبني على جهازك، غيّر القيم الافتراضية (defaultValue) هنا.

/// رابط المتجر
const String kHomeUrl = String.fromEnvironment(
  'STORE_URL',
  defaultValue: 'https://almalekah.com.sa/',
);

/// اسم التطبيق
const String kAppName = String.fromEnvironment(
  'APP_NAME',
  defaultValue: 'متجر الملكة',
);

/// لون المتجر (Hex)
const String kBrandHex = String.fromEnvironment(
  'BRAND_COLOR',
  defaultValue: '#C9949F',
);

/// رقم الواتساب بالكود الدولي من غير + (فاضي = من غير زرار واتساب)
const String kWhatsApp = String.fromEnvironment(
  'WHATSAPP',
  defaultValue: '966537711129',
);

/// الشريط السفلي (true / false)
const String kBottomNav = String.fromEnvironment(
  'BOTTOM_NAV',
  defaultValue: 'true',
);
// ======================================================

/// صفحات الشريط السفلي (مسارات سلة القياسية)
class NavTab {
  const NavTab(this.label, this.icon, this.selectedIcon, this.path);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String path;
}

const List<NavTab> kTabs = [
  NavTab('الرئيسية', Icons.home_outlined, Icons.home_rounded, '/'),
  NavTab('المنتجات', Icons.grid_view_outlined, Icons.grid_view_rounded, '/products'),
  NavTab('السلة', Icons.shopping_bag_outlined, Icons.shopping_bag_rounded, '/cart'),
  NavTab('المفضلة', Icons.favorite_border_rounded, Icons.favorite_rounded, '/wishlist'),
  NavTab('حسابي', Icons.person_outline_rounded, Icons.person_rounded, '/profile'),
];

Color _parseHex(String hex) {
  var h = hex.trim().replaceAll('#', '');
  if (h.length == 6) h = 'FF$h';
  return Color(int.tryParse(h, radix: 16) ?? 0xFFC9949F);
}

final Color kBrandColor = _parseHex(kBrandHex);

/// لون أغمق من لون المتجر للزراير وشريط التحميل
final Color kAccentColor = () {
  final hsl = HSLColor.fromColor(kBrandColor);
  return hsl.withLightness((hsl.lightness * 0.6).clamp(0.0, 1.0)).toColor();
}();

/// لون الكلام والأيقونات فوق لون المتجر
final bool kBrandIsLight = kBrandColor.computeLuminance() > 0.5;
final Color kOnBrand = kBrandIsLight ? Colors.black87 : Colors.white;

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
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: kBrandColor,
    statusBarIconBrightness: kBrandIsLight ? Brightness.dark : Brightness.light,
    statusBarBrightness: kBrandIsLight ? Brightness.light : Brightness.dark,
  ));
  runApp(const StoreApp());
}

class StoreApp extends StatelessWidget {
  const StoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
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
  final Uri _home = Uri.parse(kHomeUrl);
  int _progress = 0;
  bool _hasError = false;
  bool _firstLoadDone = false;
  bool _canGoBack = false;
  int _tab = 0;
  String _currentUrl = kHomeUrl;

  bool get _showBottomNav => kBottomNav.toLowerCase() != 'false';

  @override
  void initState() {
    super.initState();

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
          onProgress: (p) {
            setState(() => _progress = p);
            if (p > 30) _injectAppStyles();
          },
          onPageStarted: (url) {
            setState(() => _hasError = false);
            _onUrl(url);
          },
          onPageFinished: (url) async {
            final back = await _controller.canGoBack();
            if (!mounted) return;
            setState(() {
              _progress = 100;
              _firstLoadDone = true;
              _canGoBack = back;
            });
            _onUrl(url);
            _injectAppStyles();
            if (url.contains('intended_to=')) {
              await Future.delayed(const Duration(milliseconds: 1200));
              if (await _isGuest()) await _openLogin();
            }
          },
          onUrlChange: (change) {
            if (change.url != null) _onUrl(change.url!);
          },
          onWebResourceError: (error) {
            // شاشة "مفيش إنترنت" تظهر بس لو الصفحة نفسها فشلت بسبب الاتصال
            if (error.isForMainFrame == false) return;
            const offlineTypes = {
              WebResourceErrorType.hostLookup,
              WebResourceErrorType.connect,
              WebResourceErrorType.timeout,
              WebResourceErrorType.io,
            };
            if (offlineTypes.contains(error.errorType)) {
              setState(() => _hasError = true);
            }
          },
          onNavigationRequest: _handleNavigation,
        ),
      )
      ..loadRequest(_home);

    if (controller.platform is WebKitWebViewController) {
      (controller.platform as WebKitWebViewController)
          .setAllowsBackForwardNavigationGestures(true);
    }
    if (controller.platform is AndroidWebViewController) {
      final android = controller.platform as AndroidWebViewController;
      android.setMediaPlaybackRequiresUserGesture(false);
      // تسجيل الدخول في سلة بيتم من accounts.salla.com جوه الصفحة،
      // وأندرويد بيقفل الكوكيز بتاعته افتراضيًا، فلازم نسمح بيها
      final cookies = WebViewCookieManager().platform;
      if (cookies is AndroidWebViewCookieManager) {
        cookies.setAcceptThirdPartyCookies(android, true);
      }
    }

    _controller = controller;
    _maybeAskForReview();
  }

  // ---------------- التنقل ----------------

  /// يحدد أنهي زرار في الشريط السفلي يتلوّن حسب الصفحة الحالية
  void _onUrl(String url) {
    _currentUrl = url;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host != _home.host) return;
    var path = Uri.decodeComponent(uri.path);
    if (path.isEmpty) path = '/';
    var index = -1;
    for (var i = kTabs.length - 1; i >= 0; i--) {
      final p = kTabs[i].path;
      if (p == '/' ? path == '/' : path.startsWith(p)) {
        index = i;
        break;
      }
    }
    // صفحات الحساب في سلة بتبدأ بـ /account
    if (path.startsWith('/account/wishlist')) index = 3;
    if (index == -1 && path.startsWith('/account')) index = 4;
    if (index != -1 && index != _tab && mounted) setState(() => _tab = index);
  }

  Future<void> _openTab(int i) async {
    HapticFeedback.selectionClick();
    setState(() {
      _tab = i;
      _hasError = false;
    });
    final path = kTabs[i].path;
    // حسابي والمفضلة محتاجين تسجيل دخول: لو العميل زائر نفتح له نافذة الدخول على طول
    if ((path == '/profile' || path == '/wishlist') && await _isGuest()) {
      await _openLogin();
      return;
    }
    await _controller.loadRequest(_home.resolve(path));
  }

  /// هل العميل مش مسجّل دخول؟ (متاجر سلة)
  Future<bool> _isGuest() async {
    try {
      final r = await _controller.runJavaScriptReturningResult(
        "(function(){try{return (window.salla&&salla.config.get('user.type'))||'unknown'}catch(e){return 'unknown'}})()",
      );
      return r.toString().contains('guest');
    } catch (_) {
      return false;
    }
  }

  /// يفتح نافذة تسجيل الدخول بتاعة سلة
  Future<void> _openLogin() async {
    try {
      await _controller.runJavaScript(
        "try{salla.event.dispatch('login::open')}catch(e){}",
      );
    } catch (_) {}
  }

  Future<NavigationDecision> _handleNavigation(NavigationRequest request) async {
    // الإطارات الداخلية (تسجيل الدخول، الدفع، التحقق) تشتغل زي ما هي
    if (!request.isMainFrame) return NavigationDecision.navigate;

    final url = request.url;
    final uri = Uri.tryParse(url);
    if (uri == null) return NavigationDecision.navigate;
    final scheme = uri.scheme.toLowerCase();

    // صفحات داخلية في المتصفح
    if (const {'about', 'data', 'blob', 'javascript'}.contains(scheme)) {
      return NavigationDecision.navigate;
    }

    // لينكات أندرويد intent:// (تمارا، تابي، STC Pay، ...)
    if (scheme == 'intent') {
      await _openIntent(url);
      return NavigationDecision.prevent;
    }

    // tel: mailto: whatsapp: sms: وأي تطبيق تاني
    if (scheme != 'http' && scheme != 'https') {
      await _openExternal(uri);
      return NavigationDecision.prevent;
    }

    // واتساب والسوشيال → تطبيقاتهم
    if (kExternalHosts.contains(uri.host.toLowerCase())) {
      await _openExternal(uri);
      return NavigationDecision.prevent;
    }

    // المتجر وصفحات الدفع → جوه التطبيق
    return NavigationDecision.navigate;
  }

  /// intent://...#Intent;scheme=x;package=y;S.browser_fallback_url=z;end
  Future<void> _openIntent(String url) async {
    final hash = url.indexOf('#Intent;');
    final params = <String, String>{};
    if (hash != -1) {
      for (final part in url.substring(hash + 8).split(';')) {
        final eq = part.indexOf('=');
        if (eq > 0) params[part.substring(0, eq)] = part.substring(eq + 1);
      }
    }
    final body = url.substring(9, hash == -1 ? url.length : hash);

    final appScheme = params['scheme'];
    if (appScheme != null) {
      final target = Uri.tryParse('$appScheme://$body');
      if (target != null) {
        try {
          if (await launchUrl(target, mode: LaunchMode.externalNonBrowserApplication)) {
            return;
          }
        } catch (_) {}
      }
    }

    final fallback = params['S.browser_fallback_url'];
    if (fallback != null) {
      await _controller.loadRequest(Uri.parse(Uri.decodeComponent(fallback)));
      return;
    }

    final pkg = params['package'];
    if (pkg != null) {
      await _openExternal(Uri.parse('market://details?id=$pkg'));
    }
  }

  /// بنخفي الشريط السفلي وزرار الواتساب بتوع الموقع،
  /// لأن التطبيق فيه نسخة Native منهم
  Future<void> _injectAppStyles() async {
    final uri = Uri.tryParse(_currentUrl);
    if (uri == null || uri.host != _home.host) return;
    // صفحة الدفع نسيبها زي ما هي (عشان Apple Pay يفضل شغال على الآيفون)
    if (uri.path.contains('checkout')) return;
    final hideWhatsApp = kWhatsApp.isNotEmpty && _showBottomNav;
    final css = [
      if (_showBottomNav) '.mobile-bottom-bar{display:none!important}',
      if (_showBottomNav) 'body{padding-bottom:0!important}',
      if (hideWhatsApp) '.whatsapp-container{display:none!important}',
    ].join();
    if (css.isEmpty) return;
    try {
      await _controller.runJavaScript(
        "(function(){if(document.getElementById('app-native-style'))return;"
        "var s=document.createElement('style');s.id='app-native-style';"
        "s.textContent='$css';(document.head||document.documentElement).appendChild(s);})();",
      );
    } catch (_) {}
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

  // ---------------- أزرار الشريط العلوي ----------------

  Future<void> _reload() async {
    HapticFeedback.lightImpact();
    setState(() {
      _hasError = false;
      _progress = 0;
    });
    final current = await _controller.currentUrl();
    if (current == null || current == 'about:blank') {
      await _controller.loadRequest(_home);
    } else {
      await _controller.reload();
    }
  }

  Future<void> _share() async {
    HapticFeedback.lightImpact();
    final url = await _controller.currentUrl() ?? _currentUrl;
    final title = await _controller.getTitle();
    final text = (title != null && title.isNotEmpty) ? '$title\n$url' : url;
    if (!mounted) return;
    // الآيباد محتاج مكان يطلع منه شباك المشاركة
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : Rect.fromLTWH(box.size.width - 60, 0, 48, kToolbarHeight + 40);
    await Share.share(text, subject: title ?? kAppName, sharePositionOrigin: origin);
  }

  Future<void> _search() async {
    final query = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _SearchSheet(),
    );
    if (query == null || query.trim().isEmpty) return;
    await _controller.loadRequest(
      _home.resolve('/search').replace(queryParameters: {'q': query.trim()}),
    );
  }

  Future<void> _openWhatsApp() async {
    HapticFeedback.lightImpact();
    final number = kWhatsApp.replaceAll(RegExp(r'[^0-9]'), '');
    await _openExternal(Uri.parse('https://wa.me/$number'));
  }

  Future<void> _goBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    }
  }

  // ---------------- طلب تقييم التطبيق ----------------

  /// بعد ما العميل يفتح التطبيق 5 مرات، بيظهر له طلب التقييم الرسمي مرة واحدة
  Future<void> _maybeAskForReview() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final opens = (prefs.getInt('opens') ?? 0) + 1;
      await prefs.setInt('opens', opens);
      if (opens == 5 && !(prefs.getBool('review_asked') ?? false)) {
        final review = InAppReview.instance;
        if (await review.isAvailable()) {
          await Future.delayed(const Duration(seconds: 20));
          await review.requestReview();
          await prefs.setBool('review_asked', true);
        }
      }
    } catch (_) {}
  }

  // ---------------- الشاشة ----------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: kBrandColor,
          foregroundColor: kOnBrand,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: kBrandColor,
            statusBarIconBrightness:
                kBrandIsLight ? Brightness.dark : Brightness.light,
            statusBarBrightness:
                kBrandIsLight ? Brightness.light : Brightness.dark,
          ),
          automaticallyImplyLeading: false,
          leading: _canGoBack
              ? IconButton(
                  tooltip: 'رجوع',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: _goBack,
                )
              : null,
          title: Text(
            kAppName,
            style: TextStyle(
              color: kOnBrand,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          actions: [
            IconButton(
                tooltip: 'بحث',
                icon: const Icon(Icons.search_rounded),
                onPressed: _search,
              ),
            IconButton(
              tooltip: 'مشاركة',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: _share,
            ),
            IconButton(
              tooltip: 'تحديث',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _reload,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: SizedBox(
              height: 3,
              child: (_progress < 100 && !_hasError)
                  ? LinearProgressIndicator(
                      value: _progress / 100,
                      backgroundColor: Colors.transparent,
                      color: kAccentColor,
                    )
                  : null,
            ),
          ),
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (!_firstLoadDone && !_hasError) const _LoadingView(),
            if (_hasError) _OfflineView(onRetry: _reload),
          ],
        ),
        floatingActionButton: kWhatsApp.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FloatingActionButton(
                tooltip: 'واتساب',
                onPressed: _openWhatsApp,
                backgroundColor: const Color(0xFF25D366),
                foregroundColor: Colors.white,
                shape: const CircleBorder(),
                child: const Icon(Icons.chat_rounded),
                ),
              ),
        bottomNavigationBar: _showBottomNav
            ? NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: _openTab,
                backgroundColor: Colors.white,
                indicatorColor: kBrandColor.withValues(alpha: 0.35),
                height: 64,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                destinations: [
                  for (final t in kTabs)
                    NavigationDestination(
                      icon: Icon(t.icon),
                      selectedIcon: Icon(t.selectedIcon, color: kAccentColor),
                      label: t.label,
                    ),
                ],
              )
            : null,
      ),
    );
  }
}

/// شاشة التحميل: لوجو المتجر على خلفية بيضا
class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/splash.png',
            width: 180,
            height: 180,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3, color: kAccentColor),
          ),
        ],
      ),
    );
  }
}

/// شاشة البحث
class _SearchSheet extends StatefulWidget {
  const _SearchSheet();

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ابحث في المتجر',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _text,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (v) => Navigator.pop(context, v),
            decoration: InputDecoration(
              hintText: 'اكتب اسم المنتج...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: kBrandColor.withValues(alpha: 0.12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.pop(context, _text.text),
            style: FilledButton.styleFrom(
              backgroundColor: kAccentColor,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('بحث'),
          ),
        ],
      ),
    );
  }
}

/// شاشة "لا يوجد اتصال"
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
          Icon(Icons.wifi_off_rounded, size: 72, color: kAccentColor),
          const SizedBox(height: 20),
          const Text(
            'لا يوجد اتصال بالإنترنت',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'تأكد من الاتصال بالإنترنت وحاول مرة أخرى',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.black54),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('إعادة المحاولة'),
            style: FilledButton.styleFrom(
              backgroundColor: kAccentColor,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}
