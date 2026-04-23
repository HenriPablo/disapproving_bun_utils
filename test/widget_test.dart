import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:disapproving_bun_utils/main.dart';

void main() {
  testWidgets('Transforms Flickr embed snippet into Blogger snippet', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const FlickrTransformerApp());

    const flickrSnippet = '''
<a data-flickr-embed="true"
   href="https://www.flickr.com/photos/resumeownnavigation/55209078169/in/dateposted-public/"
   title="26-04-15-gus-charlie-espresso-update-DSC_2216">
  <img
    src="https://live.staticflickr.com/65535/55209078169_d2a45324be_k.jpg"
    width="2048"
    height="1365"
    alt="26-04-15-gus-charlie-espresso-update-DSC_2216" />
</a>
<script async src="//embedr.flickr.com/assets/client-code.js" charset="utf-8"></script>
''';

    await tester.enterText(
      find.byKey(const ValueKey<String>('flickr-input')),
      flickrSnippet,
    );
    await tester.tap(find.byKey(const ValueKey<String>('transform-button')));
    await tester.pump();

    final outputField = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('blogger-output')),
    );

    final output = outputField.controller?.text ?? '';
    expect(
      output,
      contains(
        'https://live.staticflickr.com/65535/55209078169_d2a45324be_k.jpg',
      ),
    );
    expect(output, contains('data-original-width="2048"'));
    expect(output, contains('data-original-height="1365"'));
    expect(output, contains('width="600"'));
  });
}
