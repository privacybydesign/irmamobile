class VersionInformation {
  final int currentVersion;
  final int requiredVersion;

  VersionInformation({
    required this.requiredVersion,
    required this.currentVersion,
  });

  bool updateRequired() {
    return requiredVersion > currentVersion;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is VersionInformation &&
        currentVersion == other.currentVersion &&
        requiredVersion == other.requiredVersion;
  }

  @override
  int get hashCode => Object.hash(currentVersion, requiredVersion);
}
