class FtpFile {
  final String name;
  final String path;
  final bool isDirectory;
  final int size;
  final DateTime? modifiedTime;
  final String permissions;
  final String? owner;
  final String? group;

  const FtpFile({
    required this.name,
    required this.path,
    required this.isDirectory,
    required this.size,
    this.modifiedTime,
    this.permissions = '',
    this.owner,
    this.group,
  });

  factory FtpFile.fromMap(Map<String, dynamic> map) {
    return FtpFile(
      name: map['name'] as String,
      path: map['path'] as String,
      isDirectory: map['isDirectory'] as bool,
      size: map['size'] as int,
      modifiedTime: map['modifiedTime'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['modifiedTime'] as int)
          : null,
      permissions: map['permissions'] as String? ?? '',
      owner: map['owner'] as String?,
      group: map['group'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'path': path,
      'isDirectory': isDirectory,
      'size': size,
      'modifiedTime': modifiedTime?.millisecondsSinceEpoch,
      'permissions': permissions,
      'owner': owner,
      'group': group,
    };
  }

  @override
  String toString() {
    return 'FtpFile(name: $name, isDirectory: $isDirectory, size: $size, path: $path)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FtpFile &&
        other.name == name &&
        other.path == path &&
        other.isDirectory == isDirectory;
  }

  @override
  int get hashCode {
    return name.hashCode ^ path.hashCode ^ isDirectory.hashCode;
  }
}
