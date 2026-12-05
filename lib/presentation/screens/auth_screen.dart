import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Mode tampilan formulir pada [AuthScreen].
enum _AuthMode { login, register }

/// Halaman autentikasi multi-role (**Masuk**, **Daftar Akun**, dan **Tamu**)
/// dengan desain Material 3 yang bersih, lega, dan terintegrasi dengan
/// [OfflineBanner] serta [showOfflineWarning].
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _accessCodeController = TextEditingController();

  _AuthMode _mode = _AuthMode.login;
  String _selectedRole = AppUserModel.roleOrangTua;
  bool _obscurePassword = true;

  bool get _isRegisterMode => _mode == _AuthMode.register;
  bool get _isAdminSelected => _selectedRole == AppUserModel.roleAdmin;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ConnectivityProvider>().initialize();
    });
  }

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _accessCodeController.dispose();
    super.dispose();
  }

  void _switchMode(_AuthMode newMode) {
    if (_mode == newMode) return;
    context.read<AuthProvider>().clearError();
    setState(() {
      _mode = newMode;
      _formKey.currentState?.reset();
    });
  }

  void _onFieldChanged(String _) {
    final AuthProvider authProvider = context.read<AuthProvider>();
    if (authProvider.errorMessage != null) {
      authProvider.clearError();
    }
  }

  bool _ensureOnline(String actionName) {
    final bool isOnline = context.read<ConnectivityProvider>().isOnline;
    if (!isOnline) {
      showOfflineWarning(context, actionName: actionName);
      return false;
    }
    return true;
  }

  Future<void> _handleSubmit() async {
    final String actionName = _isRegisterMode ? 'Daftar Akun' : 'Masuk';
    if (!_ensureOnline(actionName)) return;

    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool success;
    if (_isRegisterMode) {
      success = await authProvider.register(
        nama: _namaController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        role: _selectedRole,
        accessCode: _isAdminSelected ? _accessCodeController.text.trim() : null,
      );
    } else {
      success = await authProvider.login(
        _emailController.text.trim(),
        _passwordController.text,
      );
    }

    if (!mounted || success) return;
    final String? error = authProvider.errorMessage;
    if (error != null && error.isNotEmpty) {
      final ScaffoldMessengerState? messenger =
          ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppTheme.statusBerisiko,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleGuestLogin() async {
    if (!_ensureOnline('Masuk sebagai Tamu')) return;

    FocusScope.of(context).unfocus();
    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool success = await authProvider.loginAsGuest();
    if (!mounted || success) return;

    final String? error = authProvider.errorMessage;
    if (error != null && error.isNotEmpty) {
      final ScaffoldMessengerState? messenger =
          ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppTheme.statusBerisiko,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  IconData _roleIcon(String role) {
    switch (role) {
      case AppUserModel.roleOrangTua:
        return Icons.family_restroom_rounded;
      case AppUserModel.roleSiswa:
        return Icons.school_outlined;
      case AppUserModel.roleAdmin:
        return Icons.admin_panel_settings_outlined;
      default:
        return Icons.person_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isOnline = context.select<ConnectivityProvider, bool>(
      (ConnectivityProvider provider) => provider.isOnline,
    );
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final bool isLoading = authProvider.isLoading;
    final String? errorMessage = authProvider.errorMessage;

    return Scaffold(
      key: const Key('auth_screen'),
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Column(
        children: <Widget>[
          const OfflineBanner(),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: !isOnline,
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 24,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // 1. Header ringkas berlogo aplikasi
                          const _AuthBrandHeader(),
                          const SizedBox(height: 24),

                          // 2. Kartu utama Masuk / Daftar Akun
                          Card(
                            margin: EdgeInsets.zero,
                            elevation: AppTheme.isDark(context) ? 0 : 0.8,
                            shadowColor: AppTheme.cardShadowColor,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusXl),
                              side: BorderSide(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    // Toggle Masuk / Daftar Akun
                                    _AuthModeToggle(
                                      mode: _mode,
                                      isLoading: isLoading,
                                      onChanged: _switchMode,
                                    ),
                                    const SizedBox(height: 20),

                                    Text(
                                      _isRegisterMode
                                          ? 'Buat Akun Baru'
                                          : 'Selamat Datang Kembali',
                                      style:
                                          theme.textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _isRegisterMode
                                          ? 'Simpan bookmark & simulasi PPDB di Cloud.'
                                          : 'Akses bookmark & draf PPDB Sandbox Anda.',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 16),

                                    // Banner error inline jika ada
                                    if (errorMessage != null &&
                                        errorMessage.isNotEmpty) ...<Widget>[
                                      _AuthErrorBox(message: errorMessage),
                                      const SizedBox(height: 14),
                                    ],

                                    // Nama Lengkap (khusus mode Daftar Akun)
                                    if (_isRegisterMode) ...<Widget>[
                                      TextFormField(
                                        key: const Key('auth_nama_field'),
                                        controller: _namaController,
                                        enabled: !isLoading,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const <String>[
                                          AutofillHints.name,
                                        ],
                                        onChanged: _onFieldChanged,
                                        decoration: const InputDecoration(
                                          labelText: 'Nama Lengkap',
                                          hintText: 'Contoh: Siti Rahmawati',
                                          prefixIcon: Icon(
                                            Icons.person_outline_rounded,
                                            color: AppTheme.primaryBlue,
                                          ),
                                        ),
                                        validator: (String? value) {
                                          if (!_isRegisterMode) return null;
                                          final String trimmed =
                                              value?.trim() ?? '';
                                          if (trimmed.isEmpty) {
                                            return 'Nama lengkap wajib diisi.';
                                          }
                                          if (trimmed.length < 2) {
                                            return 'Nama lengkap minimal 2 karakter.';
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 14),
                                    ],

                                    // Email
                                    TextFormField(
                                      key: const Key('auth_email_field'),
                                      controller: _emailController,
                                      enabled: !isLoading,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const <String>[
                                        AutofillHints.email,
                                      ],
                                      onChanged: _onFieldChanged,
                                      decoration: const InputDecoration(
                                        labelText: 'Email',
                                        hintText: 'nama@email.com',
                                        prefixIcon: Icon(
                                          Icons.email_outlined,
                                          color: AppTheme.primaryBlue,
                                        ),
                                      ),
                                      validator: (String? value) {
                                        final String trimmed =
                                            value?.trim() ?? '';
                                        if (trimmed.isEmpty) {
                                          return 'Email wajib diisi.';
                                        }
                                        final bool isValid = RegExp(
                                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                        ).hasMatch(trimmed);
                                        if (!isValid) {
                                          return 'Format alamat email tidak valid.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 14),

                                    // Password (dengan tombol show/hide)
                                    TextFormField(
                                      key: const Key('auth_password_field'),
                                      controller: _passwordController,
                                      enabled: !isLoading,
                                      obscureText: _obscurePassword,
                                      textInputAction: _isRegisterMode &&
                                              _isAdminSelected
                                          ? TextInputAction.next
                                          : TextInputAction.done,
                                      autofillHints: <String>[
                                        _isRegisterMode
                                            ? AutofillHints.newPassword
                                            : AutofillHints.password,
                                      ],
                                      onChanged: _onFieldChanged,
                                      onFieldSubmitted: (_) {
                                        if (!_isRegisterMode ||
                                            !_isAdminSelected) {
                                          _handleSubmit();
                                        }
                                      },
                                      decoration: InputDecoration(
                                        labelText: 'Password',
                                        hintText: _isRegisterMode
                                            ? 'Minimal 6 karakter'
                                            : 'Masukkan password Anda',
                                        prefixIcon: const Icon(
                                          Icons.lock_outline_rounded,
                                          color: AppTheme.primaryBlue,
                                        ),
                                        suffixIcon: IconButton(
                                          key: const Key(
                                            'auth_password_visibility_button',
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              _obscurePassword =
                                                  !_obscurePassword;
                                            });
                                          },
                                          tooltip: _obscurePassword
                                              ? 'Tampilkan password'
                                              : 'Sembunyikan password',
                                          icon: Icon(
                                            _obscurePassword
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                      validator: (String? value) {
                                        final String text = value ?? '';
                                        if (text.isEmpty) {
                                          return 'Password wajib diisi.';
                                        }
                                        if (_isRegisterMode &&
                                            text.length < 6) {
                                          return 'Password minimal 6 karakter.';
                                        }
                                        return null;
                                      },
                                    ),

                                    // Pilihan peran & kode akses operator (Daftar Akun)
                                    if (_isRegisterMode) ...<Widget>[
                                      const SizedBox(height: 18),
                                      Text(
                                        'Pilih Peran Akun',
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: AppUserModel.registrableRoles
                                            .map((String role) {
                                          final bool isSelected =
                                              _selectedRole == role;
                                          return ChoiceChip(
                                            key: Key('auth_role_chip_$role'),
                                            avatar: Icon(
                                              _roleIcon(role),
                                              size: 16,
                                              color: isSelected
                                                  ? colorScheme.onPrimary
                                                  : colorScheme.primary,
                                            ),
                                            label: Text(
                                              AppUserModel.labelForRole(role),
                                            ),
                                            selected: isSelected,
                                            showCheckmark: false,
                                            materialTapTargetSize:
                                                MaterialTapTargetSize.padded,
                                            backgroundColor:
                                                AppTheme.adaptiveSubtleSurface(
                                              context,
                                            ),
                                            selectedColor: colorScheme.primary,
                                            side: BorderSide(
                                              color: isSelected
                                                  ? colorScheme.primary
                                                  : colorScheme.outline,
                                            ),
                                            labelStyle: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: isSelected
                                                  ? colorScheme.onPrimary
                                                  : colorScheme.onSurface,
                                            ),
                                            onSelected: isLoading
                                                ? null
                                                : (_) {
                                                    authProvider.clearError();
                                                    setState(() {
                                                      _selectedRole = role;
                                                    });
                                                  },
                                          );
                                        }).toList(),
                                      ),
                                      if (_isAdminSelected) ...<Widget>[
                                        const SizedBox(height: 14),
                                        TextFormField(
                                          key: const Key(
                                            'auth_access_code_field',
                                          ),
                                          controller: _accessCodeController,
                                          enabled: !isLoading,
                                          textCapitalization:
                                              TextCapitalization.characters,
                                          textInputAction: TextInputAction.done,
                                          onChanged: _onFieldChanged,
                                          onFieldSubmitted: (_) =>
                                              _handleSubmit(),
                                          decoration: const InputDecoration(
                                            labelText: 'Kode Akses Operator',
                                            hintText: 'Masukkan kode operator',
                                            helperText:
                                                'Kode demo operator: ${AuthService.operatorAccessCode}',
                                            prefixIcon: Icon(
                                              Icons.vpn_key_outlined,
                                              color: AppTheme.statusWaspada,
                                            ),
                                          ),
                                          validator: (String? value) {
                                            if (!_isRegisterMode ||
                                                !_isAdminSelected) {
                                              return null;
                                            }
                                            final String trimmed =
                                                value?.trim() ?? '';
                                            if (trimmed.isEmpty) {
                                              return 'Kode akses operator wajib diisi.';
                                            }
                                            if (trimmed !=
                                                AuthService
                                                    .operatorAccessCode) {
                                              return 'Kode akses operator tidak valid.';
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                    ],

                                    const SizedBox(height: 22),

                                    // Tombol Utama Masuk / Daftar Akun
                                    FilledButton(
                                      key: const Key('auth_submit_button'),
                                      onPressed:
                                          isLoading ? null : _handleSubmit,
                                      style: FilledButton.styleFrom(
                                        minimumSize:
                                            const Size.fromHeight(52),
                                      ),
                                      child: isLoading
                                          ? SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.2,
                                                color: colorScheme.onPrimary,
                                              ),
                                            )
                                          : Text(
                                              _isRegisterMode
                                                  ? 'Daftar Akun'
                                                  : 'Masuk',
                                            ),
                                    ),

                                    const SizedBox(height: 18),

                                    // Pembatas "atau"
                                    Row(
                                      children: <Widget>[
                                        const Expanded(child: Divider()),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Text(
                                            'atau',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: AppTheme.textSecondary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        const Expanded(child: Divider()),
                                      ],
                                    ),
                                    const SizedBox(height: 16),

                                    // Tombol Sekunder Masuk sebagai Tamu
                                    OutlinedButton.icon(
                                      key: const Key('auth_guest_button'),
                                      onPressed:
                                          isLoading ? null : _handleGuestLogin,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            AppTheme.adaptivePrimaryText(
                                          context,
                                        ),
                                        side: BorderSide(
                                          color: colorScheme.outline,
                                          width: 1.25,
                                        ),
                                        minimumSize:
                                            const Size.fromHeight(50),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 12,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.explore_outlined,
                                        size: 19,
                                      ),
                                      label: const Text(
                                        'Masuk sebagai Tamu (Tanpa Daftar)',
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Mode Tamu: jelajah & komparasi • Akun: bookmark & Sandbox',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: AppTheme.textHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthBrandHeader extends StatelessWidget {
  const _AuthBrandHeader();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Column(
      children: <Widget>[
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                AppTheme.primaryBlue,
                AppTheme.secondaryGreen,
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x240B6E8F),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(
            Icons.school_rounded,
            size: 36,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Ayo Sekolah',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: AppTheme.adaptivePrimaryText(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Direktori & Simulasi PPDB Provinsi Lampung',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _AuthModeToggle extends StatelessWidget {
  const _AuthModeToggle({
    required this.mode,
    required this.isLoading,
    required this.onChanged,
  });

  final _AuthMode mode;
  final bool isLoading;
  final ValueChanged<_AuthMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.adaptiveElevated(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SegmentTabButton(
              key: const Key('auth_mode_login_tab'),
              label: 'Masuk',
              isSelected: mode == _AuthMode.login,
              onTap: isLoading ? null : () => onChanged(_AuthMode.login),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentTabButton(
              key: const Key('auth_mode_register_tab'),
              label: 'Daftar Akun',
              isSelected: mode == _AuthMode.register,
              onTap: isLoading ? null : () => onChanged(_AuthMode.register),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentTabButton extends StatelessWidget {
  const _SegmentTabButton({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: isSelected ? colorScheme.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppTheme.minTouchTargetSize,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected
                  ? colorScheme.onPrimary
                  : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthErrorBox extends StatelessWidget {
  const _AuthErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final Color errorColor = AppTheme.adaptiveError(context);
    return Container(
      key: const Key('auth_error_box'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.adaptiveErrorBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: errorColor.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: errorColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: errorColor,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
