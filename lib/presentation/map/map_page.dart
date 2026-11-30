import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/di/injection.dart';
import '../../core/l10n/app_strings.dart';
import '../../domain/entities/library_location.dart';
import '../../domain/repositories/geo_repository.dart';
import 'map_cubit.dart';

/// Неделя 9: карта библиотек и мест для чтения рядом с пользователем.
///
/// Карта — flutter_map + тайлы OpenStreetMap (работает на Android, Web и Windows
/// без API-ключа). Маркеры, управление камерой (MapController) и информационное
/// окно (карточка выбранного места) — аналог Google Maps Marker / InfoWindow.
class MapPage extends StatelessWidget {
  const MapPage({super.key, this.tileProvider});

  /// Источник тайлов; в widget-тестах подменяется, чтобы не ходить в сеть.
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<MapCubit>(
      create: (_) => getIt<MapCubit>()..load(),
      child: MapView(tileProvider: tileProvider),
    );
  }
}

class MapView extends StatefulWidget {
  const MapView({super.key, this.tileProvider});

  final TileProvider? tileProvider;

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  final MapController _mapController = MapController();
  bool _mapReady = false;
  bool _isListView = false;

  void _moveCamera(double lat, double lng, double zoom) {
    if (_mapReady && !_isListView) _mapController.move(LatLng(lat, lng), zoom);
  }

  void _showLocation(LibraryLocation loc) {
    context.read<MapCubit>().select(loc.id);
    if (_isListView) {
      // Карта создаётся заново и откроется сразу на выбранном месте (initialCenter).
      setState(() {
        _isListView = false;
        _mapReady = false;
      });
    } else {
      _moveCamera(loc.latitude, loc.longitude, 15);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return BlocConsumer<MapCubit, MapState>(
      listenWhen: (prev, curr) => prev.position != curr.position,
      listener: (context, state) =>
          _moveCamera(state.position.latitude, state.position.longitude, 13),
      builder: (context, state) {
        final cubit = context.read<MapCubit>();
        return Scaffold(
          appBar: AppBar(
            title: Text(s.mapTitle),
            actions: [
              IconButton(
                tooltip: _isListView ? s.showMap : s.showList,
                icon: Icon(_isListView ? Icons.map_outlined : Icons.view_list_rounded),
                onPressed: () => setState(() {
                  _isListView = !_isListView;
                  _mapReady = false;
                }),
              ),
              IconButton(
                tooltip: s.updateLocation,
                icon: const Icon(Icons.my_location),
                onPressed: state.status == MapStatus.loading ? null : cubit.refreshLocation,
              ),
            ],
          ),
          body: Column(
            children: [
              _FilterChips(selected: state.filter, onSelected: cubit.setFilter),
              if (state.status == MapStatus.ready && !state.position.isReal)
                _PermissionBanner(
                  access: state.position.access,
                  onRetry: cubit.refreshLocation,
                  onOpenSettings: cubit.openSettings,
                ),
              if (state.status == MapStatus.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: _isListView
                    ? _LocationList(state: state, onTap: _showLocation)
                    : _buildMap(context, state),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMap(BuildContext context, MapState state) {
    final s = context.s;
    final selected = state.selected;
    final center = selected != null
        ? LatLng(selected.latitude, selected.longitude)
        : LatLng(state.position.latitude, state.position.longitude);

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: selected != null ? 15 : 13,
            onMapReady: () => _mapReady = true,
            onTap: (_, __) => context.read<MapCubit>().select(null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'kz.almau.reading_tracker',
              tileProvider: widget.tileProvider,
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: LatLng(state.position.latitude, state.position.longitude),
                  width: 44,
                  height: 44,
                  child: Tooltip(message: s.youAreHere, child: const _UserMarker()),
                ),
                for (final loc in state.visible)
                  Marker(
                    point: LatLng(loc.latitude, loc.longitude),
                    width: 44,
                    height: 44,
                    child: GestureDetector(
                      onTap: () => _showLocation(loc),
                      child: LocationMarker(type: loc.type, isSelected: state.selectedId == loc.id),
                    ),
                  ),
              ],
            ),
            const RichAttributionWidget(
              attributions: [TextSourceAttribution('OpenStreetMap contributors')],
            ),
          ],
        ),
        if (selected != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              child: LocationInfoCard(
                location: selected,
                distanceKm: state.distanceTo(selected),
                onClose: () => context.read<MapCubit>().select(null),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final LocationType? selected;
  final ValueChanged<LocationType?> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final items = <(LocationType?, IconData?, String)>[
      (null, null, s.allPlaces),
      (LocationType.library, Icons.local_library_outlined, s.libraries),
      (LocationType.bookstore, Icons.menu_book_outlined, s.bookstores),
      (LocationType.readingCafe, Icons.coffee_outlined, s.coworkings),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          for (final (type, icon, label) in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: icon == null ? null : Icon(icon, size: 18),
                label: Text(label),
                selected: selected == type,
                onSelected: (_) => onSelected(type),
              ),
            ),
        ],
      ),
    );
  }
}

/// Корректная обработка отказа в разрешении: объяснение и действие.
class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({
    required this.access,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final LocationAccess access;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final scheme = Theme.of(context).colorScheme;
    final (message, action, onAction) = switch (access) {
      LocationAccess.denied => (s.locationDenied, s.allowAccess, onRetry),
      LocationAccess.deniedForever => (s.locationDeniedForever, s.openSettings, onOpenSettings),
      LocationAccess.serviceDisabled => (s.locationServiceDisabled, s.openSettings, onOpenSettings),
      _ => (s.locationUnavailable, s.retry, onRetry),
    };
    return MaterialBanner(
      backgroundColor: scheme.tertiaryContainer,
      leading: Icon(Icons.location_off_outlined, color: scheme.onTertiaryContainer),
      content: Text(message, style: TextStyle(color: scheme.onTertiaryContainer)),
      actions: [TextButton(onPressed: onAction, child: Text(action))],
    );
  }
}

class _LocationList extends StatelessWidget {
  const _LocationList({required this.state, required this.onTap});

  final MapState state;
  final ValueChanged<LibraryLocation> onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final list = state.visible;
    if (list.isEmpty) return Center(child: Text(s.noPlacesFound));

    final theme = Theme.of(context);
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final loc = list[index];
        return Card(
          child: ListTile(
            leading: LocationMarker(type: loc.type),
            title: Text(loc.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${loc.address}\n${loc.openingHours}'),
            isThreeLine: true,
            trailing: Text(
              s.distanceKmShort(state.distanceTo(loc)),
              style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary),
            ),
            onTap: () => onTap(loc),
          ),
        );
      },
    );
  }
}

class _UserMarker extends StatelessWidget {
  const _UserMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.25),
        shape: BoxShape.circle,
      ),
      padding: const EdgeInsets.all(8),
      child: const DecoratedBox(
        decoration: BoxDecoration(color: Colors.blueAccent, shape: BoxShape.circle),
        child: SizedBox.expand(),
      ),
    );
  }
}

String locationTypeLabel(AppStrings s, LocationType type) => switch (type) {
      LocationType.library => s.locTypeLibrary,
      LocationType.bookstore => s.locTypeBookstore,
      LocationType.readingCafe => s.locTypeReadingCafe,
    };

class LocationMarker extends StatelessWidget {
  const LocationMarker({super.key, required this.type, this.isSelected = false});

  final LocationType type;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final color = switch (type) {
      LocationType.library => Colors.deepPurple,
      LocationType.bookstore => Colors.amber.shade900,
      LocationType.readingCafe => Colors.teal,
    };
    final icon = switch (type) {
      LocationType.library => Icons.local_library,
      LocationType.bookstore => Icons.auto_stories,
      LocationType.readingCafe => Icons.coffee,
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: isSelected ? Colors.redAccent : color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: isSelected ? 3 : 2),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Icon(icon, color: Colors.white, size: isSelected ? 24 : 18),
    );
  }
}

/// Информационное окно выбранного маркера.
class LocationInfoCard extends StatelessWidget {
  const LocationInfoCard({
    super.key,
    required this.location,
    required this.distanceKm,
    required this.onClose,
  });

  final LibraryLocation location;
  final double distanceKm;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      elevation: 6,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    location.name,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(icon: const Icon(Icons.close, size: 20), onPressed: onClose),
              ],
            ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  label: Text(locationTypeLabel(s, location.type)),
                  visualDensity: VisualDensity.compact,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.directions_walk, size: 16, color: theme.colorScheme.primary),
                    const SizedBox(width: 4),
                    Text(
                      s.distanceKm(distanceKm),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            _InfoRow(icon: Icons.place_outlined, text: location.address),
            _InfoRow(icon: Icons.schedule, text: location.openingHours),
            if (location.phone != null) _InfoRow(icon: Icons.phone_outlined, text: location.phone!),
            const SizedBox(height: 8),
            Text(location.description, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 4, right: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: muted),
          const SizedBox(width: 6),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
