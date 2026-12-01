import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// Tipos de incidentes o alertas comunitarias en tiempo real dentro del campus.
enum CampusIncidentType {
  closure,
  parkingFull,
  gateCongestion,
  rainHazard,
  construction,
  other,
}

extension CampusIncidentTypeX on CampusIncidentType {
  String get label {
    switch (this) {
      case CampusIncidentType.closure:
        return 'Paso cerrado';
      case CampusIncidentType.parkingFull:
        return 'Parqueo lleno';
      case CampusIncidentType.gateCongestion:
        return 'Congestión en garita';
      case CampusIncidentType.rainHazard:
        return 'Lluvia / Piso resbaloso';
      case CampusIncidentType.construction:
        return 'Obra / Construcción';
      case CampusIncidentType.other:
        return 'Alerta general';
    }
  }

  double get defaultRadiusMeters {
    switch (this) {
      case CampusIncidentType.closure:
        return 20.0;
      case CampusIncidentType.construction:
        return 25.0;
      case CampusIncidentType.gateCongestion:
        return 35.0;
      case CampusIncidentType.rainHazard:
        return 30.0;
      case CampusIncidentType.parkingFull:
        return 30.0;
      case CampusIncidentType.other:
        return 20.0;
    }
  }

  Duration get defaultDuration {
    switch (this) {
      case CampusIncidentType.closure:
        return const Duration(hours: 2);
      case CampusIncidentType.construction:
        return const Duration(hours: 6);
      case CampusIncidentType.gateCongestion:
        return const Duration(minutes: 45);
      case CampusIncidentType.rainHazard:
        return const Duration(hours: 1);
      case CampusIncidentType.parkingFull:
        return const Duration(minutes: 45);
      case CampusIncidentType.other:
        return const Duration(hours: 1);
    }
  }

  /// Multiplicador aplicado al peso de las aristas afectadas en A\*.
  /// `double.infinity` bloquea el tramo por completo.
  double get routingPenaltyMultiplier {
    switch (this) {
      case CampusIncidentType.closure:
        return double.infinity;
      case CampusIncidentType.construction:
        return 3.5;
      case CampusIncidentType.gateCongestion:
        return 2.8;
      case CampusIncidentType.rainHazard:
        return 2.2;
      case CampusIncidentType.parkingFull:
        return 1.0;
      case CampusIncidentType.other:
        return 1.5;
    }
  }
}

/// Reporte geolocalizado de un incidente en tiempo real sobre el campus.
@immutable
class CampusIncident {
  final String id;
  final CampusIncidentType type;
  final LatLng location;
  final double radiusMeters;
  final String title;
  final String? description;
  final String reportedBy;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int confirmationsCount;

  const CampusIncident({
    required this.id,
    required this.type,
    required this.location,
    required this.radiusMeters,
    required this.title,
    this.description,
    this.reportedBy = 'Estudiante USAC',
    required this.createdAt,
    required this.expiresAt,
    this.confirmationsCount = 1,
  });

  bool isActiveAt(DateTime timestamp) => timestamp.isBefore(expiresAt);

  CampusIncident copyWith({
    String? id,
    CampusIncidentType? type,
    LatLng? location,
    double? radiusMeters,
    String? title,
    String? description,
    String? reportedBy,
    DateTime? createdAt,
    DateTime? expiresAt,
    int? confirmationsCount,
  }) {
    return CampusIncident(
      id: id ?? this.id,
      type: type ?? this.type,
      location: location ?? this.location,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      title: title ?? this.title,
      description: description ?? this.description,
      reportedBy: reportedBy ?? this.reportedBy,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      confirmationsCount: confirmationsCount ?? this.confirmationsCount,
    );
  }

  factory CampusIncident.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'other';
    final type = CampusIncidentType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => CampusIncidentType.other,
    );
    final createdAt = json['created_at'] != null
        ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
        : DateTime.now();
    final expiresAt = json['expires_at'] != null
        ? DateTime.tryParse(json['expires_at'] as String) ??
            createdAt.add(type.defaultDuration)
        : createdAt.add(type.defaultDuration);

    return CampusIncident(
      id: json['id'] as String? ?? '',
      type: type,
      location: LatLng(
        (json['lat'] as num).toDouble(),
        (json['lng'] as num).toDouble(),
      ),
      radiusMeters: (json['radius_meters'] as num?)?.toDouble() ??
          type.defaultRadiusMeters,
      title: json['title'] as String? ?? type.label,
      description: json['description'] as String?,
      reportedBy: json['reported_by'] as String? ?? 'Estudiante USAC',
      createdAt: createdAt,
      expiresAt: expiresAt,
      confirmationsCount: (json['confirmations_count'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'lat': location.latitude,
      'lng': location.longitude,
      'radius_meters': radiusMeters,
      'title': title,
      'description': description,
      'reported_by': reportedBy,
      'created_at': createdAt.toIso8601String(),
      'expires_at': expiresAt.toIso8601String(),
      'confirmations_count': confirmationsCount,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CampusIncident &&
        other.id == id &&
        other.type == type &&
        other.location == location &&
        other.radiusMeters == radiusMeters &&
        other.title == title &&
        other.confirmationsCount == confirmationsCount;
  }

  @override
  int get hashCode =>
      Object.hash(id, type, location, radiusMeters, title, confirmationsCount);
}
