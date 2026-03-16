class TestCase {
  final String name;
  bool selected;
  String status; // PASS, FAIL, NOT_RUN, RUNNING

  TestCase({
    required this.name,
    this.selected = true,
    this.status = 'NOT_RUN',
  });
}
