class Listing {
  const Listing({
    required this.id,
    required this.kind,
    required this.name,
    required this.description,
    required this.city,
    required this.region,
    required this.address,
    required this.capacity,
    required this.priceFrom,
    required this.facilities,
    required this.eventTypes,
    required this.addOns,
    required this.imageUrl,
  });

  final int id;
  final String kind;
  final String name;
  final String description;
  final String city;
  final String region;
  final String address;
  final int? capacity;
  final double? priceFrom;
  final List<String> facilities;
  final List<String> eventTypes;
  final List<Map<String, dynamic>> addOns;
  final String imageUrl;

  String get kindLabel => switch (kind) {
        'venue' => 'Venue',
        'catering' => 'Catering',
        'decoration' => 'Decoration',
        'photography' => 'Photography',
        _ => 'Event service',
      };

  factory Listing.fromJson(Map<String, dynamic> json) {
    return Listing(
      id: json['id'] as int,
      kind: json['kind'] as String? ?? 'venue',
      name: json['name'] as String? ?? 'Event listing',
      description: json['description'] as String? ?? '',
      city: json['city'] as String? ?? '',
      region: json['region'] as String? ?? '',
      address: json['address'] as String? ?? '',
      capacity: json['capacity'] as int?,
      priceFrom: json['price_from'] == null ? null : double.tryParse(json['price_from'].toString()),
      facilities: (json['facilities'] as List<dynamic>? ?? []).map((item) => item.toString()).toList(),
      eventTypes: (json['event_types'] as List<dynamic>? ?? []).map((item) => item.toString()).toList(),
      addOns: (json['add_ons'] as List<dynamic>? ?? []).whereType<Map<String, dynamic>>().toList(),
      imageUrl: json['image_url'] as String? ?? '',
    );
  }
}
