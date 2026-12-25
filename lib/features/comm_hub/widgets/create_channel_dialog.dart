import 'package:flutter/material.dart';
import '../models/comm_channel.dart';

class CreateChannelResult {
  final String name;
  final String description;
  final String department;
  final CommChannelType type;
  final List<String> allowedApps;
  final bool isPinned;

  const CreateChannelResult({
    required this.name,
    required this.description,
    required this.department,
    required this.type,
    required this.allowedApps,
    required this.isPinned,
  });
}

class CreateChannelDialog extends StatefulWidget {
  const CreateChannelDialog({super.key});

  static Future<CreateChannelResult?> show(BuildContext context) {
    return showDialog<CreateChannelResult>(
      context: context,
      builder: (_) => const CreateChannelDialog(),
    );
  }

  @override
  State<CreateChannelDialog> createState() => _CreateChannelDialogState();
}

class _CreateChannelDialogState extends State<CreateChannelDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _department = 'General';
  CommChannelType _type = CommChannelType.department;
  bool _isPinned = false;

  final Set<String> _selectedApps = {'manager', 'aura_agent', 'protech_pos'};

  static const _departments = [
    'General',
    'Management',
    'Sales',
    'Setup',
    'Repairs',
    'Finance',
    'Support',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF252538),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.forum_outlined, color: Color(0xFF6C63FF)),
          SizedBox(width: 10),
          Text('Create Channel'),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Channel Name',
                    hintText: 'e.g. Colombo Sales Team',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter a channel name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'What is this channel for?',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _department,
                        dropdownColor: const Color(0xFF1E1E2C),
                        decoration: const InputDecoration(
                          labelText: 'Department',
                          border: OutlineInputBorder(),
                        ),
                        items: _departments
                            .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _department = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<CommChannelType>(
                        initialValue: _type,
                        dropdownColor: const Color(0xFF1E1E2C),
                        decoration: const InputDecoration(
                          labelText: 'Channel Type',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: CommChannelType.department,
                            child: Text('Department'),
                          ),
                          DropdownMenuItem(
                            value: CommChannelType.group,
                            child: Text('Group'),
                          ),
                          DropdownMenuItem(
                            value: CommChannelType.announcement,
                            child: Text('Broadcast'),
                          ),
                          DropdownMenuItem(
                            value: CommChannelType.direct,
                            child: Text('Direct'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _type = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Connected Apps',
                  style: TextStyle(fontSize: 12.5, color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _appChip('manager', 'AuraAxon Manager'),
                    _appChip('aura_agent', 'AuraAgent'),
                    _appChip('protech_pos', 'ProTech POS'),
                  ],
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isPinned,
                  activeColor: const Color(0xFF6C63FF),
                  title: const Text('Pin channel to top', style: TextStyle(fontSize: 13.5)),
                  onChanged: (v) => setState(() => _isPinned = v ?? false),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6C63FF),
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final apps = _selectedApps.isEmpty ? ['manager'] : _selectedApps.toList();
            Navigator.of(context).pop(
              CreateChannelResult(
                name: _nameCtrl.text.trim(),
                description: _descCtrl.text.trim(),
                department: _department,
                type: _type,
                allowedApps: apps,
                isPinned: _isPinned,
              ),
            );
          },
          child: const Text('Create'),
        ),
      ],
    );
  }

  Widget _appChip(String key, String label) {
    final selected = _selectedApps.contains(key);
    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      selectedColor: const Color(0xFF6C63FF).withValues(alpha: 0.35),
      checkmarkColor: Colors.white,
      onSelected: (val) {
        setState(() {
          if (val) {
            _selectedApps.add(key);
          } else if (_selectedApps.length > 1) {
            _selectedApps.remove(key);
          }
        });
      },
    );
  }
}
