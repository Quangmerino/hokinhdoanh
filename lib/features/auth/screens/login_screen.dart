import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../support/support_and_guide_sheet.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  final BusinessController controller;

  const LoginScreen({super.key, required this.controller});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _identifierCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final savedId = widget.controller.lastLoginIdentifier;
    if (savedId != null && savedId.isNotEmpty) {
      _identifierCtrl.text = savedId;
    }
    _rememberMe = widget.controller.rememberMePreference;
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    widget.controller.clearSessionNotice();
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final error = await widget.controller.loginUser(
      identifier: _identifierCtrl.text.trim(),
      password: _passwordCtrl.text,
      rememberMe: _rememberMe,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _error = error;
    });

    if (error == null) {
      TextInput.finishAutofillContext(shouldSave: _rememberMe);
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    final dark = theme.brightness == Brightness.dark;
    final ctrl = widget.controller;
    final failure = _error ?? ctrl.sessionNotice;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const [Color(0xFF0B1117), Color(0xFF0F1D26), Color(0xFF0B1117)]
                : const [Color(0xFFF0FDFA), Color(0xFFF4F6F9), Color(0xFFEFF6FF)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Clean minimal top utility bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    _BrandLogo(colors: colors, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Sổ Tay Hộ Kinh Doanh',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Cài ứng dụng',
                      icon: const Icon(Icons.install_mobile_rounded, size: 20),
                      onPressed: () =>
                          showSupportAndGuideSheet(context, ctrl, initialTab: 2),
                    ),
                    const SizedBox(width: 6),
                    PopupMenuButton<ThemeMode>(
                      tooltip: 'Đổi giao diện',
                      initialValue: ctrl.themeMode,
                      onSelected: ctrl.setThemeMode,
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: semantic.cardBorder),
                        ),
                        child: Icon(
                          dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          size: 19,
                        ),
                      ),
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: ThemeMode.system,
                          child: Text('Theo hệ thống'),
                        ),
                        PopupMenuItem(
                          value: ThemeMode.light,
                          child: Text('Giao diện sáng'),
                        ),
                        PopupMenuItem(
                          value: ThemeMode.dark,
                          child: Text('Giao diện tối'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 900;
                    final form = Padding(
                      padding: EdgeInsets.all(wide ? 40 : 24),
                      child: AutofillGroup(
                        onDisposeAction: AutofillContextAction.cancel,
                        child: Form(
                          key: _formKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!wide) ...[
                                Row(
                                  children: [
                                    _BrandLogo(colors: colors, size: 48),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Semantics(
                                            header: true,
                                            child: Text(
                                              'Chào mừng trở lại',
                                              style: theme
                                                  .textTheme.headlineSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Đăng nhập bằng SĐT hoặc email',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                              ] else ...[
                                Semantics(
                                  header: true,
                                  child: Text(
                                    'Đăng nhập',
                                    style: theme.textTheme.headlineMedium
                                        ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Dùng số điện thoại hoặc email của cửa hàng.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 26),
                              ],
                              TextFormField(
                                controller: _identifierCtrl,
                                enabled: !_isLoading,
                                autofillHints: const [AutofillHints.username],
                                textInputAction: TextInputAction.next,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                  labelText: 'Số điện thoại hoặc email',
                                  prefixIcon: Icon(Icons.person_outline_rounded),
                                ),
                                validator: (value) => Validators.required(
                                  value,
                                  'Vui lòng nhập số điện thoại hoặc email',
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordCtrl,
                                enabled: !_isLoading,
                                autofillHints: const [AutofillHints.password],
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _handleLogin(),
                                obscureText: _obscurePassword,
                                decoration: InputDecoration(
                                  labelText: 'Mật khẩu',
                                  prefixIcon:
                                      const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Hiện mật khẩu'
                                        : 'Ẩn mật khẩu',
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                                  ),
                                ),
                                validator: (value) => Validators.required(
                                  value,
                                  'Vui lòng nhập mật khẩu',
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: semantic.subtleSurface,
                                  borderRadius: BorderRadius.circular(14),
                                  border:
                                      Border.all(color: semantic.cardBorder),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: _isLoading
                                            ? null
                                            : () => setState(
                                                  () => _rememberMe =
                                                      !_rememberMe,
                                                ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                _rememberMe
                                                    ? Icons
                                                        .check_circle_rounded
                                                    : Icons
                                                        .radio_button_unchecked_rounded,
                                                size: 20,
                                                color: _rememberMe
                                                    ? colors.primary
                                                    : colors.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Semantics(
                                                  checked: _rememberMe,
                                                  child: Text(
                                                    'Giữ đăng nhập',
                                                    style: theme
                                                        .textTheme.bodyMedium
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _isLoading
                                          ? null
                                          : () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      ForgotPasswordScreen(
                                                    controller: ctrl,
                                                    initialIdentifier:
                                                        _identifierCtrl.text
                                                            .trim(),
                                                  ),
                                                ),
                                              ),
                                      child: const Text('Quên mật khẩu?'),
                                    ),
                                  ],
                                ),
                              ),
                              if (failure != null) ...[
                                const SizedBox(height: 12),
                                Semantics(
                                  liveRegion: true,
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: colors.errorContainer,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.error_outline_rounded,
                                          size: 20,
                                          color: colors.onErrorContainer,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            failure,
                                            style: TextStyle(
                                              color: colors.onErrorContainer,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: _isLoading ? null : _handleLogin,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 52),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text('Đăng nhập'),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _isLoading
                                    ? null
                                    : () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => RegisterScreen(
                                              controller: ctrl,
                                            ),
                                          ),
                                        ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 50),
                                ),
                                child: const Text('Tạo tài khoản mới'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );

                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        child: ConstrainedBox(
                          constraints:
                              BoxConstraints(maxWidth: wide ? 920 : 460),
                          child: Card(
                            elevation: dark ? 0 : 4,
                            shadowColor: Colors.black.withValues(alpha: 0.08),
                            clipBehavior: Clip.antiAlias,
                            child: wide
                                ? IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: _LoginBrand(colors: colors),
                                        ),
                                        Expanded(child: form),
                                      ],
                                    ),
                                  )
                                : form,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  final ColorScheme colors;
  final double size;

  const _BrandLogo({required this.colors, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D9488), Color(0xFF0F766E)],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D9488).withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        Icons.storefront_rounded,
        color: Colors.white,
        size: size * 0.54,
      ),
    );
  }
}

class _LoginBrand extends StatelessWidget {
  final ColorScheme colors;

  const _LoginBrand({required this.colors});

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(36),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F766E), Color(0xFF115E59), Color(0xFF0F172A)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Quản lý cửa hàng\nnhanh gọn mỗi ngày',
            style: type.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Tất cả đơn bán, tồn kho, công nợ và thu chi trong một màn hình trực quan.',
            style: type.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 28),
          for (final (icon, label, desc) in const [
            (
              Icons.point_of_sale_rounded,
              'Bán hàng & quét mã nhanh',
              'Lên đơn 3 giây, tự tính tiền thừa và ghi nợ'
            ),
            (
              Icons.inventory_2_rounded,
              'Cảnh báo tồn kho & hạn dùng',
              'Nhắc nhập hàng kịp thời, không lo hết hàng'
            ),
            (
              Icons.account_balance_wallet_rounded,
              'Sổ nợ hộ dân & VietQR',
              'Nhắc nợ nhanh qua Zalo, đối soát rõ ràng'
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2DD4BF).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icon,
                        size: 20,
                        color: const Color(0xFF99F6E4),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: type.bodyMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            desc,
                            style: type.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
