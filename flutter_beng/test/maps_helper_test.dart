import 'package:flutter_beng/models/theatre.dart';
import 'package:flutter_beng/utils/maps_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('MapsHelper builds properly encoded search & directions URIs', () {
    const place = Theatre(
      id: 'narthaki-sapna-gandhinagar',
      name: 'Narthaki & Sapna',
      area: 'Gandhinagar',
      city: 'Bengaluru',
      placeType: 'theatre',
      category: 'single',
      groupName: 'Central Bengaluru',
    );

    final searchUri = MapsHelper.buildSearchUri(place);
    final dirUri = MapsHelper.buildDirectionsUri(place);

    expect(searchUri.scheme, 'https');
    expect(searchUri.host, 'www.google.com');
    expect(searchUri.path, '/maps/search/');
    expect(searchUri.queryParameters['api'], '1');
    expect(searchUri.queryParameters['query'], 'Narthaki & Sapna, Gandhinagar, Bengaluru, India');

    expect(dirUri.path, '/maps/dir/');
    expect(dirUri.queryParameters['api'], '1');
    expect(dirUri.queryParameters['destination'], 'Narthaki & Sapna, Gandhinagar, Bengaluru, India');
  });
}
