import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const CatSwiperApp());

class CatSwiperApp extends StatelessWidget {
  const CatSwiperApp({super.key, this.httpClient});

  /// Optional injection for tests.
  final http.Client? httpClient;

  @override
  Widget build(BuildContext context) {
    const seedPurple = Color(0xFF7C3AED);
    return MaterialApp(
      title: 'MeowFinder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedPurple,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F2FF),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
      ),
      home: SwiperHomePage(httpClient: httpClient),
    );
  }
}

class SwiperHomePage extends StatefulWidget {
  const SwiperHomePage({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<SwiperHomePage> createState() => _SwiperHomePageState();
}

class CataasCat {
  const CataasCat({
    required this.id,
    required this.tags,
  });

  final String id;
  final List<String> tags;

  factory CataasCat.fromJson(Map<String, dynamic> json) {
    final idValue = (json['id'] ?? json['_id'])?.toString();
    if (idValue == null || idValue.trim().isEmpty) {
      throw const FormatException('Missing cat id');
    }

    final tagsValue = json['tags'];
    final tags = (tagsValue is List) ? tagsValue.whereType<String>().toList() : <String>[];

    return CataasCat(
      id: idValue,
      tags: tags,
    );
  }

  String get imageUrl => 'https://cataas.com/cat/$id';
}

class _SwiperHomePageState extends State<SwiperHomePage> {
  static const int _limit = 10;
  static const int _pageSize = 60;
  static const int _maxAttempts = 10;
  static const int _maxSkip = 5000;

  late final http.Client _client = widget.httpClient ?? http.Client();
  final Random _rng = Random();

  List<CataasCat> _cats = const [];
  final List<CataasCat> _liked = [];
  final List<CataasCat> _disliked = [];
  final Set<String> _seenCatIds = <String>{};

  bool _isLoading = true;
  String? _loadError;
  bool _isFinished = false;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _fetchCats();
  }

  @override
  void dispose() {
    if (widget.httpClient == null) {
      _client.close();
    }
    super.dispose();
  }

  Future<List<CataasCat>> _getCatsFromApi({required int limit, required int skip}) async {
    final uri = Uri.https('cataas.com', '/api/cats', {
      'limit': '$limit',
      'skip': '$skip',
      // Defeat overly aggressive caching (helps with "randomness").
      '_': '${DateTime.now().millisecondsSinceEpoch}',
    });

    final response = await _client.get(uri);
    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode}');
    }

    final decoded = json.decode(response.body);
    if (decoded is! List) {
      throw const FormatException('Unexpected response format');
    }

    final cats = <CataasCat>[];
    for (final item in decoded) {
      if (item is Map<String, dynamic>) {
        try {
          cats.add(CataasCat.fromJson(item));
        } catch (_) {
          // Skip invalid items.
        }
      }
    }
    return cats;
  }

  Future<List<CataasCat>> _buildUnseenStack() async {
    final pool = <String, CataasCat>{};

    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      final skip = _rng.nextInt(_maxSkip + 1);
      final page = await _getCatsFromApi(limit: _pageSize, skip: skip);

      for (final cat in page) {
        if (_seenCatIds.contains(cat.id)) continue;
        pool.putIfAbsent(cat.id, () => cat);
      }

      if (pool.length >= _limit) break;
    }

    final candidates = pool.values.toList()..shuffle(_rng);
    if (candidates.isEmpty) return const [];
    return candidates.take(_limit).toList();
  }

  Future<void> _fetchCats({bool resetHistory = false}) async {
    setState(() {
      _isLoading = true;
      _loadError = null;
      _isFinished = false;
      _currentIndex = 0;
      _cats = const [];
      _liked.clear();
      _disliked.clear();
    });

    if (resetHistory) {
      _seenCatIds.clear();
    }

    try {
      final cats = await _buildUnseenStack();
      if (cats.isNotEmpty) {
        _seenCatIds.addAll(cats.map((c) => c.id));
      }

      if (!mounted) return;
      setState(() {
        _cats = cats;
        _isLoading = false;
        _loadError = cats.isEmpty
            ? 'No new cats left to show. You can reset history to see cats again.'
            : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Failed to load cats: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: cs.surface.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: cs.primary.withValues(alpha: 0.22)),
                boxShadow: [
                  BoxShadow(
                    color: cs.primary.withValues(alpha: 0.10),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'MEOW FINDER',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.2,
                            color: cs.primary,
                          ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 34,
                      height: 34,
                      child: Image.asset(
                        'assets/images/caticon.webp',
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/bg.jpg',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
            ),
          ),
          SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _isLoading
                  ? Center(child: CircularProgressIndicator(color: cs.primary))
                  : (_loadError != null)
                      ? _ErrorView(
                          message: _loadError!,
                          onRetry: _fetchCats,
                          secondaryActionLabel: 'Reset history',
                          onSecondaryAction: () => _fetchCats(resetHistory: true),
                        )
                      : (_isFinished)
                          ? _SummaryView(
                              totalCount: _cats.length,
                              liked: _liked,
                              dislikedCount: _disliked.length,
                              onRestart: _fetchCats,
                            )
                          : _SwipeView(
                              cats: _cats,
                              currentIndex: _currentIndex,
                              onSwipe: (previousIndex, currentIndex, direction) {
                                final cat = _cats[previousIndex];
                                if (direction == CardSwiperDirection.right) {
                                  _liked.add(cat);
                                } else if (direction == CardSwiperDirection.left) {
                                  _disliked.add(cat);
                                }

                                final swipedCount = _liked.length + _disliked.length;
                                final finished = swipedCount >= _cats.length;
                                setState(() {
                                  // Track progress based on swipes, not swiper index,
                                  // so we always reach the summary after the last card.
                                  _currentIndex = swipedCount.clamp(0, _cats.length);
                                  _isFinished = finished;
                                });

                                return true;
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwipeView extends StatelessWidget {
  const _SwipeView({
    required this.cats,
    required this.currentIndex,
    required this.onSwipe,
  });

  final List<CataasCat> cats;
  final int currentIndex;
  final CardSwiperOnSwipe onSwipe;

  @override
  Widget build(BuildContext context) {
    final progress = cats.isEmpty ? 0.0 : (currentIndex / cats.length).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: [
          const _InteractiveInstructionHint(),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(value: progress),
          ),
          const SizedBox(height: 10),
          Text(
            '${(currentIndex + 1).clamp(1, cats.length)} / ${cats.length}',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 14),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: CardSwiper(
                  cardsCount: cats.length,
                  numberOfCardsDisplayed: cats.length >= 3 ? 3 : cats.length,
                  threshold: 90,
                  allowedSwipeDirection: const AllowedSwipeDirection.symmetric(horizontal: true),
                  onSwipe: onSwipe,
                  cardBuilder: (context, index, hPct, vPct) => _CatCard(
                    cat: cats[index],
                    horizontalOffsetPercentage: hPct,
                    verticalOffsetPercentage: vPct,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatCard extends StatelessWidget {
  const _CatCard({
    required this.cat,
    required this.horizontalOffsetPercentage,
    required this.verticalOffsetPercentage,
  });

  final CataasCat cat;
  final int horizontalOffsetPercentage;
  final int verticalOffsetPercentage;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final provider = NetworkImage(cat.imageUrl);

    final h = horizontalOffsetPercentage;
    final intensity = (h.abs() / 100.0).clamp(0.0, 1.0);
    final accent = (h > 0)
        ? const Color(0xFF00E676)
        : (h < 0)
            ? const Color(0xFFFF5252)
            : Colors.transparent;

    final borderWidth = lerpDouble(0, 6, intensity) ?? 0;
    final borderColor = accent.withValues(alpha: 0.90 * intensity);
    final glowColor = accent.withValues(alpha: 0.22 * intensity);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 70),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: intensity <= 0
            ? const []
            : [
                BoxShadow(
                  color: glowColor,
                  blurRadius: 26 + (38 * intensity),
                  spreadRadius: 2 + (2 * intensity),
                  offset: Offset(0, 10 * intensity),
                ),
                BoxShadow(
                  color: accent.withValues(alpha: 0.10 * intensity),
                  blurRadius: 70,
                  spreadRadius: 0,
                  offset: const Offset(0, 0),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: BoxDecoration(color: cs.surfaceContainerHighest),
          child: Stack(
            fit: StackFit.expand,
            children: [
            // Cute blurred background to fill the card without cropping the main image.
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Image(
                image: provider,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(color: cs.surfaceContainerHighest.withValues(alpha: 0.22)),
              child: Image(
                image: provider,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Text(
                      'Image failed to load',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  );
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(child: CircularProgressIndicator(color: cs.primary));
                },
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x66000000),
                    Color(0x00000000),
                    Color(0x99000000),
                  ],
                ),
              ),
            ),
            if (intensity > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: borderColor, width: borderWidth),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 16,
              top: 16,
              child: _CornerPill(
                label: 'NOPE',
                foreground: const Color(0xFFFF5252),
              ),
            ),
            Positioned(
              right: 16,
              top: 16,
              child: _CornerPill(
                label: 'LIKE',
                foreground: const Color(0xFF00E676),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tags',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: (cat.tags.isEmpty ? const ['(no tags)'] : cat.tags.take(6)).map((t) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                        ),
                        child: Text(
                          t,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _CornerPill extends StatelessWidget {
  const _CornerPill({
    required this.label,
    required this.foreground,
  });

  final String label;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: foreground.withValues(alpha: 0.9), width: 1.6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
            ),
      ),
    );
  }
}

class _SummaryView extends StatelessWidget {
  const _SummaryView({
    required this.totalCount,
    required this.liked,
    required this.dislikedCount,
    required this.onRestart,
  });

  final int totalCount;
  final List<CataasCat> liked;
  final int dislikedCount;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final topTags = _topTags(liked, limit: 6);
    final likeCount = liked.length;
    final passCount = dislikedCount;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: cs.surface.withValues(alpha: 0.70),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: cs.primary.withValues(alpha: 0.20)),
                      boxShadow: [
                        BoxShadow(
                          color: cs.primary.withValues(alpha: 0.12),
                          blurRadius: 18,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Image.asset(
                      'assets/images/caticon.webp',
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _GradientTitleText(
                          'Purr-fect summary',
                          colors: const [
                            Color(0xFF7C3AED), // purple
                            Color(0xFFEC4899), // pink
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'You liked $likeCount of $totalCount cats • Passed $passCount',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        cs.primary.withValues(alpha: 0.22),
                        cs.secondary.withValues(alpha: 0.18),
                      ],
                    ),
                    border: Border.all(color: cs.primary.withValues(alpha: 0.18)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        _SummaryStatPill(
                          label: 'LIKED',
                          value: '$likeCount',
                          icon: Icons.favorite_rounded,
                          color: const Color(0xFFEC4899),
                        ),
                        const SizedBox(width: 12),
                        _SummaryStatPill(
                          label: 'PASSED',
                          value: '$passCount',
                          icon: Icons.close_rounded,
                          color: const Color(0xFF64748B),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Your top tags',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              if (topTags.isEmpty)
                Text(
                  'No tags yet — like a few cats to learn your preferences.',
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: topTags.map((t) => Chip(label: Text(t))).toList(),
                ),
              const SizedBox(height: 18),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: onRestart,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Start over'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: cs.primary,
                      foregroundColor: Colors.white,
                      elevation: 2,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      textStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Your liked cats',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Tip: hover over a card to make it wiggle.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              if (liked.isEmpty)
                const Text('No likes this round.')
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final maxWidth = constraints.maxWidth;
                    final columns = maxWidth >= 980
                        ? 4
                        : (maxWidth >= 720)
                            ? 3
                            : 2;

                    return MasonryGridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      clipBehavior: Clip.none,
                      crossAxisCount: columns,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      itemCount: liked.length,
                      itemBuilder: (context, index) {
                        final cat = liked[index];
                        return _HoverTiltCard(
                          borderRadius: 16,
                          child: _AdaptiveNetworkImageCard(
                            url: cat.imageUrl,
                            borderRadius: 16,
                          ),
                        );
                      },
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryStatPill extends StatelessWidget {
  const _SummaryStatPill({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              cs.surface.withValues(alpha: 0.88),
              color.withValues(alpha: 0.10),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.28), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color.withValues(alpha: 0.26),
                    color.withValues(alpha: 0.10),
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GradientTitleText extends StatelessWidget {
  const _GradientTitleText(
    this.text, {
    required this.colors,
  });

  final String text;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.displaySmall ?? const TextStyle(fontSize: 40);

    return Text(
      text,
      style: base.copyWith(
        fontSize: 44,
        height: 1.05,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.4,
        foreground: Paint()
          ..shader = LinearGradient(colors: colors).createShader(
            const Rect.fromLTWH(0, 0, 320, 70),
          ),
        shadows: [
          const Shadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
    );
  }
}

class _InteractiveInstructionHint extends StatefulWidget {
  const _InteractiveInstructionHint();

  @override
  State<_InteractiveInstructionHint> createState() => _InteractiveInstructionHintState();
}

class _InteractiveInstructionHintState extends State<_InteractiveInstructionHint> {
  bool _hovering = false;

  void _showTip() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Tip: swipe RIGHT to like, swipe LEFT to pass.'),
          duration: Duration(milliseconds: 1400),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: GestureDetector(
          onTap: _showTip,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: cs.surface.withValues(alpha: _hovering ? 0.92 : 0.80),
              border: Border.all(color: cs.primary.withValues(alpha: _hovering ? 0.30 : 0.18), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withValues(alpha: _hovering ? 0.16 : 0.08),
                  blurRadius: _hovering ? 20 : 12,
                  offset: Offset(0, _hovering ? 10 : 6),
                ),
              ],
            ),
            child: AnimatedScale(
              scale: _hovering ? 1.03 : 1.0,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swipe_rounded, size: 20, color: cs.primary),
                  const SizedBox(width: 10),
                  Text(
                    'Swipe right to like',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                          color: cs.onSurface,
                        ),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.favorite_rounded, size: 18, color: const Color(0xFF00E676)),
                  const SizedBox(width: 12),
                  Container(
                    width: 1,
                    height: 18,
                    color: cs.outlineVariant.withValues(alpha: 0.65),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Swipe left to pass',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                          color: cs.onSurface,
                        ),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.close_rounded, size: 18, color: const Color(0xFFFF5252)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HoverTiltCard extends StatefulWidget {
  const _HoverTiltCard({
    required this.child,
    required this.borderRadius,
  });

  final Widget child;
  final double borderRadius;

  @override
  State<_HoverTiltCard> createState() => _HoverTiltCardState();
}

class _HoverTiltCardState extends State<_HoverTiltCard> {
  bool _hovering = false;
  Offset _pos = Offset.zero;
  Size _size = Size.zero;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final dx = _size.width <= 0 ? 0.0 : (_pos.dx / _size.width) - 0.5;
    final dy = _size.height <= 0 ? 0.0 : (_pos.dy / _size.height) - 0.5;

    // More obvious tilt + lift + scale for a "wiggle" feel.
    final tiltX = _hovering ? (-dy * 0.26) : 0.0;
    final tiltY = _hovering ? (dx * 0.30) : 0.0;
    final scale = _hovering ? 1.06 : 1.0;
    final liftY = _hovering ? -10.0 : 0.0;
    final nudgeX = _hovering ? (dx * 10.0) : 0.0;

    final transform = Matrix4.identity()
      ..setEntry(3, 2, 0.0016)
      ..translate(nudgeX, liftY)
      ..rotateX(tiltX)
      ..rotateY(tiltY);

    void syncSizeFromBox() {
      final box = context.findRenderObject();
      if (box is RenderBox) {
        _size = box.size;
      }
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (e) => setState(() {
        syncSizeFromBox();
        _hovering = true;
        _pos = e.localPosition;
      }),
      onHover: (e) => setState(() {
        syncSizeFromBox();
        _pos = e.localPosition;
      }),
      onExit: (_) => setState(() {
        _hovering = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapDown: (d) => setState(() {
          syncSizeFromBox();
          _hovering = true;
          _pos = d.localPosition;
        }),
        onTapUp: (_) => setState(() => _hovering = false),
        onTapCancel: () => setState(() => _hovering = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          transform: transform,
          transformAlignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            boxShadow: [
              BoxShadow(
                color: (_hovering ? cs.primary : Colors.black).withValues(alpha: _hovering ? 0.22 : 0.10),
                blurRadius: _hovering ? 34 : 14,
                offset: Offset(0, _hovering ? 18 : 8),
              ),
            ],
          ),
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _AdaptiveNetworkImageCard extends StatefulWidget {
  const _AdaptiveNetworkImageCard({
    required this.url,
    required this.borderRadius,
  });

  final String url;
  final double borderRadius;

  @override
  State<_AdaptiveNetworkImageCard> createState() => _AdaptiveNetworkImageCardState();
}

class _AdaptiveNetworkImageCardState extends State<_AdaptiveNetworkImageCard> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  double? _aspectRatio;
  bool _hadError = false;
  bool _resolvedOnce = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Safe place to read MediaQuery via createLocalImageConfiguration(context).
    if (!_resolvedOnce) {
      _resolvedOnce = true;
      _resolve();
    }
  }

  @override
  void didUpdateWidget(covariant _AdaptiveNetworkImageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _aspectRatio = null;
      _hadError = false;
      _resolve();
    }
  }

  void _resolve() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }

    final provider = NetworkImage(widget.url);
    final stream = provider.resolve(createLocalImageConfiguration(context));
    _stream = stream;

    _listener = ImageStreamListener(
      (info, _) {
        final w = info.image.width.toDouble();
        final h = info.image.height.toDouble();
        final ratio = (h == 0) ? 1.0 : (w / h);
        // Clamp extreme ratios so one extra-tall/wide image doesn't wreck the layout.
        final clamped = ratio.isFinite ? ratio.clamp(0.55, 1.85) : 1.0;
        if (!mounted) return;
        setState(() {
          _aspectRatio = clamped;
        });
      },
      onError: (_, __) {
        if (!mounted) return;
        setState(() {
          _hadError = true;
          _aspectRatio = 1.0;
        });
      },
    );

    stream.addListener(_listener!);
  }

  @override
  void dispose() {
    if (_listener != null) {
      _stream?.removeListener(_listener!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ratio = _aspectRatio ?? 1.0;
    final provider = NetworkImage(widget.url);

    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: DecoratedBox(
          decoration: BoxDecoration(color: cs.surfaceContainerHighest),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!_hadError)
                Image(
                  image: provider,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.00),
                      Colors.black.withValues(alpha: 0.15),
                    ],
                  ),
                ),
              ),
              if (_aspectRatio == null && !_hadError)
                Center(child: CircularProgressIndicator(color: cs.primary)),
              if (_hadError)
                Center(
                  child: Text(
                    'Image failed to load',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final String message;
  final VoidCallback onRetry;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
                if (secondaryActionLabel != null && onSecondaryAction != null)
                  OutlinedButton.icon(
                    onPressed: onSecondaryAction,
                    icon: const Icon(Icons.restart_alt),
                    label: Text(secondaryActionLabel!),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

List<String> _topTags(List<CataasCat> liked, {required int limit}) {
  final counts = <String, int>{};
  for (final cat in liked) {
    for (final tag in cat.tags) {
      if (tag.trim().isEmpty) continue;
      counts[tag] = (counts[tag] ?? 0) + 1;
    }
  }

  final sorted = counts.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      if (byCount != 0) return byCount;
      return a.key.compareTo(b.key);
    });

  return sorted.take(limit).map((e) => e.key).toList();
}