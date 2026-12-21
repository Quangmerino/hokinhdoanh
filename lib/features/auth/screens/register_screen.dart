import 'dart:async';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../../../core/controllers/business_controller.dart';
import '../../../core/utils/validators.dart';

class RegisterScreen extends StatefulWidget {
  final BusinessController controller;

  const RegisterScreen({super.key, required this.controller});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _fullNameCtrl = TextEditingController();
  final TextEditingController _storeNameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmPassCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();

  int _step = 1; // 1 = Nhập thông tin, 2 = Nhập mã OTP Email
  bool _obscurePassword = true;
  bool _obscureConfirmPass = true;
  bool _agreedToTerms = true;
  bool _isLoading = false;

  int _countdownSeconds = 60;
  Timer? _countdownTimer;
  String? _destinationEmail;
  String? _simulatedOtp;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _fullNameCtrl.dispose();
    _storeNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPassCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _countdownSeconds = 60;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdownSeconds > 0) {
        setState(() => _countdownSeconds--);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _handleSendRegisterOtp() async {
    if (_isLoading) return;
    if (_step == 1) {
      if (!_formKey.currentState!.validate()) return;
      if (!_agreedToTerms) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng đồng ý với Điều khoản sử dụng trước khi đăng ký!'),
            backgroundColor: Colors.orange,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    }

    setState(() => _isLoading = true);
    final res = await widget.controller.sendRegisterOtp(
      email: _emailCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res['success'] == true) {
      final rawOtp = res['otp'] as String?;
      setState(() {
        _destinationEmail = (res['destination'] as String?) ?? _emailCtrl.text.trim();
        _simulatedOtp = (rawOtp != null && rawOtp.isNotEmpty) ? rawOtp : null;
        _step = 2;
      });
      _startCountdown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (res['message'] as String?)?.isNotEmpty == true
                ? res['message'] as String
                : 'Mã OTP 6 chữ số đã được gửi tới Email của bạn!',
          ),
          backgroundColor: const Color(0xFF0F766E),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((res['error'] as String?) ?? 'Không thể gửi mã xác thực qua Email!'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleCompleteRegister() async {
    if (_isLoading) return;
    final code = _otpCtrl.text.trim();
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập đủ mã xác thực gồm 6 chữ số!'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final error = await widget.controller.registerUser(
      fullName: _fullNameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
      storeName: _storeNameCtrl.text.trim(),
      otpCode: code,
      recoveryChannel: 'email',
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error == null) {
      _countdownTimer?.cancel();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🎉 Chào mừng ${_fullNameCtrl.text.trim()}! Đăng ký tài khoản thành công.'),
          backgroundColor: const Color(0xFF0F766E),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(_step == 1 ? 'Đăng Ký Tài Khoản' : 'Xác Thực Email'),
        leading: _step == 2
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: _isLoading ? null : () => setState(() => _step = 1),
              )
            : null,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: _step == 1 ? _buildStep1Form(isDark) : _buildStep2Otp(isDark),
        ),
      ),
    );
  }

  Widget _buildStep1Form(bool isDark) {
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE0F2F1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.storefront_outlined,
                size: 40,
                color: Color(0xFF0F766E),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'Tạo Tài Khoản Hộ Kinh Doanh',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'Mã xác thực 6 số sẽ được gửi qua Email để bảo vệ tài khoản của bạn',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : Colors.black54),
            ),
          ),
          const SizedBox(height: 24),

          TextFormField(
            controller: _fullNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Họ và tên chủ hộ kinh doanh *',
              hintText: 'VD: Nguyễn Minh Quang',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (v) => Validators.required(v, 'Vui lòng nhập họ và tên'),
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _storeNameCtrl,
            decoration: const InputDecoration(
              labelText: 'Tên Cửa Hàng / Hộ Kinh Doanh *',
              hintText: 'VD: Cửa Hàng Tạp Hóa Minh Quang',
              prefixIcon: Icon(Icons.store),
            ),
            validator: (v) => Validators.required(v, 'Vui lòng nhập tên cửa hàng'),
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Số điện thoại đăng nhập *',
              hintText: 'VD: 0987654321',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: Validators.requiredPhone,
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Hộp thư Gmail / Email nhận mã xác thực *',
              hintText: 'VD: quangmerino@gmail.com',
              prefixIcon: Icon(Icons.email_outlined),
              helperText: 'Dùng để nhận mã OTP khi đăng ký & lấy lại mật khẩu',
            ),
            validator: Validators.requiredEmail,
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Mật khẩu bảo vệ *',
              hintText: 'Tối thiểu 6 ký tự',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: Validators.password,
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _confirmPassCtrl,
            obscureText: _obscureConfirmPass,
            decoration: InputDecoration(
              labelText: 'Xác nhận lại mật khẩu *',
              prefixIcon: const Icon(Icons.lock_reset),
              suffixIcon: IconButton(
                icon: Icon(_obscureConfirmPass ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _obscureConfirmPass = !_obscureConfirmPass),
              ),
            ),
            validator: (v) => Validators.confirmPassword(v, _passwordCtrl.text),
          ),
          const SizedBox(height: 14),

          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _agreedToTerms,
            onChanged: (v) => setState(() => _agreedToTerms = v ?? false),
            title: const Text(
              'Tôi đồng ý với Điều khoản sử dụng và Chính sách bảo mật dữ liệu của ứng dụng.',
              style: TextStyle(fontSize: 12),
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _isLoading ? null : _handleSendRegisterOtp,
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.mark_email_read_outlined),
              label: Text(_isLoading ? 'Đang gửi mã OTP...' : 'Tiếp Tục & Gửi Mã Qua Email'),
            ),
          ),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Đã có tài khoản? ', style: TextStyle(fontSize: 13)),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đăng nhập ngay', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Otp(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (kDebugMode && _simulatedOtp != null && _simulatedOtp!.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: isDark ? Colors.amber.shade900.withValues(alpha: 0.3) : Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isDark ? Colors.amber.shade700 : Colors.amber.shade400),
            ),
            child: Row(
              children: [
                const Icon(Icons.mark_email_unread_outlined, color: Colors.amber, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '🔔 [Chế độ Debug] Mã OTP: $_simulatedOtp',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _otpCtrl.text = _simulatedOtp ?? ''),
                  child: const Text('Điền nhanh'),
                ),
              ],
            ),
          ),

        Center(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE0F2F1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              size: 40,
              color: Color(0xFF0F766E),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Center(
          child: Text(
            'Nhập Mã Xác Thực Email',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Mã OTP gồm 6 chữ số đã được gửi tới hộp thư:\n${_destinationEmail ?? _emailCtrl.text.trim()}\n(Kiểm tra cả mục Thư rác / Spam nếu chưa thấy)',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : Colors.black54, height: 1.4),
        ),
        const SizedBox(height: 20),

        TextFormField(
          controller: _otpCtrl,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 8),
          decoration: const InputDecoration(
            hintText: '------',
            counterText: '',
            prefixIcon: Icon(Icons.key_outlined),
          ),
        ),
        const SizedBox(height: 12),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Chưa nhận được mã? ', style: TextStyle(fontSize: 13)),
            if (_countdownSeconds > 0)
              Text(
                'Gửi lại sau ${_countdownSeconds}s',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
              )
            else
              TextButton(
                onPressed: _isLoading ? null : _handleSendRegisterOtp,
                child: const Text('Gửi lại mã', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
          ],
        ),
        const SizedBox(height: 16),

        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: _isLoading ? null : _handleCompleteRegister,
            icon: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.verified_user_outlined),
            label: Text(_isLoading ? 'Đang tạo tài khoản...' : 'Xác Nhận & Hoàn Tất Đăng Ký'),
          ),
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: _isLoading ? null : () => setState(() => _step = 1),
          icon: const Icon(Icons.edit_outlined, size: 17),
          label: const Text('Quay lại sửa thông tin / Email'),
        ),
      ],
    );
  }
}
