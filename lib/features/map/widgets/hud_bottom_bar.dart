import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/app_theme.dart';
import '../../cameras/cameras_provider.dart';
import '../../flights/flights_provider.dart';
import '../../seismic/seismic_provider.dart';
import '../../ships/ships_provider.dart';

class HudBottomBar extends ConsumerStatefulWidget {
  const HudBottomBar({super.key});

  @override
  ConsumerState<HudBottomBar> createState() => _HudBottomBarState();
}

class _HudBottomBarState extends ConsumerState<HudBottomBar> {
  late Timer _timer;
  late DateTime _utcNow;

  @override
  void initState() {
    super.initState();
    _utcNow = DateTime.now().toUtc();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _utcNow = DateTime.now().toUtc());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock = DateFormat('HH:mm:ss').format(_utcNow);
    final seismic = ref.watch(seismicProvider);
    final flights = ref.watch(flightsProvider);
    final ships = ref.watch(shipsProvider);
    final cameras = ref.watch(camerasProvider);

    final staleTimes = <DateTime>[
      if (flights.isStale && flights.lastUpdated != null)
        flights.lastUpdated!,
      if (ships.isStale && ships.lastUpdated != null)
        ships.lastUpdated!,
      if (cameras.isStale && cameras.lastUpdated != null)
        cameras.lastUpdated!,
      if (seismic.isStale && seismic.lastUpdated != null)
        seismic.lastUpdated!,
    ];
    final oldestStale = staleTimes.isEmpty
        ? null
        : staleTimes.reduce((a, b) => a.isBefore(b) ? a : b);

    return Container(
      height: 30,
      decoration: const BoxDecoration(
        color: AppColors.panel,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Text('TUSCANY v1.0', style: AppTheme.mono(size: 11)),
          const SizedBox(width: 20),
          _countLabel('flights', flights.flights.length),
          _countLabel('satellites', 0),
          _countLabel('ships', ships.ships.length),
          _countLabel('wildfire', 0),
          _countLabel('seismic', seismic.events.length),
          _countLabel('cameras', cameras.cameras.length),
          _countLabel('weather', 0),
          if (oldestStale != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                _staleText(oldestStale),
                style: AppTheme.mono(size: 11, color: AppColors.warn),
              ),
            ),
          const Spacer(),
          Text('UTC $clock', style: AppTheme.mono(size: 11)),
        ],
      ),
    );
  }

  Widget _countLabel(String name, int count) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Text(
        '$name $count',
        style: AppTheme.mono(size: 11, color: AppColors.textDim),
      ),
    );
  }

  String _staleText(DateTime lastUpdated) {
    final diff = DateTime.now().difference(lastUpdated);
    if (diff.inSeconds < 60) {
      return 'STALE ${diff.inSeconds}s ago';
    }
    if (diff.inMinutes < 60) {
      return 'STALE ${diff.inMinutes}m ago';
    }
    return 'STALE ${diff.inHours}h ago';
  }
}