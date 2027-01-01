import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/onboarding_providers.dart';
import '../../../core/platform/platform_capabilities.dart';
import '../../../ui/student_shell.dart';

class OnboardingGate extends ConsumerWidget {
  const OnboardingGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(onboardingCompletedProvider)
        .when(
          data: (completed) =>
              completed ? const StudentShell() : const OnboardingScreen(),
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => const StudentShell(),
        );
  }
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _page = 0;
  bool _saving = false;

  List<_OnboardingPageData> get _pages {
    final handwritingAvailable =
        PlatformCapabilities.current().nativeDigitalInk;
    return [
      _OnboardingPageData(
        icon: Icons.draw_outlined,
        eyebrow: 'KEEP THE PEN',
        title: 'Write it your way.',
        description: handwritingAvailable
            ? 'Use a zoomable canvas for class notes, equations and diagrams. On Android and iOS, download the English handwriting model once. Recognition runs on-device; review suggestions because equations can be misread.'
            : 'Use a zoomable canvas for class notes, equations and diagrams. Saved ink and typed equations work here. On-device handwriting-to-text is available on Android and iOS; review recognition suggestions there because equations can be misread.',
      ),
      _OnboardingPageData(
        icon: Icons.auto_awesome,
        eyebrow: 'MAKE NOTES COMPUTABLE',
        title: 'Your notes can do more.',
        description: handwritingAvailable
            ? 'Review handwriting suggestions, then turn supported science problems into interactive models. Unsupported questions are never guessed.'
            : 'Enter equations to use local math recognition and turn supported science problems into interactive models. Unsupported questions are never guessed.',
      ),
      _OnboardingPageData(
        icon: Icons.school_outlined,
        eyebrow: 'START FREE',
        title: 'Study with your notes.',
        description: 'Local notes and supported visualizations work without an account. Optional account services are separate and not required to begin.',
      ),
    ];
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(onboardingRepositoryProvider).markIntroComplete();
      ref.invalidate(onboardingCompletedProvider);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save intro status: $error')),
        );
      }
    }
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
    setState(() => _page++);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final compactLayout = size.shortestSide < 600 || size.height < 520;
    final horizontalPadding = size.shortestSide < 600 ? 16.0 : 24.0;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            compactLayout ? 6 : 12,
            horizontalPadding,
            compactLayout ? 12 : 20,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'SWORDNOTE',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _saving ? null : _finish,
                    child: const Text('Skip intro'),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (value) => setState(() => _page = value),
                  itemBuilder: (context, index) {
                    final item = _pages[index];
                    final titleStyle = compactLayout
                        ? Theme.of(context).textTheme.headlineSmall
                        : Theme.of(context).textTheme.headlineMedium;
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: compactLayout ? 80 : 104,
                                height: compactLayout ? 80 : 104,
                                decoration: BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: colors.primary.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Icon(
                                  item.icon,
                                  size: compactLayout ? 40 : 48,
                                  color: colors.primary,
                                ),
                              ),
                              SizedBox(height: compactLayout ? 16 : 32),
                              Text(
                                item.eyebrow,
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      color: colors.primary,
                                      letterSpacing: 2,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              SizedBox(height: compactLayout ? 8 : 12),
                              Text(
                                item.title,
                                textAlign: TextAlign.center,
                                style: titleStyle?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: compactLayout ? 10 : 16),
                              Text(
                                item.description,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(color: colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _pages.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: index == _page ? 24 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: index == _page
                          ? colors.primary
                          : colors.onSurface.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ),
              SizedBox(height: compactLayout ? 12 : 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _next,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      _saving
                          ? 'Saving…'
                          : _page == _pages.length - 1
                          ? 'Get started'
                          : 'Continue',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
}
