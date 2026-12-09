class PhoneSignupSession {
  PhoneSignupSession._();

  static String? _selectedRole;

  static String? get selectedRole => _selectedRole;

  static void start(String? role) {
    _selectedRole = role == 'customer' || role == 'vendor' ? role : null;
  }

  static void clear() {
    _selectedRole = null;
  }
}
