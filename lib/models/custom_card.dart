/// A flashcard the student made themselves.
class CustomCard {
  const CustomCard({
    required this.id,
    required this.front,
    required this.back,
    this.status,
  });

  final int id;
  final String front;
  final String back;

  /// 'known', 'review', or null if not practiced yet.
  final String? status;
}