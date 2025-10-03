class FtpConnection {
  final String host;
  final int port;
  final String username;
  final String password;
  final bool isSecure;
  final bool passive;
  final int timeout;

  const FtpConnection({
    required this.host,
    this.port = 21,
    required this.username,
    required this.password,
    this.isSecure = false,
    this.passive = true,
    this.timeout = 30000,
  });

  FtpConnection copyWith({
    String? host,
    int? port,
    String? username,
    String? password,
    bool? isSecure,
    bool? passive,
    int? timeout,
  }) {
    return FtpConnection(
      host: host ?? this.host,
      port: port ?? this.port,
      username: username ?? this.username,
      password: password ?? this.password,
      isSecure: isSecure ?? this.isSecure,
      passive: passive ?? this.passive,
      timeout: timeout ?? this.timeout,
    );
  }

  @override
  String toString() {
    return 'FtpConnection(host: $host, port: $port, username: $username, isSecure: $isSecure, passive: $passive)';
  }
}
