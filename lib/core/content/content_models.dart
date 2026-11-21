enum VerificationStatus {
  unverified('unverified'),
  licencePending('licence_pending'),
  verified('verified'),
  rejected('rejected');

  const VerificationStatus(this.dbValue);
  final String dbValue;

  static VerificationStatus parse(String? value) => values.firstWhere(
    (s) => s.dbValue == value,
    orElse: () => VerificationStatus.unverified,
  );
}

class ContentSource {
  const ContentSource({
    required this.id,
    required this.name,
    required this.category,
    this.owner,
    this.url,
    this.notes,
  });

  final String id;
  final String name;
  final String category;
  final String? owner;
  final String? url;
  final String? notes;
}

class ContentLicence {
  const ContentLicence({
    required this.id,
    required this.sourceId,
    required this.status,
    this.licenceName,
    this.licenceUrl,
    this.attribution,
    this.redistributionAllowed,
    this.offlineStorageAllowed,
    this.updatePolicy,
    this.verifiedOn,
    this.notes,
  });

  final String id;
  final String sourceId;
  final VerificationStatus status;
  final String? licenceName;
  final String? licenceUrl;
  final String? attribution;

  /// null means unknown. Unknown is never treated as allowed.
  final bool? redistributionAllowed;
  final bool? offlineStorageAllowed;
  final String? updatePolicy;
  final String? verifiedOn;
  final String? notes;
}

class RegistryEntry {
  const RegistryEntry({required this.source, this.licence});

  final ContentSource source;
  final ContentLicence? licence;

  /// Content may be bundled only when the licence is verified AND both
  /// permissions are explicitly true.
  bool get canBundle {
    final l = licence;
    return l != null &&
        l.status == VerificationStatus.verified &&
        l.redistributionAllowed == true &&
        l.offlineStorageAllowed == true;
  }
}
