import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/app_constants.dart';

/// Campus map screen with geofence zone visualization placeholder
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  bool _showZones = true;
  bool _showMarker = true;
  String _selectedZone = 'CS Department';

  final _zones = [
    'CS Department',
    'Main Library',
    'Science Block',
    'Admin Block',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Stack(
          children: [
            // ── Map placeholder ──────────────────────────────────────────
            _MapPlaceholder(
              showZones: _showZones,
              showMarker: _showMarker,
              selectedZone: _selectedZone,
            ),

            // ── Top bar ──────────────────────────────────────────────────
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _MapTopBar(
                showZones: _showZones,
                showMarker: _showMarker,
                onToggleZones: () =>
                    setState(() => _showZones = !_showZones),
                onToggleMarker: () =>
                    setState(() => _showMarker = !_showMarker),
              ),
            ),

            // ── Zone selector ────────────────────────────────────────────
            Positioned(
              top: 80,
              left: AppConstants.pagePaddingH,
              right: AppConstants.pagePaddingH,
              child: _ZoneSelector(
                zones: _zones,
                selected: _selectedZone,
                onSelect: (z) => setState(() => _selectedZone = z),
              ),
            ),

            // ── Bottom info card ─────────────────────────────────────────
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _BottomInfoCard(selectedZone: _selectedZone),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Map placeholder ───────────────────────────────────────────────────────────

class _MapPlaceholder extends StatelessWidget {
  const _MapPlaceholder({
    required this.showZones,
    required this.showMarker,
    required this.selectedZone,
  });

  final bool showZones;
  final bool showMarker;
  final String selectedZone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: const Color(0xFFE8F0E8),
      child: Stack(
        children: [
          // Grid lines (map-like)
          CustomPaint(
            size: Size(MediaQuery.of(context).size.width,
                MediaQuery.of(context).size.height),
            painter: _MapGridPainter(),
          ),

          // Roads
          CustomPaint(
            size: Size(MediaQuery.of(context).size.width,
                MediaQuery.of(context).size.height),
            painter: _RoadsPainter(),
          ),

          // Geofence polygon overlay
          if (showZones)
            CustomPaint(
              size: Size(MediaQuery.of(context).size.width,
                  MediaQuery.of(context).size.height),
              painter: _GeofencePainter(),
            ),

          // Buildings
          ..._buildingPositions(context).map((b) => Positioned(
                left: b['x'] as double,
                top: b['y'] as double,
                child: _BuildingBlock(
                  label: b['label'] as String,
                  width: b['w'] as double,
                  height: b['h'] as double,
                  isSelected: b['label'] == selectedZone,
                ),
              )),

          // Current location marker
          if (showMarker)
            Positioned(
              left: MediaQuery.of(context).size.width * 0.48,
              top: MediaQuery.of(context).size.height * 0.42,
              child: _LocationMarker(),
            ),

          // Map attribution
          Positioned(
            bottom: 220,
            right: 12,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.8),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '© Campus Map',
                style: AppTextStyles.caption,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _buildingPositions(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;
    return [
      {
        'label': 'CS Department',
        'x': w * 0.35,
        'y': h * 0.3,
        'w': 100.0,
        'h': 70.0,
      },
      {
        'label': 'Main Library',
        'x': w * 0.55,
        'y': h * 0.25,
        'w': 80.0,
        'h': 60.0,
      },
      {
        'label': 'Science Block',
        'x': w * 0.2,
        'y': h * 0.45,
        'w': 90.0,
        'h': 65.0,
      },
      {
        'label': 'Admin Block',
        'x': w * 0.55,
        'y': h * 0.45,
        'w': 85.0,
        'h': 55.0,
      },
    ];
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD4E4D4)
      ..strokeWidth = 0.5;

    const spacing = 40.0;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class _RoadsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    // Horizontal roads
    canvas.drawLine(
        Offset(0, size.height * 0.38),
        Offset(size.width, size.height * 0.38),
        paint);
    canvas.drawLine(
        Offset(0, size.height * 0.6),
        Offset(size.width, size.height * 0.6),
        paint);

    // Vertical roads
    canvas.drawLine(
        Offset(size.width * 0.3, 0),
        Offset(size.width * 0.3, size.height),
        paint);
    canvas.drawLine(
        Offset(size.width * 0.65, 0),
        Offset(size.width * 0.65, size.height),
        paint);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _GeofencePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = AppColors.primary.withOpacity(0.08)
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = AppColors.primary.withOpacity(0.5)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(size.width * 0.15, size.height * 0.2)
      ..lineTo(size.width * 0.75, size.height * 0.18)
      ..lineTo(size.width * 0.82, size.height * 0.55)
      ..lineTo(size.width * 0.6, size.height * 0.65)
      ..lineTo(size.width * 0.12, size.height * 0.62)
      ..close();

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _BuildingBlock extends StatelessWidget {
  const _BuildingBlock({
    required this.label,
    required this.width,
    required this.height,
    required this.isSelected,
  });

  final String label;
  final double width;
  final double height;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primary.withOpacity(0.3)
            : const Color(0xFFB8CEB8),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isSelected ? AppColors.primary : const Color(0xFF8AAA8A),
          width: isSelected ? 2 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                )
              ]
            : null,
      ),
      child: Center(
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: isSelected ? AppColors.primary : const Color(0xFF4A6A4A),
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 9,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _LocationMarker extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.15),
            shape: BoxShape.circle,
          ),
        )
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .scale(
              begin: const Offset(0.8, 0.8),
              end: const Offset(1.2, 1.2),
              duration: 1500.ms,
              curve: Curves.easeInOut,
            ),
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.4),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Top bar ───────────────────────────────────────────────────────────────────

class _MapTopBar extends StatelessWidget {
  const _MapTopBar({
    required this.showZones,
    required this.showMarker,
    required this.onToggleZones,
    required this.onToggleMarker,
  });

  final bool showZones;
  final bool showMarker;
  final VoidCallback onToggleZones;
  final VoidCallback onToggleMarker;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.pagePaddingH, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.background,
            AppColors.background.withOpacity(0),
          ],
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadowDark,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(Icons.arrow_back_rounded,
                  color: AppColors.textPrimary, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadowDark,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded,
                      color: AppColors.textTertiary, size: 18),
                  const SizedBox(width: 8),
                  Text('Search campus...',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textTertiary)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Toggle zones
          _MapToggleButton(
            icon: Icons.layers_outlined,
            isActive: showZones,
            onTap: onToggleZones,
            tooltip: 'Zones',
          ),
          const SizedBox(width: 8),
          // Toggle marker
          _MapToggleButton(
            icon: Icons.my_location_rounded,
            isActive: showMarker,
            onTap: onToggleMarker,
            tooltip: 'Me',
          ),
        ],
      ),
    );
  }
}

class _MapToggleButton extends StatelessWidget {
  const _MapToggleButton({
    required this.icon,
    required this.isActive,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? AppColors.primary : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadowDark,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: isActive ? Colors.white : AppColors.textSecondary,
          size: 18,
        ),
      ),
    );
  }
}

// ── Zone selector ─────────────────────────────────────────────────────────────

class _ZoneSelector extends StatelessWidget {
  const _ZoneSelector({
    required this.zones,
    required this.selected,
    required this.onSelect,
  });

  final List<String> zones;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: zones.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final z = zones[i];
          final isSelected = z == selected;
          return GestureDetector(
            onTap: () => onSelect(z),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.border,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadowDark,
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                z,
                style: AppTextStyles.labelMedium.copyWith(
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                  fontWeight:
                      isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Bottom info card ──────────────────────────────────────────────────────────

class _BottomInfoCard extends StatelessWidget {
  const _BottomInfoCard({required this.selectedZone});

  final String selectedZone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowDark,
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.location_on_rounded,
                    color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(selectedZone,
                        style: AppTextStyles.headlineSmall),
                    Text('State University of Technology',
                        style: AppTextStyles.bodySmall),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.successLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'In Range',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Info row
          Row(
            children: [
              _MapInfoChip(
                icon: Icons.straighten_rounded,
                label: '±4.2m accuracy',
              ),
              const SizedBox(width: 8),
              _MapInfoChip(
                icon: Icons.people_outline_rounded,
                label: '4 zones',
              ),
              const SizedBox(width: 8),
              _MapInfoChip(
                icon: Icons.update_rounded,
                label: 'Live',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MapInfoChip extends StatelessWidget {
  const _MapInfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Text(label, style: AppTextStyles.caption),
        ],
      ),
    );
  }
}
