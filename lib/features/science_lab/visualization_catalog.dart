import '../biology/diffusion_study.dart';
import '../study/data_analysis/data_study.dart';
import 'rc_charge_study.dart';
import 'spring_oscillator.dart';
import 'ideal_gas_study.dart';
import 'ph_study.dart';
import 'binomial_study.dart';
import 'kinetics_study.dart';
import 'thermal_study.dart';
import 'wave_superposition.dart';
import 'unit_conversion.dart';
import 'measurement_uncertainty.dart';
import 'arithmetic_study.dart';
import 'fraction_study.dart';
import 'geometry_study.dart';
import 'numeracy_study.dart';
import 'category_counts.dart';
import 'vector_span_study.dart';
import 'matrix_study.dart';
import 'matrix_elimination.dart';
import 'control_state_study.dart';
import 'transfer_response_study.dart';
import 'step_performance_study.dart';
import 'block_algebra_study.dart';
import 'routh_stability_study.dart';
import '../biology/enzyme_study.dart';

enum VisualSubject {
  physics('Physics'),
  electrical('Electrical'),
  chemistry('Chemistry'),
  biology('Biology'),
  mathematics('Mathematics'),
  data('Data analysis'),
  measurement('Measurement');

  const VisualSubject(this.label);
  final String label;
}

class VisualModelEntry {
  const VisualModelEntry(
    this.id,
    this.subject,
    this.title,
    this.example,
    this.description, {
    this.keywords = '',
    this.saveable = true,
  });
  final String id, title, example, description, keywords;
  final VisualSubject subject;

  /// Ability to save adjusted inputs when opened from a notebook.
  final bool saveable;

  bool matches(String query) {
    final tokens = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty);
    final searchable = '$title $example $description $keywords ${subject.label}'
        .toLowerCase();
    return tokens.every(searchable.contains);
  }
}

/// Explicit, supported examples only. Catalog retrieval never invents an
/// equation, changes a student's input, or claims to parse natural language.
class VisualizationCatalog {
  static const entries = <VisualModelEntry>[
    VisualModelEntry(
      'category-counts',
      VisualSubject.data,
      'Category counts and bar charts',
      CategoryCounts.fruitExample,
      'Explore labeled whole-number counts, largest category, ties and total responses.',
      keywords: 'pictograph tally bar chart categorical survey counts',
    ),
    VisualModelEntry(
      'decimal-compare',
      VisualSubject.mathematics,
      'Compare decimals',
      NumeracyStudy.compareExample,
      'Align decimal place values and compare exact quantities.',
      keywords: 'decimal place value tenths hundredths',
    ),
    VisualModelEntry(
      'decimal-multiply',
      VisualSubject.mathematics,
      'Multiply decimals',
      NumeracyStudy.multiplyExample,
      'Multiply decimal factors exactly, then compare their sizes.',
      keywords: 'decimal multiplication',
    ),
    VisualModelEntry(
      'percentage-whole',
      VisualSubject.mathematics,
      'Percentage of a whole',
      NumeracyStudy.percentExample,
      'Calculate a percentage of a whole and compare part and whole.',
      keywords: 'percentage percent part whole',
    ),
    VisualModelEntry(
      'percentage-change',
      VisualSubject.mathematics,
      'Percentage change',
      NumeracyStudy.changeExample,
      'Compare initial and new values using the initial baseline.',
      keywords: 'percent growth decrease economics',
    ),
    VisualModelEntry(
      'ratio-shares',
      VisualSubject.mathematics,
      'Ratio shares',
      NumeracyStudy.ratioExample,
      'Compare the shares of two parts of the same whole.',
      keywords: 'ratio proportion share',
    ),
    VisualModelEntry(
      'ratio-split',
      VisualSubject.mathematics,
      'Divide a total in a ratio',
      NumeracyStudy.splitExample,
      'Divide a continuous quantity into two proportional parts.',
      keywords: 'ratio total sharing divide',
    ),
    VisualModelEntry(
      'ratio-scale',
      VisualSubject.mathematics,
      'Equivalent ratio scaling',
      NumeracyStudy.scaleExample,
      'Scale both ratio parts using a known first amount.',
      keywords: 'ratio proportion missing term recipe',
    ),
    VisualModelEntry(
      'geometry-rectangle',
      VisualSubject.mathematics,
      'Rectangle area and perimeter',
      GeometryStudy.rectangleExample,
      'Edit two sides and see the shape, area and perimeter.',
      keywords: 'geometry area rectangle perimeter',
    ),
    VisualModelEntry(
      'geometry-right-triangle',
      VisualSubject.mathematics,
      'Right-triangle geometry',
      GeometryStudy.triangleExample,
      'Explore the Pythagorean relation, area and perimeter.',
      keywords: 'geometry triangle hypotenuse Pythagorean theorem',
    ),
    VisualModelEntry(
      'geometry-circle',
      VisualSubject.mathematics,
      'Circle geometry',
      GeometryStudy.circleExample,
      'Calculate the area and circumference from the radius.',
      keywords: 'geometry circle radius pi',
    ),
    VisualModelEntry(
      'geometry-angle',
      VisualSubject.mathematics,
      'Angles and turns',
      GeometryStudy.angleExample,
      'Explore degrees from zero to a full turn.',
      keywords: 'geometry acute obtuse right reflex angle',
    ),

    VisualModelEntry(
      'fraction-show',
      VisualSubject.mathematics,
      'Equal parts of a whole',
      FractionStudy.showExample,
      'Explore the numerator and denominator using equal-sized strips.',
      keywords: 'primary fraction numerator denominator',
    ),
    VisualModelEntry(
      'fraction-compare',
      VisualSubject.mathematics,
      'Compare fractions',
      FractionStudy.compareExample,
      'Compare equal wholes and exact common denominators.',
      keywords: 'fraction equivalent ratio compare',
    ),
    VisualModelEntry(
      'fraction-add',
      VisualSubject.mathematics,
      'Add fractions',
      FractionStudy.addExample,
      'Find the common denominator and add the parts.',
      keywords: 'fraction add LCM',
    ),
    VisualModelEntry(
      'fraction-subtract',
      VisualSubject.mathematics,
      'Subtract fractions',
      FractionStudy.subtractExample,
      'Find the exact difference of two nonnegative fractions.',
      keywords: 'fraction subtract common denominator',
    ),

    VisualModelEntry(
      'arithmetic-add',
      VisualSubject.mathematics,
      'Counting and adding',
      ArithmeticStudy.addExample,
      'Count the first and added amounts using rows of ten.',
      keywords: 'primary addition whole numbers counters',
    ),
    VisualModelEntry(
      'arithmetic-subtract',
      VisualSubject.mathematics,
      'Taking away',
      ArithmeticStudy.subtractExample,
      'Cross out objects and count the remainder.',
      keywords: 'primary subtraction whole numbers counters',
    ),
    VisualModelEntry(
      'arithmetic-multiply',
      VisualSubject.mathematics,
      'Multiplication arrays',
      ArithmeticStudy.multiplyExample,
      'Use equal rows of objects to calculate a product.',
      keywords: 'primary multiplication whole numbers groups',
    ),
    VisualModelEntry(
      'arithmetic-divide',
      VisualSubject.mathematics,
      'Equal sharing',
      ArithmeticStudy.divideExample,
      'Share whole objects among equal groups and see leftovers.',
      keywords: 'primary division quotient remainder',
    ),

    VisualModelEntry(
      'weight',
      VisualSubject.physics,
      'Weight and gravity',
      'F = mg',
      'Change mass and gravity; explore the force and graph.',
      keywords: 'newton gravitational mass',
    ),
    VisualModelEntry(
      'newton',
      VisualSubject.physics,
      'Newton’s second law',
      'F = ma',
      'Force, mass and acceleration.',
      keywords: 'motion dynamics',
    ),
    VisualModelEntry(
      'kinetic',
      VisualSubject.physics,
      'Kinetic energy',
      'K = ½mv²',
      'Energy as mass or speed changes.',
      keywords: 'work energy velocity',
    ),
    VisualModelEntry(
      'work',
      VisualSubject.physics,
      'Net work from rest',
      'W = 1/2 mv²',
      'Work-energy relationship from rest.',
      keywords: 'work kinetic velocity',
    ),
    VisualModelEntry(
      'potential',
      VisualSubject.physics,
      'Gravitational potential energy',
      'E = mgh',
      'Mass, height and gravity.',
      keywords: 'energy',
    ),
    VisualModelEntry(
      'momentum',
      VisualSubject.physics,
      'Linear momentum',
      'p = mv',
      'Momentum against mass and speed.',
    ),
    VisualModelEntry(
      'density',
      VisualSubject.physics,
      'Density',
      'ρ = m/V',
      'Mass and volume; nonzero volume.',
      keywords: 'rho',
    ),
    VisualModelEntry(
      'speed',
      VisualSubject.physics,
      'Average speed',
      'v = d/t',
      'Distance divided by elapsed time.',
    ),
    VisualModelEntry(
      'pressure',
      VisualSubject.physics,
      'Contact pressure',
      'P = F/A',
      'Force spread over area.',
    ),
    VisualModelEntry(
      'hooke',
      VisualSubject.physics,
      'Hooke’s law',
      'F = kx',
      'Spring force magnitude and displacement.',
      keywords: 'spring elastic',
    ),
    VisualModelEntry(
      'wave',
      VisualSubject.physics,
      'Wave speed',
      'v = fλ',
      'Frequency and wavelength.',
      keywords: 'waves lambda',
    ),
    VisualModelEntry(
      'frequency',
      VisualSubject.physics,
      'Frequency and period',
      'f = 1/T',
      'Inverse relationship between time and frequency.',
    ),
    VisualModelEntry(
      'spring',
      VisualSubject.physics,
      'Spring oscillator',
      SpringOscillator.example,
      'Ideal harmonic motion with energy and time plots.',
      keywords: 'SHM oscillation kinetic potential',
    ),
    VisualModelEntry(
      'uncertainty-product',
      VisualSubject.measurement,
      'Product measurement uncertainty',
      MeasurementUncertainty.example,
      'First-order uncertainty of a product with explicitly supplied standard uncertainties and correlation.',
      keywords: 'error propagation standard uncertainty measurement covariance',
    ),
    VisualModelEntry(
      'uncertainty-addition',
      VisualSubject.measurement,
      'Addition measurement uncertainty',
      MeasurementUncertainty.additionExample,
      'Normalize compatible units and combine supplied standard uncertainties.',
      keywords: 'error propagation standard uncertainty measurement covariance',
    ),
    VisualModelEntry(
      'uncertainty-correlated',
      VisualSubject.measurement,
      'Correlated subtraction uncertainty',
      MeasurementUncertainty.correlatedExample,
      'Explore a supplied correlation and the signed covariance term.',
      keywords: 'error propagation standard uncertainty measurement covariance',
    ),
    VisualModelEntry(
      'unit-speed',
      VisualSubject.measurement,
      'Speed unit conversion',
      UnitConversion.example,
      'Convert compatible measurement units through explicit scale factors.',
      keywords: 'unit conversion measurement speed SI',
    ),
    VisualModelEntry(
      'unit-temperature',
      VisualSubject.measurement,
      'Absolute temperature conversion',
      UnitConversion.temperatureExample,
      'Convert Celsius, Kelvin or Fahrenheit using an offset.',
      keywords: 'unit conversion measurement Celsius Kelvin Fahrenheit',
    ),
    VisualModelEntry(
      'unit-gap',
      VisualSubject.measurement,
      'Temperature difference conversion',
      UnitConversion.differenceExample,
      'Convert signed temperature changes without an absolute offset.',
      keywords: 'unit conversion measurement delta temperature Celsius Kelvin Fahrenheit',
    ),
    VisualModelEntry(
      'wave-destructive',
      VisualSubject.physics,
      'Destructive wave interference',
      WaveSuperposition.example,
      'Two co-propagating component waves and their resultant; equal opposite phase cancels.',
      keywords: 'wave superposition sine phase amplitude interference',
    ),
    VisualModelEntry(
      'wave-constructive',
      VisualSubject.physics,
      'Constructive wave interference',
      WaveSuperposition.inPhaseExample,
      'Same phase adds amplitudes; explore the resultant and probe.',
      keywords: 'wave superposition sine phase amplitude interference',
    ),
    VisualModelEntry(
      'thermal-cooling',
      VisualSubject.physics,
      'Newtonian cooling',
      ThermalStudy.example,
      'Temperature and rate of change toward a fixed ambient temperature.',
      keywords:
          'thermal heat temperature cooling heating equilibrium exponential',
    ),
    VisualModelEntry(
      'thermal-heating',
      VisualSubject.physics,
      'Newtonian heating',
      ThermalStudy.heatingExample,
      'A colder object approaches a warmer ambient temperature.',
      keywords:
          'thermal heat temperature cooling heating equilibrium exponential',
    ),
    VisualModelEntry(
      'projectile',
      VisualSubject.physics,
      'Projectile motion',
      'Projectile at 20 m/s at 30 degrees',
      'Ideal level-ground motion without air drag.',
      saveable: false,
    ),
    VisualModelEntry(
      'pendulum',
      VisualSubject.physics,
      'Small-angle pendulum',
      'Pendulum length 1.5 m, amplitude 10 degrees',
      'Ideal Earth-gravity pendulum.',
      saveable: false,
    ),
    VisualModelEntry(
      'ohm',
      VisualSubject.electrical,
      'Ohm’s law',
      'V = IR',
      'Voltage, resistance and current.',
      keywords: 'circuit resistor',
    ),
    VisualModelEntry(
      'power',
      VisualSubject.electrical,
      'Electrical power',
      'P = VI',
      'Power against voltage or current.',
      keywords: 'electric watt',
    ),
    VisualModelEntry(
      'rc',
      VisualSubject.electrical,
      'RC capacitor charging',
      RcChargeStudy.example,
      'Voltage, current, charge, stored energy and time constant.',
      keywords: 'resistor capacitor circuit electronics',
    ),
    VisualModelEntry(
      'ideal-gas',
      VisualSubject.chemistry,
      'Ideal gas law',
      IdealGasStudy.example,
      'Pressure as volume, temperature and amount change.',
      keywords: 'physics thermodynamics Boyle Charles Avogadro PV nRT',
    ),
    VisualModelEntry(
      'binomial',
      VisualSubject.mathematics,
      'Binomial probability',
      BinomialStudy.example,
      'Explore the distribution and inclusive interval probabilities.',
      keywords: 'statistics Bernoulli probability mass mean variance coin toss',
    ),
    VisualModelEntry(
      'ph',
      VisualSubject.chemistry,
      'pH and dilution',
      PhStudy.example,
      'Ideal strong acids/bases, water equilibrium and logarithmic dilution.',
      keywords: 'acidity alkalinity hydrogen hydroxide pOH',
    ),
    VisualModelEntry(
      'kinetics-zero',
      VisualSubject.chemistry,
      'Zero-order reaction kinetics',
      KineticsStudy.zeroExample,
      'Constant rate until depletion, with concentration and half-life.',
      keywords: 'reaction order rate kinetics',
    ),
    VisualModelEntry(
      'kinetics-first',
      VisualSubject.chemistry,
      'First-order reaction kinetics',
      KineticsStudy.example,
      'Exponential concentration decay and concentration-independent half-life.',
      keywords: 'reaction order rate kinetics',
    ),
    VisualModelEntry(
      'kinetics-second',
      VisualSubject.chemistry,
      'Second-order reaction kinetics',
      KineticsStudy.secondExample,
      'Inverse concentration evolution and concentration-dependent half-life.',
      keywords: 'reaction order rate kinetics',
    ),
    VisualModelEntry(
      'molarity',
      VisualSubject.chemistry,
      'Molar concentration',
      'c = n/V',
      'Moles per litre of solution.',
    ),
    VisualModelEntry(
      'moles',
      VisualSubject.chemistry,
      'Amount of substance',
      'n = m/M',
      'Convert mass and molar mass to moles.',
    ),
    VisualModelEntry(
      'mass',
      VisualSubject.chemistry,
      'Mass from moles',
      'm = nM',
      'Compute mass from moles and molar mass.',
    ),
    VisualModelEntry(
      'composition',
      VisualSubject.chemistry,
      'Compound composition',
      'Composition of NaCl',
      'Atom counts, molar mass and element mass percentages.',
    ),
    VisualModelEntry(
      'molar-mass',
      VisualSubject.chemistry,
      'Molar mass',
      'Molar mass of Ca(OH)2',
      'Compute formula mass using atomic weights.',
    ),
    VisualModelEntry(
      'dilution',
      VisualSubject.chemistry,
      'Concentration and dilution',
      'Concentration of NaCl',
      'Ideal concentration changes with conserved solute.',
    ),
    VisualModelEntry(
      'geometry',
      VisualSubject.chemistry,
      'Molecular geometry',
      'Show the molecular geometry of NH3',
      'Supported molecular structures; no arbitrary geometry prediction.',
      saveable: false,
    ),
    VisualModelEntry(
      'reaction',
      VisualSubject.chemistry,
      'Balanced reaction',
      'N2 + 3H2 -> 2NH3',
      'Conserved atoms, not reaction rate or mechanism.',
      saveable: false,
    ),
    VisualModelEntry(
      'combustion',
      VisualSubject.chemistry,
      'Balanced methane reaction',
      'CH4 + 2O2 -> CO2 + 2H2O',
      'Illustrative balanced atom rearrangement only.',
      saveable: false,
    ),
    VisualModelEntry(
      'enzyme',
      VisualSubject.biology,
      'Enzyme saturation',
      EnzymeStudy.example,
      'Abstract Michaelis–Menten rate curve, half-max concentration and sensitivity.',
      keywords: 'enzyme substrate Km Vmax biology initial rate',
    ),
    VisualModelEntry(
      'diffusion',
      VisualSubject.biology,
      'Diffusion between compartments',
      DiffusionStudy.example,
      'Ideal exchange and conservation towards equilibrium.',
      keywords: 'membrane concentration gradient cells',
    ),
    VisualModelEntry(
      'vector',
      VisualSubject.mathematics,
      'Cartesian vector addition',
      'Vectors (3, 4) + (-1, 2)',
      'Vector geometry, magnitude, products and angle.',
    ),
    VisualModelEntry(
      'vector-spatial',
      VisualSubject.mathematics,
      'Spatial vectors and cross products',
      'Vectors (1,2,3) cross (4,-1,2)',
      'Explore three-dimensional cross products, projections, lengths and an isometric view.',
      keywords: '3D linear algebra spatial unit vectors cross',
    ),
    VisualModelEntry(
      'vector-high-dimensional',
      VisualSubject.mathematics,
      'Higher-dimensional feature vectors',
      'Vectors (1,2,3,4,5,6) dot (6,5,4,3,2,1)',
      'Explore all coordinates, cosine similarity and selected projections for ML features or weights.',
      keywords: 'machine learning high dimensions vector dot cosine embeddings',
    ),
    VisualModelEntry(
      'control-routh-stable',
      VisualSubject.mathematics,
      'Regular Routh array',
      RouthStabilityStudy.stableExample,
      'Calculate exact rows and first-column signs for a stable cubic.',
      keywords: 'control systems Routh Hurwitz stability polynomial table',
    ),
    VisualModelEntry(
      'control-routh-unstable',
      VisualSubject.mathematics,
      'Unstable Routh array',
      RouthStabilityStudy.unstableExample,
      'Count strict right-half-plane roots using sign changes.',
      keywords: 'control systems Routh unstable right half plane sign changes',
    ),
    VisualModelEntry(
      'control-routh-zero-pivot',
      VisualSubject.mathematics,
      'Routh zero first element',
      RouthStabilityStudy.zeroPivotExample,
      'Explore exact positive infinitesimal pivot and shifted-polynomial verification.',
      keywords: 'Routh zero pivot epsilon special case',
    ),
    VisualModelEntry(
      'control-routh-zero-row',
      VisualSubject.mathematics,
      'Routh entire zero row',
      RouthStabilityStudy.zeroRowExample,
      'Use the auxiliary polynomial and its derivative, count boundary roots.',
      keywords: 'Routh full zero row auxiliary polynomial imaginary roots',
    ),
    VisualModelEntry(
      'control-routh-origin',
      VisualSubject.mathematics,
      'Roots at the origin',
      RouthStabilityStudy.originExample,
      'Factor origin roots before the regular Routh table.',
      keywords: 'Routh stability zero roots origin boundary',
    ),
    VisualModelEntry(
      'control-block-series',
      VisualSubject.mathematics,
      'Series block reduction',
      BlockAlgebraStudy.seriesExample,
      'Multiply two transfers, inspect shared polynomial products and exact probe.',
      keywords: 'control system block diagrams series cascade transfer',
    ),
    VisualModelEntry(
      'control-block-parallel',
      VisualSubject.mathematics,
      'Parallel block reduction',
      BlockAlgebraStudy.parallelExample,
      'Sum two paths with the common denominator and compare exact transfer values.',
      keywords: 'control system block diagrams parallel summing transfer',
    ),
    VisualModelEntry(
      'control-block-negative',
      VisualSubject.mathematics,
      'Negative feedback algebra',
      BlockAlgebraStudy.negativeExample,
      'Inspect the signal equation, characteristic polynomial and equivalent transfer.',
      keywords: 'control systems negative feedback closed loop characteristic algebra',
    ),
    VisualModelEntry(
      'control-block-positive',
      VisualSubject.mathematics,
      'Positive feedback algebra',
      BlockAlgebraStudy.positiveExample,
      'Inspect the changed sign and compare the resulting elementary pole.',
      keywords: 'control systems positive feedback characteristic equation',
    ),
    VisualModelEntry(
      'control-block-cancel',
      VisualSubject.mathematics,
      'Exact common-factor cancellation',
      BlockAlgebraStudy.cancelExample,
      'Distinguish original block composition singularity, candidate modes and reduced transfer.',
      keywords:
          'block algebra transfer pole zero cancellation internal stability',
    ),
    VisualModelEntry(
      'control-performance-first',
      VisualSubject.mathematics,
      'First-order rise and settling',
      StepPerformanceStudy.firstExample,
      'Measure exact first-order time constant, rise and settling.',
      keywords:
          'control systems time response time constant rise time settling',
    ),
    VisualModelEntry(
      'control-performance-under',
      VisualSubject.mathematics,
      'Underdamped response measurements',
      StepPerformanceStudy.underExample,
      'Inspect damping, natural frequency, peak overshoot and last band crossing.',
      keywords: 'control systems damping ratio peak overshoot settling time natural frequency',
    ),
    VisualModelEntry(
      'control-performance-critical',
      VisualSubject.mathematics,
      'Critical damping response measurements',
      StepPerformanceStudy.criticalExample,
      'Explore monotone critical response and compare rise and settling.',
      keywords: 'control systems critical damping peak time rise time',
    ),
    VisualModelEntry(
      'control-performance-over',
      VisualSubject.mathematics,
      'Overdamped response measurements',
      StepPerformanceStudy.overExample,
      'Explore distinct real poles and a five-percent settling band.',
      keywords:
          'control systems overdamped dominant time constant settling band',
    ),
    VisualModelEntry(
      'control-transfer-first',
      VisualSubject.mathematics,
      'First-order transfer and step response',
      TransferResponseStudy.firstExample,
      'Derive the Laplace model, pole, DC gain and time response.',
      keywords: 'control systems Laplace first order transfer function step response RC',
    ),
    VisualModelEntry(
      'control-transfer-second',
      VisualSubject.mathematics,
      'Second-order underdamped step',
      TransferResponseStudy.secondExample,
      'Inspect complex poles and separate forced and free outputs.',
      keywords:
          'control systems Laplace second order damping response oscillation',
    ),
    VisualModelEntry(
      'control-transfer-impulse',
      VisualSubject.mathematics,
      'Critical damping and impulse response',
      TransferResponseStudy.criticalExample,
      'Explore a repeated pole and inverse Laplace impulse expression.',
      keywords:
          'control system critically damped impulse Laplace repeated pole',
    ),
    VisualModelEntry(
      'control-transfer-cancellation',
      VisualSubject.mathematics,
      'Pole-zero cancellation and hidden free modes',
      TransferResponseStudy.cancellationExample,
      'Compare reduced external stability with original ODE free modes.',
      keywords:
          'transfer function cancellation BIBO internal stability poles zeros',
    ),
    VisualModelEntry(
      'control-transfer-free',
      VisualSubject.mathematics,
      'Free undamped oscillation',
      TransferResponseStudy.freeExample,
      'Use nonzero initial conditions without an external input.',
      keywords: 'ordinary differential equation free response initial conditions Laplace',
    ),
    VisualModelEntry(
      'control-state-stable',
      VisualSubject.mathematics,
      'Continuous state stability',
      ControlStateStudy.stableExample,
      'Find exact characteristic roots and inspect a decaying two-state response.',
      keywords: 'control system state space eigenvalues poles continuous Hurwitz stability',
    ),
    VisualModelEntry(
      'control-state-center',
      VisualSubject.mathematics,
      'Complex eigenvalues and oscillation',
      ControlStateStudy.centerExample,
      'Explore imaginary eigenvalues, phase plane and a bounded nondecaying response.',
      keywords:
          'control system eigenvalues imaginary complex marginal stability',
    ),
    VisualModelEntry(
      'control-state-discrete',
      VisualSubject.mathematics,
      'Discrete state stability',
      ControlStateStudy.discreteExample,
      'Inspect poles inside the unit circle and actual repeated state products.',
      keywords: 'digital control discrete time Schur unit circle',
    ),
    VisualModelEntry(
      'control-state-jordan',
      VisualSubject.mathematics,
      'Defective boundary root',
      ControlStateStudy.jordanExample,
      'See why a repeated unit root with one direction can lead to unbounded growth.',
      keywords:
          'control system Jordan defective eigenvector boundary instability',
    ),
    VisualModelEntry(
      'matrix-eliminate-unique',
      VisualSubject.mathematics,
      'Gaussian elimination and a unique solution',
      MatrixElimination.uniqueExample,
      'Explore exact row operations, intersecting equations, rank and solution.',
      keywords: 'linear algebra equation system gaussian elimination rref rank',
    ),
    VisualModelEntry(
      'matrix-eliminate-infinite',
      VisualSubject.mathematics,
      'Underdetermined equations and null space',
      MatrixElimination.infiniteExample,
      'Explore free variables, particular solutions and null-space directions.',
      keywords: 'linear algebra rank deficiency null space free variables',
    ),
    VisualModelEntry(
      'matrix-eliminate-inconsistent',
      VisualSubject.mathematics,
      'Parallel equations and inconsistent systems',
      MatrixElimination.inconsistentExample,
      'See contradiction, augmented rank and why the system has no solution.',
      keywords: 'linear algebra inconsistent system parallel lines augmented rank contradiction',
    ),
    VisualModelEntry(
      'matrix-eliminate-inverse',
      VisualSubject.mathematics,
      'Determinant and inverse',
      MatrixElimination.inverseExample,
      'Reduce the augmented identity, inspect row operations and exact inverse.',
      keywords: 'matrix inverse determinant gauss jordan',
    ),
    VisualModelEntry(
      'matrix-product',
      VisualSubject.mathematics,
      'Rectangular matrix multiplication',
      MatrixStudy.productExample,
      'Multiply actual matrices, inspect each row-column dot product and test dimensions.',
      keywords: 'matrix linear algebra rectangular multiplication neural layer weights',
    ),
    VisualModelEntry(
      'matrix-transform',
      VisualSubject.mathematics,
      'Matrix-vector linear transformation',
      MatrixStudy.transformExample,
      'Explore a column combination and the transformed unit square.',
      keywords: 'matrix vector linear map shear basis transformation',
    ),
    VisualModelEntry(
      'vector-span',
      VisualSubject.mathematics,
      'Vector span and basis',
      VectorSpanStudy.example,
      'Explore linear combination, exact span membership, dimension and an orthonormal basis.',
      keywords: 'linear algebra vector space basis independence projection gram schmidt',
    ),
    VisualModelEntry(
      'vector-dependent',
      VisualSubject.mathematics,
      'Dependent vectors and target outside span',
      VectorSpanStudy.dependentExample,
      'Find redundant generators and distinguish exact rank from projected geometry.',
      keywords: 'linear dependence rank inconsistent equations',
    ),
    VisualModelEntry(
      'quadratic',
      VisualSubject.mathematics,
      'Quadratic function',
      'y = x²',
      'Graph an explicit quadratic relationship.',
      keywords: 'parabola algebra',
    ),
    VisualModelEntry(
      'reciprocal',
      VisualSubject.mathematics,
      'Reciprocal function',
      'y = 1/x',
      'Explore a graph with an undefined point.',
      keywords: 'rational asymptote algebra',
    ),
    VisualModelEntry(
      'parameter',
      VisualSubject.mathematics,
      'Parameterized function',
      'z = 2*x + a',
      'Explore a variable and editable parameter.',
      keywords: 'linear slope algebra',
    ),
    VisualModelEntry(
      'sine',
      VisualSubject.mathematics,
      'Sine function',
      'y = sin(x)',
      'Plot a trigonometric relationship.',
      keywords: 'trigonometry oscillation',
    ),
    VisualModelEntry(
      'scatter',
      VisualSubject.data,
      'Paired data and linear fit',
      DataStudy.example,
      'Scatter plot, means and descriptive least-squares fit.',
      keywords: 'statistics regression observations correlation',
    ),
  ];
  static List<VisualModelEntry> find(String query, VisualSubject? subject) =>
      List.unmodifiable(
        entries.where(
          (e) => (subject == null || e.subject == subject) && e.matches(query),
        ),
      );
}
