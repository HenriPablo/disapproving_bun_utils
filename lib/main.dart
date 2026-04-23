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
  final TextEditingController _widthController = TextEditingController(
    text: '600',
  );

  String? _statusMessage;
  bool _statusIsError = false;
  String? _extractedImageUrl;

  @override
  void dispose() {
    _inputController.dispose();
    _outputController.dispose();
    _titleOverrideController.dispose();
    _widthController.dispose();
    super.dispose();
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
      final titleOverride = _titleOverrideController.text.trim();
      final title = titleOverride.isEmpty ? extracted.title : titleOverride;
      final alt = titleOverride.isEmpty ? extracted.alt : titleOverride;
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
    return Scaffold(
      appBar: AppBar(title: const Text('Flickr to Blogger Transformer')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 140,
                    child: TextField(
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
                      controller: _titleOverrideController,
                      decoration: const InputDecoration(
                        labelText: 'Title override (optional)',
                        hintText: 'Use this for title + alt text',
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
                    onPressed: _copyOutput,
                    icon: const Icon(Icons.content_copy),
                    label: const Text('Copy Output'),
                  ),
                  TextButton(onPressed: _clearAll, child: const Text('Clear')),
                ],
              ),
              const SizedBox(height: 12),
              if (_statusMessage != null)
                Container(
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
                const SizedBox(height: 10),
                SelectableText(
                  'Extracted image URL: $_extractedImageUrl',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final isWide = constraints.maxWidth >= 980;
                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(child: _buildInputPanel()),
                          const SizedBox(width: 12),
                          Expanded(child: _buildOutputPanel()),
                        ],
                      );
                    }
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputPanel() {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Flickr Embed HTML',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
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
