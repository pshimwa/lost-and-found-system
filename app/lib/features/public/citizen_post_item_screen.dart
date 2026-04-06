import 'dart:io';

import 'package:app/core/constants/app_colors.dart';
import 'package:app/core/constants/rwanda_locations.dart';
import 'package:app/core/network/api_service.dart';
import 'package:app/features/public/client_auth_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

const List<String> _kNonSensitiveTypes = [
  'WALLET', 'BAG', 'GLASSES', 'KEYS', 'PHONE', 'OTHER'
];

const Map<String, String> _kTypeLabels = {
  'WALLET': 'Wallet',
  'BAG': 'Bag',
  'GLASSES': 'Glasses',
  'KEYS': 'Keys',
  'PHONE': 'Phone',
  'OTHER': 'Other',
};

class CitizenPostItemScreen extends StatefulWidget {
  const CitizenPostItemScreen({super.key});

  @override
  State<CitizenPostItemScreen> createState() => _CitizenPostItemScreenState();
}

class _CitizenPostItemScreenState extends State<CitizenPostItemScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  String _selectedType = 'WALLET';
  String _selectedProvince = '';
  String _selectedDistrict = '';
  String _selectedSector = '';
  String _foundDate = '';
  XFile? _photo;
  bool _busy = false;
  String? _error;
  String? _successRef;

  final _picker = ImagePicker();

  List<String> get _availableDistricts {
    if (_selectedProvince.isEmpty) return [];
    return kRwandaProvinces[_selectedProvince] ?? [];
  }

  List<String> get _availableSectors {
    if (_selectedDistrict.isEmpty) return [];
    return kRwandaDistricts[_selectedDistrict] ?? [];
  }

  Future<void> _pickPhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 85,
    );
    if (picked != null && mounted) {
      setState(() => _photo = picked);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _foundDate =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please provide a title/description of the item.');
      return;
    }
    if (_selectedDistrict.isEmpty) {
      setState(() => _error = 'Please select where the item was found (district).');
      return;
    }
    if (_foundDate.isEmpty) {
      setState(() => _error = 'Please select the date you found the item.');
      return;
    }

    setState(() { _busy = true; _error = null; });

    try {
      final api = context.read<ApiService>();
      final clientAuth = getClientAuth(api);

      final formData = FormData.fromMap({
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'item_type': _selectedType,
        'district': _selectedDistrict,
        'sector': _selectedSector,
        'found_date': _foundDate,
        'holder_location_text': _locationCtrl.text.trim(),
        if (_photo != null)
          'photo': await MultipartFile.fromFile(
            _photo!.path,
            filename: 'photo.jpg',
          ),
      });

      final res = await api.client.post<Map<String, dynamic>>(
        '/client/items',
        data: formData,
        options: Options(
          headers: {'Authorization': 'Bearer ${clientAuth.clientToken}'},
          contentType: 'multipart/form-data',
        ),
      );

      final ref = res.data?['case']?['reference_code']?.toString() ?? '';
      if (mounted) {
        setState(() {
          _successRef = ref;
          _busy = false;
        });
      }
    } on DioException catch (e) {
      final msg = e.response?.data is Map
          ? e.response!.data['message'] ?? 'Failed to post item'
          : 'Failed to post item';
      if (mounted) setState(() { _error = msg.toString(); _busy = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Failed to post item'; _busy = false; });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAuthOnLoad());
  }

  Future<void> _checkAuthOnLoad() async {
    final clientAuth = getClientAuth(context.read<ApiService>());
    if (clientAuth.isLoggedIn) return;
    final loggedIn = await showClientAuthDialog(
      context,
      message: 'Create an account or log in to post a found item.',
    );
    if (!loggedIn && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_successRef != null) {
      return _buildSuccess();
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FB),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text(
          'Post a Found Item',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _infoCard(),
                const SizedBox(height: 20),
                _card(
                  title: 'Item Details',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Item Type'),
                      const SizedBox(height: 6),
                      _typeDropdown(),
                      const SizedBox(height: 14),
                      _label('Title / Short Description *'),
                      const SizedBox(height: 6),
                      _field(_titleCtrl, 'e.g. "Black leather wallet"'),
                      const SizedBox(height: 14),
                      _label('Additional Details'),
                      const SizedBox(height: 6),
                      _field(_descCtrl, 'Color, brand, contents, any unique marks...', maxLines: 3),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _card(
                  title: 'Where was it found?',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Province *'),
                      const SizedBox(height: 6),
                      _dropdown(
                        value: _selectedProvince.isEmpty ? null : _selectedProvince,
                        hint: 'Select Province',
                        items: kRwandaProvinces.keys.toList(),
                        onChanged: (v) => setState(() {
                          _selectedProvince = v ?? '';
                          _selectedDistrict = '';
                          _selectedSector = '';
                        }),
                      ),
                      const SizedBox(height: 14),
                      _label('District *'),
                      const SizedBox(height: 6),
                      _dropdown(
                        value: _selectedDistrict.isEmpty ? null : _selectedDistrict,
                        hint: 'Select District',
                        items: _availableDistricts,
                        onChanged: _availableDistricts.isEmpty
                            ? null
                            : (v) => setState(() {
                                _selectedDistrict = v ?? '';
                                _selectedSector = '';
                              }),
                      ),
                      const SizedBox(height: 14),
                      _label('Sector (optional)'),
                      const SizedBox(height: 6),
                      _dropdown(
                        value: _selectedSector.isEmpty ? null : _selectedSector,
                        hint: 'Select Sector',
                        items: _availableSectors,
                        onChanged: _availableSectors.isEmpty
                            ? null
                            : (v) => setState(() => _selectedSector = v ?? ''),
                      ),
                      const SizedBox(height: 14),
                      _label('Date Found *'),
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: _pickDate,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlueFill,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 18, color: AppColors.primary),
                              const SizedBox(width: 10),
                              Text(
                                _foundDate.isEmpty ? 'Tap to select date' : _foundDate,
                                style: TextStyle(
                                  color: _foundDate.isEmpty ? Colors.grey[500] : AppColors.textPrimary,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _card(
                  title: 'Where to meet for handover?',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tell the owner where they can collect the item. This will be visible in your chat. Admin can see this for safety monitoring.',
                        style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      _field(
                        _locationCtrl,
                        'e.g. "Near KBC bus stop, Kimironko" or leave blank',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _card(
                  title: 'Photo (optional)',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_photo != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(_photo!.path),
                            height: 160,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        )
                      else
                        Container(
                          height: 100,
                          decoration: BoxDecoration(
                            color: AppColors.lightBlueFill,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.withAlpha(30)),
                          ),
                          child: Center(
                            child: Icon(Icons.add_photo_alternate, size: 40, color: Colors.grey[400]),
                          ),
                        ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _pickPhoto,
                        icon: const Icon(Icons.photo_library, size: 18),
                        label: Text(_photo != null ? 'Change Photo' : 'Add Photo'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withAlpha(15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.danger.withAlpha(80)),
                    ),
                    child: Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
                  ),
                  const SizedBox(height: 10),
                ],
                ElevatedButton(
                  onPressed: _busy ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 22, height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text(
                          'Post Found Item',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FB),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Item Posted'),
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle, size: 80, color: AppColors.success),
                const SizedBox(height: 20),
                const Text(
                  'Item posted successfully!',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.primary),
                  textAlign: TextAlign.center,
                ),
                if (_successRef != null && _successRef!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.lightBlueFill,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Reference: $_successRef',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'The owner can now find this item on the public portal and contact you via the in-app chat to arrange a safe handover.\n\nYou can manage this item and respond to chats from your dashboard.',
                  style: TextStyle(fontSize: 14, color: Colors.black54, height: 1.6),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => context.go('/citizen-dashboard'),
                    icon: const Icon(Icons.dashboard_outlined, size: 18),
                    label: const Text('Go to My Dashboard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => context.go('/public'),
                    icon: const Icon(Icons.search, size: 18),
                    label: const Text('Back to Public Portal'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFBC02D).withAlpha(80)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Color(0xFFF57F17), size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Only non-sensitive items (wallets, bags, phones, glasses, keys, etc.) can be posted here.\n\nSensitive items like National IDs, passports, bank cards, or driving licences must be handed to the nearest district office or police station.',
              style: TextStyle(fontSize: 13, height: 1.55, color: Color(0xFF5D4037)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightBlueFill, width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(8), blurRadius: 8, offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primary)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _label(String text) {
    return Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.black54));
  }

  Widget _field(TextEditingController ctrl, String hint, {int maxLines = 1}) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13),
        filled: true,
        fillColor: AppColors.lightBlueFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        isDense: true,
      ),
    );
  }

  Widget _typeDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.lightBlueFill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedType,
          isExpanded: true,
          items: _kNonSensitiveTypes.map((t) => DropdownMenuItem(
            value: t,
            child: Text(_kTypeLabels[t] ?? t, style: const TextStyle(fontSize: 14)),
          )).toList(),
          onChanged: (v) => setState(() => _selectedType = v ?? 'WALLET'),
        ),
      ),
    );
  }

  Widget _dropdown({
    required String? value,
    required String hint,
    required List<String> items,
    ValueChanged<String?>? onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.lightBlueFill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          hint: Text(hint, style: const TextStyle(fontSize: 13, color: Colors.grey)),
          items: items.map((s) => DropdownMenuItem(
            value: s,
            child: Text(s, style: const TextStyle(fontSize: 14)),
          )).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
