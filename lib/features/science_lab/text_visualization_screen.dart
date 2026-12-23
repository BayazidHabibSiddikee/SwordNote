import 'package:flutter/material.dart';
import 'science_lab_screen.dart';
import 'visualization_request.dart';

class TextVisualizationScreen extends StatefulWidget {
  const TextVisualizationScreen({super.key, this.initialText = ''});
  final String initialText;

  @override
  State<TextVisualizationScreen> createState() =>
      _TextVisualizationScreenState();
}

class _TextVisualizationScreenState extends State<TextVisualizationScreen> {
  late final TextEditingController _text;
  String? _error;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.initialText);
    if (widget.initialText.length > 512) {
      _error =
          'Choose one complete problem under 512 characters; the note has not been truncated.';
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _visualize() {
    final result = VisualizationParser().parse(_text.text);
    if (result.request == null) {
      setState(() => _error = result.error);
      return;
    }
    setState(() => _error = null);
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScienceLabScreen(initialRequest: result.request),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Text to visualize')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'From words to working models',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          const Text(
            'Enter a supported science problem or balanced equation. SwordNote checks the values locally before drawing it. No paid AI or internet required.',
          ),
          const SizedBox(height: 20),
          TextField(
            key: const ValueKey('visualization-input'),
            controller: _text,
            maxLength: 512,
            minLines: 3,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: 'Your science question',
              hintText: 'Projectile at 20 m/s at 30 degrees',
              border: const OutlineInputBorder(),
              errorText: _error,
              errorMaxLines: 4,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _visualize,
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Visualize'),
          ),
          const SizedBox(height: 24),
          Text(
            'Try a supported example',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final example in VisualizationParser.examples)
            Card(
              child: ListTile(
                title: Text(example),
                trailing: const Icon(Icons.arrow_upward),
                onTap: () => setState(() {
                  _text.text = example;
                  _error = null;
                }),
              ),
            ),
          const SizedBox(height: 12),
          const Text(
            'The current engine covers ideal projectile and pendulum motion, four known molecular geometries, and bounded balanced atom rearrangements. Unsupported problems stay visibly unsupported; there is no guessed simulation.',
          ),
        ],
      ),
    ),
  );
}
