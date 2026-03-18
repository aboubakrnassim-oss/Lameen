class Job {
  final int id;
  final String title;
  final String description;
  final String city;
  final String status;
  final bool isUrgent;
  final double? latitude; // 👇 Nouveau
  final double? longitude; // 👇 Nouveau
  final String? mediaUrl;
  final String? audioUrl;

  Job({
    required this.id,
    required this.title,
    required this.description,
    required this.city,
    required this.status,
    required this.isUrgent,
    this.latitude,
    this.longitude,
    this.mediaUrl,
    this.audioUrl,
  });

  factory Job.fromJson(Map<String, dynamic> json) {
    return Job(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      city: json['city'],
      status: json['status'],
      // Gestion robuste des booléens et nombres
      isUrgent: json['isUrgent'] == true || json['isUrgent'] == 'true',
      latitude: json['latitude'] != null
          ? (json['latitude'] as num).toDouble()
          : null,
      longitude: json['longitude'] != null
          ? (json['longitude'] as num).toDouble()
          : null,
      mediaUrl: json['mediaUrl'],
      audioUrl: json['audioUrl'],
    );
  }
}
