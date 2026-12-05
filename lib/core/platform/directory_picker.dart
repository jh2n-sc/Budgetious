import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Native directory chooser used by the Settings screens.
///
/// An interface so the flows can be faked in tests and so widgets never touch
/// the `file_picker` plugin directly.
abstract interface class DirectoryPicker {
  /// Shows a folder picker and returns the chosen absolute path, or `null` when
  /// the dialog was cancelled or no folder is available on the platform.
  Future<String?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
  });
}

/// [DirectoryPicker] backed by `file_picker`.
///
/// `file_picker` ships native implementations for Linux (XDG portal), Windows
/// (Win32 common dialogs), macOS, Android and iOS.
class FilePickerDirectoryPicker implements DirectoryPicker {
  const FilePickerDirectoryPicker();

  @override
  Future<String?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
  }) {
    return FilePicker.getDirectoryPath(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
    );
  }
}

final directoryPickerProvider = Provider<DirectoryPicker>(
  (ref) => const FilePickerDirectoryPicker(),
);
