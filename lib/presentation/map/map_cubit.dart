import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/library_location.dart';
import '../../domain/repositories/geo_repository.dart';

enum MapStatus { loading, ready }

class MapState extends Equatable {
  const MapState({
    required this.position,
    this.status = MapStatus.loading,
    this.locations = const [],
    this.filter,
    this.selectedId,
  });

  final MapStatus status;
  final UserPosition position;
  final List<LibraryLocation> locations;
  final LocationType? filter;
  final String? selectedId;

  /// Места с учётом фильтра, отсортированные по расстоянию от пользователя.
  List<LibraryLocation> get visible {
    final list =
        filter == null ? List.of(locations) : locations.where((l) => l.type == filter).toList();
    list.sort((a, b) => distanceTo(a).compareTo(distanceTo(b)));
    return list;
  }

  LibraryLocation? get selected {
    for (final l in locations) {
      if (l.id == selectedId) return l;
    }
    return null;
  }

  double distanceTo(LibraryLocation loc) =>
      distanceKm(position.latitude, position.longitude, loc.latitude, loc.longitude);

  MapState copyWith({
    MapStatus? status,
    UserPosition? position,
    List<LibraryLocation>? locations,
    LocationType? Function()? filter,
    String? Function()? selectedId,
  }) {
    return MapState(
      status: status ?? this.status,
      position: position ?? this.position,
      locations: locations ?? this.locations,
      filter: filter != null ? filter() : this.filter,
      selectedId: selectedId != null ? selectedId() : this.selectedId,
    );
  }

  @override
  List<Object?> get props => [status, position, locations, filter, selectedId];
}

/// Неделя 9: логика экрана карты (геопозиция, фильтр, выбранный маркер).
class MapCubit extends Cubit<MapState> {
  MapCubit(this._repository) : super(MapState(position: _repository.fallbackPosition));

  final GeoRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(status: MapStatus.loading, locations: _repository.getLocations()));
    await refreshLocation();
  }

  Future<void> refreshLocation() async {
    emit(state.copyWith(status: MapStatus.loading));
    final position = await _repository.getCurrentPosition();
    if (isClosed) return;
    emit(state.copyWith(status: MapStatus.ready, position: position));
  }

  void setFilter(LocationType? type) {
    final keepSelection = type == null || state.selected?.type == type;
    emit(state.copyWith(
      filter: () => type,
      selectedId: keepSelection ? null : () => null,
    ));
  }

  void select(String? id) => emit(state.copyWith(selectedId: () => id));

  Future<bool> openSettings() => _repository.openSettings(state.position.access);
}
