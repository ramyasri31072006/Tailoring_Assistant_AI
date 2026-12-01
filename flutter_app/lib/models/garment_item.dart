class GarmentMeasurements {
  final String chest;
  final String waist;
  final String length;
  final String sleeve;

  const GarmentMeasurements({
    this.chest = '',
    this.waist = '',
    this.length = '',
    this.sleeve = '',
  });

  GarmentMeasurements copyWith({
    String? chest,
    String? waist,
    String? length,
    String? sleeve,
  }) {
    return GarmentMeasurements(
      chest: chest ?? this.chest,
      waist: waist ?? this.waist,
      length: length ?? this.length,
      sleeve: sleeve ?? this.sleeve,
    );
  }

  Map<String, dynamic> toMap() => {
        'chest': chest,
        'waist': waist,
        'length': length,
        'sleeve': sleeve,
      };

  factory GarmentMeasurements.fromMap(Map<String, dynamic> map) {
    return GarmentMeasurements(
      chest: (map['chest'] ?? '').toString(),
      waist: (map['waist'] ?? '').toString(),
      length: (map['length'] ?? '').toString(),
      sleeve: (map['sleeve'] ?? '').toString(),
    );
  }
}

class GarmentItem {
  final String id;
  final String garmentTypeAndModel;
  final bool useSampleGarment;
  final String? samplePhotoPathOrUrl;
  final GarmentMeasurements measurements;
  final double price;
  final String? alterationType;

  const GarmentItem({
    required this.id,
    required this.garmentTypeAndModel,
    this.useSampleGarment = false,
    this.samplePhotoPathOrUrl,
    this.measurements = const GarmentMeasurements(),
    this.price = 0,
    this.alterationType,
  });

  GarmentItem copyWith({
    String? id,
    String? garmentTypeAndModel,
    bool? useSampleGarment,
    String? samplePhotoPathOrUrl,
    GarmentMeasurements? measurements,
    double? price,
    String? alterationType,
  }) {
    return GarmentItem(
      id: id ?? this.id,
      garmentTypeAndModel: garmentTypeAndModel ?? this.garmentTypeAndModel,
      useSampleGarment: useSampleGarment ?? this.useSampleGarment,
      samplePhotoPathOrUrl: samplePhotoPathOrUrl ?? this.samplePhotoPathOrUrl,
      measurements: measurements ?? this.measurements,
      price: price ?? this.price,
      alterationType: alterationType ?? this.alterationType,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'garmentTypeAndModel': garmentTypeAndModel,
        'useSampleGarment': useSampleGarment,
        'samplePhotoPathOrUrl': samplePhotoPathOrUrl,
        'measurements': measurements.toMap(),
        'price': price,
        'alterationType': alterationType,
      };

  factory GarmentItem.fromMap(Map<String, dynamic> map) {
    return GarmentItem(
      id: (map['id'] ?? '').toString(),
      garmentTypeAndModel: (map['garmentTypeAndModel'] ?? '').toString(),
      useSampleGarment: map['useSampleGarment'] == true,
      samplePhotoPathOrUrl: map['samplePhotoPathOrUrl'] as String?,
      measurements: map['measurements'] is Map<String, dynamic>
          ? GarmentMeasurements.fromMap(map['measurements'] as Map<String, dynamic>)
          : const GarmentMeasurements(),
      price: (map['price'] is num) ? (map['price'] as num).toDouble() : 0.0,
      alterationType: map['alterationType'] as String?,
    );
  }
}
