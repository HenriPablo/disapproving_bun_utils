import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const FlickrTransformerApp());
}

class FlickrTransformerApp extends StatelessWidget {
  const FlickrTransformerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flickr to Blogger Transformer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0D5C63)),
        scaffoldBackgroundColor: const Color(0xFFF8F6F1),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      home: const FlickrTransformerScreen(),
    );
  }
}

class FlickrTransformerScreen extends StatefulWidget {
  const FlickrTransformerScreen({super.key});

  @override
  State<FlickrTransformerScreen> createState() =>
      _FlickrTransformerScreenState();
}

class _FlickrTransformerScreenState extends State<FlickrTransformerScreen> {
  final TextEditingController _inputController = TextEditingController();
  final TextEditingController _outputController = TextEditingController();
  final TextEditingController _titleOverrideController =
      TextEditingController();
  final TextEditingController _altOverrideController = TextEditingController();
  final FocusNode _titleFocusNode = FocusNode();
  final FocusNode _altFocusNode = FocusNode();
  final TextEditingController _widthController = TextEditingController(
    text: '600',
  );

  String? _statusMessage;
  bool _statusIsError = false;
  String? _extractedImageUrl;
  bool _titleEditedByUser = false;
  bool _altEditedByUser = false;
  bool _suppressOverrideEditTracking = false;

  @override
  void initState() {
    super.initState();
    _inputController.addListener(_onInputChanged);
    _titleOverrideController.addListener(_onTitleOverrideChanged);
    _altOverrideController.addListener(_onAltOverrideChanged);
    _titleFocusNode.addListener(_onOverrideFieldFocusChanged);
    _altFocusNode.addListener(_onOverrideFieldFocusChanged);
  }

  @override
  void dispose() {
    _inputController.removeListener(_onInputChanged);
    _titleOverrideController.removeListener(_onTitleOverrideChanged);
    _altOverrideController.removeListener(_onAltOverrideChanged);
    _titleFocusNode.removeListener(_onOverrideFieldFocusChanged);
    _altFocusNode.removeListener(_onOverrideFieldFocusChanged);
    _inputController.dispose();
    _outputController.dispose();
    _titleOverrideController.dispose();
    _altOverrideController.dispose();
    _titleFocusNode.dispose();
    _altFocusNode.dispose();
    _widthController.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    _tryAutofillOverridesFromInput();
  }

  void _onTitleOverrideChanged() {
    if (_suppressOverrideEditTracking) {
      return;
    }
    _titleEditedByUser = true;
  }

  void _onAltOverrideChanged() {
    if (_suppressOverrideEditTracking) {
      return;
    }
    _altEditedByUser = true;
  }

  void _onOverrideFieldFocusChanged() {
    if (_titleFocusNode.hasFocus || _altFocusNode.hasFocus) {
      _tryAutofillOverridesFromInput();
    }
  }

  void _setOverrideControllerText(
    TextEditingController controller,
    String value,
  ) {
    if (controller.text == value) {
      return;
    }
    _suppressOverrideEditTracking = true;
    controller.text = value;
    _suppressOverrideEditTracking = false;
  }

  void _tryAutofillOverridesFromInput() {
    final input = _inputController.text.trim();
    if (input.isEmpty) {
      return;
    }

    try {
      final extracted = _extractFromFlickrSnippet(input);
      final currentTitle = _titleOverrideController.text.trim();
      final currentAlt = _altOverrideController.text.trim();

      if (!_titleEditedByUser || currentTitle.isEmpty) {
        _setOverrideControllerText(_titleOverrideController, extracted.title);
      }
      if (!_altEditedByUser || currentAlt.isEmpty) {
        _setOverrideControllerText(_altOverrideController, extracted.alt);
      }
    } on FormatException {
      // Ignore while user is still pasting/typing incomplete HTML.
    }
  }

  void _setStatus(String message, {required bool isError}) {
    setState(() {
      _statusMessage = message;
      _statusIsError = isError;
    });
  }

  void _clearAll() {
    setState(() {
      _inputController.clear();
      _outputController.clear();
      _titleOverrideController.clear();
      _altOverrideController.clear();
      _titleEditedByUser = false;
      _altEditedByUser = false;
      _statusMessage = null;
      _extractedImageUrl = null;
    });
  }

  void _transform() {
    final input = _inputController.text.trim();
    if (input.isEmpty) {
      _setStatus('Paste Flickr HTML first.', isError: true);
      return;
    }

    final outputWidth = int.tryParse(_widthController.text.trim());
    if (outputWidth == null || outputWidth <= 0) {
      _setStatus('Output width must be a positive number.', isError: true);
      return;
    }

    try {
      final extracted = _extractFromFlickrSnippet(input);
      if (_titleOverrideController.text.trim().isEmpty) {
        _titleOverrideController.text = extracted.title;
      }
      if (_altOverrideController.text.trim().isEmpty) {
        _altOverrideController.text = extracted.alt;
      }

      final titleOverride = _titleOverrideController.text.trim();
      final altOverride = _altOverrideController.text.trim();
      final title = titleOverride.isEmpty ? extracted.title : titleOverride;
      final alt = altOverride.isEmpty ? extracted.alt : altOverride;
      final snippet = _buildBloggerSnippet(
        imageUrl: extracted.imageUrl,
        title: title,
        alt: alt,
        originalWidth: extracted.originalWidth,
        originalHeight: extracted.originalHeight,
        outputWidth: outputWidth,
      );
      setState(() {
        _outputController.text = snippet;
        _statusMessage = 'Snippet generated. Copy and paste it into Blogger.';
        _statusIsError = false;
        _extractedImageUrl = extracted.imageUrl;
      });
    } on FormatException catch (error) {
      _setStatus(error.message, isError: true);
    }
  }

  Future<void> _copyOutput() async {
    final output = _outputController.text;
    if (output.trim().isEmpty) {
      _setStatus(
        'Nothing to copy yet. Generate the snippet first.',
        isError: true,
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: output));
    _setStatus('Blogger snippet copied to clipboard.', isError: false);
  }

  @override
  Widget build(BuildContext context) {
    // Think of this method as a "UI blueprint" that Flutter rebuilds whenever
    // setState() is called.
    //
    // Layout flow from outside -> inside:
    // 1) Scaffold: page shell (app bar + body)
    // 2) SafeArea: avoids system UI overlaps (notch, status bar)
    // 3) Padding: gives the whole content breathing room
    // 4) Column: stacks major vertical sections in order
    //
    // In a Column, children are placed top-to-bottom exactly in this list.
    // So to move a section lower, you move it lower in this children array.
    return Scaffold(
      appBar: AppBar(title: const Text('Flickr to Blogger Transformer')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // This status box sits above the editors so errors/success messages
              // are visible immediately while users are typing.
              if (_statusMessage != null)
                Container(
                  // `double.infinity` means: stretch to the maximum width
                  // allowed by the parent (the Column in this case).
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _statusIsError
                        ? Colors.red.withValues(alpha: 0.12)
                        : Colors.green.withValues(alpha: 0.14),
                    border: Border.all(
                      color: _statusIsError ? Colors.red : Colors.green,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_statusMessage!),
                ),
              if (_extractedImageUrl != null) ...[
                // `...[ ]` is the spread operator in a collection.
                // It inserts this mini-list of widgets only when URL exists.
                const SizedBox(height: 10),
                SelectableText(
                  'Extracted image URL: $_extractedImageUrl',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 12),
              // This is the "row with the 2 text areas" (on wide screens).
              // In wide mode below, a Row holds `_buildInputPanel()` and
              // `_buildOutputPanel()` side-by-side.
              //
              // Expanded tells this whole editor section to take remaining
              // vertical space.
              // Inside it, LayoutBuilder lets us switch UI based on available width:
              // - wide screens: input/output side by side (Row)
              // - narrow screens: input/output stacked (Column)
              //
              // Why wrap in Expanded?
              // Without Expanded, these big editor panels would try to use their
              // intrinsic size and could cause overflow. Expanded gives them an
              // exact height budget: "fill whatever height is left after widgets
              // above/below are laid out."
              //
              // The editors now use a capped height so they don't dominate the page.
              // This makes the two text areas roughly half as tall as before.
              Flexible(
                fit: FlexFit.loose,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 480),
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      // `constraints.maxWidth` is the real width this widget gets
                      // after parent layout is resolved. This is more reliable than
                      // hard-coding device types because it works for desktop window
                      // resizing and split-screen too.
                      final isWide = constraints.maxWidth >= 980;
                      if (isWide) {
                        // Wide mode: Row means horizontal layout.
                        // Each inner Expanded takes 1 flex unit, so input/output
                        // split the width 50/50 (minus the SizedBox gap).
                        return Row(
                          children: [
                            Expanded(child: _buildInputPanel()),
                            const SizedBox(width: 12),
                            Expanded(child: _buildOutputPanel()),
                          ],
                        );
                      }
                      // Narrow mode: Column means vertical layout.
                      // Again, each inner Expanded gets half of available height.
                      return Column(
                        children: [
                          Expanded(child: _buildInputPanel()),
                          const SizedBox(height: 12),
                          Expanded(child: _buildOutputPanel()),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Controls are now BELOW the two text areas.
              // Wrap works like a responsive row: items flow to the next line
              // automatically when horizontal space is limited.
              //
              // This is useful here because text fields + buttons have fixed-ish
              // preferred widths. On smaller windows, Wrap prevents overflow by
              // moving extra items to a new line.
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 140,
                    child: TextField(
                      key: const ValueKey<String>('image-width-input'),
                      controller: _widthController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Image width',
                        hintText: '600',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 320,
                    child: TextField(
                      key: const ValueKey<String>('title-override-input'),
                      controller: _titleOverrideController,
                      focusNode: _titleFocusNode,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        hintText: 'Auto-filled from pasted HTML; edit if needed',
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 320,
                    child: TextField(
                      key: const ValueKey<String>('alt-override-input'),
                      controller: _altOverrideController,
                      focusNode: _altFocusNode,
                      decoration: const InputDecoration(
                        labelText: 'Alt',
                        hintText: 'Auto-filled from pasted HTML; edit if needed',
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    key: const ValueKey<String>('transform-button'),
                    onPressed: _transform,
                    icon: const Icon(Icons.auto_fix_high),
                    label: const Text('Transform'),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey<String>('copy-output-button'),
                    onPressed: _copyOutput,
                    icon: const Icon(Icons.content_copy),
                    label: const Text('Copy Output'),
                  ),
                  TextButton(
                    key: const ValueKey<String>('clear-button'),
                    onPressed: _clearAll,
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputPanel() {
    // Both panel builders return Card -> Padding -> Column so they behave the
    // same structurally and feel like a matched pair.
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // This heading is fixed-height content at the top of the card.
            const Text(
              'Flickr Embed HTML',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            // Expanded gives the TextField all remaining card height.
            // Using expands:true + max/minLines:null makes it behave like
            // a full-height editor panel instead of a single-line input.
            //
            // Practical mental model:
            // - Expanded: "take leftover height in parent Column"
            // - expands:true: "TextField should fill its own box"
            // Combined, the text area stretches to fill the card body.
            Expanded(
              child: TextField(
                key: const ValueKey<String>('flickr-input'),
                controller: _inputController,
                expands: true,
                maxLines: null,
                minLines: null,
                keyboardType: TextInputType.multiline,
                style: const TextStyle(fontFamily: 'monospace'),
                decoration: const InputDecoration(
                  hintText: 'Paste Flickr embed HTML here...',
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOutputPanel() {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Same structure as input panel so both cards stay visually aligned.
            // Keeping these parallel makes responsive behavior easier to reason
            // about and easier to maintain.
            const Text(
              'Blogger Snippet',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TextField(
                key: const ValueKey<String>('blogger-output'),
                controller: _outputController,
                expands: true,
                maxLines: null,
                minLines: null,
                readOnly: true,
                style: const TextStyle(fontFamily: 'monospace'),
                decoration: const InputDecoration(
                  hintText: 'Transformed Blogger HTML will appear here...',
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExtractedFlickrData {
  const _ExtractedFlickrData({
    required this.imageUrl,
    required this.title,
    required this.alt,
    this.originalWidth,
    this.originalHeight,
  });

  final String imageUrl;
  final String title;
  final String alt;
  final String? originalWidth;
  final String? originalHeight;
}

_ExtractedFlickrData _extractFromFlickrSnippet(String html) {
  final imageTagMatch = RegExp(
    r'<img\b[^>]*>',
    caseSensitive: false,
    dotAll: true,
  ).firstMatch(html);
  if (imageTagMatch == null) {
    throw const FormatException('No <img> tag found in the pasted snippet.');
  }
  final imageTag = imageTagMatch.group(0)!;

  final imageUrl = _extractAttribute(imageTag, 'src');
  if (imageUrl == null || imageUrl.trim().isEmpty) {
    throw const FormatException('Could not find img src in the snippet.');
  }

  final originalWidth = _extractNumericAttribute(imageTag, 'width');
  final originalHeight = _extractNumericAttribute(imageTag, 'height');
  final imageAlt = _extractAttribute(imageTag, 'alt');

  final anchorTag = RegExp(
    r'<a\b[^>]*>',
    caseSensitive: false,
    dotAll: true,
  ).firstMatch(html)?.group(0);
  final anchorTitle = anchorTag == null
      ? null
      : _extractAttribute(anchorTag, 'title');

  final fallbackText = 'Flickr image';
  final title = (anchorTitle ?? imageAlt ?? fallbackText).trim();
  final alt = (imageAlt ?? anchorTitle ?? fallbackText).trim();

  return _ExtractedFlickrData(
    imageUrl: imageUrl.trim(),
    title: title.isEmpty ? fallbackText : title,
    alt: alt.isEmpty ? fallbackText : alt,
    originalWidth: originalWidth,
    originalHeight: originalHeight,
  );
}

String? _extractAttribute(String tag, String attributeName) {
  final escapedName = RegExp.escape(attributeName);
  final quoted = RegExp(
    '\\b$escapedName\\s*=\\s*([\'"])(.*?)\\1',
    caseSensitive: false,
    dotAll: true,
  ).firstMatch(tag);
  if (quoted != null) {
    return quoted.group(2);
  }

  final unquoted = RegExp(
    '\\b$escapedName\\s*=\\s*([^\\s>]+)',
    caseSensitive: false,
  ).firstMatch(tag);
  if (unquoted != null) {
    return unquoted.group(1);
  }
  return null;
}

String? _extractNumericAttribute(String tag, String attributeName) {
  final value = _extractAttribute(tag, attributeName);
  if (value == null) {
    return null;
  }
  return RegExp(r'\d+').firstMatch(value)?.group(0);
}

String _buildBloggerSnippet({
  required String imageUrl,
  required String title,
  required String alt,
  required int outputWidth,
  String? originalWidth,
  String? originalHeight,
}) {
  final attributeEscaper = const HtmlEscape(HtmlEscapeMode.attribute);
  final escapedUrl = attributeEscaper.convert(imageUrl);
  final escapedTitle = attributeEscaper.convert(title);
  final escapedAlt = attributeEscaper.convert(alt);

  final imageLine = StringBuffer('    <img alt="$escapedAlt" border="0"');
  if (originalHeight != null) {
    imageLine.write(' data-original-height="$originalHeight"');
  }
  if (originalWidth != null) {
    imageLine.write(' data-original-width="$originalWidth"');
  }
  imageLine.write(' src="$escapedUrl" width="$outputWidth" />');

  return <String>[
    '<div class="separator" style="clear: both;">',
    '  <a href="$escapedUrl"',
    '      style="display: block; padding: 1em 0px; text-align: center;"',
    '      title="$escapedTitle">',
    imageLine.toString(),
    '  </a>',
    '</div>',
  ].join('\n');
}
