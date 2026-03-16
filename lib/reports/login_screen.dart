import 'package:flutter/material.dart';
import '../app/app_shell.dart';
import '../services/workspace_service.dart';
import '../services/admin_service.dart';
import '../auth/create_admin/create_admin_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  bool _adminExists = false, _isLoading = true;
  final _userUser = TextEditingController();
  final _userPass = TextEditingController();
  final _adminUser = TextEditingController();
  final _adminPass = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    AdminService.adminExists().then(
      (e) => setState(() {
        _adminExists = e;
        _isLoading = false;
      }),
    );
  }

  @override
  void dispose() {
    _tab.dispose();
    _userUser.dispose();
    _userPass.dispose();
    _adminUser.dispose();
    _adminPass.dispose();
    super.dispose();
  }

  Future<void> _login(bool admin) async {
    final user = (admin ? _adminUser : _userUser).text.trim();
    final pass = (admin ? _adminPass : _userPass).text.trim();

    if (user.isEmpty || pass.isEmpty) {
      _msg('Please enter username and password');
      return;
    }

    // Validate credentials - both Admin and User login use the same validation
    final isValid = await AdminService.validateAdmin(user, pass);

    if (!isValid) {
      _msg('Invalid username or password');
      return;
    }

    await WorkspaceService.loadProjects();
    _msg('Logging in...');
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const AppShell()));
  }

  void _msg(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _createAdmin() async {
    if (await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => const CreateAdminScreen()),
        ) ==
        true) {
      setState(() => _adminExists = true);
      _msg('Admin created!');
    }
  }

  Future<void> _resetAdmin() async {
    if (await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Reset Admin'),
            content: const Text('Delete existing admin user?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ==
        true) {
      await AdminService.deleteAdmin();
      setState(() => _adminExists = false);
      _msg('Admin deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF4F6FA), Color(0xFFE8EDF3), Color(0xFFDDE4EC)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: _card(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card() => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.08),
          blurRadius: 30,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _LoginHeader(),
        const SizedBox(height: 32),
        _tabs(),
        const SizedBox(height: 24),
        SizedBox(
          height: 260,
          child: TabBarView(
            controller: _tab,
            children: [_form(false), _form(true)],
          ),
        ),
      ],
    ),
  );

  Widget _tabs() => Container(
    decoration: BoxDecoration(
      color: const Color(0xFFF4F6FA),
      borderRadius: BorderRadius.circular(12),
    ),
    padding: const EdgeInsets.all(4),
    child: TabBar(
      controller: _tab,
      indicator: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      labelColor: const Color(0xFF0A1D37),
      unselectedLabelColor: Colors.grey,
      labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      unselectedLabelStyle: const TextStyle(
        fontWeight: FontWeight.w500,
        fontSize: 14,
      ),
      tabs: const [
        Tab(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person_outline, size: 18),
              SizedBox(width: 8),
              Text('User Login'),
            ],
          ),
        ),
        Tab(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.admin_panel_settings_outlined, size: 18),
              SizedBox(width: 8),
              Text('Admin Login'),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _form(bool admin) => SingleChildScrollView(
    child: Column(
      children: [
        if (admin && !_adminExists) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.orange, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No admin user found. Create one to continue.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.orange,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _btn(
            'Create Admin User',
            _createAdmin,
            icon: Icons.person_add,
            secondary: true,
          ),
        ] else ...[
          _field(
            admin ? _adminUser : _userUser,
            'Username',
            Icons.person_outline,
          ),
          const SizedBox(height: 16),
          _field(
            admin ? _adminPass : _userPass,
            'Password',
            Icons.lock_outline,
            pwd: true,
          ),
          if (admin) ...[
            const SizedBox(height: 16),
            TextButton(
              onPressed: _resetAdmin,
              child: const Text(
                'Reset Admin',
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ),
          ],
          const SizedBox(height: 8),
          _btn('Login as ${admin ? 'Admin' : 'User'}', () => _login(admin)),
        ],
      ],
    ),
  );

  Widget _field(
    TextEditingController c,
    String h,
    IconData i, {
    bool pwd = false,
  }) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
    ),
    child: TextFormField(
      controller: c,
      obscureText: pwd,
      style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
      decoration: InputDecoration(
        hintText: h,
        hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
        prefixIcon: Icon(i, color: const Color(0xFF64748B), size: 20),
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    ),
  );

  Widget _btn(
    String t,
    VoidCallback f, {
    IconData? icon,
    bool secondary = false,
  }) => Container(
    width: double.infinity,
    height: 50,
    decoration: BoxDecoration(
      gradient: secondary
          ? const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)])
          : const LinearGradient(
              colors: [Color(0xFF0A1D37), Color(0xFF1C3F60), Color(0xFF2D5A87)],
            ),
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: (secondary ? const Color(0xFF10B981) : const Color(0xFF0A1D37))
              .withOpacity(0.3),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: ElevatedButton(
      onPressed: f,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
          ],
          Text(
            t,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    ),
  );
}

class _LoginHeader extends StatelessWidget {
  const _LoginHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 140,
          height: 100,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          "Bob's Auto Suite",
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0A1D37),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Auto Suite – Smart Automation IDE',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
