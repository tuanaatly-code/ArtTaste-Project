class Recommendation {
  const Recommendation({
    required this.artworkId,
    required this.score,
    required this.matchedCategories,
    required this.explanation,
    required this.fallback,
  });

  factory Recommendation.fromMap(Map<String, Object?> data) {
    final artworkId = data['artworkId'];
    final score = data['score'];
    final matchedCategories = data['matchedCategories'];
    final explanation = data['explanation'];
    if (artworkId is! String ||
        artworkId.isEmpty ||
        score is! num ||
        matchedCategories is! List ||
        explanation is! String) {
      throw const FormatException('Malformed recommendation');
    }
    return Recommendation(
      artworkId: artworkId,
      score: score.toDouble(),
      matchedCategories: matchedCategories.whereType<String>().toList(),
      explanation: explanation,
      fallback: data['fallback'] == true,
    );
  }

  final String artworkId;
  final double score;
  final List<String> matchedCategories;
  final String explanation;
  final bool fallback;
}
