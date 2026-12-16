import 'package:latlong2/latlong.dart';

import '../models/campus_incident.dart';

/// Contrato abstracto para repositorios de incidentes y alertas en vivo del campus.
///
/// Permite conectar un backend en tiempo real (Supabase Realtime, WebSockets,
/// Firebase o API REST) extendiendo esta clase con `super.base()`.
abstract class CampusIncidentRepository {
  CampusIncidentRepository.base();

  static CampusIncidentRepository get instance =>
      InMemoryCampusIncidentRepository.instance;

  factory CampusIncidentRepository() =>
      InMemoryCampusIncidentRepository.instance;

  factory CampusIncidentRepository.isolated() =>
      InMemoryCampusIncidentRepository.isolated();

  List<CampusIncident> getActiveIncidents({DateTime? now});

  CampusIncident reportIncident({
    required CampusIncidentType type,
    required LatLng location,
    String? title,
    String? description,
    double? radiusMeters,
    Duration? duration,
    String reportedBy = 'Estudiante USAC',
    DateTime? now,
  });

  void confirmIncident(String incidentId);

  void removeIncident(String incidentId);

  Future<void> refreshIncidents() async {}

  Future<CampusIncident> reportIncidentAsync({
    required CampusIncidentType type,
    required LatLng location,
    String? title,
    String? description,
    double? radiusMeters,
    Duration? duration,
    String reportedBy = 'Estudiante USAC',
    DateTime? now,
  }) async {
    return reportIncident(
      type: type,
      location: location,
      title: title,
      description: description,
      radiusMeters: radiusMeters,
      duration: duration,
      reportedBy: reportedBy,
      now: now,
    );
  }

  Future<void> confirmIncidentAsync(String incidentId) async {
    confirmIncident(incidentId);
  }
}

/// Implementación en memoria de [CampusIncidentRepository] sin datos falsos
/// precargados; filtra automáticamente incidentes expirados.
class InMemoryCampusIncidentRepository extends CampusIncidentRepository {
  static final InMemoryCampusIncidentRepository _singleton =
      InMemoryCampusIncidentRepository._internal();

  static InMemoryCampusIncidentRepository get instance => _singleton;

  factory InMemoryCampusIncidentRepository() => _singleton;

  final List<CampusIncident> _incidents = [];
  int _seq = 0;

  InMemoryCampusIncidentRepository._internal() : super.base();

  InMemoryCampusIncidentRepository.isolated() : super.base();

  @override
  List<CampusIncident> getActiveIncidents({DateTime? now}) {
    final ref = now ?? DateTime.now();
    _incidents.removeWhere((inc) => !inc.isActiveAt(ref));
    return List<CampusIncident>.unmodifiable(_incidents);
  }

  @override
  CampusIncident reportIncident({
    required CampusIncidentType type,
    required LatLng location,
    String? title,
    String? description,
    double? radiusMeters,
    Duration? duration,
    String reportedBy = 'Estudiante USAC',
    DateTime? now,
  }) {
    final created = now ?? DateTime.now();
    final effectiveDuration = duration ?? type.defaultDuration;
    final incident = CampusIncident(
      id: 'inc_${created.millisecondsSinceEpoch}_${_seq++}',
      type: type,
      location: location,
      radiusMeters: radiusMeters ?? type.defaultRadiusMeters,
      title: title != null && title.trim().isNotEmpty
          ? title.trim()
          : type.label,
      description: description?.trim().isNotEmpty == true
          ? description!.trim()
          : null,
      reportedBy: reportedBy,
      createdAt: created,
      expiresAt: created.add(effectiveDuration),
    );
    _incidents.add(incident);
    return incident;
  }

  @override
  void confirmIncident(String incidentId) {
    final idx = _incidents.indexWhere((i) => i.id == incidentId);
    if (idx < 0) return;
    final current = _incidents[idx];
    _incidents[idx] = current.copyWith(
      confirmationsCount: current.confirmationsCount + 1,
    );
  }

  @override
  void removeIncident(String incidentId) {
    _incidents.removeWhere((i) => i.id == incidentId);
  }
}
