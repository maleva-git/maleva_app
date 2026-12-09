import 'package:equatable/equatable.dart';

/// A photo stored on an incident report (the shared `IRReport/<IR id>` folder the web files them in).
class IrPhoto extends Equatable {
  const IrPhoto({required this.name, required this.path});

  final String name;

  /// `/Upload/...` path on the Java server; `fileUrl(path)` makes the link.
  final String path;

  @override
  List<Object?> get props => [name, path];
}
