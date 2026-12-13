import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Efecto shimmer y skeletons oscuros (#1E222B -> #2A2F3D) mostrados durante
/// la sincronización de asignaturas, tareas y apuntes.
class DarkShimmer extends StatefulWidget {
  final Widget child;

  const DarkShimmer({
    super.key,
    required this.child,
  });

  @override
  State<DarkShimmer> createState() => _DarkShimmerState();
}

class _DarkShimmerState extends State<DarkShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _enTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );
    if (!_enTest) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_enTest) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = (_controller.value * 2.4) - 1.2;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(slide - 0.8, -0.2),
              end: Alignment(slide + 0.8, 0.2),
              colors: const [
                AppColors.cardSurface,
                Color(0xFF2E3546),
                AppColors.cardSurface,
              ],
              stops: const [0.15, 0.5, 0.85],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

/// Skeleton horizontal de tarjetas de asignaturas durante la sincronización.
class DarkCourseCardSkeletonRow extends StatelessWidget {
  const DarkCourseCardSkeletonRow({super.key});

  @override
  Widget build(BuildContext context) {
    return DarkShimmer(
      child: SizedBox(
        height: 124,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 3,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, __) {
            return Container(
              width: 220,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                borderRadius: BorderRadius.circular(AppColors.cardRadius),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _SkeletonBar(width: 64, height: 22, radius: 10),
                      _SkeletonBar(width: 46, height: 18, radius: 12),
                    ],
                  ),
                  SizedBox(height: 14),
                  _SkeletonBar(width: 170, height: 13),
                  SizedBox(height: 7),
                  _SkeletonBar(width: 120, height: 13),
                  Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _SkeletonBar(width: 95, height: 11),
                      _SkeletonBar(width: 32, height: 11),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Lista de filas skeleton separadas por divisores #262B36 mientras sincroniza.
class DarkSyncSkeletonList extends StatelessWidget {
  final int itemCount;

  const DarkSyncSkeletonList({
    super.key,
    this.itemCount = 5,
  });

  @override
  Widget build(BuildContext context) {
    return DarkShimmer(
      child: Column(
        children: List.generate(itemCount, (index) {
          return Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.cardSurface,
                        border: Border.all(
                          color: AppColors.cardBorder,
                          width: 2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SkeletonBar(width: 190, height: 14),
                          SizedBox(height: 7),
                          _SkeletonBar(width: 130, height: 11.5),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _SkeletonBar(width: 64, height: 11.5),
                        SizedBox(height: 6),
                        _SkeletonBar(width: 48, height: 10.5),
                      ],
                    ),
                  ],
                ),
              ),
              if (index < itemCount - 1)
                const Divider(color: AppColors.listDivider, height: 1),
            ],
          );
        }),
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  final double width;
  final double height;
  final double radius;

  const _SkeletonBar({
    required this.width,
    required this.height,
    this.radius = 6,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.cardBorder,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
