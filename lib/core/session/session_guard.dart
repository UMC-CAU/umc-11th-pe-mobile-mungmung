class SessionGuard {
  int _generation = 0;
  String? _email;

  int get generation => _generation;
  String? get email => _email;

  void update(String? email) {
    _email = email;
    _generation++;
  }

  bool isCurrent(int generation, String email) =>
      _generation == generation && _email == email;
}
