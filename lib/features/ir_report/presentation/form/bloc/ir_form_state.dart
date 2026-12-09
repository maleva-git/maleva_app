part of 'ir_form_bloc.dart';

enum IrSubmitStatus { idle, submitting, success, failure }

class IrFormState extends Equatable {
  const IrFormState({
    this.loadStatus = IrViewStatus.initial,
    this.loadError,
    this.lookups = IrLookups.empty,
    this.draft = const IrDraft(),
    this.errors = const {},
    this.showErrors = false,
    this.submitStatus = IrSubmitStatus.idle,
    this.saved,
    this.message,
    this.photos = const [],
    this.pendingPhotos = const [],
    this.photoBusy = false,
    this.photoWarning,
  });

  final IrViewStatus loadStatus;
  final String? loadError;
  final IrLookups lookups;
  final IrDraft draft;

  /// Always current; only shown once the user has tried to save.
  final Map<IrField, String> errors;
  final bool showErrors;

  final IrSubmitStatus submitStatus;

  /// The row the server returned after a successful save.
  final IrReport? saved;
  final IrUiMessage? message;

  /// Photos already stored on the report.
  final List<IrPhoto> photos;

  /// Phone file paths picked for a new report, sent right after the report is saved.
  final List<String> pendingPhotos;

  /// A photo upload is running.
  final bool photoBusy;

  /// Set after a save whose report was stored but whose photos were not.
  final String? photoWarning;

  bool get isNew => draft.isNew;

  String? errorFor(IrField field) => showErrors ? errors[field] : null;

  IrFormState copyWith({
    IrViewStatus? loadStatus,
    String? Function()? loadError,
    IrLookups? lookups,
    IrDraft? draft,
    Map<IrField, String>? errors,
    bool? showErrors,
    IrSubmitStatus? submitStatus,
    IrReport? Function()? saved,
    IrUiMessage? Function()? message,
    List<IrPhoto>? photos,
    List<String>? pendingPhotos,
    bool? photoBusy,
    String? Function()? photoWarning,
  }) {
    return IrFormState(
      loadStatus: loadStatus ?? this.loadStatus,
      loadError: loadError != null ? loadError() : this.loadError,
      lookups: lookups ?? this.lookups,
      draft: draft ?? this.draft,
      errors: errors ?? this.errors,
      showErrors: showErrors ?? this.showErrors,
      submitStatus: submitStatus ?? this.submitStatus,
      saved: saved != null ? saved() : this.saved,
      message: message != null ? message() : this.message,
      photos: photos ?? this.photos,
      pendingPhotos: pendingPhotos ?? this.pendingPhotos,
      photoBusy: photoBusy ?? this.photoBusy,
      photoWarning: photoWarning != null ? photoWarning() : this.photoWarning,
    );
  }

  @override
  List<Object?> get props => [
        loadStatus,
        loadError,
        lookups,
        draft,
        errors,
        showErrors,
        submitStatus,
        saved,
        message,
        photos,
        pendingPhotos,
        photoBusy,
        photoWarning,
      ];
}
