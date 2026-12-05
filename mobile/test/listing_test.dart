import 'package:flutter_test/flutter_test.dart';

import 'package:event_planner/listing.dart';

void main() {
  test('parses a venue listing from the API', () {
    final listing = Listing.fromJson({
      'id': 3,
      'kind': 'venue',
      'name': 'Garden Hall',
      'description': 'A leafy outdoor venue',
      'city': 'Kozhikode',
      'region': 'Kerala',
      'address': 'Beach Road',
      'capacity': 240,
      'price_from': '75000.00',
      'facilities': ['Parking', 'Catering'],
      'event_types': ['wedding'],
      'add_ons': [
        {'name': 'Decoration', 'price': '12000'},
      ],
      'image_url': 'https://example.com/hall.jpg',
    });

    expect(listing.id, 3);
    expect(listing.kindLabel, 'Venue');
    expect(listing.city, 'Kozhikode');
    expect(listing.priceFrom, 75000);
    expect(listing.capacity, 240);
    expect(listing.facilities, contains('Parking'));
    expect(listing.addOns.single['name'], 'Decoration');
  });

  test('uses safe defaults for optional listing data', () {
    final listing = Listing.fromJson({'id': 4, 'name': 'Caterer'});

    expect(listing.kindLabel, 'Venue');
    expect(listing.facilities, isEmpty);
    expect(listing.addOns, isEmpty);
    expect(listing.priceFrom, isNull);
    expect(listing.imageUrl, isEmpty);
  });
}
