/// Role chosen on the maintenance login card and sent as `role` on `/register`.
enum MaintenanceRole {
  /// Handwerker / service provider.
  worker,

  /// Immobilienverwalter.
  manager,

  /// Eigentümer.
  landlord,
}
