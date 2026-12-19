/// One TMDb keyword: an id, used as a discover filter, and the English name
/// TMDb gives it. TMDb does not translate keyword names, so they are shown as
/// they arrive on both language pages.
class Keyword {
  const Keyword({required this.id, required this.name});

  final int id;
  final String name;

  factory Keyword.fromJson(Map<String, dynamic> json) => Keyword(
        id: (json['id'] as num?)?.toInt() ?? -1,
        name: '${json['name'] ?? ''}',
      );

  bool get isValid => id > 0 && name.trim().isNotEmpty;
}
