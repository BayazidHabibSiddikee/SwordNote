import 'package:flutter/material.dart';

/// Original example questions for the explicit SI inverse grammar. They are
/// starting points, not a limit to the numerical inputs a learner may use.
class PhysicsPracticeExamplesScreen extends StatelessWidget {
  const PhysicsPracticeExamplesScreen({super.key});

  static const examples = <({String title, String question})>[
    (
      title: 'Weight and mass',
      question: 'Find the mass of an object with weight 98.1 N at gravitational acceleration 9.81 m/s²',
    ),
    (
      title: 'Force and acceleration',
      question:
          'Find the acceleration of a 3 kg mass under a net force of 12 N',
    ),
    (
      title: 'Kinetic energy and speed',
      question: 'Find the speed of a 3 kg mass with kinetic energy 24 J',
    ),
    (
      title: 'Ohm’s law',
      question:
          'Find the resistance of a resistor with voltage 10 V and current 2 A',
    ),
    (
      title: 'Pressure and contact area',
      question: 'Find the contact area of a surface under a normal force of 120 N at a pressure of 60 Pa',
    ),
    (
      title: 'Electrical power and current',
      question: 'Find the current of a circuit with electrical power 30 W and voltage 12 V',
    ),
    (
      title: 'Density and volume',
      question:
          'Find the volume of an object with mass 6 kg and density 15 kg/m³',
    ),
    (
      title: 'Momentum and mass',
      question:
          'Find the mass of an object with momentum 8 kg·m/s and speed 2 m/s',
    ),
    (
      title: 'Wave speed and wavelength',
      question:
          'Find the wavelength of a wave with speed 6 m/s and frequency 2 Hz',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Physics practice examples')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Choose an original SI question, then edit the given values or practise it with offline hints. The existing model ranges still apply. These are supported written patterns, not arbitrary prose recognition.',
              ),
              const SizedBox(height: 12),
              for (final (i, e) in examples.indexed)
                Card(
                  child: ListTile(
                    key: ValueKey('physics-practice-example-$i'),
                    title: Text(e.title),
                    subtitle: Text(e.question),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(context, e.question),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
