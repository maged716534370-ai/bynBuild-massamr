import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/l10n/app_strings.dart';
import '../core/theme/asm_theme.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';

class AsmController extends ChangeNotifier {
  final AsmDatabase _db = AsmDatabase.instance;

  bool isInitialized = false;
  bool isAr = true;
  ThemeMode themeMode = ThemeMode.light;
  AsmThemePreset themePreset = AsmThemePreset.purple;
  double fontScale = 1.0;
  double cornerRadius = 14.0;
  bool compactDensity = false;
  bool forceDesktopMode = false;
  bool hideBalances = false;
  bool preventNegativeStock = true;
  bool enableVibrate = true;
  double defaultTaxRate = 0.0;

  // Security & Lock
  String pinHash = '';
  bool isLocked = false;
  int failedPinAttempts = 0;
  DateTime? lockoutUntil;

  // Active Context
  List<CompanyModel> companies = [];
  List<BranchModel> branches = [];
  List<UserModel> users = [];
  List<CurrencyModel> currencies = [];
  List<ModuleConfigModel> modules = [];
  int activeCompanyId = 1;
  int activeBranchId = 1;
  int activeUserId = 1;
  String activeCurrency = 'YER';

  // Dashboard live data
  DashboardSummary summary = DashboardSummary.empty;
  int pendingSyncCount = 0;

  // Offline 5-second rule
  bool _isConnected = true;
  bool showOfflineBanner = false;
  Timer? _offlineTimer;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  AppStrings get s => AppStrings(isAr);

  CompanyModel? get activeCompany => companies.isEmpty
      ? null
      : companies.firstWhere((c) => c.id == activeCompanyId, orElse: () => companies.first);

  BranchModel? get activeBranch => branches.isEmpty
      ? null
      : branches.firstWhere((b) => b.id == activeBranchId, orElse: () => branches.first);

  UserModel? get activeUser => users.isEmpty
      ? null
      : users.firstWhere((u) => u.id == activeUserId, orElse: () => users.first);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    isAr = prefs.getBool('asm_is_ar') ?? true;
    final tm = prefs.getString('asm_theme_mode') ?? 'light';
    themeMode = tm == 'dark'
        ? ThemeMode.dark
        : tm == 'system'
            ? ThemeMode.system
            : ThemeMode.light;
    final presetIdx = prefs.getInt('asm_theme_preset') ?? 0;
    themePreset = AsmThemePreset.values[presetIdx.clamp(0, AsmThemePreset.values.length - 1)];
    fontScale = prefs.getDouble('asm_font_scale') ?? 1.0;
    cornerRadius = prefs.getDouble('asm_corner_radius') ?? 14.0;
    compactDensity = prefs.getBool('asm_compact') ?? false;
    forceDesktopMode = prefs.getBool('asm_desktop') ?? false;
    hideBalances = prefs.getBool('asm_hide_balances') ?? false;
    preventNegativeStock = prefs.getBool('asm_prevent_neg_stock') ?? true;
    defaultTaxRate = prefs.getDouble('asm_tax_rate') ?? 0.0;
    activeCompanyId = prefs.getInt('asm_company_id') ?? 1;
    activeBranchId = prefs.getInt('asm_branch_id') ?? 1;
    activeUserId = prefs.getInt('asm_user_id') ?? 1;
    activeCurrency = prefs.getString('asm_currency') ?? 'YER';
    pinHash = prefs.getString('asm_pin_hash') ?? '';
    isLocked = pinHash.isNotEmpty;

    await reloadAll();
    _initConnectivity();
    isInitialized = true;
    notifyListeners();
  }

  void _initConnectivity() {
    final conn = Connectivity();
    conn.checkConnectivity().then(_handleConn);
    _connSub = conn.onConnectivityChanged.listen(_handleConn);
  }

  void _handleConn(List<ConnectivityResult> results) {
    final connected = results.isNotEmpty && !results.every((r) => r == ConnectivityResult.none);
    if (connected == _isConnected) return;
    _isConnected = connected;

    if (!connected) {
      _offlineTimer?.cancel();
      _offlineTimer = Timer(const Duration(seconds: 5), () {
        if (!_isConnected) {
          showOfflineBanner = true;
          notifyListeners();
        }
      });
    } else {
      _offlineTimer?.cancel();
      showOfflineBanner = false;
      processSyncQueue();
      notifyListeners();
    }
  }

  Future<void> processSyncQueue() async {
    try {
      final d = await _db.db;
      final pending = await d.query('sync_queue', where: "status = 'pending'");
      if (pending.isNotEmpty && _isConnected) {
        await d.update(
          'sync_queue',
          {'status': 'synced'},
          where: "status = 'pending'",
        );
      }
      final cntRes = await d.rawQuery("SELECT COUNT(*) AS c FROM sync_queue WHERE status = 'pending'");
      pendingSyncCount = ((cntRes.first['c'] as num?) ?? 0).toInt();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> reloadAll() async {
    final d = await _db.db;
    final compRows = await d.query('companies', orderBy: 'id ASC');
    companies = compRows.map(CompanyModel.fromMap).toList();
    if (companies.isNotEmpty && !companies.any((c) => c.id == activeCompanyId)) {
      activeCompanyId = companies.first.id;
    }

    final brRows = await d.query('branches', where: 'company_id = ? AND is_active = 1', whereArgs: [activeCompanyId]);
    branches = brRows.map(BranchModel.fromMap).toList();
    if (branches.isNotEmpty && !branches.any((b) => b.id == activeBranchId)) {
      activeBranchId = branches.first.id;
    }

    final uRows = await d.query('users', where: 'company_id = ? AND is_active = 1', whereArgs: [activeCompanyId]);
    users = uRows.map(UserModel.fromMap).toList();
    if (users.isNotEmpty && !users.any((u) => u.id == activeUserId)) {
      activeUserId = users.first.id;
    }

    final cRows = await d.query('currencies', where: 'is_active = 1');
    currencies = cRows.map(CurrencyModel.fromMap).toList();

    final mRows = await d.query('modules_registry', orderBy: 'sort_order ASC');
    modules = mRows.map(ModuleConfigModel.fromMap).toList();

    summary = await _db.getDashboardSummary(activeCompanyId);
    final cntRes = await d.rawQuery("SELECT COUNT(*) AS c FROM sync_queue WHERE status = 'pending'");
    pendingSyncCount = ((cntRes.first['c'] as num?) ?? 0).toInt();
    notifyListeners();
  }

  bool isModuleEnabled(String key) {
    final m = modules.where((e) => e.moduleKey == key);
    if (m.isEmpty) return true;
    return m.first.isEnabled && m.first.isImplemented;
  }

  bool hasRoleAccess(String moduleKey) {
    final role = activeUser?.role ?? UserRole.owner;
    if (role == UserRole.owner || role == UserRole.manager) return true;
    switch (role) {
      case UserRole.accountant:
        return ['dashboard', 'accounting', 'cash_banks', 'debts', 'currencies', 'expenses', 'reports', 'asm_ai', 'customers', 'suppliers'].contains(moduleKey);
      case UserRole.sales:
        return ['dashboard', 'pos', 'customers', 'debts', 'crm', 'whatsapp'].contains(moduleKey);
      case UserRole.warehouse:
        return ['dashboard', 'inventory', 'purchases', 'manufacturing'].contains(moduleKey);
      case UserRole.developer:
        return ['dashboard', 'system_doctor', 'reports'].contains(moduleKey);
      default:
        return true;
    }
  }

  Future<void> setLanguage(bool ar) async {
    isAr = ar;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('asm_is_ar', ar);
    notifyListeners();
  }

  Future<void> setTheme({ThemeMode? mode, AsmThemePreset? preset}) async {
    final prefs = await SharedPreferences.getInstance();
    if (mode != null) {
      themeMode = mode;
      await prefs.setString('asm_theme_mode', mode == ThemeMode.dark ? 'dark' : mode == ThemeMode.system ? 'system' : 'light');
    }
    if (preset != null) {
      themePreset = preset;
      await prefs.setInt('asm_theme_preset', preset.index);
    }
    notifyListeners();
  }

  Future<void> setUiPrefs({
    double? font,
    double? radius,
    bool? compact,
    bool? desktop,
    bool? hideBal,
    bool? negStock,
    double? tax,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (font != null) {
      fontScale = font;
      await prefs.setDouble('asm_font_scale', font);
    }
    if (radius != null) {
      cornerRadius = radius;
      await prefs.setDouble('asm_corner_radius', radius);
    }
    if (compact != null) {
      compactDensity = compact;
      await prefs.setBool('asm_compact', compact);
    }
    if (desktop != null) {
      forceDesktopMode = desktop;
      await prefs.setBool('asm_desktop', desktop);
    }
    if (hideBal != null) {
      hideBalances = hideBal;
      await prefs.setBool('asm_hide_balances', hideBal);
    }
    if (negStock != null) {
      preventNegativeStock = negStock;
      await prefs.setBool('asm_prevent_neg_stock', negStock);
    }
    if (tax != null) {
      defaultTaxRate = tax;
      await prefs.setDouble('asm_tax_rate', tax);
    }
    notifyListeners();
  }

  Future<void> switchContext({int? companyId, int? branchId, int? userId, String? currency}) async {
    final prefs = await SharedPreferences.getInstance();
    if (companyId != null) {
      activeCompanyId = companyId;
      await prefs.setInt('asm_company_id', companyId);
    }
    if (branchId != null) {
      activeBranchId = branchId;
      await prefs.setInt('asm_branch_id', branchId);
    }
    if (userId != null) {
      activeUserId = userId;
      await prefs.setInt('asm_user_id', userId);
    }
    if (currency != null) {
      activeCurrency = currency;
      await prefs.setString('asm_currency', currency);
    }
    await reloadAll();
  }

  Future<void> setPin(String newPin) async {
    final prefs = await SharedPreferences.getInstance();
    pinHash = newPin.isEmpty ? '' : AsmDatabase.hashPin(newPin);
    await prefs.setString('asm_pin_hash', pinHash);
    isLocked = false;
    failedPinAttempts = 0;
    notifyListeners();
  }

  bool verifyPin(String input) {
    if (lockoutUntil != null && DateTime.now().isBefore(lockoutUntil!)) {
      return false;
    }
    if (AsmDatabase.hashPin(input) == pinHash) {
      isLocked = false;
      failedPinAttempts = 0;
      lockoutUntil = null;
      notifyListeners();
      return true;
    } else {
      failedPinAttempts++;
      if (failedPinAttempts >= 5) {
        lockoutUntil = DateTime.now().add(const Duration(seconds: 30));
      }
      notifyListeners();
      return false;
    }
  }

  void lockApp() {
    if (pinHash.isNotEmpty) {
      isLocked = true;
      notifyListeners();
    }
  }

  Future<void> toggleModule(String key, {bool? enabled, bool? pinned}) async {
    final d = await _db.db;
    final updates = <String, Object?>{};
    if (enabled != null) updates['is_enabled'] = enabled ? 1 : 0;
    if (pinned != null) updates['is_pinned'] = pinned ? 1 : 0;
    if (updates.isNotEmpty) {
      await d.update('modules_registry', updates, where: 'module_key = ?', whereArgs: [key]);
      await reloadAll();
    }
  }

  @override
  void dispose() {
    _offlineTimer?.cancel();
    _connSub?.cancel();
    super.dispose();
  }
}
