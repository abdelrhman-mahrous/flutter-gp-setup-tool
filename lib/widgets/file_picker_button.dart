import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

class FilePickerButton extends StatelessWidget {
  final String label;
  final String? selectedPath;
  final bool isDirectory;
  final List<String>? allowedExtensions;
  final ValueChanged<String?> onSelected;

  const FilePickerButton({
    super.key,
    required this.label,
    this.selectedPath,
    this.isDirectory = false,
    this.allowedExtensions,
    required this.onSelected,
  });

  Future<void> _pickFile(BuildContext context) async {
    if (isDirectory) {
      final result = await FilePicker.platform.getDirectoryPath();
      onSelected(result);
    } else {
      final result = await FilePicker.platform.pickFiles(
        type: allowedExtensions != null ? FileType.custom : FileType.any,
        allowedExtensions: allowedExtensions,
      );
      if (result != null && result.files.isNotEmpty) {
        onSelected(result.files.first.path);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _pickFile(context),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey.shade50,
            ),
            child: Row(
              children: [
                Icon(
                  isDirectory ? Icons.folder_open : Icons.file_open,
                  color: Colors.blue,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    selectedPath ?? 'Tap to select ${isDirectory ? 'folder' : 'file'}',
                    style: TextStyle(
                      color: selectedPath != null ? Colors.black87 : Colors.grey,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (selectedPath != null)
                  IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () => onSelected(null),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
