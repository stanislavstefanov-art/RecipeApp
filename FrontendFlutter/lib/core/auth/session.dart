/// The signed-in user as the app remembers it. `userId` is the JWT `sub`.
class Session {
  const Session({
    required this.token,
    required this.expiresAt,
    required this.userId,
    required this.email,
    required this.displayName,
  });

  /// Parses the backend `AuthResultDto` (`{token, expiresAt, user: {id, email, displayName}}`).
  factory Session.fromAuthResult(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    return Session(
      token: json['token'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String).toUtc(),
      userId: user['id'] as String,
      email: user['email'] as String,
      displayName: user['displayName'] as String,
    );
  }

  factory Session.fromJson(Map<String, dynamic> json) => Session(
        token: json['token'] as String,
        expiresAt: DateTime.parse(json['expiresAt'] as String).toUtc(),
        userId: json['userId'] as String,
        email: json['email'] as String,
        displayName: json['displayName'] as String,
      );

  final String token;
  final DateTime expiresAt;
  final String userId;
  final String email;
  final String displayName;

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);

  Map<String, dynamic> toJson() => {
        'token': token,
        'expiresAt': expiresAt.toIso8601String(),
        'userId': userId,
        'email': email,
        'displayName': displayName,
      };
}
