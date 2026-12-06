import 'dart:async';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/review_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/compare_advisor_screen.dart';
import 'package:ayo_sekolah/presentation/screens/home_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/tracking_sandbox_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/interactive_tutorial_overlay.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/welcome_greeting_banner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Shell navigasi utama aplikasi Ayo Sekolah menggunakan Material 3
/// `NavigationBar` dengan 4 tab utama:
/// 1. Beranda (`HomeScreen`)
/// 2. Bandingkan & Peluang (`CompareAdvisorScreen`)
/// 3. Simulasi Daftar (`TrackingSandboxScreen`)
/// 4. Profil (`ProfileScreen`)
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({
    super.key,
    this.enableAutoTutorial = true,
    this.enableWelcomeGreeting,
    this.nowProvider,
    this.greetingDisplayDuration = const Duration(milliseconds: 3800),
  });

  /// Mengaktifkan pemutaran otomatis tutorial interaktif lintas 4 tab
  /// (6 langkah) khusus **akun baru** (`AuthEntryReason.freshRegister`) yang
  /// belum pernah melihat tutorial. Setel `false` pada widget test yang tidak
  /// menguji tutorial agar interaksi layar tidak terhalang overlay.
  final bool enableAutoTutorial;

  /// Mengaktifkan *floating pill* sapaan selamat datang adaptif untuk akun
  /// lama login ulang (`returningLogin`) dan buka aplikasi (`appLaunch`).
  /// Default mengikuti [enableAutoTutorial].
  final bool? enableWelcomeGreeting;

  /// Penyedia waktu lokal opsional (berguna untuk pengujian unit/widget).
  final DateTime Function()? nowProvider;

  /// Lama tampil banner sapaan sebelum menghilang otomatis.
  final Duration greetingDisplayDuration;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  static const int _homeTabIndex = 0;
  static const int _compareTabIndex = 1;
  static const int _sandboxTabIndex = 2;

  final GlobalKey<HomeScreenState> _homeScreenKey =
      GlobalKey<HomeScreenState>();
  final GlobalKey<TrackingSandboxScreenState> _sandboxScreenKey =
      GlobalKey<TrackingSandboxScreenState>();

  // GlobalKey target untuk 6 langkah tur sorot interaktif lintas 4 tab.
  final GlobalKey _searchFilterTutorialKey = GlobalKey(
    debugLabel: 'tutorial_search_filter',
  );
  final GlobalKey _viewModeToggleTutorialKey = GlobalKey(
    debugLabel: 'tutorial_view_mode_toggle',
  );
  final GlobalKey _firstSchoolCardTutorialKey = GlobalKey(
    debugLabel: 'tutorial_first_school_card',
  );
  final GlobalKey _compareTabTutorialKey = GlobalKey(
    debugLabel: 'tutorial_compare_tab',
  );
  final GlobalKey _sandboxTabTutorialKey = GlobalKey(
    debugLabel: 'tutorial_sandbox_tab',
  );
  final GlobalKey _profileTabTutorialKey = GlobalKey(
    debugLabel: 'tutorial_profile_tab',
  );

  int _selectedIndex = _homeTabIndex;
  SettingsProvider? _settingsProvider;
  AuthProvider? _authProvider;
  OverlayEntry? _tutorialOverlayEntry;
  OverlayEntry? _greetingOverlayEntry;
  String? _handledSessionKey;
  bool _isTutorialScheduled = false;
  bool _isGreetingScheduled = false;

  bool get _shouldShowWelcomeGreeting =>
      widget.enableWelcomeGreeting ?? widget.enableAutoTutorial;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ConnectivityProvider>().initialize();
      final SchoolProvider schoolProvider = context.read<SchoolProvider>();
      if (schoolProvider.allSchools.isEmpty &&
          !schoolProvider.isLoadingSchools) {
        schoolProvider.initialize();
      }
      final SandboxProvider sandboxProvider = context.read<SandboxProvider>();
      if (!sandboxProvider.isGuestMode &&
          !sandboxProvider.isLoading &&
          !sandboxProvider.hasLoadedOnce) {
        sandboxProvider.loadDrafts();
      }
      try {
        final ReviewProvider reviewProvider = context.read<ReviewProvider>();
        if (!reviewProvider.isLoading && !reviewProvider.hasLoadedOnce) {
          unawaited(reviewProvider.loadReviews());
        }
      } on ProviderNotFoundException {
        // Aman bila MainNavigationScreen diuji terpisah tanpa ReviewProvider.
      }
      _evaluateTutorialTrigger();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    SettingsProvider? nextSettings;
    try {
      nextSettings = Provider.of<SettingsProvider>(context, listen: false);
    } on ProviderNotFoundException {
      nextSettings = null;
    }
    if (!identical(_settingsProvider, nextSettings)) {
      _settingsProvider?.removeListener(_handleTutorialProviderChanged);
      _settingsProvider = nextSettings;
      _settingsProvider?.addListener(_handleTutorialProviderChanged);
    }

    AuthProvider? nextAuth;
    try {
      nextAuth = Provider.of<AuthProvider>(context, listen: false);
    } on ProviderNotFoundException {
      nextAuth = null;
    }
    if (!identical(_authProvider, nextAuth)) {
      _authProvider?.removeListener(_handleTutorialProviderChanged);
      _authProvider = nextAuth;
      _authProvider?.addListener(_handleTutorialProviderChanged);
    }
  }

  @override
  void dispose() {
    _settingsProvider?.removeListener(_handleTutorialProviderChanged);
    _authProvider?.removeListener(_handleTutorialProviderChanged);
    _removeTutorialOverlay();
    _removeGreetingOverlay();
    super.dispose();
  }

  void _handleTutorialProviderChanged() {
    if (!mounted) return;
    _evaluateTutorialTrigger();
  }

  void _evaluateTutorialTrigger() {
    final SettingsProvider? settings = _settingsProvider;
    final AuthProvider? auth = _authProvider;
    final AppUserModel? user = auth?.currentUser;
    final String? uid = user?.uid;

    if (user == null || uid == null || auth == null) {
      _handledSessionKey = null;
      _removeTutorialOverlay();
      _removeGreetingOverlay();
      return;
    }

    if (settings == null) return;

    // 1. Permintaan replay manual (dari Profil, Pengaturan, atau tombol Panduan)
    if (settings.requestReplayTutorial) {
      settings.consumeReplayTutorialRequest(notify: false);
      _startReplayTutorial();
      return;
    }

    // 2. Pengalaman masuk adaptif (1× per sesi uid + sessionEntryNonce)
    if (!settings.isLoaded) return;
    final String sessionKey = '${uid}_${auth.sessionEntryNonce}';
    if (_handledSessionKey == sessionKey) return;
    if (_tutorialOverlayEntry != null ||
        _isTutorialScheduled ||
        _isGreetingScheduled) {
      return;
    }

    final AuthEntryReason reason = auth.entryReason;
    final bool hasSeenTutorial = settings.hasSeenTutorialForUser(uid);

    // Skenario 1 — Akun Baru (freshRegister & belum pernah lihat tutorial):
    // langsung jalankan Tutorial Interaktif Lintas 4 Tab (6 langkah) 1×.
    if (reason == AuthEntryReason.freshRegister &&
        !user.isGuest &&
        !hasSeenTutorial) {
      if (!widget.enableAutoTutorial) return;
      _handledSessionKey = sessionKey;
      _scheduleShowTutorial(uid: uid);
      return;
    }

    // Skenario 2 — Akun Lama Login Ulang (returningLogin):
    // JANGAN tampilkan tutorial otomatis; tampilkan sapaan hangat + tombol Panduan.
    if (reason == AuthEntryReason.returningLogin && !user.isGuest) {
      if (!_shouldShowWelcomeGreeting) return;
      _handledSessionKey = sessionKey;
      _scheduleShowGreeting(
        kind: WelcomeGreetingKind.returningLogin,
        user: user,
      );
      return;
    }

    // Skenario 3 — Aplikasi Baru Dibuka (appLaunch / mode Tamu / sudah lihat tur):
    // tampilkan sapaan ramah sesuai jam lokal.
    if (!_shouldShowWelcomeGreeting) return;
    _handledSessionKey = sessionKey;
    _scheduleShowGreeting(
      kind: WelcomeGreetingKind.appLaunch,
      user: user,
    );
  }

  void _startReplayTutorial() {
    if (!mounted) return;
    final String? uid = _authProvider?.currentUser?.uid;
    _removeGreetingOverlay();
    _removeTutorialOverlay();
    if (_selectedIndex != _homeTabIndex) {
      setState(() => _selectedIndex = _homeTabIndex);
    }
    _homeScreenKey.currentState?.showListViewMode();
    _scheduleShowTutorial(uid: uid);
  }

  void _scheduleShowTutorial({String? uid}) {
    if (_isTutorialScheduled) return;
    _isTutorialScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isTutorialScheduled = false;
      if (!mounted) return;
      _showTutorialOverlay(uid: uid);
    });
  }

  void _showTutorialOverlay({String? uid}) {
    if (!mounted || _tutorialOverlayEntry != null) return;
    _removeGreetingOverlay();

    if (_selectedIndex != _homeTabIndex) {
      setState(() => _selectedIndex = _homeTabIndex);
    }
    _homeScreenKey.currentState?.showListViewMode();

    void finishAndResetHome() {
      final SettingsProvider? settings = _settingsProvider;
      final AuthProvider? auth = _authProvider;
      final String? activeUid = uid ?? auth?.currentUser?.uid;
      if (settings != null && activeUid != null && activeUid.isNotEmpty) {
        if (auth != null) {
          _handledSessionKey = '${activeUid}_${auth.sessionEntryNonce}';
        }
        unawaited(settings.markTutorialSeenForUser(activeUid));
      }
      if (mounted && _selectedIndex != _homeTabIndex) {
        setState(() => _selectedIndex = _homeTabIndex);
      }
    }

    final List<TutorialStepData> steps = buildDefaultAppTutorialSteps(
      searchFilterKey: _searchFilterTutorialKey,
      viewModeToggleKey: _viewModeToggleTutorialKey,
      firstSchoolCardKey: _firstSchoolCardTutorialKey,
      compareTabKey: _compareTabTutorialKey,
      sandboxTabKey: _sandboxTabTutorialKey,
      profileTabKey: _profileTabTutorialKey,
    );

    _tutorialOverlayEntry = insertInteractiveTutorialOverlay(
      context,
      steps: steps,
      onSelectTab: (int tabIndex) {
        if (!mounted) return;
        if (tabIndex == _homeTabIndex) {
          _homeScreenKey.currentState?.showListViewMode();
        }
        _selectTab(tabIndex);
      },
      onComplete: finishAndResetHome,
      onSkip: finishAndResetHome,
      onRemoved: () {
        _tutorialOverlayEntry = null;
      },
    );
  }

  void _scheduleShowGreeting({
    required WelcomeGreetingKind kind,
    required AppUserModel user,
  }) {
    if (_isGreetingScheduled) return;
    _isGreetingScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isGreetingScheduled = false;
      if (!mounted) return;
      if (_tutorialOverlayEntry != null || _isTutorialScheduled) return;
      _removeGreetingOverlay();
      final DateTime now = widget.nowProvider?.call() ?? DateTime.now();
      final WelcomeGreetingContent content = buildWelcomeGreetingContent(
        kind: kind,
        userName: user.nama,
        isGuest: user.isGuest,
        now: now,
      );
      _greetingOverlayEntry = insertWelcomeGreetingOverlay(
        context,
        content: content,
        displayDuration: widget.greetingDisplayDuration,
        onOpenGuide: content.showGuideButton ? _startReplayTutorial : null,
        onRemoved: () {
          _greetingOverlayEntry = null;
        },
      );
    });
  }

  void _removeTutorialOverlay() {
    final OverlayEntry? entry = _tutorialOverlayEntry;
    _tutorialOverlayEntry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }

  void _removeGreetingOverlay() {
    final OverlayEntry? entry = _greetingOverlayEntry;
    _greetingOverlayEntry = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }

  void _selectTab(int index) {
    if (_selectedIndex == index) return;
    setState(() => _selectedIndex = index);
  }

  void _handleStartSandboxSimulation(
    SchoolModel school, {
    String? initialJalur,
    double? initialRapor,
  }) {
    _selectTab(_sandboxTabIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sandboxScreenKey.currentState?.openDraftForm(
        preselectedSchool: school,
        initialJalur: initialJalur,
        initialRapor: initialRapor,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isOnline = context.select<ConnectivityProvider, bool>(
      (ConnectivityProvider provider) => provider.isOnline,
    );
    final int comparedCount = context.select<SchoolProvider, int>(
      (SchoolProvider provider) => provider.comparedCount,
    );
    final int draftCount = context.select<SandboxProvider, int>(
      (SandboxProvider provider) => provider.totalDrafts,
    );
    final int bookmarkCount = context.select<AuthProvider, int>(
      (AuthProvider provider) => provider.isGuest
          ? 0
          : (provider.currentUser?.bookmarks.length ?? 0),
    );

    final List<Widget> pages = <Widget>[
      HomeScreen(
        key: _homeScreenKey,
        searchFilterTutorialKey: _searchFilterTutorialKey,
        viewModeToggleTutorialKey: _viewModeToggleTutorialKey,
        firstSchoolCardTutorialKey: _firstSchoolCardTutorialKey,
        onNavigateToCompare: () => _selectTab(_compareTabIndex),
        onStartSandboxSimulation: (SchoolModel school) =>
            _handleStartSandboxSimulation(school),
      ),
      CompareAdvisorScreen(
        onBackToHome: () => _selectTab(_homeTabIndex),
        onStartSandboxSimulation: _handleStartSandboxSimulation,
      ),
      TrackingSandboxScreen(
        key: _sandboxScreenKey,
        onBackToHome: () => _selectTab(_homeTabIndex),
      ),
      ProfileScreen(
        onBackToHome: () => _selectTab(_homeTabIndex),
        onStartSandboxSimulation: (SchoolModel school) =>
            _handleStartSandboxSimulation(school),
        onReplayTutorial: _startReplayTutorial,
      ),
    ];

    return Scaffold(
      body: Column(
        children: <Widget>[
          const OfflineBanner(),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: !isOnline,
              child: FluidIndexedStack(
                index: _selectedIndex,
                duration: const Duration(milliseconds: 200),
                children: pages,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: <NavigationDestination>[
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            key: _compareTabTutorialKey,
            icon: Badge.count(
              isLabelVisible: comparedCount > 0,
              count: comparedCount,
              backgroundColor: AppTheme.secondaryGreen,
              child: const Icon(Icons.compare_arrows_outlined),
            ),
            selectedIcon: Badge.count(
              isLabelVisible: comparedCount > 0,
              count: comparedCount,
              backgroundColor: AppTheme.secondaryGreen,
              child: const Icon(Icons.compare_arrows_rounded),
            ),
            label: 'Bandingkan',
          ),
          NavigationDestination(
            key: _sandboxTabTutorialKey,
            icon: Badge.count(
              isLabelVisible: draftCount > 0,
              count: draftCount,
              backgroundColor: AppTheme.primaryBlue,
              child: const Icon(Icons.assignment_outlined),
            ),
            selectedIcon: Badge.count(
              isLabelVisible: draftCount > 0,
              count: draftCount,
              backgroundColor: AppTheme.primaryBlue,
              child: const Icon(Icons.assignment_rounded),
            ),
            label: 'Simulasi',
          ),
          NavigationDestination(
            key: _profileTabTutorialKey,
            icon: Badge.count(
              isLabelVisible: bookmarkCount > 0,
              count: bookmarkCount,
              backgroundColor: AppTheme.secondaryGreen,
              child: const Icon(Icons.person_outline_rounded),
            ),
            selectedIcon: Badge.count(
              isLabelVisible: bookmarkCount > 0,
              count: bookmarkCount,
              backgroundColor: AppTheme.secondaryGreen,
              child: const Icon(Icons.person_rounded),
            ),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
