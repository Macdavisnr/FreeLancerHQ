/// Mirrors USER_COLUMNS in server/src/users.ts. If you add a column there, add it here too.
class User {
  User({
    required this.id,
    required this.name,
    required this.email,
    this.title,
    this.phone,
    this.bio,
    required this.emailVerified,
    required this.phoneVerified,
  });

  final String id;
  final String name;
  final String email;
  final String? title;
  final String? phone;
  final String? bio;
  final bool emailVerified;
  final bool phoneVerified;

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        title: json['title'] as String?,
        phone: json['phone'] as String?,
        bio: json['bio'] as String?,
        emailVerified: json['emailVerified'] as bool? ?? false,
        phoneVerified: json['phoneVerified'] as bool? ?? false,
      );
}
