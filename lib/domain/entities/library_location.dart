enum LocationType { library, bookstore, readingCafe }

class LibraryLocation {
  const LibraryLocation({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.type,
    required this.openingHours,
    required this.description,
    this.phone,
    this.website,
  });

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final LocationType type;
  final String openingHours;
  final String description;
  final String? phone;
  final String? website;
}
