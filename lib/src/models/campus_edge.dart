class CampusEdge {
  final String source;
  final String target;
  final double weight;
  final String type;
  final bool hasRamp;
  final bool isCovered;
  final bool isWalkable;

  const CampusEdge({
    required this.source,
    required this.target,
    required this.weight,
    required this.type,
    this.hasRamp = false,
    this.isCovered = false,
    this.isWalkable = true,
  });

  bool get isAccessible => type != 'stairs' || hasRamp;
  bool get hasRoofCover => isCovered || type == 'covered';

  CampusEdge copyWith({
    String? source,
    String? target,
    double? weight,
    String? type,
    bool? hasRamp,
    bool? isCovered,
    bool? isWalkable,
  }) {
    return CampusEdge(
      source: source ?? this.source,
      target: target ?? this.target,
      weight: weight ?? this.weight,
      type: type ?? this.type,
      hasRamp: hasRamp ?? this.hasRamp,
      isCovered: isCovered ?? this.isCovered,
      isWalkable: isWalkable ?? this.isWalkable,
    );
  }

  factory CampusEdge.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String? ?? 'walkway';
    return CampusEdge(
      source: json['source'] as String,
      target: json['target'] as String,
      weight: (json['weight'] as num).toDouble(),
      type: type,
      hasRamp: json['has_ramp'] as bool? ?? false,
      isCovered: json['is_covered'] as bool? ?? (type == 'covered'),
      isWalkable: json['walkable'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'source': source,
        'target': target,
        'weight': weight,
        'type': type,
        if (hasRamp) 'has_ramp': hasRamp,
        if (isCovered) 'is_covered': isCovered,
        if (!isWalkable) 'walkable': isWalkable,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CampusEdge &&
          runtimeType == other.runtimeType &&
          source == other.source &&
          target == other.target &&
          type == other.type &&
          hasRamp == other.hasRamp &&
          isCovered == other.isCovered &&
          isWalkable == other.isWalkable;

  @override
  int get hashCode =>
      Object.hash(source, target, type, hasRamp, isCovered, isWalkable);
}
