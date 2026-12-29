import 'package:flutter/material.dart';

import 'transcription_study.dart';

class TranscriptionStudyScreen extends StatefulWidget {
  const TranscriptionStudyScreen({super.key, this.initial});

  final TranscriptionStudy? initial;

  @override
  State<TranscriptionStudyScreen> createState() =>
      _TranscriptionStudyScreenState();
}

class _TranscriptionStudyScreenState extends State<TranscriptionStudyScreen> {
  late final TextEditingController _template;
  String? _error;
  late TranscriptionStudy _study;

  @override
  void initState() {
    super.initState();
    _template = TextEditingController(text: widget.initial?.template ?? 'TAC');
    _study = TranscriptionStudy(template: _template.text);
  }

  @override
  void dispose() {
    _template.dispose();
    super.dispose();
  }

  void _update(String value) {
    setState(() {
      try {
        _study = TranscriptionStudy(template: value);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('DNA to RNA practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Build the complementary RNA strand',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Enter the DNA template from 3′ to 5′. The mRNA is written antiparallel, from 5′ to 3′.',
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey('transcription-template'),
                  controller: _template,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: 'DNA template (3′ → 5′)',
                    hintText: 'TAC',
                    errorText: _error,
                  ),
                  onChanged: _update,
                ),
                if (_error == null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Base pairing',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var index = 0;
                                  index < _study.template.length;
                                  index++)
                                Chip(
                                  backgroundColor: colors.secondaryContainer,
                                  label: Text(
                                    '${_study.template[index]} → ${_study.mrna[index]}',
                                  ),
                                ),
                            ],
                          ),
                          const Divider(height: 24),
                          Text(
                            '3′-${_study.template}-5′',
                            key: const ValueKey('transcription-dna'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const Icon(Icons.arrow_downward),
                          Text(
                            '5′-${_study.mrna}-3′',
                            key: const ValueKey('transcription-mrna'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                const Text(
                  'RNA uses U instead of T. This short sequence model shows base pairing and direction only; it does not model promoters, introns or transcription machinery.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
