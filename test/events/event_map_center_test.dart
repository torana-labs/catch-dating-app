import 'package:catch_dating_app/events/presentation/event_map_center.dart';
import 'package:catch_kernel/city_data.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveEventMapInitialCenter', () {
    const selectedCity = CityData(
      name: 'mumbai',
      label: 'Mumbai',
      latitude: 19.076,
      longitude: 72.8777,
    );

    test('uses device location while the city is auto-selected', () {
      final center = resolveEventMapInitialCenter(
        deviceLocation: const LocationCoordinate(22.7, 75.8),
        selectedCity: selectedCity,
        selectedCityWasUserSelected: false,
      );

      expect(center.latitude, 22.7);
      expect(center.longitude, 75.8);
    });

    test('uses selected city when device location is unavailable', () {
      final center = resolveEventMapInitialCenter(
        selectedCity: selectedCity,
        selectedCityWasUserSelected: false,
      );

      expect(center.latitude, 19.076);
      expect(center.longitude, 72.8777);
    });

    test('uses selected city when the user overrides the city', () {
      final center = resolveEventMapInitialCenter(
        deviceLocation: const LocationCoordinate(22.7, 75.8),
        selectedCity: selectedCity,
        selectedCityWasUserSelected: true,
      );

      expect(center.latitude, 19.076);
      expect(center.longitude, 72.8777);
    });
  });
}
