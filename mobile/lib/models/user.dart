class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.dailyCapacityMinutes,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        dailyCapacityMinutes:
            (json['dailyCapacityMinutes'] as num?)?.toInt() ?? 480,
      );

  final String id;
  final String name;
  final String email;

  /// Minutes of realistic work per day: the basis of Paceify's capacity view.
  final int dailyCapacityMinutes;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}
