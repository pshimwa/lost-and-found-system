import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:app/core/auth/auth_controller.dart';
import 'package:app/core/constants/app_colors.dart';
import 'package:app/core/constants/rwanda_locations.dart';
import 'package:app/core/models/models.dart';
import 'package:app/core/utils/photo_url.dart';
import 'package:app/core/utils/print_helper.dart';
import 'package:app/shared/utils/document_input_validation.dart';
import 'package:app/shared/widgets/hover_list_tile.dart';
import 'package:app/shared/widgets/portal_data_table.dart';
import 'package:app/shared/widgets/status_chip.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

// ─── Shell ────────────────────────────────────────────────────────────────────

class StaffPortal extends StatefulWidget {
  const StaffPortal({super.key});

  @override
  State<StaffPortal> createState() => _StaffPortalState();
}

class _StaffPortalState extends State<StaffPortal> {
  int _selectedIndex = 0;

  void goToIndex(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();

    final destinations = <_NavItem>[
      _NavItem(
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard,
        label: 'Dashboard',
        page: const _StaffDashboardPage(),
      ),
      _NavItem(
        icon: Icons.list_alt_outlined,
        activeIcon: Icons.list_alt,
        label: 'Case List',
        page: const _StaffCaseListPage(),
      ),
      _NavItem(
        icon: Icons.add_box_outlined,
        activeIcon: Icons.add_box,
        label: 'Create Case',
        page: const _CreateCasePage(),
      ),
      _NavItem(
        icon: Icons.person_search_outlined,
        activeIcon: Icons.person_search,
        label: 'Registry Search',
        page: const _RegistrySearchPage(),
      ),
      _NavItem(
        icon: Icons.folder_special_outlined,
        activeIcon: Icons.folder_special,
        label: 'Collections',
        page: const _StaffRegistryCollectionsPage(),
      ),
      _NavItem(
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2,
        label: 'Inventory',
        page: const _InventorySummaryPage(),
      ),
      _NavItem(
        icon: Icons.campaign_outlined,
        activeIcon: Icons.campaign,
        label: 'Reporters',
        page: const _PersonTrackingPage(mode: _TrackedPersonMode.reporter),
      ),
      _NavItem(
        icon: Icons.verified_user_outlined,
        activeIcon: Icons.verified_user,
        label: 'Owners',
        page: const _PersonTrackingPage(mode: _TrackedPersonMode.owner),
      ),
      _NavItem(
        icon: Icons.account_circle_outlined,
        activeIcon: Icons.account_circle,
        label: 'Profile',
        page: const _ProfilePage(),
      ),
    ];

    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrow = screenWidth < 700;
    final showUserInfo = screenWidth >= 980;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F6FA),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        toolbarHeight: 72,
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.find_in_page, color: AppColors.accent, size: 26),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'Staff Portal',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (!isNarrow && showUserInfo)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    auth.user?.fullName ?? '–',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    auth.user?.district ?? '–',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: OutlinedButton.icon(
              onPressed: () async {
                await auth.logout();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout, size: 16, color: Colors.white),
              label: const Text(
                'Logout',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.white54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: isNarrow
          ? _buildBottomNavLayout(destinations, auth)
          : _buildSideNavLayout(destinations, auth),
      bottomNavigationBar: isNarrow
          ? NavigationBar(
              selectedIndex: _selectedIndex > destinations.length - 1
                  ? 0
                  : _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              destinations: destinations
                  .map(
                    (d) => NavigationDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(
                        d.activeIcon,
                        color: AppColors.primary,
                      ),
                      label: d.label,
                    ),
                  )
                  .toList(),
            )
          : null,
    );
  }

  Widget _buildSideNavLayout(List<_NavItem> destinations, AuthController auth) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 220,
          height: double.infinity,
          color: Colors.white,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                color: AppColors.lightBlueFill,
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.primary,
                      child: Text(
                        auth.user?.fullName.substring(0, 1).toUpperCase() ??
                            '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            auth.user?.fullName ?? '–',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            auth.user?.district ?? '–',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 8,
                  ),
                  itemCount: destinations.length,
                  itemBuilder: (_, i) {
                    final d = destinations[i];
                    final isSelected = _selectedIndex == i;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: ListTile(
                        selected: isSelected,
                        selectedTileColor: AppColors.lightBlueFill,
                        selectedColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        leading: Icon(
                          isSelected ? d.activeIcon : d.icon,
                          size: 20,
                        ),
                        title: Text(
                          d.label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.normal,
                          ),
                        ),
                        onTap: () => setState(() => _selectedIndex = i),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 0,
                        ),
                        minLeadingWidth: 20,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: KeyedSubtree(
              key: ValueKey<int>(
                _selectedIndex > destinations.length - 1 ? 0 : _selectedIndex,
              ),
              child:
                  destinations[_selectedIndex > destinations.length - 1
                          ? 0
                          : _selectedIndex]
                      .page,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomNavLayout(
    List<_NavItem> destinations,
    AuthController auth,
  ) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: KeyedSubtree(
        key: ValueKey<int>(
          _selectedIndex > destinations.length - 1 ? 0 : _selectedIndex,
        ),
        child:
            destinations[_selectedIndex > destinations.length - 1
                    ? 0
                    : _selectedIndex]
                .page,
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Widget page;
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.page,
  });
}

const List<String> _kSensitiveItemTypes = [
  'NATIONAL_ID',
  'PASSPORT',
  'DRIVING_LICENCE',
  'BANK_CARD',
  'STUDENT_CARD',
];

const List<String> _kGeneralItemTypes = [
  'WALLET',
  'BAG',
  'PHONE',
  'KEYS',
  'GLASSES',
  'OTHER',
];

String _formatEnumLabel(String value) {
  final upper = value.trim().toUpperCase();
  switch (upper) {
    case 'READY_FOR_PICKUP':
      return 'Ready for Pickup';
    case 'CLAIM_SUBMITTED':
      return 'Claims';
    case 'DELETED_BACKUP':
    case 'DELETED':
      return 'Deleted';
  }
  return value
      .toLowerCase()
      .split('_')
      .map(
        (part) => part.isEmpty
            ? part
            : '${part[0].toUpperCase()}${part.substring(1)}',
      )
      .join(' ');
}

String _inventoryStatusLabel(Map<String, dynamic> row) {
  final status = '${row['status'] ?? ''}'.trim();
  final isDeleted =
      row['backup_id'] != null ||
      status.toUpperCase() == 'DELETED_BACKUP' ||
      status.toUpperCase() == 'DELETED';
  return isDeleted ? 'Deleted' : _formatEnumLabel(status);
}

double _staffViewportTableHeight(
  BoxConstraints constraints, {
  required double reservedHeight,
  double minHeight = 220,
  double maxHeight = 560,
}) {
  final availableHeight = constraints.maxHeight.isFinite
      ? constraints.maxHeight - reservedHeight
      : maxHeight;
  return availableHeight.clamp(minHeight, maxHeight).toDouble();
}

bool _staffUseCompactScroll(BoxConstraints constraints) {
  return constraints.maxHeight < 620 || constraints.maxWidth < 760;
}

// ─── Shared themed card ───────────────────────────────────────────────────────

Widget _staffCard({
  required String title,
  required Widget child,
  Widget? action,
  bool centerTitle = false,
}) {
  return Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withAlpha(5),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    padding: const EdgeInsets.all(20),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final headerAction = action;
        final stackHeader = headerAction != null && constraints.maxWidth < 760;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!stackHeader)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      textAlign: centerTitle
                          ? TextAlign.center
                          : TextAlign.start,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (headerAction != null) headerAction,
                ],
              ),
            if (stackHeader) ...[
              Align(
                alignment: centerTitle
                    ? Alignment.center
                    : Alignment.centerLeft,
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              headerAction,
            ],
            const SizedBox(height: 14),
            child,
          ],
        );
      },
    ),
  );
}

Widget _centeredPane(Widget child, {double maxWidth = 900}) {
  return Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

InputDecoration _staffInputDecoration(String label, {String? helperText}) {
  return InputDecoration(
    labelText: label,
    helperText: helperText,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
  );
}

String _formatDateValue(dynamic value) {
  final raw = value?.toString();
  if (raw == null || raw.isEmpty) {
    return '-';
  }

  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return raw;
  }
  return DateFormat('yyyy-MM-dd').format(parsed);
}

String _formatDateTimeValue(dynamic value) {
  final raw = value?.toString();
  if (raw == null || raw.isEmpty) {
    return '-';
  }

  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return raw;
  }
  return DateFormat('yyyy-MM-dd HH:mm').format(parsed.toLocal());
}

Map<String, dynamic>? _personSnapshot(dynamic raw) {
  if (raw is Map<String, dynamic>) {
    return raw;
  }
  if (raw is Map) {
    return raw.map((key, value) => MapEntry('$key', value));
  }
  if (raw is String && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry('$key', value));
      }
    } catch (_) {}
  }
  return null;
}

String _personSnapshotLabel(Map<String, dynamic>? snapshot) {
  if (snapshot == null) {
    return '-';
  }
  return '${snapshot['name'] ?? snapshot['claimer_name'] ?? snapshot['reporter_name'] ?? snapshot['full_name'] ?? snapshot['recipient'] ?? '-'}';
}

String _personSnapshotContact(Map<String, dynamic>? snapshot) {
  if (snapshot == null) {
    return '-';
  }
  final parts = [
    '${snapshot['phone'] ?? snapshot['claimer_phone'] ?? snapshot['reporter_phone'] ?? ''}'
        .trim(),
    '${snapshot['email'] ?? snapshot['reporter_email'] ?? ''}'.trim(),
  ].where((entry) => entry.isNotEmpty).toList();
  return parts.isEmpty ? '-' : parts.join(' | ');
}

bool _isCitizenHostedData(Map<String, dynamic> row) {
  final raw = row['posted_by_client_id'];
  if (raw is num) {
    return raw.toInt() > 0;
  }
  return int.tryParse('${raw ?? ''}') != null;
}

String _hostTypeLabel(Map<String, dynamic> row) {
  return _isCitizenHostedData(row) ? 'Citizen Host' : 'Office / Station';
}

String _hostLocationLabel(Map<String, dynamic> row) {
  if (_isCitizenHostedData(row)) {
    final holderLocation = '${row['holder_location_text'] ?? ''}'.trim();
    if (holderLocation.isNotEmpty) {
      return holderLocation;
    }
    final citizenName = '${row['posted_by_client_name'] ?? ''}'.trim();
    if (citizenName.isNotEmpty) {
      return citizenName;
    }
    return 'Citizen-held item';
  }

  final pickupPoint = '${row['pickup_point_name'] ?? ''}'.trim();
  return pickupPoint.isNotEmpty ? pickupPoint : 'District office / station';
}

Widget _hostInfoCell({
  required bool isCitizenHosted,
  required String label,
  required String detail,
}) {
  final backgroundColor = isCitizenHosted
      ? const Color(0xFFE6F6EA)
      : const Color(0xFFEAF2FF);
  final foregroundColor = isCitizenHosted
      ? const Color(0xFF216E39)
      : AppColors.primary;
  final icon = isCitizenHosted ? Icons.person_pin_circle_outlined : Icons.apartment_outlined;

  return Align(
    alignment: Alignment.centerLeft,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: foregroundColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: 150,
          child: Text(
            detail,
            style: TextStyle(fontSize: 11, color: Colors.grey[700]),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}

Widget _personStageCard(
  String title,
  Map<String, dynamic>? snapshot, {
  String emptyLabel = 'No information recorded.',
}) {
  Widget infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  return Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFF9FBFD),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.lightBlueFill),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 8),
        if (snapshot == null)
          Text(
            emptyLabel,
            style: TextStyle(fontSize: 13, color: Colors.grey[600]),
          )
        else ...[
          infoRow('Name', _personSnapshotLabel(snapshot)),
          infoRow('Contact', _personSnapshotContact(snapshot)),
          infoRow(
            'Source',
            '${snapshot['source_label'] ?? snapshot['source'] ?? '-'}',
          ),
          if ('${snapshot['reference_code'] ?? ''}'.trim().isNotEmpty)
            infoRow('Reference', '${snapshot['reference_code']}'),
          if ('${snapshot['note'] ?? ''}'.trim().isNotEmpty)
            infoRow('Note', '${snapshot['note']}'),
        ],
      ],
    ),
  );
}

Widget _peopleSummaryCell({
  required String status,
  Map<String, dynamic>? finder,
  Map<String, dynamic>? claim,
  Map<String, dynamic>? notified,
  Map<String, dynamic>? resolved,
}) {
  String label = 'Found';
  Map<String, dynamic>? snapshot = finder;

  switch (status) {
    case 'RESOLVED':
      label = 'Resolved';
      snapshot = resolved;
      break;
    case 'NOTIFIED':
      label = 'Notified';
      snapshot = notified;
      break;
    case 'CLAIM_SUBMITTED':
    case 'VERIFIED':
    case 'READY_FOR_PICKUP':
    case 'ESCALATED':
      label = 'Claimed';
      snapshot = claim;
      if (snapshot == null && resolved != null) {
        snapshot = resolved;
        if (status == 'VERIFIED' || status == 'READY_FOR_PICKUP') {
          label = 'Verified To';
        }
      }
      break;
    default:
      break;
  }

  return Align(
    alignment: Alignment.centerLeft,
    child: Text(
      '$label: ${_personSnapshotLabel(snapshot)}',
      style: TextStyle(
        fontSize: 11,
        color: snapshot == null ? Colors.grey[600] : AppColors.textPrimary,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

Widget _matchWarningInline(String warning) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(
        Icons.warning_amber_rounded,
        size: 14,
        color: Color(0xFFB26A00),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          warning,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFF8A5300),
            fontWeight: FontWeight.w600,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}

Widget _matchStatusCell(String status, {String? warning}) {
  return Align(
    alignment: Alignment.centerLeft,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatusChip(status: status),
        if (warning != null && warning.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          SizedBox(width: 120, child: _matchWarningInline(warning)),
        ],
      ],
    ),
  );
}

Widget _matchReferenceCell(String reference, {String? warning}) {
  return Align(
    alignment: Alignment.centerLeft,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(reference),
        if (warning != null && warning.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          SizedBox(width: 150, child: _matchWarningInline(warning)),
        ],
      ],
    ),
  );
}

String _staffPhotoUrl(BuildContext context, String? rawPath) {
  final baseUrl = context
      .read<AuthController>()
      .apiService
      .client
      .options
      .baseUrl;
  return resolvePhotoUrl(baseUrl, rawPath);
}

Widget _staffCasePhotoPreview(
  BuildContext context,
  String? rawPath, {
  double height = 180,
}) {
  final url = _staffPhotoUrl(context, rawPath);
  if (url.isEmpty) {
    return const SizedBox.shrink();
  }

  return ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Image.network(
      url,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    ),
  );
}

// ─── Dashboard ────────────────────────────────────────────────────────────────

class _StaffDashboardPage extends StatefulWidget {
  const _StaffDashboardPage();
  @override
  State<_StaffDashboardPage> createState() => _StaffDashboardPageState();
}

class _StaffDashboardPageState extends State<_StaffDashboardPage> {
  bool _loading = true;
  int _todayNew = 0;
  int _unmatched = 0;
  int _notified = 0;
  int _pendingClaims = 0;
  int _resolvedThisWeek = 0;
  List<Map<String, dynamic>> _recentCases = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<AuthController>().apiService.client;
    try {
      final response = await api.get<Map<String, dynamic>>(
        '/cases',
        queryParameters: {'pageSize': 500},
      );
      final data = (response.data?['data'] as List<dynamic>? ?? const []);
      final now = DateTime.now();
      final startOfToday = DateTime(now.year, now.month, now.day);
      final startOfWeek = startOfToday.subtract(
        Duration(days: now.weekday - 1),
      );

      _todayNew = data.where((entry) {
        final createdAt = DateTime.tryParse('${entry['created_at'] ?? ''}');
        return createdAt != null && !createdAt.isBefore(startOfToday);
      }).length;
      _unmatched = data
          .where((e) => (e['status'] as String?) == 'UNMATCHED')
          .length;
      _notified = data.where((e) => (e['status'] as String?) == 'NOTIFIED').length;
      _pendingClaims = data.where((e) {
        final s = e['status'] as String?;
        return s == 'CLAIM_SUBMITTED' || s == 'VERIFIED';
      }).length;
      _resolvedThisWeek = data.where((entry) {
        final createdAt = DateTime.tryParse(
          '${entry['updated_at'] ?? entry['created_at'] ?? ''}',
        );
        return entry['status'] == 'RESOLVED' &&
            createdAt != null &&
            !createdAt.isBefore(startOfWeek);
      }).length;
      _recentCases = data
          .take(5)
          .map((entry) => entry as Map<String, dynamic>)
          .toList();
    } on DioException catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final portal = context.findAncestorStateOfType<_StaffPortalState>();

    return ListView(
      children: [
        const Text(
          "Today's Snapshot",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 16.0;
            final width = constraints.maxWidth;
            final columns = width >= 1200
                ? 5
                : width >= 920
                ? 4
                : width >= 680
                ? 3
                : width >= 420
                ? 2
                : 1;
            final cardWidth = columns == 1
                ? width
                : (width - (spacing * (columns - 1))) / columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                _metricCard(
                  "Today's New Cases",
                  _todayNew.toString(),
                  Icons.today,
                  width: cardWidth,
                ),
                _metricCard(
                  'Unmatched Items',
                  _unmatched.toString(),
                  Icons.link_off,
                  width: cardWidth,
                ),
                _metricCard(
                  'Notified',
                  _notified.toString(),
                  Icons.notifications_active_outlined,
                  width: cardWidth,
                ),
                _metricCard(
                  'Pending Claims',
                  _pendingClaims.toString(),
                  Icons.pending_actions,
                  width: cardWidth,
                ),
                _metricCard(
                  'Resolved This Week',
                  _resolvedThisWeek.toString(),
                  Icons.check_circle_outline,
                  width: cardWidth,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _staffCard(
          title: 'Quick Actions',
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              ElevatedButton.icon(
                onPressed: () => portal?.goToIndex(2),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('Create New Case'),
              ),
              OutlinedButton.icon(
                onPressed: () => portal?.goToIndex(3),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                ),
                icon: const Icon(Icons.person_search_outlined),
                label: const Text('Search Registry'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _staffCard(
          title: 'Recent Activity',
          action: IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          child: _recentCases.isEmpty
              ? Text(
                  'No recent activity.',
                  style: TextStyle(color: Colors.grey[600]),
                )
              : Column(
                  children: _recentCases.map((entry) {
                    return HoverListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.inventory_2_outlined,
                        color: AppColors.primary,
                        size: 18,
                      ),
                      title: Text(
                        '${entry['reference_code'] ?? '-'} • ${entry['title'] ?? '-'}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        '${_formatEnumLabel('${entry['item_type'] ?? ''}')} • ${entry['sector'] ?? '-'}',
                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                      ),
                      trailing: StatusChip(status: '${entry['status'] ?? '-'}'),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  Widget _metricCard(String title, String value, IconData icon, {double? width}) {
    return Container(
      width: width ?? 220,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lightBlueFill, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(5),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.lightBlueFill,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary, size: 24),
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
              fontWeight: FontWeight.w600,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ─── Case List ────────────────────────────────────────────────────────────────

class _StaffCaseListPage extends StatefulWidget {
  const _StaffCaseListPage();
  @override
  State<_StaffCaseListPage> createState() => _StaffCaseListPageState();
}

class _StaffCaseListPageState extends State<_StaffCaseListPage> {
  bool _loading = true;
  String _caseMode = 'FOUND';
  List<FoundCase> _cases = const [];
  List<Map<String, dynamic>> _lostCases = const [];
  String? _status;
  String? _itemType;
  final _searchCtrl = TextEditingController();
  Timer? _refreshTimer;
  static const double _controlHeight = 48;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        _load(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() => _loading = true);
    }
    final api = context.read<AuthController>().apiService.client;
    final query = _searchCtrl.text.trim().toLowerCase();

    if (_caseMode == 'FOUND') {
      final res = await api.get<Map<String, dynamic>>(
        '/cases',
        queryParameters: {
          'pageSize': 300,
          if (_status != null && _status!.isNotEmpty) 'status': _status,
          if (_itemType != null && _itemType!.isNotEmpty)
            'item_type': _itemType,
        },
      );
      setState(() {
        final rows = ((res.data?['data'] as List?) ?? [])
            .map((e) => FoundCase.fromJson(e as Map<String, dynamic>))
            .toList();
        _cases = query.isEmpty
            ? rows
            : rows.where((entry) {
                return entry.referenceCode.toLowerCase().contains(query) ||
                    entry.title.toLowerCase().contains(query) ||
                    (entry.documentNumber?.toLowerCase().contains(query) ??
                        false);
              }).toList();
        _loading = false;
      });
      return;
    }

    final res = await api.get<Map<String, dynamic>>(
      '/lost-cases',
      queryParameters: {
        'pageSize': 300,
        if (_status != null && _status!.isNotEmpty) 'status': _status,
        if (_itemType != null && _itemType!.isNotEmpty) 'item_type': _itemType,
      },
    );
    setState(() {
      final rows = ((res.data?['data'] as List?) ?? [])
          .map((e) => e as Map<String, dynamic>)
          .toList();
      _lostCases = query.isEmpty
          ? rows
          : rows.where((entry) {
              return '${entry['reference_code'] ?? ''}'.toLowerCase().contains(
                    query,
                  ) ||
                  '${entry['title'] ?? ''}'.toLowerCase().contains(query) ||
                  '${entry['document_number'] ?? ''}'.toLowerCase().contains(
                    query,
                  ) ||
                  '${entry['reporter_name'] ?? ''}'.toLowerCase().contains(
                    query,
                  );
            }).toList();
      _loading = false;
    });
  }

  Map<String, dynamic> _documentDetailsMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return raw.map((key, value) => MapEntry('$key', value));
    }
    return const {};
  }

  bool _isSensitiveRecord(String category, String itemType) {
    return category.toUpperCase() == 'SENSITIVE_DOCUMENT' ||
        _kSensitiveItemTypes.contains(itemType.toUpperCase());
  }

  Future<bool> _showEditRecordDialog({
    required bool isFoundCase,
    required int recordId,
    required Map<String, dynamic> data,
  }) async {
    final api = context.read<AuthController>().apiService.client;
    final formKey = GlobalKey<FormState>();
    final originalCategory = '${data['category'] ?? 'GENERAL_ITEM'}'
        .toUpperCase();
    final originalItemType = '${data['item_type'] ?? 'OTHER'}'.toUpperCase();
    final originalDocumentDetails = _documentDetailsMap(
      data['document_details'],
    );
    final titleCtrl = TextEditingController(text: '${data['title'] ?? ''}');
    final descriptionCtrl = TextEditingController(
      text: '${data['description'] ?? ''}',
    );
    final documentNumberCtrl = TextEditingController(
      text: '${data['document_number'] ?? ''}',
    );
    final documentNamesCtrl = TextEditingController(
      text: '${originalDocumentDetails['document_names'] ?? ''}',
    );
    final passportExpiryCtrl = TextEditingController(
      text: '${originalDocumentDetails['expiry_date'] ?? ''}',
    );
    final bankAccountCtrl = TextEditingController(
      text: '${originalDocumentDetails['bank_account_number'] ?? ''}',
    );
    final studentInstitutionCtrl = TextEditingController(
      text: '${originalDocumentDetails['institution_name'] ?? ''}',
    );
    final pickupCtrl = TextEditingController(
      text: '${data['pickup_point_name'] ?? ''}',
    );
    final finderSnapshot = _personSnapshot(data['finder_details']);
    final finderNameCtrl = TextEditingController(
      text: '${finderSnapshot?['name'] ?? ''}',
    );
    final finderPhoneCtrl = TextEditingController(
      text: '${finderSnapshot?['phone'] ?? ''}',
    );
    final finderEmailCtrl = TextEditingController(
      text: '${finderSnapshot?['email'] ?? ''}',
    );
    final finderNoteCtrl = TextEditingController(
      text: '${finderSnapshot?['note'] ?? ''}',
    );
    final reporterNameCtrl = TextEditingController(
      text: '${data['reporter_name'] ?? ''}',
    );
    final reporterPhoneCtrl = TextEditingController(
      text: '${data['reporter_phone'] ?? ''}',
    );
    final reporterEmailCtrl = TextEditingController(
      text: '${data['reporter_email'] ?? ''}',
    );
    Uint8List? selectedPhotoBytes;
    String? selectedPhotoName;
    final currentPhotoPath = data['photo_path']?.toString();

    String category = originalCategory;
    String itemType = originalItemType;
    String district = '${data['district'] ?? kRwandaDistricts.keys.first}';
    final initialSectorOptions = kRwandaDistricts[district] ?? const [''];
    String sector = '${data['sector'] ?? initialSectorOptions.first}';
    DateTime eventDate =
        DateTime.tryParse(
          '${data[isFoundCase ? 'found_date' : 'lost_date'] ?? ''}',
        ) ??
        DateTime.now();
    final drivingCategories = <String>{
      ...((originalDocumentDetails['categories'] as List?) ?? const []).map(
        (value) => '$value'.toUpperCase(),
      ),
    };
    bool busy = false;
    bool updated = false;

    Future<void> saveChanges(
      BuildContext dialogContext,
      StateSetter setModalState,
    ) async {
      final dialogNavigator = Navigator.of(dialogContext);
      if (!formKey.currentState!.validate()) {
        return;
      }

      final sensitive = _isSensitiveRecord(category, itemType);
      final payload = <String, dynamic>{
        'category': category,
        'item_type': itemType,
        'title': titleCtrl.text.trim(),
        'description': descriptionCtrl.text.trim(),
        'district': district,
        'sector': sector,
        if (isFoundCase) 'pickup_point_name': pickupCtrl.text.trim(),
        if (isFoundCase)
          'found_date':
              '${eventDate.year.toString().padLeft(4, '0')}-${eventDate.month.toString().padLeft(2, '0')}-${eventDate.day.toString().padLeft(2, '0')}',
        if (!isFoundCase)
          'lost_date':
              '${eventDate.year.toString().padLeft(4, '0')}-${eventDate.month.toString().padLeft(2, '0')}-${eventDate.day.toString().padLeft(2, '0')}',
      };

      if (sensitive) {
        payload['document_number'] = documentNumberCtrl.text.trim();
        payload['document_details'] = {
          'document_names': documentNamesCtrl.text.trim(),
          if (itemType == 'PASSPORT')
            'expiry_date': passportExpiryCtrl.text.trim(),
          if (itemType == 'DRIVING_LICENCE')
            'categories': drivingCategories.toList()..sort(),
          if (itemType == 'BANK_CARD')
            'bank_account_number': bankAccountCtrl.text.trim(),
          if (itemType == 'STUDENT_CARD')
            'institution_name': studentInstitutionCtrl.text.trim(),
        };
      }

      if (isFoundCase) {
        payload.addAll({
          'finder_name': finderNameCtrl.text.trim(),
          'finder_phone': finderPhoneCtrl.text.trim(),
          'finder_email': finderEmailCtrl.text.trim(),
          'finder_note': finderNoteCtrl.text.trim(),
        });
      } else {
        payload.addAll({
          'reporter_name': reporterNameCtrl.text.trim(),
          'reporter_phone': reporterPhoneCtrl.text.trim(),
          'reporter_email': reporterEmailCtrl.text.trim(),
        });
      }

      setModalState(() => busy = true);
      try {
        await api.patch(
          isFoundCase ? '/cases/$recordId' : '/lost-cases/$recordId',
          data: payload,
        );
        if (selectedPhotoBytes != null) {
          await api.post(
            isFoundCase ? '/cases/$recordId/photo' : '/lost-cases/$recordId/photo',
            data: FormData.fromMap({
              'photo': MultipartFile.fromBytes(
                selectedPhotoBytes!,
                filename: selectedPhotoName ??
                    (isFoundCase ? 'edited-item-photo.jpg' : 'edited-lost-item-photo.jpg'),
              ),
            }),
          );
        }
        updated = true;
        if (!mounted) return;
        dialogNavigator.pop();
        return;
      } on DioException catch (e) {
        final msg = (e.response?.data is Map)
            ? (e.response!.data['message'] ?? 'Update failed')
            : 'Update failed';
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(msg.toString())));
        }
      }
      if (dialogContext.mounted) {
        setModalState(() => busy = false);
      }
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final sensitive = _isSensitiveRecord(category, itemType);
            final itemTypeOptions = category == 'SENSITIVE_DOCUMENT'
                ? _kSensitiveItemTypes
                : _kGeneralItemTypes;
            final sectorOptions = kRwandaDistricts[district] ?? const [];
            if (!itemTypeOptions.contains(itemType)) {
              itemType = itemTypeOptions.first;
            }
            if (!sectorOptions.contains(sector) && sectorOptions.isNotEmpty) {
              sector = sectorOptions.first;
            }

            return AlertDialog(
              title: Text(isFoundCase ? 'Edit Found Case' : 'Edit Lost Report'),
              content: SizedBox(
                width: 620,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: category,
                                decoration: _staffInputDecoration('Category'),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'SENSITIVE_DOCUMENT',
                                    child: Text('Sensitive Document'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'GENERAL_ITEM',
                                    child: Text('General Item'),
                                  ),
                                ],
                                onChanged: busy
                                    ? null
                                    : (value) {
                                        if (value != null) {
                                          setModalState(() {
                                            category = value;
                                            itemType =
                                                (value == 'SENSITIVE_DOCUMENT')
                                                ? _kSensitiveItemTypes.first
                                                : _kGeneralItemTypes.first;
                                          });
                                        }
                                      },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: itemType,
                                decoration: _staffInputDecoration('Item Type'),
                                items: itemTypeOptions
                                    .map(
                                      (value) => DropdownMenuItem(
                                        value: value,
                                        child: Text(
                                          _formatEnumLabel(value),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: busy
                                    ? null
                                    : (value) {
                                        if (value != null) {
                                          setModalState(() => itemType = value);
                                        }
                                      },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (sensitive) ...[
                          TextFormField(
                            controller: documentNumberCtrl,
                            autovalidateMode: AutovalidateMode.onUserInteraction,
                            decoration: _staffInputDecoration(
                              'Document Number',
                            ),
                            validator: (value) =>
                                validateSensitiveDocumentNumberForUi(
                                  itemType,
                                  value,
                                ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: documentNamesCtrl,
                            decoration: _staffInputDecoration(
                              'Names on Document',
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          if (itemType == 'PASSPORT') ...[
                            TextFormField(
                              controller: passportExpiryCtrl,
                              decoration: _staffInputDecoration(
                                'Passport Expiry Date (YYYY-MM-DD)',
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (itemType == 'BANK_CARD') ...[
                            TextFormField(
                              controller: bankAccountCtrl,
                              decoration: _staffInputDecoration(
                                'Bank Account Number',
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (itemType == 'DRIVING_LICENCE') ...[
                            const Text(
                              'Driving Licence Categories',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: ['A', 'B', 'C', 'D', 'E', 'F'].map((
                                value,
                              ) {
                                return FilterChip(
                                  selected: drivingCategories.contains(value),
                                  label: Text(value),
                                  onSelected: busy
                                      ? null
                                      : (selected) {
                                          setModalState(() {
                                            if (selected) {
                                              drivingCategories.add(value);
                                            } else {
                                              drivingCategories.remove(value);
                                            }
                                          });
                                        },
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (itemType == 'STUDENT_CARD') ...[
                            TextFormField(
                              controller: studentInstitutionCtrl,
                              decoration: _staffInputDecoration(
                                'Institution Name (optional)',
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                        TextFormField(
                          controller: titleCtrl,
                          decoration: _staffInputDecoration('Title'),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: descriptionCtrl,
                          maxLines: 3,
                          decoration: _staffInputDecoration('Description'),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Item Photo',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      try {
                                        final result = await FilePicker.platform.pickFiles(
                                          allowMultiple: false,
                                          type: FileType.custom,
                                          allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
                                          withData: true,
                                        );
                                        if (result == null || result.files.isEmpty) {
                                          return;
                                        }
                                        final picked = result.files.single;
                                        if (picked.bytes == null || picked.bytes!.isEmpty) {
                                          return;
                                        }
                                        setModalState(() {
                                          selectedPhotoBytes = picked.bytes;
                                          selectedPhotoName = picked.name;
                                        });
                                      } catch (_) {
                                        if (!mounted) return;
                                        ScaffoldMessenger.of(this.context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Image selection failed. Try a full restart if plugin changes were recent.'),
                                          ),
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.photo_camera_outlined, size: 16),
                              label: Text(
                                selectedPhotoBytes == null ? 'Choose Image' : 'Replace Image',
                              ),
                            ),
                            if (selectedPhotoBytes != null)
                              TextButton.icon(
                                onPressed: busy
                                    ? null
                                    : () {
                                        setModalState(() {
                                          selectedPhotoBytes = null;
                                          selectedPhotoName = null;
                                        });
                                      },
                                icon: const Icon(Icons.close, size: 16),
                                label: const Text('Clear'),
                              ),
                          ],
                        ),
                        if (selectedPhotoBytes != null) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              selectedPhotoBytes!,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          if (selectedPhotoName != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              selectedPhotoName!,
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                          ],
                        ] else if ((currentPhotoPath?.isNotEmpty ?? false)) ...[
                          const SizedBox(height: 10),
                          _staffCasePhotoPreview(
                            this.context,
                            currentPhotoPath,
                            height: 180,
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: district,
                                decoration: _staffInputDecoration('District'),
                                items: kRwandaDistricts.keys
                                    .map(
                                      (value) => DropdownMenuItem(
                                        value: value,
                                        child: Text(
                                          value,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: busy
                                    ? null
                                    : (value) {
                                        if (value != null) {
                                          setModalState(() {
                                            district = value;
                                            sector =
                                                (kRwandaDistricts[value] ??
                                                        const [''])
                                                    .first;
                                          });
                                        }
                                      },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: sector,
                                decoration: _staffInputDecoration('Sector'),
                                items: sectorOptions
                                    .map(
                                      (value) => DropdownMenuItem(
                                        value: value,
                                        child: Text(
                                          value,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: busy
                                    ? null
                                    : (value) {
                                        if (value != null) {
                                          setModalState(() => sector = value);
                                        }
                                      },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: busy
                              ? null
                              : () async {
                                  final selected = await showDatePicker(
                                    context: dialogContext,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime.now(),
                                    initialDate: eventDate,
                                  );
                                  if (selected != null) {
                                    setModalState(() => eventDate = selected);
                                  }
                                },
                          child: InputDecorator(
                            decoration: _staffInputDecoration(
                              isFoundCase ? 'Found Date' : 'Lost Date',
                            ),
                            child: Text(
                              '${eventDate.year.toString().padLeft(4, '0')}-${eventDate.month.toString().padLeft(2, '0')}-${eventDate.day.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (isFoundCase) ...[
                          TextFormField(
                            controller: pickupCtrl,
                            decoration: _staffInputDecoration('Pickup Point'),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: finderNameCtrl,
                            decoration: _staffInputDecoration(
                              'Found / Brought By',
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: finderPhoneCtrl,
                                  decoration: _staffInputDecoration(
                                    'Finder Phone (optional)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: finderEmailCtrl,
                                  decoration: _staffInputDecoration(
                                    'Finder Email (optional)',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: finderNoteCtrl,
                            maxLines: 2,
                            decoration: _staffInputDecoration('Finder Note'),
                          ),
                        ] else ...[
                          TextFormField(
                            controller: reporterNameCtrl,
                            decoration: _staffInputDecoration('Reporter Name'),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: reporterPhoneCtrl,
                            decoration: _staffInputDecoration('Reporter Phone'),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: reporterEmailCtrl,
                            decoration: _staffInputDecoration(
                              'Reporter Email (optional)',
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          'Saving will resubmit this record for matching again when matching details changed.',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: busy
                      ? null
                      : () => saveChanges(dialogContext, setModalState),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(busy ? 'Saving...' : 'Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );

    await Future<void>.delayed(kThemeAnimationDuration);
    titleCtrl.dispose();
    descriptionCtrl.dispose();
    documentNumberCtrl.dispose();
    documentNamesCtrl.dispose();
    passportExpiryCtrl.dispose();
    bankAccountCtrl.dispose();
    studentInstitutionCtrl.dispose();
    pickupCtrl.dispose();
    finderNameCtrl.dispose();
    finderPhoneCtrl.dispose();
    finderEmailCtrl.dispose();
    finderNoteCtrl.dispose();
    reporterNameCtrl.dispose();
    reporterPhoneCtrl.dispose();
    reporterEmailCtrl.dispose();

    return updated;
  }

  Future<void> _showCaseDetails(int caseId) async {
    final auth = context.read<AuthController>();
    final api = auth.apiService.client;
    final currentUserId = auth.user?.id;
    final response = await api.get<Map<String, dynamic>>('/cases/$caseId');
    final data = response.data ?? {};
    final notifications = (data['notifications'] as List<dynamic>? ?? const []);
    final claims = (data['claims'] as List<dynamic>? ?? const [])
        .map((entry) => entry as Map<String, dynamic>)
        .toList();
    final finderDetails = _personSnapshot(data['finder_details']);
    final latestClaimDetails = _personSnapshot(data['latest_claim_details']);
    final lastNotifiedDetails = _personSnapshot(data['last_notified_details']);
    final resolutionDetails = _personSnapshot(data['resolution_details']);
    final matchedName = data['matched_full_name']?.toString();
    final matchedPhone = data['matched_phone']?.toString();
    final matchedEmail = data['matched_email']?.toString();
    final status = '${data['status'] ?? '-'}';
    final hasMatchedContact =
        (matchedPhone != null && matchedPhone.trim().isNotEmpty) ||
        (matchedEmail != null && matchedEmail.trim().isNotEmpty);
    final canNotify =
        matchedName != null &&
        hasMatchedContact &&
        !const {'RESOLVED', 'ESCALATED', 'ARCHIVED'}.contains(status);
    final canVerify = const {
      'MATCHED',
      'NOTIFIED',
      'CLAIM_SUBMITTED',
    }.contains(status);
    final canResolve = const {
      'READY_FOR_PICKUP',
      'VERIFIED',
      'NOTIFIED',
      'CLAIM_SUBMITTED',
      'ESCALATED',
    }.contains(status);
    final canRevert = const {
      'RESOLVED',
      'READY_FOR_PICKUP',
      'VERIFIED',
      'NOTIFIED',
      'CLAIM_SUBMITTED',
      'ESCALATED',
    }.contains(status);
    final canEscalate = !const {
      'RESOLVED',
      'ESCALATED',
      'ARCHIVED',
    }.contains(status);
    final canEdit =
        !const {'RESOLVED', 'ARCHIVED'}.contains(status) &&
        !claims.any((claim) => '${claim['status'] ?? ''}' != 'REJECTED');
    final createdBy = data['created_by'] is num
        ? (data['created_by'] as num).toInt()
        : int.tryParse('${data['created_by'] ?? ''}');
    final canDelete = currentUserId != null && createdBy == currentUserId;
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final dialogWidth = screenWidth < 900 ? screenWidth - 24 : 860.0;
        final dialogHeight = screenHeight < 820 ? screenHeight * 0.82 : 680.0;
        final isStacked = dialogWidth < 760;

        final detailsPane = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Case ${data['reference_code']}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                StatusChip(status: status),
              ],
            ),
            const Divider(height: 24),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if ((data['photo_path']?.toString().isNotEmpty ??
                        false)) ...[
                      _staffCasePhotoPreview(
                        context,
                        data['photo_path']?.toString(),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _detailRow('Title', '${data['title'] ?? '-'}'),
                    _detailRow(
                      'Type',
                      _formatEnumLabel('${data['item_type'] ?? '-'}'),
                    ),
                    _detailRow(
                      'Location',
                      '${data['district'] ?? '-'} / ${data['sector'] ?? '-'}',
                    ),
                    _detailRow(
                      'Submitted',
                      _formatDateTimeValue(data['created_at']),
                    ),
                    _detailRow(
                      'Found Date',
                      _formatDateValue(data['found_date']),
                    ),
                    _detailRow('Hosted Through', _hostTypeLabel(data)),
                    _detailRow('Host Location', _hostLocationLabel(data)),
                    if (_isCitizenHostedData(data))
                      _detailRow(
                        'Citizen Account',
                        '${data['posted_by_client_name'] ?? _personSnapshot(data['finder_details'])?['name'] ?? '-'}',
                      )
                    else
                      _detailRow('Pickup', '${data['pickup_point_name'] ?? '-'}'),
                    if ((data['matched_lost_reference']
                            ?.toString()
                            .isNotEmpty ??
                        false))
                      _detailRow(
                        'Matched Lost Report',
                        '${data['matched_lost_reference']}',
                      ),
                    if ('${data['matched_lost_name_warning'] ?? ''}'
                        .trim()
                        .isNotEmpty)
                      _detailRow(
                        'Match Review',
                        '${data['matched_lost_name_warning']}',
                      ),
                    if (matchedName != null) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Matched Person',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _detailRow('Name', matchedName),
                      if (matchedPhone != null)
                        _detailRow('Phone', matchedPhone),
                      if (matchedEmail != null && matchedEmail.isNotEmpty)
                        _detailRow('Email', matchedEmail),
                      if (data['document_number'] != null)
                        _detailRow('Document', '${data['document_number']}'),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      'People Flow',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _personStageCard(
                      'Found / Brought By',
                      finderDetails,
                      emptyLabel: 'No finder details were recorded.',
                    ),
                    _personStageCard(
                      'Latest Claimant',
                      latestClaimDetails,
                      emptyLabel: 'No claim has been submitted yet.',
                    ),
                    _personStageCard(
                      'Latest Notified Recipient',
                      lastNotifiedDetails,
                      emptyLabel:
                          'No notification recipient has been recorded.',
                    ),
                    _personStageCard(
                      'Resolved To',
                      resolutionDetails,
                      emptyLabel: 'This item has not been resolved yet.',
                    ),
                    if (claims.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Latest Claim',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._buildClaimDetails(claims.first),
                      const SizedBox(height: 12),
                      _buildClaimantsSection(
                        claims,
                        initiallyExpanded:
                            status == 'ESCALATED' || claims.length > 1,
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      'Notifications',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (notifications.isEmpty)
                      Text(
                        'No notifications yet.',
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      )
                    else
                      ...notifications.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.notifications_outlined,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${_personSnapshotLabel(_personSnapshot(item['recipient_details']))} (${item['channel']})',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    Text(
                                      _personSnapshotContact(
                                        _personSnapshot(
                                          item['recipient_details'],
                                        ),
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                    Text(
                                      '${item['sent_at'] ?? '-'}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                item['status'] as String? ?? '-',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ),
          ],
        );

        final actionsPane = SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Actions',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: canEdit
                    ? () async {
                        final detailNavigator = Navigator.of(context);
                        final messenger = ScaffoldMessenger.of(this.context);
                        detailNavigator.pop();
                        await Future<void>.delayed(Duration.zero);
                        if (!mounted) return;
                        final updated = await _showEditRecordDialog(
                          isFoundCase: true,
                          recordId: caseId,
                          data: data,
                        );
                        if (!mounted || !updated) return;
                        await _load();
                        if (!mounted) return;
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Case updated and resubmitted for matching.',
                            ),
                          ),
                        );
                      }
                    : null,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit & Resubmit'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _printCaseDetails(data),
                icon: const Icon(Icons.print_outlined, size: 16),
                label: const Text('Print'),
              ),
              const SizedBox(height: 10),
              _actionBtn(
                'Notify',
                Icons.notification_add,
                canNotify
                    ? () => _runCaseAction(
                        action: () => api.post('/cases/$caseId/notify'),
                        successMessage: 'Notification sent.',
                      )
                    : null,
              ),
              const SizedBox(height: 10),
              _actionBtn(
                'Verify',
                Icons.verified,
                canVerify
                    ? () => _runCaseAction(
                        action: () => api.post(
                          '/cases/$caseId/verify',
                          data: {'method': 'MANUAL'},
                        ),
                        successMessage: 'Case verified.',
                      )
                    : null,
              ),
              const SizedBox(height: 10),
              _actionBtn(
                'Resolve',
                Icons.check_circle,
                canResolve
                    ? () => _showResolveDialog(caseId, data, claims)
                    : null,
              ),
              const SizedBox(height: 10),
              _actionBtn(
                'Revert',
                Icons.undo,
                canRevert
                    ? () => _runCaseAction(
                        action: () => api.post(
                          '/cases/$caseId/revert',
                          data: {'reason': 'Manual revert from staff portal'},
                        ),
                        successMessage: 'Case reverted.',
                      )
                    : null,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: canEscalate
                    ? () => _runCaseAction(
                        action: () => api.post(
                          '/cases/$caseId/escalate',
                          data: {'reason': 'Manual escalation'},
                        ),
                        successMessage: 'Case escalated.',
                      )
                    : null,
                icon: const Icon(
                  Icons.warning_amber,
                  size: 16,
                  color: Colors.orange,
                ),
                label: const Text(
                  'Escalate',
                  style: TextStyle(color: Colors.orange),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: canDelete
                    ? () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: const Text('Delete Case'),
                            content: Text(
                              'Delete case ${data['reference_code'] ?? caseId}? This will move it to deleted backup.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialogContext, false),
                                child: const Text('Cancel'),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(dialogContext, true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true || !mounted) {
                          return;
                        }
                        await _runCaseAction(
                          action: () => api.delete(
                            '/cases/$caseId',
                            data: {'reason': 'Deleted by case creator from staff portal'},
                          ),
                          successMessage: 'Case deleted.',
                        );
                      }
                    : null,
                icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                label: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        );

        return Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: SizedBox(
            width: dialogWidth,
            height: dialogHeight,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: isStacked
                  ? Column(
                      children: [
                        Expanded(child: detailsPane),
                        const Divider(height: 24),
                        SizedBox(height: 220, child: actionsPane),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 3, child: detailsPane),
                        const VerticalDivider(width: 24),
                        SizedBox(width: 220, child: actionsPane),
                      ],
                    ),
            ),
          ),
        );
      },
    );
    _load();
  }

  Future<void> _showLostCaseDetails(int caseId) async {
    final api = context.read<AuthController>().apiService.client;
    final response = await api.get<Map<String, dynamic>>('/lost-cases/$caseId');
    final data = response.data ?? {};
    final canEdit = !const {
      'RESOLVED',
      'ARCHIVED',
    }.contains('${data['status'] ?? 'OPEN'}');
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) {
        final screenWidth = MediaQuery.of(context).size.width;
        final dialogWidth = screenWidth < 760 ? screenWidth - 24 : 640.0;

        return Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: SizedBox(
            width: dialogWidth,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Lost Report ${data['reference_code'] ?? '-'}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      StatusChip(status: '${data['status'] ?? 'OPEN'}'),
                    ],
                  ),
                  const Divider(height: 24),
                  _detailRow('Title', '${data['title'] ?? '-'}'),
                  _detailRow(
                    'Type',
                    _formatEnumLabel('${data['item_type'] ?? '-'}'),
                  ),
                  _detailRow(
                    'Category',
                    _formatEnumLabel('${data['category'] ?? '-'}'),
                  ),
                  _detailRow('Document', '${data['document_number'] ?? '-'}'),
                  _detailRow(
                    'Location',
                    '${data['district'] ?? '-'} / ${data['sector'] ?? '-'}',
                  ),
                  _detailRow('Lost Date', _formatDateValue(data['lost_date'])),
                  _detailRow('Reported By', '${data['reporter_name'] ?? '-'}'),
                  _detailRow('Phone', '${data['reporter_phone'] ?? '-'}'),
                  _detailRow('Email', '${data['reporter_email'] ?? '-'}'),
                  _detailRow(
                    'Matched Found Case',
                    '${data['matched_found_reference'] ?? '-'}',
                  ),
                  if ('${data['matched_found_name_warning'] ?? ''}'
                      .trim()
                      .isNotEmpty)
                    _detailRow(
                      'Match Review',
                      '${data['matched_found_name_warning']}',
                    ),
                  if ((data['photo_path']?.toString().isNotEmpty ?? false)) ...[
                    const SizedBox(height: 14),
                    _staffCasePhotoPreview(
                      context,
                      data['photo_path']?.toString(),
                    ),
                  ],
                  if ((data['description']?.toString().isNotEmpty ??
                      false)) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'Description',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${data['description']}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Close'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: canEdit
                              ? () async {
                                  final detailNavigator = Navigator.of(context);
                                  final messenger = ScaffoldMessenger.of(
                                    this.context,
                                  );
                                  detailNavigator.pop();
                                  await Future<void>.delayed(Duration.zero);
                                  if (!mounted) return;
                                  final updated = await _showEditRecordDialog(
                                    isFoundCase: false,
                                    recordId: caseId,
                                    data: data,
                                  );
                                  if (!mounted || !updated) return;
                                  await _load();
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Lost report updated and resubmitted for matching.',
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit & Resubmit'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    _load(silent: true);
  }

  Future<void> _showResolveDialog(
    int caseId,
    Map<String, dynamic> data,
    List<Map<String, dynamic>> claims,
  ) async {
    final api = context.read<AuthController>().apiService.client;
    final activeClaims = claims
        .where((claim) => '${claim['status'] ?? ''}' != 'REJECTED')
        .toList();
    final matchedPersonId = data['matched_person_id'] is num
        ? (data['matched_person_id'] as num).toInt()
        : null;
    final matchedLostCaseId = data['matched_lost_case_id'] is num
        ? (data['matched_lost_case_id'] as num).toInt()
        : null;

    final manualNameCtrl = TextEditingController();
    final manualPhoneCtrl = TextEditingController();
    final manualEmailCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final options = <Map<String, dynamic>>[
      ...activeClaims.map(
        (claim) => {
          'id': 'CLAIM_${claim['id']}',
          'type': 'CLAIM',
          'title': '${claim['claimer_name'] ?? '-'}',
          'subtitle': 'Claimant • ${claim['claimer_phone'] ?? '-'}',
          'claim_id': claim['id'],
        },
      ),
      if (matchedPersonId != null)
        {
          'id': 'REGISTRY',
          'type': 'REGISTRY',
          'title': '${data['matched_full_name'] ?? '-'}',
          'subtitle':
              'Registry match • ${data['matched_phone'] ?? data['matched_email'] ?? '-'}',
          'registry_person_id': matchedPersonId,
        },
      if (matchedLostCaseId != null)
        {
          'id': 'LOST_REPORT',
          'type': 'LOST_REPORT',
          'title': '${data['matched_lost_reporter_name'] ?? '-'}',
          'subtitle':
              'Lost report owner • ${data['matched_lost_reporter_phone'] ?? '-'}',
          'lost_case_id': matchedLostCaseId,
        },
      {
        'id': 'MANUAL',
        'type': 'MANUAL',
        'title': 'New person',
        'subtitle': 'Enter recipient details manually',
      },
    ];

    String selectedId = options.isNotEmpty
        ? '${options.first['id']}'
        : 'MANUAL';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final selected = options.firstWhere(
              (option) => '${option['id']}' == selectedId,
              orElse: () => options.last,
            );
            final isManual = '${selected['type']}' == 'MANUAL';

            return AlertDialog(
              title: const Text('Resolve Item To'),
              content: SizedBox(
                width: 560,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Choose who received this item, then confirm the handover details.',
                        style: TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                      ...options.map(
                        (option) => RadioListTile<String>(
                          value: '${option['id']}',
                          groupValue: selectedId,
                          contentPadding: EdgeInsets.zero,
                          title: Text('${option['title']}'),
                          subtitle: Text('${option['subtitle']}'),
                          onChanged: (value) {
                            if (value != null) {
                              setModalState(() => selectedId = value);
                            }
                          },
                        ),
                      ),
                      if (isManual) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: manualNameCtrl,
                          decoration: _staffInputDecoration('Recipient Name'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: manualPhoneCtrl,
                          decoration: _staffInputDecoration('Recipient Phone'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: manualEmailCtrl,
                          decoration: _staffInputDecoration('Recipient Email'),
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: noteCtrl,
                        maxLines: 2,
                        decoration: _staffInputDecoration(
                          'Resolution Note',
                          helperText:
                              'Optional handover note, ID check note, or explanation.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final dialogMessenger = ScaffoldMessenger.of(dialogContext);
                    final dialogNavigator = Navigator.of(dialogContext);
                    final pageNavigator = Navigator.of(this.context);
                    final payload = <String, dynamic>{
                      'source': selected['type'],
                      if (selected['claim_id'] != null)
                        'claim_id': selected['claim_id'],
                      if (selected['registry_person_id'] != null)
                        'registry_person_id': selected['registry_person_id'],
                      if (selected['lost_case_id'] != null)
                        'lost_case_id': selected['lost_case_id'],
                      if (noteCtrl.text.trim().isNotEmpty)
                        'note': noteCtrl.text.trim(),
                    };

                    if (isManual) {
                      if (manualNameCtrl.text.trim().isEmpty) {
                        dialogMessenger.showSnackBar(
                          const SnackBar(
                            content: Text('Recipient name is required.'),
                          ),
                        );
                        return;
                      }
                      payload['name'] = manualNameCtrl.text.trim();
                      if (manualPhoneCtrl.text.trim().isNotEmpty) {
                        payload['phone'] = manualPhoneCtrl.text.trim();
                      }
                      if (manualEmailCtrl.text.trim().isNotEmpty) {
                        payload['email'] = manualEmailCtrl.text.trim();
                      }
                    }

                    try {
                      await api.post(
                        '/cases/$caseId/resolve',
                        data: {
                          'notes': noteCtrl.text.trim().isEmpty
                              ? 'Released by staff'
                              : noteCtrl.text.trim(),
                          'resolution_recipient': payload,
                        },
                      );
                      if (!mounted) return;
                      dialogNavigator.pop();
                      pageNavigator.pop();
                      await _load();
                      if (!mounted) return;
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(content: Text('Case resolved.')),
                      );
                    } on DioException catch (e) {
                      if (!mounted) return;
                      final msg = (e.response?.data is Map)
                          ? (e.response!.data['message'] ?? 'Action failed')
                          : 'Action failed';
                      dialogMessenger.showSnackBar(
                        SnackBar(content: Text(msg.toString())),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Resolve'),
                ),
              ],
            );
          },
        );
      },
    );

    await Future<void>.delayed(const Duration(milliseconds: 250));
    manualNameCtrl.dispose();
    manualPhoneCtrl.dispose();
    manualEmailCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _runCaseAction({
    required Future<Response<dynamic>> Function() action,
    required String successMessage,
  }) async {
    try {
      await action();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(successMessage)));
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Action failed')
          : 'Action failed';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<void> _printCaseDetails(Map<String, dynamic> data) async {
    final claims = (data['claims'] as List<dynamic>? ?? const [])
        .map((entry) => entry as Map<String, dynamic>)
        .toList();
    final latestClaim = claims.isNotEmpty ? claims.first : null;
    Map<String, dynamic> latestProof = const {};
    if (latestClaim?['proof_answers'] is String &&
        (latestClaim?['proof_answers'] as String).isNotEmpty) {
      try {
        final decoded = jsonDecode(latestClaim?['proof_answers'] as String);
        if (decoded is Map<String, dynamic>) {
          latestProof = decoded;
        }
      } catch (_) {}
    } else if (latestClaim?['proof_answers'] is Map<String, dynamic>) {
      latestProof = latestClaim?['proof_answers'] as Map<String, dynamic>;
    }
    final proofSummary = latestProof.isEmpty
        ? '-'
        : latestProof.entries
              .map((entry) => '${_formatEnumLabel(entry.key)}: ${entry.value}')
              .join('\n');
    final notifications = (data['notifications'] as List<dynamic>? ?? const [])
        .map((entry) => entry as Map<String, dynamic>)
        .toList();
    final finderDetails = _personSnapshot(data['finder_details']);
    final latestClaimDetails = _personSnapshot(
      data['latest_claim_details'] ?? latestClaim,
    );
    final lastNotifiedDetails = _personSnapshot(data['last_notified_details']);
    final resolutionDetails = _personSnapshot(data['resolution_details']);

    final printed = await printDetails(
      title: 'Case ${data['reference_code'] ?? '-'}',
      sections: [
        PrintSection(
          title: 'Item Details',
          fields: [
            MapEntry('Reference', '${data['reference_code'] ?? '-'}'),
            MapEntry('Item Name', '${data['title'] ?? '-'}'),
            MapEntry(
              'Category',
              _formatEnumLabel('${data['category'] ?? '-'}'),
            ),
            MapEntry(
              'Item Type',
              _formatEnumLabel('${data['item_type'] ?? '-'}'),
            ),
            MapEntry('Status', '${data['status'] ?? '-'}'),
            MapEntry('District', '${data['district'] ?? '-'}'),
            MapEntry('Sector', '${data['sector'] ?? '-'}'),
            MapEntry('Submitted At', _formatDateTimeValue(data['created_at'])),
            MapEntry('Found Date', _formatDateValue(data['found_date'])),
            MapEntry('Pickup Point', '${data['pickup_point_name'] ?? '-'}'),
            MapEntry(
              'Matched Lost Report',
              '${data['matched_lost_reference'] ?? '-'}',
            ),
            MapEntry('Matched Person', '${data['matched_full_name'] ?? '-'}'),
            MapEntry('Matched Phone', '${data['matched_phone'] ?? '-'}'),
            MapEntry('Matched Email', '${data['matched_email'] ?? '-'}'),
          ],
        ),
        PrintSection(
          title: 'People Flow',
          fields: [
            MapEntry('Found / Brought By', _personSnapshotLabel(finderDetails)),
            MapEntry('Finder Contact', _personSnapshotContact(finderDetails)),
            MapEntry('Claimed By', _personSnapshotLabel(latestClaimDetails)),
            MapEntry(
              'Claimant Contact',
              _personSnapshotContact(latestClaimDetails),
            ),
            MapEntry(
              'Latest Notified To',
              _personSnapshotLabel(lastNotifiedDetails),
            ),
            MapEntry(
              'Notified Contact',
              _personSnapshotContact(lastNotifiedDetails),
            ),
            MapEntry('Resolved To', _personSnapshotLabel(resolutionDetails)),
            MapEntry(
              'Resolved Contact',
              _personSnapshotContact(resolutionDetails),
            ),
          ],
        ),
        PrintSection(
          title: 'Claimant Details',
          fields: [
            MapEntry('Claimant Name', '${latestClaim?['claimer_name'] ?? '-'}'),
            MapEntry('Claim Phone', '${latestClaim?['claimer_phone'] ?? '-'}'),
            MapEntry('Claim Status', '${latestClaim?['status'] ?? '-'}'),
            MapEntry(
              'OTP Verified',
              latestClaim?['otp_verified'] == true ? 'Yes' : 'No',
            ),
            MapEntry('Ownership Proof', proofSummary),
          ],
        ),
        PrintSection(
          title: 'Resolution Details',
          fields: [
            MapEntry('Resolved To', _personSnapshotLabel(resolutionDetails)),
            MapEntry('Resolved At', _formatDateTimeValue(data['resolved_at'])),
            MapEntry('Resolved By', '${data['resolved_by_name'] ?? '-'}'),
            MapEntry('Final Status', '${data['status'] ?? '-'}'),
          ],
        ),
        PrintSection(
          title: 'Notification History',
          fields: notifications.isEmpty
              ? [const MapEntry('Notifications', 'No notifications yet.')]
              : notifications.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final row = entry.value;
                  return MapEntry(
                    'Notification $idx',
                    '${_personSnapshotLabel(_personSnapshot(row['recipient_details']))} | ${row['channel'] ?? '-'} | ${_formatDateTimeValue(row['sent_at'])} | ${row['status'] ?? '-'}',
                  );
                }).toList(),
        ),
      ],
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          printed
              ? 'Print dialog opened.'
              : 'Printing is only available in the web browser view.',
        ),
      ),
    );
  }

  List<Widget> _buildClaimDetails(Map<String, dynamic> claim) {
    Map<String, dynamic> proofAnswers = const {};
    final proofRaw = claim['proof_answers'];
    if (proofRaw is String && proofRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(proofRaw);
        if (decoded is Map<String, dynamic>) {
          proofAnswers = decoded;
        }
      } catch (_) {}
    } else if (proofRaw is Map<String, dynamic>) {
      proofAnswers = proofRaw;
    }

    final widgets = <Widget>[
      _detailRow('Claimant', '${claim['claimer_name'] ?? '-'}'),
      _detailRow('Phone', '${claim['claimer_phone'] ?? '-'}'),
      _detailRow('OTP', claim['otp_verified'] == true ? 'Verified' : 'Pending'),
      _detailRow('Status', '${claim['status'] ?? '-'}'),
    ];

    if (proofAnswers.isNotEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: proofAnswers.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${_formatEnumLabel(entry.key)}: ${entry.value}',
                  style: const TextStyle(fontSize: 13),
                ),
              );
            }).toList(),
          ),
        ),
      );
    }

    return widgets;
  }

  Widget _buildClaimantsSection(
    List<Map<String, dynamic>> claims, {
    required bool initiallyExpanded,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightBlueFill),
      ),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        title: Text(
          'All Claimants (${claims.length})',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        subtitle: Text(
          'Review every claimant on this case.',
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        children: claims.map((claim) {
          return Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FBFD),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.lightBlueFill),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _buildClaimDetails(claim),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(String label, IconData icon, VoidCallback? onTap) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: Colors.white),
      label: Text(label, style: const TextStyle(color: Colors.white)),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        elevation: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _staffUseCompactScroll(constraints);
        final tableHeight = compact
            ? 320.0
            : _staffViewportTableHeight(constraints, reservedHeight: 190);
        final content = Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(
                    value: 'FOUND',
                    icon: Icon(Icons.inventory_2_outlined),
                    label: Text('Found Cases'),
                  ),
                  ButtonSegment<String>(
                    value: 'LOST',
                    icon: Icon(Icons.report_problem_outlined),
                    label: Text('Lost Reports'),
                  ),
                ],
                selected: {_caseMode},
                onSelectionChanged: (selection) {
                  setState(() {
                    _caseMode = selection.first;
                    _status = null;
                    _itemType = null;
                  });
                  _load();
                },
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 220,
                  height: _controlHeight,
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: _staffInputDecoration(
                      _caseMode == 'FOUND'
                          ? 'Search by reference or title'
                          : 'Search by reference, title, or reporter',
                    ),
                    onSubmitted: (_) => _load(),
                  ),
                ),
                SizedBox(
                  width: 180,
                  height: _controlHeight,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _status ?? '',
                    decoration: _staffInputDecoration('Status'),
                    items:
                        (_caseMode == 'FOUND'
                                ? const [
                                    DropdownMenuItem(
                                      value: '',
                                      child: Text(
                                        'All statuses',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'UNMATCHED',
                                      child: Text(
                                        'Unmatched',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'MATCHED',
                                      child: Text(
                                        'Matched',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'NOTIFIED',
                                      child: Text(
                                        'Notified',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'CLAIM_SUBMITTED',
                                      child: Text(
                                        'Claim Submitted',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'ESCALATED',
                                      child: Text(
                                        'Escalated',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'READY_FOR_PICKUP',
                                      child: Text(
                                        'Ready for Pickup',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'RESOLVED',
                                      child: Text(
                                        'Resolved',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ]
                                : const [
                                    DropdownMenuItem(
                                      value: '',
                                      child: Text(
                                        'All statuses',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'OPEN',
                                      child: Text(
                                        'Open',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'MATCHED',
                                      child: Text(
                                        'Matched',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'NOTIFIED',
                                      child: Text(
                                        'Notified',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'RESOLVED',
                                      child: Text(
                                        'Resolved',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'ARCHIVED',
                                      child: Text(
                                        'Archived',
                                        style: TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ])
                            .toList(),
                    onChanged: (v) {
                      setState(
                        () => _status = (v == null || v.isEmpty) ? null : v,
                      );
                      _load();
                    },
                  ),
                ),
                SizedBox(
                  width: 190,
                  height: _controlHeight,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _itemType ?? '',
                    decoration: _staffInputDecoration('Item Type'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text(
                          'All item types',
                          style: TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...[..._kSensitiveItemTypes, ..._kGeneralItemTypes].map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(
                            _formatEnumLabel(value),
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      setState(
                        () => _itemType = (v == null || v.isEmpty) ? null : v,
                      );
                      _load();
                    },
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.search),
                  label: const Text('Apply'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(132, _controlHeight),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: tableHeight,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _caseMode == 'FOUND'
                  ? PortalDataTable(
                      minWidth: 1380,
                      emptyLabel: 'No cases match the current filters.',
                      columns: const [
                        PortalTableColumn(label: 'Reference'),
                        PortalTableColumn(label: 'Title'),
                        PortalTableColumn(label: 'Item Type'),
                        PortalTableColumn(label: 'District'),
                        PortalTableColumn(label: 'Sector'),
                        PortalTableColumn(label: 'Host'),
                        PortalTableColumn(label: 'People'),
                        PortalTableColumn(label: 'Status'),
                      ],
                      rows: _cases.map((item) {
                        return PortalTableRow(
                          onTap: () => _showCaseDetails(item.id),
                          cells: [
                            Text(item.referenceCode),
                            Text(item.title, overflow: TextOverflow.ellipsis),
                            Text(_formatEnumLabel(item.itemType)),
                            Text(item.district),
                            Text(item.sector),
                            _hostInfoCell(
                              isCitizenHosted: item.postedByClientId != null,
                              label: item.postedByClientId != null
                                  ? 'Citizen Host'
                                  : 'Office / Station',
                              detail: item.postedByClientId != null
                                  ? ((item.holderLocationText?.trim().isNotEmpty ?? false)
                                        ? item.holderLocationText!.trim()
                                        : ((item.postedByClientName?.trim().isNotEmpty ?? false)
                                              ? item.postedByClientName!.trim()
                                              : 'Citizen-held item'))
                                  : ((item.pickupPointName?.trim().isNotEmpty ?? false)
                                        ? item.pickupPointName!.trim()
                                        : 'District office / station'),
                            ),
                            _peopleSummaryCell(
                              status: item.status,
                              finder: item.finderDetails,
                              claim: item.latestClaimDetails,
                              notified: item.lastNotifiedDetails,
                              resolved: item.resolutionDetails,
                            ),
                            _matchStatusCell(
                              item.status,
                              warning: item.matchedLostNameWarning,
                            ),
                          ],
                        );
                      }).toList(),
                    )
                  : PortalDataTable(
                      minWidth: 1040,
                      emptyLabel: 'No lost reports match the current filters.',
                      columns: const [
                        PortalTableColumn(label: 'Reference'),
                        PortalTableColumn(label: 'Title'),
                        PortalTableColumn(label: 'Item Type'),
                        PortalTableColumn(label: 'District'),
                        PortalTableColumn(label: 'Reporter'),
                        PortalTableColumn(label: 'Matched Found Case'),
                        PortalTableColumn(label: 'Status'),
                      ],
                      rows: _lostCases.map((item) {
                        return PortalTableRow(
                          onTap: () =>
                              _showLostCaseDetails((item['id'] as num).toInt()),
                          cells: [
                            Text('${item['reference_code'] ?? '-'}'),
                            Text(
                              '${item['title'] ?? '-'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              _formatEnumLabel('${item['item_type'] ?? '-'}'),
                            ),
                            Text('${item['district'] ?? '-'}'),
                            Text(
                              '${item['reporter_name'] ?? '-'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            _matchReferenceCell(
                              '${item['matched_found_reference'] ?? '-'}',
                              warning:
                                  item['matched_found_name_warning']?.toString(),
                            ),
                            _matchStatusCell('${item['status'] ?? 'OPEN'}'),
                          ],
                        );
                      }).toList(),
                    ),
            ),
          ],
        );
        return _staffCard(
          title: 'Cases',
          child: Expanded(
            child: compact ? SingleChildScrollView(child: content) : content,
          ),
        );
      },
    );
  }
}

// ─── Create Case ──────────────────────────────────────────────────────────────

class _CreateCasePage extends StatefulWidget {
  const _CreateCasePage();
  @override
  State<_CreateCasePage> createState() => _CreateCasePageState();
}

class _CreateCasePageState extends State<_CreateCasePage> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _documentNumber = TextEditingController();
  final _documentNames = TextEditingController();
  final _passportExpiry = TextEditingController();
  final _bankAccountNumber = TextEditingController();
  final _studentInstitution = TextEditingController();
  final _pickup = TextEditingController(text: 'District Service Desk');
  final _finderName = TextEditingController();
  final _finderPhone = TextEditingController();
  final _finderEmail = TextEditingController();
  final _finderNote = TextEditingController();
  final _reporterName = TextEditingController();
  final _reporterPhone = TextEditingController();
  final _reporterEmail = TextEditingController();
  Timer? _documentLookupDebounce;

  String _recordMode = 'FOUND';
  String _category = 'SENSITIVE_DOCUMENT';
  String _itemType = 'NATIONAL_ID';
  String _district = 'Gasabo';
  String _sector = 'Kimironko';
  DateTime _foundDate = DateTime.now();
  DateTime _lostDate = DateTime.now();
  bool _recordInInventory = true;
  bool _busy = false;
  String? _lastCreatedReference;
  Uint8List? _photoBytes;
  String? _photoName;
  final Set<String> _drivingCategories = {};
  List<Map<String, dynamic>> _collections = [];
  bool _collectionsLoading = true;
  int? _selectedCollectionId;
  List<Map<String, dynamic>> _documentSuggestions = [];
  bool _documentSuggestionsLoading = false;
  bool _suppressDocumentSuggestionLookup = false;

  @override
  void initState() {
    super.initState();
    _loadCollections();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _title.dispose();
    _description.dispose();
    _documentNumber.dispose();
    _documentNames.dispose();
    _passportExpiry.dispose();
    _bankAccountNumber.dispose();
    _studentInstitution.dispose();
    _pickup.dispose();
    _finderName.dispose();
    _finderPhone.dispose();
    _finderEmail.dispose();
    _finderNote.dispose();
    _reporterName.dispose();
    _reporterPhone.dispose();
    _reporterEmail.dispose();
    _documentLookupDebounce?.cancel();
    super.dispose();
  }

  bool get _isSensitive => _category == 'SENSITIVE_DOCUMENT';
  bool get _isFoundMode => _recordMode == 'FOUND';
  List<String> get _itemTypeOptions =>
      _isSensitive ? _kSensitiveItemTypes : _kGeneralItemTypes;
  List<String> get _sectorOptions => kRwandaDistricts[_district] ?? const [];
  bool get _collectionRequired =>
      _isFoundMode && _isSensitive && _itemType == 'STUDENT_CARD';
  List<Map<String, dynamic>> get _matchingCollections => _collections.where((collection) {
    return (collection['item_type'] as String? ?? '').toUpperCase() == _itemType;
  }).toList();

  Future<void> _loadCollections() async {
    try {
      final res = await context.read<AuthController>().apiService.client
          .get<List<dynamic>>('/admin/registry/collections');
      if (!mounted) return;
      setState(() {
        _collections = (res.data ?? [])
            .map((e) => e as Map<String, dynamic>)
            .where((collection) => collection['can_access_data'] != false)
            .toList();
        _collectionsLoading = false;
        if (_selectedCollectionId != null &&
            !_matchingCollections.any(
              (collection) => (collection['id'] as num).toInt() == _selectedCollectionId,
            )) {
          _selectedCollectionId = null;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _collectionsLoading = false);
      }
    }
  }

  String get _documentNumberLabel {
    switch (_itemType) {
      case 'NATIONAL_ID':
        return 'National ID Number';
      case 'PASSPORT':
        return 'Passport Number';
      case 'DRIVING_LICENCE':
        return 'Driving Licence Number';
      case 'BANK_CARD':
        return 'Card Number';
      case 'STUDENT_CARD':
        return 'Student Card Number';
      default:
        return 'Document Number';
    }
  }

  Map<String, dynamic> get _documentDetailsPayload {
    final payload = <String, dynamic>{
      'document_names': _documentNames.text.trim(),
    };
    switch (_itemType) {
      case 'PASSPORT':
        payload['expiry_date'] = _passportExpiry.text.trim();
        return payload;
      case 'DRIVING_LICENCE':
        payload['categories'] = _drivingCategories.toList()..sort();
        return payload;
      case 'BANK_CARD':
        payload['bank_account_number'] = _bankAccountNumber.text.trim();
        return payload;
      case 'STUDENT_CARD':
        payload['institution_name'] = _studentInstitution.text.trim();
        return payload;
      default:
        return payload;
    }
  }

  void _syncCategoryFromItemType(String itemType) {
    if (_kSensitiveItemTypes.contains(itemType)) {
      _category = 'SENSITIVE_DOCUMENT';
    } else {
      _category = 'GENERAL_ITEM';
    }
  }

  void _clearSensitiveDocumentExtras() {
    _passportExpiry.clear();
    _bankAccountNumber.clear();
    _studentInstitution.clear();
    _drivingCategories.clear();
  }

  void _resetInventoryTrackingPreference() {
    _recordInInventory = _isFoundMode && _isSensitive;
  }

  Future<void> _lookupDocumentSuggestions(String rawValue) async {
    if (_suppressDocumentSuggestionLookup) {
      return;
    }
    final query = rawValue.trim();
    if (!_isSensitive || query.length < 2) {
      if (mounted) {
        setState(() {
          _documentSuggestions = [];
          _documentSuggestionsLoading = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() => _documentSuggestionsLoading = true);
    }

    try {
      final res = await context.read<AuthController>().apiService.client
          .get<Map<String, dynamic>>('/admin/registry', queryParameters: {
        'document_type': _itemType,
        'document_number': query,
        'pageSize': 6,
      });
      if (!mounted) {
        return;
      }
      final rows = ((res.data?['data'] ?? []) as List)
          .map((entry) => entry as Map<String, dynamic>)
          .toList();
      setState(() {
        _documentSuggestions = rows;
        _documentSuggestionsLoading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _documentSuggestions = [];
        _documentSuggestionsLoading = false;
      });
    }
  }

  void _scheduleDocumentSuggestions(String value) {
    if (_suppressDocumentSuggestionLookup) {
      return;
    }
    _documentLookupDebounce?.cancel();
    _documentLookupDebounce = Timer(
      const Duration(milliseconds: 250),
      () => _lookupDocumentSuggestions(value),
    );
  }

  Map<String, dynamic> _suggestionDetails(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return raw.map((key, value) => MapEntry('$key', value));
    }
    return const {};
  }

  void _applyDocumentSuggestion(Map<String, dynamic> row) {
    final details = _suggestionDetails(row['document_details']);
    _documentLookupDebounce?.cancel();
    _suppressDocumentSuggestionLookup = true;
    setState(() {
      _documentNumber.text = '${row['document_number'] ?? ''}';
      _documentNames.text = '${row['full_name'] ?? ''}';
      if (_itemType == 'PASSPORT' && details['expiry_date'] != null) {
        _passportExpiry.text = '${details['expiry_date']}';
      }
      if (_itemType == 'BANK_CARD' &&
          details['bank_account_number'] != null) {
        _bankAccountNumber.text = '${details['bank_account_number']}';
      }
      if (_itemType == 'STUDENT_CARD' &&
          details['institution_name'] != null) {
        _studentInstitution.text = '${details['institution_name']}';
      }
      if (_itemType == 'DRIVING_LICENCE') {
        final categories = ((details['categories'] as List?) ?? const [])
            .map((value) => '$value'.toUpperCase());
        _drivingCategories
          ..clear()
          ..addAll(categories);
      }
      _documentSuggestions = [];
    });
    Future<void>.delayed(const Duration(milliseconds: 50), () {
      _suppressDocumentSuggestionLookup = false;
    });
  }

  Future<void> _pickPhoto() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) {
        return;
      }

      final picked = result.files.single;
      final bytes = picked.bytes;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('Selected file could not be read');
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _photoBytes = bytes;
        _photoName = picked.name;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Image selection is not available yet. Fully restart the app after dependency changes, then try again.',
          ),
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_collectionRequired && _selectedCollectionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select the school collection for this student card before creating the case.'),
        ),
      );
      return;
    }
    if (_isSensitive &&
        _itemType == 'DRIVING_LICENCE' &&
        _drivingCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one driving licence category.'),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (_isFoundMode) {
        final response = await api.post<Map<String, dynamic>>(
          '/cases',
          data: {
            'category': _category,
            'item_type': _itemType,
            'record_in_inventory': _recordInInventory,
            'document_number': _isSensitive
                ? _documentNumber.text.trim()
                : null,
            'document_details': _isSensitive ? _documentDetailsPayload : null,
            if (_isFoundMode && _isSensitive && _selectedCollectionId != null)
              'collection_id': _selectedCollectionId,
            'title': _title.text.trim(),
            'description': _description.text.trim(),
            'district': _district,
            'sector': _sector,
            'pickup_point_name': _pickup.text.trim(),
            'found_date': DateFormat('yyyy-MM-dd').format(_foundDate),
            'finder_name': _finderName.text.trim(),
            'finder_phone': _finderPhone.text.trim(),
            'finder_email': _finderEmail.text.trim(),
            'finder_note': _finderNote.text.trim(),
          },
        );
        if (!mounted) return;
        final createdCase = response.data?['case'] as Map<String, dynamic>?;
        final caseId = createdCase?['id'];
        if (_photoBytes != null && caseId is num) {
          await api.post(
            '/cases/${caseId.toInt()}/photo',
            data: FormData.fromMap({
              'photo': MultipartFile.fromBytes(
                _photoBytes!,
                filename: _photoName ?? 'item-photo.jpg',
              ),
            }),
          );
        }
        setState(
          () => _lastCreatedReference = createdCase?['reference_code']
              ?.toString(),
        );
        final reference =
            createdCase?['reference_code']?.toString() ?? 'new case';
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '$reference created. Background matching has been queued.',
            ),
          ),
        );
      } else {
        final response = await api.post<Map<String, dynamic>>(
          '/lost-cases',
          data: {
            'category': _category,
            'item_type': _itemType,
            'document_number': _isSensitive
                ? _documentNumber.text.trim()
                : null,
            'document_details': _isSensitive ? _documentDetailsPayload : null,
            'title': _title.text.trim(),
            'description': _description.text.trim(),
            'district': _district,
            'sector': _sector,
            'lost_date': DateFormat('yyyy-MM-dd').format(_lostDate),
            'reporter_name': _reporterName.text.trim(),
            'reporter_phone': _reporterPhone.text.trim(),
            'reporter_email': _reporterEmail.text.trim().isEmpty
                ? null
                : _reporterEmail.text.trim(),
          },
        );
        if (!mounted) return;
        final createdCase = response.data?['case'] as Map<String, dynamic>?;
        final lostCaseId = createdCase?['id'];
        if (_photoBytes != null && lostCaseId is num) {
          await api.post(
            '/lost-cases/${lostCaseId.toInt()}/photo',
            data: FormData.fromMap({
              'photo': MultipartFile.fromBytes(
                _photoBytes!,
                filename: _photoName ?? 'lost-item-photo.jpg',
              ),
            }),
          );
        }
        setState(
          () => _lastCreatedReference = createdCase?['reference_code']
              ?.toString(),
        );
        final reference =
            createdCase?['reference_code']?.toString() ?? 'new lost report';
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '$reference registered. Background matching has been queued.',
            ),
          ),
        );
      }

      _formKey.currentState?.reset();
      _title.clear();
      _description.clear();
      _documentNumber.clear();
      _documentSuggestions.clear();
      _documentNames.clear();
      _passportExpiry.clear();
      _bankAccountNumber.clear();
      _studentInstitution.clear();
      _drivingCategories.clear();
      _finderName.clear();
      _finderPhone.clear();
      _finderEmail.clear();
      _finderNote.clear();
      _reporterName.clear();
      _reporterPhone.clear();
      _reporterEmail.clear();
      setState(() {
        _photoBytes = null;
        _photoName = null;
        if (_collectionRequired) {
          _selectedCollectionId = null;
        }
        _resetInventoryTrackingPreference();
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Failed')
          : 'Failed';
      messenger.showSnackBar(SnackBar(content: Text(msg.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final userFullName = auth.user?.fullName;
    if (_finderName.text.isEmpty &&
        userFullName != null &&
        userFullName.isNotEmpty) {
      _finderName.text = userFullName;
    }
    return _staffCard(
      title: _isFoundMode ? 'Create Found Case' : 'Register Lost Item',
      centerTitle: true,
      child: Expanded(
        child: Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.only(top: 12, right: 4),
            child: _centeredPane(
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment<String>(
                            value: 'FOUND',
                            icon: Icon(Icons.inventory_2_outlined),
                            label: Text('Found Item'),
                          ),
                          ButtonSegment<String>(
                            value: 'LOST',
                            icon: Icon(Icons.report_problem_outlined),
                            label: Text('Lost Item'),
                          ),
                        ],
                        selected: {_recordMode},
                        onSelectionChanged: _busy
                            ? null
                            : (selection) {
                                setState(() {
                                  _recordMode = selection.first;
                                  _photoBytes = null;
                                  _photoName = null;
                                  _documentSuggestions = [];
                                  if (!_isFoundMode) {
                                    _selectedCollectionId = null;
                                  }
                                  _resetInventoryTrackingPreference();
                                });
                              },
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_lastCreatedReference != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlueFill,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Last created reference: $_lastCreatedReference',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _category,
                            decoration: _staffInputDecoration('Category'),
                            items: const [
                              DropdownMenuItem(
                                value: 'SENSITIVE_DOCUMENT',
                                child: Text('Sensitive Document'),
                              ),
                              DropdownMenuItem(
                                value: 'GENERAL_ITEM',
                                child: Text('General Item'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() {
                                  _category = v;
                                  _itemType = _itemTypeOptions.first;
                                  _clearSensitiveDocumentExtras();
                                  _selectedCollectionId = null;
                                  _documentSuggestions = [];
                                  _resetInventoryTrackingPreference();
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _itemType,
                            decoration: _staffInputDecoration('Item Type'),
                            items: _itemTypeOptions
                                .map(
                                  (value) => DropdownMenuItem(
                                    value: value,
                                    child: Text(
                                      _formatEnumLabel(value),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() {
                                  _itemType = v;
                                  _syncCategoryFromItemType(v);
                                  _clearSensitiveDocumentExtras();
                                  _documentSuggestions = [];
                                  if (!_matchingCollections.any(
                                    (collection) =>
                                        (collection['id'] as num).toInt() == _selectedCollectionId,
                                  )) {
                                    _selectedCollectionId = null;
                                  }
                                  _resetInventoryTrackingPreference();
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_isSensitive)
                      Builder(builder: (ctx) {
                        final rules = DocumentTypeRules.forType(_itemType);
                        return TextFormField(
                          controller: _documentNumber,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          keyboardType: rules.keyboardType,
                          inputFormatters: rules.formatters,
                          maxLength: rules.maxLength,
                          decoration: _staffInputDecoration(_documentNumberLabel).copyWith(
                            hintText: rules.hint,
                            counterText: '',
                          ),
                          onChanged: _scheduleDocumentSuggestions,
                          validator: _isSensitive ? rules.validate : null,
                        );
                      }),
                    if (_isSensitive) const SizedBox(height: 12),
                    if (_isSensitive &&
                        (_documentSuggestionsLoading ||
                            _documentSuggestions.isNotEmpty)) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: _documentSuggestionsLoading
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                    SizedBox(width: 10),
                                    Text('Searching registry collections...'),
                                  ],
                                ),
                              )
                            : Column(
                                children: _documentSuggestions.map((row) {
                                  return ListTile(
                                    dense: true,
                                    title: Text('${row['document_number'] ?? '-'}'),
                                    subtitle: Text(
                                      '${row['full_name'] ?? '-'}'
                                      '${row['collection_name'] != null ? ' • ${row['collection_name']}' : ''}',
                                    ),
                                    trailing: const Icon(
                                      Icons.north_west,
                                      size: 16,
                                    ),
                                    onTap: () => _applyDocumentSuggestion(row),
                                  );
                                }).toList(),
                              ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_isSensitive)
                      TextFormField(
                        controller: _documentNames,
                        decoration: _staffInputDecoration('Names on Document'),
                        validator: (v) =>
                            _isSensitive && (v == null || v.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                    if (_isSensitive) const SizedBox(height: 12),
                    if (_isSensitive && _itemType == 'PASSPORT') ...[
                      TextFormField(
                        controller: _passportExpiry,
                        decoration: _staffInputDecoration(
                          'Passport Expiry Date (YYYY-MM-DD)',
                        ),
                        validator: (v) =>
                            _isSensitive &&
                                _itemType == 'PASSPORT' &&
                                (v == null || v.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_isSensitive && _itemType == 'BANK_CARD') ...[
                      TextFormField(
                        controller: _bankAccountNumber,
                        decoration: _staffInputDecoration(
                          'Bank Account Number',
                        ),
                        validator: (v) =>
                            _isSensitive &&
                                _itemType == 'BANK_CARD' &&
                                (v == null || v.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_isSensitive && _itemType == 'DRIVING_LICENCE') ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Driving Licence Categories',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ['A', 'B', 'C', 'D', 'E', 'F'].map((
                          category,
                        ) {
                          final selected = _drivingCategories.contains(
                            category,
                          );
                          return FilterChip(
                            selected: selected,
                            label: Text(category),
                            onSelected: (value) {
                              setState(() {
                                if (value) {
                                  _drivingCategories.add(category);
                                } else {
                                  _drivingCategories.remove(category);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      if (_drivingCategories.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Select at least one category.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                    if (_isSensitive && _itemType == 'STUDENT_CARD') ...[
                      TextFormField(
                        controller: _studentInstitution,
                        decoration: _staffInputDecoration(
                          'Institution Name (optional)',
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_isFoundMode && _isSensitive) ...[
                      if (_collectionsLoading)
                        const LinearProgressIndicator(minHeight: 2)
                      else if (_matchingCollections.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlueFill,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _collectionRequired
                                ? 'Create a student-card collection in the Collections page first, then come back and select it here.'
                                : 'No saved collections for $_itemType yet. You can still create this case without one.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              height: 1.45,
                            ),
                          ),
                        )
                      else
                        DropdownButtonFormField<int?>(
                          isExpanded: true,
                          value: _selectedCollectionId,
                          decoration: _staffInputDecoration(
                            _collectionRequired
                                ? 'Registry Collection *'
                                : 'Registry Collection (optional)',
                            helperText: _collectionRequired
                                ? 'Required for student cards so matching stays inside the correct school collection.'
                                : 'Choose a collection if this document belongs to a specific batch or organisation.',
                          ),
                          items: [
                            if (!_collectionRequired)
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Text('No collection'),
                              ),
                            ..._matchingCollections.map((collection) {
                              final id = (collection['id'] as num).toInt();
                              return DropdownMenuItem<int?>(
                                value: id,
                                child: Text(
                                  '${collection['name'] ?? '-'}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }),
                          ],
                          onChanged: _busy
                              ? null
                              : (value) => setState(() => _selectedCollectionId = value),
                        ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _title,
                      decoration: _staffInputDecoration(
                        _isFoundMode ? 'Title' : 'Lost Item Title',
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _description,
                      maxLines: 3,
                      decoration: _staffInputDecoration(
                        'Description',
                        helperText: _isSensitive
                            ? (_isFoundMode
                                  ? 'Describe document condition and any visible details.'
                                  : 'Describe where it was lost and any identifying document details.')
                            : (_isFoundMode
                                  ? 'Include color, brand, unique marks, and contents.'
                                  : 'Describe the item clearly so future found cases can be matched.'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _district,
                            decoration: _staffInputDecoration('District'),
                            items: kRwandaDistricts.keys
                                .map(
                                  (value) => DropdownMenuItem(
                                    value: value,
                                    child: Text(
                                      value,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                final firstSector =
                                    (kRwandaDistricts[value] ?? const [''])
                                        .first;
                                setState(() {
                                  _district = value;
                                  _sector = firstSector;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _sectorOptions.contains(_sector)
                                ? _sector
                                : (_sectorOptions.isNotEmpty
                                      ? _sectorOptions.first
                                      : null),
                            decoration: _staffInputDecoration('Sector'),
                            items: _sectorOptions
                                .map(
                                  (value) => DropdownMenuItem(
                                    value: value,
                                    child: Text(
                                      value,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _sector = value);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () {
                          final district = auth.user?.district;
                          if (district != null &&
                              kRwandaDistricts.containsKey(district)) {
                            setState(() {
                              _district = district;
                              _sector =
                                  (kRwandaDistricts[district] ?? const [''])
                                      .first;
                            });
                          }
                        },
                        icon: const Icon(Icons.my_location, size: 18),
                        label: const Text('Use My District'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_isFoundMode) ...[
                      SwitchListTile.adaptive(
                        value: _recordInInventory,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Record this item in inventory'),
                        subtitle: Text(
                          _recordInInventory
                              ? 'Creates an IN entry now and tracks later OUT movement.'
                              : 'Case will be saved without inventory ledger entries.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        onChanged: _busy
                            ? null
                            : (value) {
                                setState(() => _recordInInventory = value);
                              },
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_isFoundMode)
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _pickup,
                              decoration: _staffInputDecoration('Pickup Point'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final sel = await showDatePicker(
                                  context: context,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime.now(),
                                  initialDate: _foundDate,
                                );
                                if (sel != null) {
                                  setState(() => _foundDate = sel);
                                }
                              },
                              child: InputDecorator(
                                decoration: _staffInputDecoration('Found Date'),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      DateFormat(
                                        'yyyy-MM-dd',
                                      ).format(_foundDate),
                                    ),
                                    const Icon(
                                      Icons.calendar_month,
                                      size: 20,
                                      color: Colors.grey,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      InkWell(
                        onTap: () async {
                          final sel = await showDatePicker(
                            context: context,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                            initialDate: _lostDate,
                          );
                          if (sel != null) setState(() => _lostDate = sel);
                        },
                        child: InputDecorator(
                          decoration: _staffInputDecoration('Lost Date'),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(DateFormat('yyyy-MM-dd').format(_lostDate)),
                              const Icon(
                                Icons.calendar_month,
                                size: 20,
                                color: Colors.grey,
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (_isFoundMode) ...[
                      TextFormField(
                        controller: _finderName,
                        decoration: _staffInputDecoration('Found / Brought By'),
                        validator: (v) =>
                            _isFoundMode && (v == null || v.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _finderPhone,
                              decoration: _staffInputDecoration(
                                'Finder Phone (optional)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _finderEmail,
                              decoration: _staffInputDecoration(
                                'Finder Email (optional)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _finderNote,
                        maxLines: 2,
                        decoration: _staffInputDecoration(
                          'Finder Note',
                          helperText:
                              'Optional note about how the item was brought in.',
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (!_isFoundMode) ...[
                      TextFormField(
                        controller: _reporterName,
                        decoration: _staffInputDecoration('Reporter Name'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _reporterPhone,
                              decoration: _staffInputDecoration(
                                'Reporter Phone (+250...)',
                              ),
                              validator: (v) {
                                final value = v?.trim() ?? '';
                                if (value.isEmpty) return 'Required';
                                if (!RegExp(r'^\+250\d{9}$').hasMatch(value)) {
                                  return 'Use +250XXXXXXXXX';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _reporterEmail,
                              decoration: _staffInputDecoration(
                                'Reporter Email (optional)',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _isFoundMode
                            ? (_isSensitive
                                  ? 'Optional photo. Sensitive-item photos are shown to the public only as a heavily blurred preview.'
                                  : 'Optional photo. General-item photos may be shown publicly to help the owner recognize the item.')
                            : (_isSensitive
                                  ? 'Optional lost-item photo. Staff/Admin can use it for matching. If a matching found case is published, the public preview stays heavily blurred.'
                                  : 'Optional lost-item photo. Staff/Admin can use it to compare future found cases.'),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _pickPhoto,
                            icon: const Icon(
                              Icons.photo_camera_outlined,
                              size: 18,
                            ),
                            label: Text(
                              _photoBytes == null
                                  ? (_isFoundMode
                                        ? 'Select Item Photo'
                                        : 'Select Lost Item Photo')
                                  : 'Replace Photo',
                            ),
                          ),
                        ),
                        if (_photoBytes != null) ...[
                          const SizedBox(width: 12),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                    _photoBytes = null;
                                    _photoName = null;
                                  }),
                            child: const Text('Remove'),
                          ),
                        ],
                      ],
                    ),
                    if (_photoBytes != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          _photoBytes!,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      if (_photoName != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _photoName!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _busy ? null : _submit,
                      icon: const Icon(Icons.save, color: Colors.white),
                      label: Text(
                        _busy
                            ? 'Saving...'
                            : (_isFoundMode
                                  ? 'Create Case'
                                  : 'Register Lost Item'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Registry Search ──────────────────────────────────────────────────────────

class _RegistrySearchPage extends StatefulWidget {
  const _RegistrySearchPage();
  @override
  State<_RegistrySearchPage> createState() => _RegistrySearchPageState();
}

class _RegistrySearchPageState extends State<_RegistrySearchPage> {
  final _query = TextEditingController();
  bool _loading = false;
  List<Map<String, dynamic>> _rows = const [];
  int _page = 1;
  final int _pageSize = 100;
  int _total = 0;

  List<Map<String, dynamic>> _collections = [];
  int? _selectedCollectionId;

  @override
  void initState() {
    super.initState();
    _loadCollections();
  }

  Future<void> _loadCollections() async {
    try {
      final res = await context.read<AuthController>().apiService.client
          .get<List<dynamic>>('/admin/registry/collections');
      if (mounted) {
        setState(() => _collections = (res.data ?? [])
            .map((e) => e as Map<String, dynamic>)
            .where((collection) => collection['can_access_data'] != false)
            .toList());
        _search();
      }
    } catch (_) {
      _search();
    }
  }

  Future<void> _search() async {
    setState(() => _loading = true);
    final term = _query.text.trim();
    try {
      final res = await context
          .read<AuthController>()
          .apiService
          .client
          .get<Map<String, dynamic>>(
            '/admin/registry',
            queryParameters: {
              'page': _page,
              'pageSize': _pageSize,
              if (term.isNotEmpty) 'q': term,
              if (_selectedCollectionId != null) 'collection_id': _selectedCollectionId,
            },
          );
      setState(() {
        _rows = ((res.data?['data'] ?? []) as List)
            .map((e) => e as Map<String, dynamic>)
            .toList();
        _total = (res.data?['meta']?['total'] as num?)?.toInt() ?? _rows.length;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _totalPages => _total == 0 ? 1 : (_total / _pageSize).ceil();

  Widget _registryDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showRegistryDetails(Map<String, dynamic> row) async {
    final canDelete = '${row['source'] ?? ''}'.toUpperCase() == 'MANUAL';
    final action = await showDialog<String>(
      context: context,
      builder: (context) {
        final screenHeight = MediaQuery.of(context).size.height;
        final fields = [
          MapEntry('Full Name', '${row['full_name'] ?? '-'}'),
          MapEntry('Collection', '${row['collection_name'] ?? '-'}'),
          MapEntry('Document Type', '${row['document_type'] ?? '-'}'),
          MapEntry('Document Number', '${row['document_number'] ?? '-'}'),
          MapEntry('Phone', '${row['phone'] ?? '-'}'),
          MapEntry('Email', '${row['email'] ?? '-'}'),
          MapEntry('Source', '${row['source'] ?? '-'}'),
          MapEntry('Created', _formatDateTimeValue(row['created_at'])),
          MapEntry('Updated', _formatDateTimeValue(row['updated_at'])),
        ];

        return Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: SizedBox(
            width: 520,
            height: screenHeight < 820 ? screenHeight * 0.78 : 560,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Registry Record',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: fields
                            .map(
                              (field) =>
                                  _registryDetailRow(field.key, field.value),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (canDelete)
                        TextButton.icon(
                          onPressed: () => Navigator.pop(context, 'delete'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                          icon: const Icon(Icons.delete_forever, size: 16),
                          label: const Text('Delete'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _printRegistryDetails(
                          fields,
                          row['full_name']?.toString() ?? 'Registry Record',
                        ),
                        icon: const Icon(Icons.print_outlined, size: 16),
                        label: const Text('Print'),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.pop(context, 'close'),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (action == 'delete') {
      await _deleteRegistryEntry(row);
    }
  }

  Future<void> _deleteRegistryEntry(Map<String, dynamic> row) async {
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Registry Entry'),
        content: Text(
          '${row['full_name'] ?? 'This person'} will be permanently removed from the registry.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    try {
      final res = await api.delete(
        '/admin/registry/${row['id']}',
      );
      if (!mounted) return;
      setState(() {
        _page = 1;
      });
      await _search();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${res.data?['full_name'] ?? row['full_name'] ?? 'Registry entry'} deleted permanently.',
          ),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Delete failed')
          : 'Delete failed';
      messenger.showSnackBar(
        SnackBar(content: Text(msg.toString())),
      );
    }
  }

  Future<void> _printRegistryDetails(
    List<MapEntry<String, String>> fields,
    String title,
  ) async {
    final printed = await printDetails(title: title, fields: fields);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          printed
              ? 'Print dialog opened.'
              : 'Printing is only available in the web browser view.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _staffUseCompactScroll(constraints);
        final tableHeight = compact
            ? 320.0
            : _staffViewportTableHeight(constraints, reservedHeight: 260);
        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 260,
                  child: TextField(
                    controller: _query,
                    decoration: InputDecoration(
                      labelText: 'Search by name or document number',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      isDense: true,
                    ),
                    onSubmitted: (_) {
                      setState(() => _page = 1);
                      _search();
                    },
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    value: _selectedCollectionId,
                    decoration: InputDecoration(
                      labelText: 'Collection',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      isDense: true,
                    ),
                    hint: const Text('All collections', overflow: TextOverflow.ellipsis),
                    items: [
                      const DropdownMenuItem<int>(value: null, child: Text('All collections', overflow: TextOverflow.ellipsis)),
                      ..._collections.map((c) => DropdownMenuItem<int>(
                        value: (c['id'] as num).toInt(),
                        child: Text('${c['name']} (${c['item_type']})', overflow: TextOverflow.ellipsis),
                      )),
                    ],
                    onChanged: (v) {
                      setState(() { _selectedCollectionId = v; _page = 1; });
                      _search();
                    },
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() => _page = 1);
                    _search();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Search'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  'Showing ${_rows.isEmpty ? 0 : ((_page - 1) * _pageSize) + 1}-${((_page - 1) * _pageSize) + _rows.length} of $_total',
                  style: TextStyle(color: Colors.grey[700], fontSize: 12),
                ),
                const Spacer(),
                Text(
                  '100 per page',
                  style: TextStyle(color: Colors.grey[700], fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: tableHeight,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _rows.isEmpty
                  ? Center(
                      child: Text(
                        'No results.',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    )
                  : PortalDataTable(
                      minWidth: 1060,
                      columns: const [
                        PortalTableColumn(label: 'Full Name'),
                        PortalTableColumn(label: 'Collection'),
                        PortalTableColumn(label: 'Document Number'),
                        PortalTableColumn(label: 'Phone'),
                        PortalTableColumn(label: 'Email'),
                        PortalTableColumn(label: 'Source'),
                      ],
                      rows: _rows.map((r) {
                        return PortalTableRow(
                          onTap: () => _showRegistryDetails(r),
                          cells: [
                            Text('${r['full_name'] ?? '-'}'),
                            Text('${r['collection_name'] ?? r['document_type'] ?? '-'}'),
                            Text('${r['document_number'] ?? '-'}'),
                            Text('${r['phone'] ?? '-'}'),
                            Text('${r['email'] ?? '-'}'),
                            Text('${r['source'] ?? '-'}'),
                          ],
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _page > 1
                      ? () {
                          setState(() => _page -= 1);
                          _search();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Previous'),
                ),
                const SizedBox(width: 12),
                Text(
                  'Page $_page of $_totalPages',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _page < _totalPages
                      ? () {
                          setState(() => _page += 1);
                          _search();
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.chevron_right),
                  label: const Text('Next'),
                ),
              ],
            ),
          ],
        );
        return _staffCard(
          title: 'Registry Search',
          child: Expanded(
            child: compact ? SingleChildScrollView(child: content) : content,
          ),
        );
      },
    );
  }
}

// ─── Registry Collections (Staff) ─────────────────────────────────────────────

class _StaffRegistryCollectionsPage extends StatefulWidget {
  const _StaffRegistryCollectionsPage();
  @override
  State<_StaffRegistryCollectionsPage> createState() => _StaffRegistryCollectionsPageState();
}

class _StaffRegistryCollectionsPageState extends State<_StaffRegistryCollectionsPage> {
  Map<String, dynamic>? _selected;

  @override
  Widget build(BuildContext context) {
    if (_selected != null) {
      return _StaffRegistryEntriesView(
        collection: _selected!,
        onBack: () => setState(() => _selected = null),
      );
    }
    return _StaffCollectionsListView(onOpen: (c) => setState(() => _selected = c));
  }
}

// ── Collections list ──────────────────────────────────────────────────────────

class _StaffCollectionsListView extends StatefulWidget {
  const _StaffCollectionsListView({required this.onOpen});
  final void Function(Map<String, dynamic>) onOpen;
  @override
  State<_StaffCollectionsListView> createState() => _StaffCollectionsListViewState();
}

class _StaffCollectionsListViewState extends State<_StaffCollectionsListView> {
  bool _loading = true;
  List<Map<String, dynamic>> _collections = [];

  bool _canAccessCollectionData(Map<String, dynamic> col) {
    return col['can_access_data'] != false;
  }

  bool _canEditCollection(Map<String, dynamic> col) {
    return col['can_edit'] == true;
  }

  bool _canDeleteCollection(Map<String, dynamic> col) {
    return col['can_delete'] == true;
  }

  Future<void> _openCollection(Map<String, dynamic> col) async {
    if (_canAccessCollectionData(col)) {
      widget.onOpen(col);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This collection is restricted. Only selected staff can open its data.'),
      ),
    );
  }

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AuthController>().apiService.client
          .get<List<dynamic>>('/admin/registry/collections');
      if (mounted) setState(() {
        _collections = (res.data ?? []).map((e) => e as Map<String, dynamic>).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildCollectionRulesSection({
    required String itemType,
    required RegistryCollectionRules rules,
    required TextEditingController docLimitCtrl,
    required TextEditingController bankNumberLimitCtrl,
    required bool saving,
    required ValueChanged<RegistryCollectionRules> onRulesChanged,
  }) {
    RegistryCollectionRules updateRules({
      int? documentNumberMaxLength,
      String? documentNumberCharset,
      bool? requiresPassportExpiry,
      bool? requiresDrivingCategories,
      bool? requiresBankAccountNumber,
      int? bankAccountNumberMaxLength,
    }) {
      return RegistryCollectionRules(
        itemType: rules.itemType,
        documentNumberMaxLength:
            documentNumberMaxLength ?? rules.documentNumberMaxLength,
        documentNumberCharset:
            documentNumberCharset ?? rules.documentNumberCharset,
        requiresPassportExpiry:
            requiresPassportExpiry ?? rules.requiresPassportExpiry,
        requiresDrivingCategories:
            requiresDrivingCategories ?? rules.requiresDrivingCategories,
        requiresBankAccountNumber:
            requiresBankAccountNumber ?? rules.requiresBankAccountNumber,
        bankAccountNumberMaxLength:
            bankAccountNumberMaxLength ?? rules.bankAccountNumberMaxLength,
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Collection Matching Rules',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: docLimitCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Document Number Limit *',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            value: rules.documentNumberCharset,
            decoration: InputDecoration(
              labelText: 'Document Number Content *',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              isDense: true,
            ),
            items: const [
              DropdownMenuItem(
                value: 'ALPHANUMERIC',
                child: Text('Letters and numbers'),
              ),
              DropdownMenuItem(
                value: 'NUMERIC_ONLY',
                child: Text('Numbers only'),
              ),
            ],
            onChanged: saving
                ? null
                : (value) {
                    if (value != null) {
                      onRulesChanged(updateRules(documentNumberCharset: value));
                    }
                  },
          ),
          if (itemType == 'PASSPORT') ...[
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              value: rules.requiresPassportExpiry,
              contentPadding: EdgeInsets.zero,
              title: const Text('Require passport expiry date'),
              onChanged: saving
                  ? null
                  : (value) => onRulesChanged(
                        updateRules(requiresPassportExpiry: value),
                      ),
            ),
          ],
          if (itemType == 'DRIVING_LICENCE') ...[
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              value: rules.requiresDrivingCategories,
              contentPadding: EdgeInsets.zero,
              title: const Text('Require driving categories'),
              onChanged: saving
                  ? null
                  : (value) => onRulesChanged(
                        updateRules(requiresDrivingCategories: value),
                      ),
            ),
          ],
          if (itemType == 'BANK_CARD') ...[
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              value: rules.requiresBankAccountNumber,
              contentPadding: EdgeInsets.zero,
              title: const Text('Require bank/account number'),
              onChanged: saving
                  ? null
                  : (value) => onRulesChanged(
                        updateRules(requiresBankAccountNumber: value),
                      ),
            ),
            if (rules.requiresBankAccountNumber) ...[
              const SizedBox(height: 12),
              TextField(
                controller: bankNumberLimitCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Bank Number Limit *',
                  border:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _create() async {
    final api = context.read<AuthController>().apiService.client;
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String itemType = 'STUDENT_CARD';
    var collectionRules = RegistryCollectionRules.defaultsForType(itemType);
    final docLimitCtrl = TextEditingController(
      text: '${collectionRules.documentNumberMaxLength}',
    );
    final bankNumberLimitCtrl = TextEditingController(
      text: '${collectionRules.bankAccountNumberMaxLength ?? 16}',
    );
    bool saving = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
        title: const Text('New Registry Collection'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Guidance
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.lightBlueFill, borderRadius: BorderRadius.circular(8)),
                child: const Text(
                  'Create one collection per organisation or batch — e.g. "INES-Ruhengeri Student Cards 2024", "Bank of Kigali Cards", or "Rwanda National IDs – Gasabo Batch A".',
                  style: TextStyle(fontSize: 12, color: AppColors.primary, height: 1.5),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Collection Name *',
                  hintText: 'e.g. INES-Ruhengeri Student Cards 2024',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                isExpanded: true,
                value: itemType,
                decoration: InputDecoration(
                  labelText: 'Document Type *',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'NATIONAL_ID', child: Text('National ID')),
                  DropdownMenuItem(value: 'PASSPORT', child: Text('Passport')),
                  DropdownMenuItem(value: 'DRIVING_LICENCE', child: Text('Driving Licence')),
                  DropdownMenuItem(value: 'BANK_CARD', child: Text('Bank Card')),
                  DropdownMenuItem(value: 'STUDENT_CARD', child: Text('Student Card')),
                ],
                onChanged: saving
                    ? null
                    : (v) {
                        if (v != null) {
                          final nextRules =
                              RegistryCollectionRules.defaultsForType(v);
                          set(() {
                            itemType = v;
                            collectionRules = nextRules;
                            docLimitCtrl.text =
                                '${nextRules.documentNumberMaxLength}';
                            bankNumberLimitCtrl.text =
                                '${nextRules.bankAccountNumberMaxLength ?? 16}';
                          });
                        }
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Description (optional)',
                  hintText: 'e.g. 2024 intake student IDs, submitted by registrar',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              _buildCollectionRulesSection(
                itemType: itemType,
                rules: collectionRules,
                docLimitCtrl: docLimitCtrl,
                bankNumberLimitCtrl: bankNumberLimitCtrl,
                saving: saving,
                onRulesChanged: (nextRules) {
                  set(() => collectionRules = nextRules);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: saving ? null : () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: saving ? null : () async {
              if (nameCtrl.text.trim().isEmpty) return;
              set(() => saving = true);
              try {
                collectionRules = RegistryCollectionRules(
                  itemType: itemType,
                  documentNumberMaxLength:
                      int.tryParse(docLimitCtrl.text.trim()) ??
                      collectionRules.documentNumberMaxLength,
                  documentNumberCharset: collectionRules.documentNumberCharset,
                  requiresPassportExpiry:
                      collectionRules.requiresPassportExpiry,
                  requiresDrivingCategories:
                      collectionRules.requiresDrivingCategories,
                  requiresBankAccountNumber:
                      collectionRules.requiresBankAccountNumber,
                  bankAccountNumberMaxLength:
                      int.tryParse(bankNumberLimitCtrl.text.trim()) ??
                      collectionRules.bankAccountNumberMaxLength,
                );
                await api.post('/admin/registry/collections', data: {
                  'name': nameCtrl.text.trim(),
                  'item_type': itemType,
                  if (descCtrl.text.trim().isNotEmpty) 'description': descCtrl.text.trim(),
                  ...collectionRules.toPayload(),
                });
                if (ctx.mounted) Navigator.pop(ctx, true);
              } on DioException catch (e) {
                final msg = (e.response?.data is Map) ? e.response!.data['message'] ?? 'Failed' : 'Failed';
                if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg.toString())));
                set(() => saving = false);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            child: saving
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Create'),
          ),
        ],
      )),
    );
    nameCtrl.dispose();
    descCtrl.dispose();
    docLimitCtrl.dispose();
    bankNumberLimitCtrl.dispose();
    if (ok == true) _load();
  }

  Future<void> _edit(Map<String, dynamic> col) async {
    final api = context.read<AuthController>().apiService.client;
    final nameCtrl = TextEditingController(text: '${col['name'] ?? ''}');
    final descCtrl = TextEditingController(text: '${col['description'] ?? ''}');
    final itemType = '${col['item_type'] ?? ''}'.toUpperCase();
    var collectionRules = RegistryCollectionRules.fromCollection(col);
    final docLimitCtrl = TextEditingController(
      text: '${collectionRules.documentNumberMaxLength}',
    );
    final bankNumberLimitCtrl = TextEditingController(
      text: '${collectionRules.bankAccountNumberMaxLength ?? 16}',
    );
    bool saving = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Edit Registry Collection'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Collection Name *',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Description (optional)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 14),
                _buildCollectionRulesSection(
                  itemType: itemType,
                  rules: collectionRules,
                  docLimitCtrl: docLimitCtrl,
                  bankNumberLimitCtrl: bankNumberLimitCtrl,
                  saving: saving,
                  onRulesChanged: (nextRules) {
                    set(() => collectionRules = nextRules);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: saving ? null : () async {
              if (nameCtrl.text.trim().isEmpty) return;
              set(() => saving = true);
              try {
                collectionRules = RegistryCollectionRules(
                  itemType: itemType,
                  documentNumberMaxLength:
                      int.tryParse(docLimitCtrl.text.trim()) ??
                      collectionRules.documentNumberMaxLength,
                  documentNumberCharset: collectionRules.documentNumberCharset,
                  requiresPassportExpiry:
                      collectionRules.requiresPassportExpiry,
                  requiresDrivingCategories:
                      collectionRules.requiresDrivingCategories,
                  requiresBankAccountNumber:
                      collectionRules.requiresBankAccountNumber,
                  bankAccountNumberMaxLength:
                      int.tryParse(bankNumberLimitCtrl.text.trim()) ??
                      collectionRules.bankAccountNumberMaxLength,
                );
                await api.patch('/admin/registry/collections/${col['id']}', data: {
                  'name': nameCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  ...collectionRules.toPayload(),
                });
                if (ctx.mounted) Navigator.pop(ctx, true);
              } on DioException catch (e) {
                  final msg = (e.response?.data is Map) ? e.response!.data['message'] ?? 'Failed' : 'Failed';
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg.toString())));
                  }
                  set(() => saving = false);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    descCtrl.dispose();
    docLimitCtrl.dispose();
    bankNumberLimitCtrl.dispose();
    if (ok == true) _load();
  }

  Future<void> _delete(Map<String, dynamic> col) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${col['name']}"?'),
        content: const Text('The collection must be empty before it can be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await context.read<AuthController>().apiService.client
          .delete('/admin/registry/collections/${col['id']}');
      _load();
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map) ? e.response!.data['message'] ?? 'Failed' : 'Failed';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  static const _typeColors = {
    'NATIONAL_ID': Color(0xFF1565C0),
    'PASSPORT': Color(0xFF6A1B9A),
    'DRIVING_LICENCE': Color(0xFF2E7D32),
    'BANK_CARD': Color(0xFFE65100),
    'STUDENT_CARD': Color(0xFF00838F),
  };

  @override
  Widget build(BuildContext context) {
    return _staffCard(
      title: 'Registry Collections',
      child: Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Each organisation or school gets its own collection. Tap a collection to manage its entries.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.5),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('New Collection'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(onPressed: _load, icon: const Icon(Icons.refresh, size: 18), tooltip: 'Refresh'),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_collections.isEmpty)
              const Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.folder_open, size: 48, color: Colors.grey),
                      SizedBox(height: 12),
                      Text('No collections yet.\nCreate one above to start adding entries.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, height: 1.5)),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: LayoutBuilder(builder: (ctx, constraints) {
                  final width = constraints.maxWidth;
                  final columns = width >= 1320
                      ? 4
                      : width >= 980
                      ? 3
                      : width >= 620
                      ? 2
                      : 1;
                  final ratio = columns == 1
                      ? 2.8
                      : columns == 4
                      ? 1.2
                      : 1.35;
                  return GridView.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: ratio,
                    ),
                    itemCount: _collections.length,
                    itemBuilder: (ctx, index) {
                      final col = _collections[index];
                      final count = (col['entry_count'] ?? 0) as num;
                      final type = (col['item_type'] as String? ?? '').toUpperCase();
                      final color = _typeColors[type] ?? AppColors.primary;
                      final canEdit = _canEditCollection(col);
                      final canDelete = _canDeleteCollection(col);
                      final owner = '${col['created_by_name'] ?? ''}'.trim();
                      final allowedUserNames = ((col['allowed_user_names'] as List?) ?? const [])
                          .map((entry) => '$entry')
                          .where((entry) => entry.trim().isNotEmpty)
                          .toList();
                      final isRestricted = col['is_restricted'] == true;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _openCollection(col),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: color.withAlpha(60)),
                            boxShadow: [BoxShadow(color: Colors.black.withAlpha(8), blurRadius: 5, offset: const Offset(0, 2))],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                          decoration: BoxDecoration(color: color.withAlpha(18), borderRadius: BorderRadius.circular(5)),
                                          child: Text(
                                            type,
                                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isRestricted)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFFF4E5),
                                              borderRadius: BorderRadius.circular(5),
                                            ),
                                            child: const Text(
                                              'Restricted',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF9A5B00),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (canEdit || canDelete)
                                    PopupMenuButton<String>(
                                      onSelected: (v) {
                                        if (v == 'edit') _edit(col);
                                        if (v == 'delete') _delete(col);
                                      },
                                      itemBuilder: (_) => [
                                        if (canEdit)
                                          const PopupMenuItem(
                                            value: 'edit',
                                            child: Row(
                                              children: [
                                                Icon(Icons.edit_outlined, size: 15),
                                                SizedBox(width: 8),
                                                Text('Edit'),
                                              ],
                                            ),
                                          ),
                                        if (canDelete)
                                          const PopupMenuItem(
                                            value: 'delete',
                                            child: Row(
                                              children: [
                                                Icon(Icons.delete_outline, size: 15, color: Colors.red),
                                                SizedBox(width: 8),
                                                Text('Delete', style: TextStyle(color: Colors.red)),
                                              ],
                                            ),
                                          ),
                                      ],
                                      child: const Icon(Icons.more_vert, size: 17, color: Colors.grey),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                col['name'] as String? ?? '',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if ((col['description'] as String? ?? '').isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  col['description'] as String,
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              if (owner.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Owner: $owner',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              if (isRestricted && allowedUserNames.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Allowed: ${allowedUserNames.join(', ')}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const Spacer(),
                              Row(
                                children: [
                                  Icon(Icons.people_outline, size: 13, color: color),
                                  const SizedBox(width: 5),
                                  Text('$count entries', style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
                                  const Spacer(),
                                  const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                }),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Entries within a collection (staff) ──────────────────────────────────────

class _StaffRegistryEntriesView extends StatefulWidget {
  const _StaffRegistryEntriesView({required this.collection, required this.onBack});
  final Map<String, dynamic> collection;
  final VoidCallback onBack;
  @override
  State<_StaffRegistryEntriesView> createState() => _StaffRegistryEntriesViewState();
}

class _StaffRegistryEntriesViewState extends State<_StaffRegistryEntriesView> {
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];
  final _searchCtrl = TextEditingController();
  String? _error;

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  int get _colId => (widget.collection['id'] as num).toInt();
  String get _itemType => (widget.collection['item_type'] as String? ?? '').toUpperCase();
  RegistryCollectionRules get _collectionRules =>
      RegistryCollectionRules.fromCollection(widget.collection);

  Map<String, dynamic> _entryDetailsMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return raw.map((key, value) => MapEntry('$key', value));
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        if (decoded is Map) {
          return decoded.map((key, value) => MapEntry('$key', value));
        }
      } catch (_) {}
    }
    return const {};
  }

  Map<String, dynamic> _buildEntryDetailsPayload({
    required TextEditingController expiryCtrl,
    required TextEditingController bankAccountCtrl,
    required TextEditingController institutionCtrl,
    required Set<String> drivingCategories,
  }) {
    return {
      if (_itemType == 'PASSPORT' && _collectionRules.requiresPassportExpiry)
        'expiry_date': expiryCtrl.text.trim(),
      if (_itemType == 'BANK_CARD' &&
          (_collectionRules.requiresBankAccountNumber ||
              bankAccountCtrl.text.trim().isNotEmpty))
        'bank_account_number': bankAccountCtrl.text.trim(),
      if (_itemType == 'DRIVING_LICENCE' &&
          (_collectionRules.requiresDrivingCategories ||
              drivingCategories.isNotEmpty))
        'categories': drivingCategories.toList()..sort(),
      if (_itemType == 'STUDENT_CARD' &&
          institutionCtrl.text.trim().isNotEmpty)
        'institution_name': institutionCtrl.text.trim(),
    };
  }

  String? _validateRegistryEntryExtras({
    required RegistryCollectionRules rules,
    required TextEditingController expiryCtrl,
    required TextEditingController bankAccountCtrl,
    required Set<String> drivingCategories,
  }) {
    if (_itemType == 'PASSPORT' && rules.requiresPassportExpiry) {
      final value = expiryCtrl.text.trim();
      if (value.isEmpty) {
        return 'Passport expiry date is required.';
      }
      if (DateTime.tryParse(value) == null) {
        return 'Passport expiry must use YYYY-MM-DD.';
      }
    }

    if (_itemType == 'DRIVING_LICENCE' &&
        rules.requiresDrivingCategories &&
        drivingCategories.isEmpty) {
      return 'Select at least one driving category.';
    }

    if (_itemType == 'BANK_CARD' &&
        rules.requiresBankAccountNumber &&
        bankAccountCtrl.text.trim().isEmpty) {
      return 'Bank number is required for this collection.';
    }

    return null;
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await context.read<AuthController>().apiService.client
          .get<Map<String, dynamic>>('/admin/registry', queryParameters: {
        'collection_id': _colId,
        'pageSize': 300,
        if (_searchCtrl.text.trim().isNotEmpty) 'q': _searchCtrl.text.trim(),
      });
      if (mounted) setState(() {
        _rows = ((res.data?['data'] ?? []) as List).map((e) => e as Map<String, dynamic>).toList();
        _loading = false;
      });
    } on DioException catch (e) {
      if (mounted) setState(() { _error = (e.response?.data is Map) ? e.response!.data['message'] ?? 'Failed' : 'Failed'; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Failed to load'; _loading = false; });
    }
  }

  Future<void> _addEntry() async {
    final api = context.read<AuthController>().apiService.client;
    final formKey = GlobalKey<FormState>();
    final docCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final expiryCtrl = TextEditingController();
    final bankAccountCtrl = TextEditingController();
    final institutionCtrl = TextEditingController();
    final drivingCategories = <String>{};
    bool saving = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final rules = _collectionRules;
        return AlertDialog(
          title: Text('Add Entry to "${widget.collection['name']}"'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: AppColors.lightBlueFill, borderRadius: BorderRadius.circular(7)),
                      child: Text('Type: $_itemType', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: docCtrl,
                      enabled: !saving,
                      keyboardType: rules.documentKeyboardType,
                      inputFormatters: rules.documentInputFormatters,
                      maxLength: rules.documentNumberMaxLength,
                      decoration: _staffInputDecoration('Document Number *').copyWith(hintText: rules.documentHint, counterText: ''),
                      validator: rules.validateDocumentNumber,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameCtrl,
                      enabled: !saving,
                      decoration: _staffInputDecoration('Full Name *'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneCtrl,
                      enabled: !saving,
                      decoration: _staffInputDecoration('Phone (+250...)'),
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        if (s.isEmpty) return 'Required';
                        if (!RegExp(r'^\+250\d{9}$').hasMatch(s)) return 'Use +250XXXXXXXXX';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: emailCtrl,
                      enabled: !saving,
                      decoration: _staffInputDecoration('Email (optional)'),
                    ),
                    if (_itemType == 'PASSPORT' &&
                        rules.requiresPassportExpiry) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: expiryCtrl,
                        enabled: !saving,
                        decoration:
                            _staffInputDecoration('Passport Expiry Date *'),
                        validator: (value) => (value == null || value.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                    ],
                    if (_itemType == 'BANK_CARD' &&
                        rules.requiresBankAccountNumber) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bankAccountCtrl,
                        enabled: !saving,
                        maxLength: rules.bankAccountNumberMaxLength,
                        decoration: _staffInputDecoration('Bank Number *')
                            .copyWith(counterText: ''),
                        validator: (value) => (value == null || value.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                    ],
                    if (_itemType == 'DRIVING_LICENCE' &&
                        rules.requiresDrivingCategories) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Driving Categories *',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ['A', 'B', 'C', 'D', 'E', 'F'].map((category) {
                          return FilterChip(
                            selected: drivingCategories.contains(category),
                            label: Text(category),
                            onSelected: saving
                                ? null
                                : (value) {
                                    set(() {
                                      if (value) {
                                        drivingCategories.add(category);
                                      } else {
                                        drivingCategories.remove(category);
                                      }
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                    ],
                    if (_itemType == 'STUDENT_CARD') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: institutionCtrl,
                        enabled: !saving,
                        decoration:
                            _staffInputDecoration('Institution Name (optional)'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
            onPressed: saving ? null : () async {
              if (!formKey.currentState!.validate()) return;
              final extraValidation = _validateRegistryEntryExtras(
                rules: rules,
                expiryCtrl: expiryCtrl,
                bankAccountCtrl: bankAccountCtrl,
                drivingCategories: drivingCategories,
              );
              if (extraValidation != null) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(extraValidation)),
                  );
                }
                return;
              }
              set(() => saving = true);
              try {
                  await api.post('/admin/registry', data: {
                    'collection_id': _colId,
                    'document_type': _itemType,
                    'document_number': docCtrl.text.trim(),
                    'full_name': nameCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    if (emailCtrl.text.trim().isNotEmpty) 'email': emailCtrl.text.trim(),
                    'document_details': _buildEntryDetailsPayload(
                      expiryCtrl: expiryCtrl,
                      bankAccountCtrl: bankAccountCtrl,
                      institutionCtrl: institutionCtrl,
                      drivingCategories: drivingCategories,
                    ),
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } on DioException catch (e) {
                  final msg = (e.response?.data is Map) ? e.response!.data['message'] ?? 'Failed' : 'Failed';
                  if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg.toString())));
                  set(() => saving = false);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              child: saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Add'),
            ),
          ],
        );
      }),
    );
    if (ok == true) _load();
  }

  Future<void> _editEntry(Map<String, dynamic> row) async {
    final api = context.read<AuthController>().apiService.client;
    final formKey = GlobalKey<FormState>();
    final docCtrl = TextEditingController(text: '${row['document_number'] ?? ''}');
    final nameCtrl = TextEditingController(text: '${row['full_name'] ?? ''}');
    final phoneCtrl = TextEditingController(text: '${row['phone'] ?? ''}');
    final emailCtrl = TextEditingController(text: '${row['email'] ?? ''}');
    final entryDetails = _entryDetailsMap(row['document_details']);
    final expiryCtrl = TextEditingController(text: '${entryDetails['expiry_date'] ?? ''}');
    final bankAccountCtrl = TextEditingController(text: '${entryDetails['bank_account_number'] ?? ''}');
    final institutionCtrl = TextEditingController(text: '${entryDetails['institution_name'] ?? ''}');
    final drivingCategories = <String>{
      ...((entryDetails['categories'] as List?) ?? const []).map((value) => '$value'.toUpperCase()),
    };
    bool saving = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final rules = _collectionRules;
        return AlertDialog(
          title: Text('Edit Entry in "${widget.collection['name']}"'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: AppColors.lightBlueFill, borderRadius: BorderRadius.circular(7)),
                      child: Text('Type: $_itemType', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: docCtrl,
                      enabled: !saving,
                      keyboardType: rules.documentKeyboardType,
                      inputFormatters: rules.documentInputFormatters,
                      maxLength: rules.documentNumberMaxLength,
                      decoration: _staffInputDecoration('Document Number *').copyWith(hintText: rules.documentHint, counterText: ''),
                      validator: rules.validateDocumentNumber,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameCtrl,
                      enabled: !saving,
                      decoration: _staffInputDecoration('Full Name *'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneCtrl,
                      enabled: !saving,
                      decoration: _staffInputDecoration('Phone (+250...)'),
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        if (s.isEmpty) return 'Required';
                        if (!RegExp(r'^\+250\d{9}$').hasMatch(s)) return 'Use +250XXXXXXXXX';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: emailCtrl,
                      enabled: !saving,
                      decoration: _staffInputDecoration('Email (optional)'),
                    ),
                    if (_itemType == 'PASSPORT' &&
                        rules.requiresPassportExpiry) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: expiryCtrl,
                        enabled: !saving,
                        decoration:
                            _staffInputDecoration('Passport Expiry Date *'),
                        validator: (value) => (value == null || value.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                    ],
                    if (_itemType == 'BANK_CARD' &&
                        rules.requiresBankAccountNumber) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bankAccountCtrl,
                        enabled: !saving,
                        maxLength: rules.bankAccountNumberMaxLength,
                        decoration: _staffInputDecoration('Bank Number *')
                            .copyWith(counterText: ''),
                        validator: (value) => (value == null || value.trim().isEmpty)
                            ? 'Required'
                            : null,
                      ),
                    ],
                    if (_itemType == 'DRIVING_LICENCE' &&
                        rules.requiresDrivingCategories) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Driving Categories *',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ['A', 'B', 'C', 'D', 'E', 'F'].map((category) {
                          return FilterChip(
                            selected: drivingCategories.contains(category),
                            label: Text(category),
                            onSelected: saving
                                ? null
                                : (value) {
                                    set(() {
                                      if (value) {
                                        drivingCategories.add(category);
                                      } else {
                                        drivingCategories.remove(category);
                                      }
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                    ],
                    if (_itemType == 'STUDENT_CARD') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: institutionCtrl,
                        enabled: !saving,
                        decoration:
                            _staffInputDecoration('Institution Name (optional)'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
            onPressed: saving ? null : () async {
              if (!formKey.currentState!.validate()) return;
              final extraValidation = _validateRegistryEntryExtras(
                rules: rules,
                expiryCtrl: expiryCtrl,
                bankAccountCtrl: bankAccountCtrl,
                drivingCategories: drivingCategories,
              );
              if (extraValidation != null) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(extraValidation)),
                  );
                }
                return;
              }
              set(() => saving = true);
              try {
                  await api.patch('/admin/registry/${row['id']}', data: {
                    'document_type': _itemType,
                    'document_number': docCtrl.text.trim(),
                    'full_name': nameCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    'email': emailCtrl.text.trim(),
                    'document_details': _buildEntryDetailsPayload(
                      expiryCtrl: expiryCtrl,
                      bankAccountCtrl: bankAccountCtrl,
                      institutionCtrl: institutionCtrl,
                      drivingCategories: drivingCategories,
                    ),
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } on DioException catch (e) {
                  final msg = (e.response?.data is Map) ? e.response!.data['message'] ?? 'Failed' : 'Failed';
                  if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg.toString())));
                  set(() => saving = false);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              child: saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
            ),
          ],
        );
      }),
    );
    if (ok == true) _load();
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entry'),
        content: Text('Remove ${row['full_name'] ?? 'this entry'}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AuthController>().apiService.client.delete('/admin/registry/${row['id']}');
      _load();
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map) ? e.response!.data['message'] ?? 'Failed' : 'Failed';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<void> _showEntryDetails(Map<String, dynamic> row) async {
    final entryDetails = _entryDetailsMap(row['document_details']);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${row['full_name'] ?? 'Registry Entry'}'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow('Collection', '${widget.collection['name'] ?? '-'}'),
                _detailRow('Document Type', _itemType),
                _detailRow('Document Number', '${row['document_number'] ?? '-'}'),
                _detailRow('Phone', '${row['phone'] ?? '-'}'),
                _detailRow('Email', '${row['email'] ?? '-'}'),
                if (_itemType == 'PASSPORT' &&
                    entryDetails['expiry_date'] != null)
                  _detailRow(
                    'Passport Expiry',
                    '${entryDetails['expiry_date']}',
                  ),
                if (_itemType == 'BANK_CARD' &&
                    entryDetails['bank_account_number'] != null)
                  _detailRow(
                    'Bank Number',
                    '${entryDetails['bank_account_number']}',
                  ),
                if (_itemType == 'DRIVING_LICENCE' &&
                    (entryDetails['categories'] as List?)?.isNotEmpty == true)
                  _detailRow(
                    'Categories',
                    (entryDetails['categories'] as List).join(', '),
                  ),
                if (_itemType == 'STUDENT_CARD' &&
                    entryDetails['institution_name'] != null)
                  _detailRow(
                    'Institution',
                    '${entryDetails['institution_name']}',
                  ),
                _detailRow('Source', '${row['source'] ?? '-'}'),
                _detailRow('Created At', _formatDateTimeValue(row['created_at'])),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              await _editEntry(row);
            },
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Edit'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final compact = _staffUseCompactScroll(constraints);
      final tableHeight = compact ? 300.0 : _staffViewportTableHeight(constraints, reservedHeight: 220);
      final content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TextButton.icon(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back, size: 15), label: const Text('Collections')),
              const Icon(Icons.chevron_right, size: 15, color: Colors.grey),
              const SizedBox(width: 6),
              Expanded(child: Text(widget.collection['name'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 240,
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(labelText: 'Search entries', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true, prefixIcon: const Icon(Icons.search, size: 17)),
                  onSubmitted: (_) => _load(),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.search, size: 15),
                label: const Text('Search'),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              ),
              ElevatedButton.icon(
                onPressed: _addEntry,
                icon: const Icon(Icons.person_add, size: 15),
                label: const Text('Add Entry'),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('${_rows.length} entries · Type: $_itemType', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text('Hover a row and click it to view full entry details.', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
          const SizedBox(height: 8),
          SizedBox(
            height: tableHeight,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
                : _rows.isEmpty
                ? Center(child: Text('No entries yet. Tap "Add Entry" to start.', style: TextStyle(color: Colors.grey[600])))
                : PortalDataTable(
                    minWidth: 760,
                    columns: const [
                      PortalTableColumn(label: 'Full Name'),
                      PortalTableColumn(label: 'Document Number'),
                      PortalTableColumn(label: 'Phone'),
                      PortalTableColumn(label: 'Email'),
                      PortalTableColumn(label: ''),
                    ],
                    rows: _rows.map((r) => PortalTableRow(
                      onTap: () => _showEntryDetails(r),
                      cells: [
                        Text('${r['full_name'] ?? '-'}'),
                        Text('${r['document_number'] ?? '-'}'),
                        Text('${r['phone'] ?? '-'}'),
                        Text('${r['email'] ?? '-'}'),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 15, color: AppColors.primary),
                              tooltip: 'Edit entry',
                              onPressed: () => _editEntry(r),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 15, color: Colors.red),
                              tooltip: 'Delete entry',
                              onPressed: () => _delete(r),
                            ),
                          ],
                        ),
                      ],
                    )).toList(),
                    emptyLabel: 'No entries.',
                  ),
          ),
        ],
      );
      return _staffCard(
        title: widget.collection['name'] as String? ?? 'Collection',
        child: compact ? SingleChildScrollView(child: content) : Expanded(child: content),
      );
    });
  }
}

// ─── Add Registry (quick-add, kept for legacy access) ─────────────────────────

class _AddRegistryPage extends StatefulWidget {
  const _AddRegistryPage();
  @override
  State<_AddRegistryPage> createState() => _AddRegistryPageState();
}

class _AddRegistryPageState extends State<_AddRegistryPage> {
  final _formKey = GlobalKey<FormState>();
  final _docNum = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  bool _busy = false;

  List<Map<String, dynamic>> _collections = [];
  bool _collectionsLoading = true;
  int? _selectedCollectionId;

  @override
  void initState() {
    super.initState();
    _loadCollections();
  }

  Future<void> _loadCollections() async {
    try {
      final res = await context.read<AuthController>().apiService.client
          .get<List<dynamic>>('/admin/registry/collections');
      if (mounted) {
        setState(() {
          _collections = (res.data ?? [])
              .map((e) => e as Map<String, dynamic>)
              .where((collection) => collection['can_access_data'] != false)
              .toList();
          _collectionsLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _collectionsLoading = false);
    }
  }

  String get _selectedItemType {
    if (_selectedCollectionId == null) return '';
    final col = _collections.firstWhere(
      (c) => (c['id'] as num).toInt() == _selectedCollectionId,
      orElse: () => {},
    );
    return (col['item_type'] as String? ?? '').toUpperCase();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCollectionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a registry collection.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<AuthController>().apiService.client.post(
        '/admin/registry',
        data: {
          'collection_id': _selectedCollectionId,
          'document_type': _selectedItemType,
          'document_number': _docNum.text.trim(),
          'full_name': _name.text.trim(),
          'phone': _phone.text.trim(),
          'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registry entry created.')));
      _formKey.currentState?.reset();
      _docNum.clear();
      _name.clear();
      _phone.clear();
      _email.clear();
      setState(() => _selectedCollectionId = null);
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map) ? (e.response!.data['message'] ?? 'Failed') : 'Failed';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _staffCard(
      title: 'Add Registry Entry',
      centerTitle: true,
      child: _centeredPane(
        Padding(
          padding: const EdgeInsets.only(top: 30),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Collection picker
                _collectionsLoading
                    ? const Center(child: CircularProgressIndicator())
                    : DropdownButtonFormField<int>(
                        isExpanded: true,
                        value: _selectedCollectionId,
                        decoration: _staffInputDecoration('Registry Collection *'),
                        hint: const Text('Select collection', overflow: TextOverflow.ellipsis),
                        items: _collections.map((c) => DropdownMenuItem<int>(
                          value: (c['id'] as num).toInt(),
                          child: Text(
                            '${c['name']} (${c['item_type']})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        )).toList(),
                        onChanged: _busy ? null : (v) => setState(() => _selectedCollectionId = v),
                        validator: (v) => v == null ? 'Select a collection' : null,
                      ),
                if (_selectedItemType.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('Document type: $_selectedItemType', style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _docNum,
                  decoration: _staffInputDecoration('Document Number *'),
                  validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration: _staffInputDecoration('Full Name *'),
                  validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _phone,
                        decoration: _staffInputDecoration('Phone (+250...)'),
                        validator: (v) {
                          final value = v?.trim() ?? '';
                          if (value.isEmpty) return 'Required';
                          if (!RegExp(r'^\+250\d{9}$').hasMatch(value)) return 'Use +250XXXXXXXXX';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _email,
                        decoration: _staffInputDecoration('Email (optional)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.person_add, color: Colors.white),
                  label: Text(_busy ? 'Saving...' : 'Save Entry', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Inventory ────────────────────────────────────────────────────────────────

class _InventorySummaryPage extends StatefulWidget {
  const _InventorySummaryPage();
  @override
  State<_InventorySummaryPage> createState() => _InventorySummaryPageState();
}

class _InventorySummaryPageState extends State<_InventorySummaryPage> {
  bool _loading = true;
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<AuthController>().apiService.client;
    try {
      final res = await api.get<List<dynamic>>('/reports/inventory/items');
      _rows = (res.data ?? [])
          .map((e) => e as Map<String, dynamic>)
          .toList();
    } on DioException {
      _rows = const [];
    }
    if (mounted) setState(() => _loading = false);
  }

  String _inventoryDateLabel(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '-';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    return '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
  }

  Widget _inventoryDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[700],
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Future<void> _printInventoryLedger() async {
    final printed = await printDetails(
      title: 'Inventory Ledger',
      sections: _rows.map((row) {
        return PrintSection(
          title: '${row['reference_code'] ?? '-'} • ${row['movement_type'] ?? '-'}',
          fields: [
            MapEntry('Title', '${row['title'] ?? '-'}'),
            MapEntry('Item Type', _formatEnumLabel('${row['item_type'] ?? '-'}')),
            MapEntry('Movement', '${row['movement_type'] ?? '-'}'),
            MapEntry('Status', _inventoryStatusLabel(row)),
            MapEntry('District', '${row['district'] ?? '-'}'),
            MapEntry('Sector', '${row['sector'] ?? '-'}'),
            MapEntry('Moved At', _inventoryDateLabel(row['timestamp']?.toString())),
            MapEntry('Handled By', '${row['handled_by_name'] ?? '-'}'),
          ],
        );
      }).toList(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          printed
              ? 'Print dialog opened.'
              : 'Printing is only available in the web browser view.',
        ),
      ),
    );
  }

  Future<void> _showInventoryCaseDetails(Map<String, dynamic> item) async {
    Map<String, dynamic> data = item;
    final api = context.read<AuthController>().apiService.client;

    final caseId = item['case_id'];
    if (caseId is num) {
      try {
        final res = await api.get<Map<String, dynamic>>('/cases/${caseId.toInt()}');
        data = res.data ?? item;
      } on DioException {
        data = item;
      }
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Case ${data['reference_code'] ?? item['reference_code'] ?? '-'}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _inventoryDetailRow('Status', _inventoryStatusLabel(data)),
                _inventoryDetailRow('Item Type', _formatEnumLabel('${data['item_type'] ?? '-'}')),
                _inventoryDetailRow('Title', '${data['title'] ?? '-'}'),
                _inventoryDetailRow('District', '${data['district'] ?? '-'}'),
                _inventoryDetailRow('Sector', '${data['sector'] ?? '-'}'),
                _inventoryDetailRow('Movement', '${item['movement_type'] ?? '-'}'),
                _inventoryDetailRow('Moved At', _inventoryDateLabel(item['timestamp']?.toString())),
                _inventoryDetailRow('Handled By', '${item['handled_by_name'] ?? '-'}'),
                _inventoryDetailRow('Pickup Point', '${data['pickup_point_name'] ?? '-'}'),
                _inventoryDetailRow('Document', '${data['document_number'] ?? '-'}'),
                if ('${item['notes'] ?? ''}'.trim().isNotEmpty)
                  _inventoryDetailRow('Inventory Note', '${item['notes']}'),
                const SizedBox(height: 12),
                Text(
                  'Description',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 6),
                Text('${data['description'] ?? '-'}'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _staffUseCompactScroll(constraints);
        final tableHeight = compact
            ? 300.0
            : _staffViewportTableHeight(constraints, reservedHeight: 100);
        return _staffCard(
          title: 'Inventory Ledger',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: _rows.isEmpty ? null : _printInventoryLedger,
                icon: const Icon(Icons.print_outlined, size: 18),
                tooltip: 'Print inventory',
              ),
              IconButton(
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 18),
                tooltip: 'Refresh',
              ),
            ],
          ),
          child: compact
              ? SingleChildScrollView(
                  child: SizedBox(
                    height: tableHeight,
                    child: PortalDataTable(
                      minWidth: 1220,
                      emptyLabel: 'No inventory records found.',
                      columns: const [
                        PortalTableColumn(label: 'Reference'),
                        PortalTableColumn(label: 'Title'),
                        PortalTableColumn(label: 'Item Type'),
                        PortalTableColumn(label: 'Movement'),
                        PortalTableColumn(label: 'Status'),
                        PortalTableColumn(label: 'District'),
                        PortalTableColumn(label: 'Sector'),
                        PortalTableColumn(label: 'Moved At'),
                        PortalTableColumn(label: 'Handled By'),
                      ],
                      rows: _rows.map((row) {
                        return PortalTableRow(
                          onTap: () => _showInventoryCaseDetails(row),
                          cells: [
                            Text('${row['reference_code'] ?? '-'}'),
                            Text(
                              '${row['title'] ?? '-'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              _formatEnumLabel(
                                row['item_type']?.toString() ?? '-',
                              ),
                            ),
                            Text('${row['movement_type'] ?? '-'}'),
                            StatusChip(status: _inventoryStatusLabel(row)),
                            Text('${row['district'] ?? '-'}'),
                            Text('${row['sector'] ?? '-'}'),
                            Text(_inventoryDateLabel(row['timestamp']?.toString())),
                            Text(
                              '${row['handled_by_name'] ?? '-'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                )
              : SizedBox(
                  height: tableHeight,
                  child: PortalDataTable(
                    minWidth: 1220,
                    emptyLabel: 'No inventory records found.',
                    columns: const [
                      PortalTableColumn(label: 'Reference'),
                      PortalTableColumn(label: 'Title'),
                      PortalTableColumn(label: 'Item Type'),
                      PortalTableColumn(label: 'Movement'),
                      PortalTableColumn(label: 'Status'),
                      PortalTableColumn(label: 'District'),
                      PortalTableColumn(label: 'Sector'),
                      PortalTableColumn(label: 'Moved At'),
                      PortalTableColumn(label: 'Handled By'),
                    ],
                    rows: _rows.map((row) {
                      return PortalTableRow(
                        onTap: () => _showInventoryCaseDetails(row),
                        cells: [
                          Text('${row['reference_code'] ?? '-'}'),
                          Text(
                            '${row['title'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _formatEnumLabel(
                              row['item_type']?.toString() ?? '-',
                            ),
                          ),
                          Text('${row['movement_type'] ?? '-'}'),
                          StatusChip(status: _inventoryStatusLabel(row)),
                          Text('${row['district'] ?? '-'}'),
                          Text('${row['sector'] ?? '-'}'),
                          Text(_inventoryDateLabel(row['timestamp']?.toString())),
                          Text(
                            '${row['handled_by_name'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
        );
      },
    );
  }
}

enum _TrackedPersonMode { reporter, owner }

class _PersonTrackingPage extends StatefulWidget {
  const _PersonTrackingPage({required this.mode});

  final _TrackedPersonMode mode;

  @override
  State<_PersonTrackingPage> createState() => _PersonTrackingPageState();
}

class _PersonTrackingPageState extends State<_PersonTrackingPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _rows = const [];

  bool get _isReporterMode => widget.mode == _TrackedPersonMode.reporter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Widget _trackingDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _trackingStatusLabel(String status) {
    return _formatEnumLabel(status);
  }

  Map<String, dynamic>? _ownerSnapshot(Map<String, dynamic> row) {
    final ownerName = '${row['reporter_name'] ?? ''}'.trim();
    final ownerPhone = '${row['reporter_phone'] ?? ''}'.trim();
    final ownerEmail = '${row['reporter_email'] ?? ''}'.trim();
    if (ownerName.isEmpty && ownerPhone.isEmpty && ownerEmail.isEmpty) {
      return null;
    }

    final documentDetails = row['document_details'] is Map<String, dynamic>
        ? row['document_details'] as Map<String, dynamic>
        : _parseJsonMap('${row['document_details'] ?? ''}');

    return {
      'name': ownerName.isEmpty ? 'Lost Item Owner' : ownerName,
      'phone': ownerPhone,
      'email': ownerEmail,
      'document_names': '${documentDetails['document_names'] ?? ''}'.trim(),
      'source_label': 'Lost Item Report',
      'stage_label': 'Reported Lost',
    };
  }

  Map<String, dynamic>? _reporterSnapshot(Map<String, dynamic> row) {
    final finder = _personSnapshot(row['finder_details']);
    if (finder == null) {
      return null;
    }
    return {
      ...finder,
      'stage_label': 'Reporter / Brought By',
    };
  }

  Map<String, dynamic>? _buildTrackedRow(Map<String, dynamic> row) {
    final snapshot = _isReporterMode
        ? _reporterSnapshot(row)
        : _ownerSnapshot(row);
    if (snapshot == null) {
      return null;
    }

    return {
      'record_id': row['id'],
      'reference_code': '${row['reference_code'] ?? '-'}',
      'title': '${row['title'] ?? '-'}',
      'item_type': '${row['item_type'] ?? '-'}',
      'status': '${row['status'] ?? '-'}',
      'district': '${row['district'] ?? '-'}',
      'sector': '${row['sector'] ?? '-'}',
      'name': _personSnapshotLabel(snapshot),
      'contact': _personSnapshotContact(snapshot),
      'source_label': '${snapshot['source_label'] ?? snapshot['source'] ?? '-'}',
      'stage_label': '${snapshot['stage_label'] ?? '-'}',
      'snapshot': snapshot,
      'linked_reference': _isReporterMode
          ? '${row['reference_code'] ?? '-'}'
          : '${row['matched_found_reference'] ?? '-'}',
      'matched_warning': _isReporterMode
          ? '${row['matched_lost_name_warning'] ?? ''}'.trim()
          : '${row['matched_found_name_warning'] ?? ''}'.trim(),
    };
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<AuthController>().apiService.client;
    try {
      final response = await api.get<Map<String, dynamic>>(
        _isReporterMode ? '/cases' : '/lost-cases',
        queryParameters: {'pageSize': 500},
      );
      final data = (response.data?['data'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

      final tracked = data
          .map(_buildTrackedRow)
          .whereType<Map<String, dynamic>>()
          .toList()
        ..sort((left, right) {
          final statusCompare = '${left['status']}'.compareTo('${right['status']}');
          if (statusCompare != 0) {
            return statusCompare;
          }
          return '${left['reference_code']}'.compareTo('${right['reference_code']}');
        });

      if (!mounted) {
        return;
      }
      setState(() => _rows = tracked);
    } on DioException {
      if (!mounted) {
        return;
      }
      setState(() => _rows = const []);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _showTrackedDetails(Map<String, dynamic> row) async {
    final api = context.read<AuthController>().apiService.client;
    Map<String, dynamic> caseData = row;
    final recordId = row['record_id'];

    if (recordId is num) {
      try {
        final response = await api.get<Map<String, dynamic>>(
          _isReporterMode
              ? '/cases/${recordId.toInt()}'
              : '/lost-cases/${recordId.toInt()}',
        );
        caseData = response.data ?? row;
      } on DioException {
        caseData = row;
      }
    }

    if (!mounted) {
      return;
    }

    final trackedSnapshot = _isReporterMode
        ? _reporterSnapshot(caseData) ?? row['snapshot'] as Map<String, dynamic>?
        : _ownerSnapshot(caseData) ?? row['snapshot'] as Map<String, dynamic>?;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          '${_isReporterMode ? 'Reporter / Brought By' : 'Lost Item Owner'} • ${caseData['reference_code'] ?? row['reference_code'] ?? '-'}',
        ),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _personStageCard(
                  _isReporterMode
                      ? 'Reporter / Brought By Details'
                      : 'Lost Item Owner Details',
                  trackedSnapshot,
                ),
                const SizedBox(height: 6),
                _trackingDetailRow('Item Title', '${caseData['title'] ?? row['title'] ?? '-'}'),
                _trackingDetailRow('Item Type', _formatEnumLabel('${caseData['item_type'] ?? row['item_type'] ?? '-'}')),
                _trackingDetailRow('Status', _trackingStatusLabel('${caseData['status'] ?? row['status'] ?? '-'}')),
                _trackingDetailRow('District', '${caseData['district'] ?? row['district'] ?? '-'}'),
                _trackingDetailRow('Sector', '${caseData['sector'] ?? row['sector'] ?? '-'}'),
                if (!_isReporterMode)
                  _trackingDetailRow(
                    'Names on Document',
                    '${trackedSnapshot?['document_names'] ?? '-'}'.trim().isEmpty
                        ? '-'
                        : '${trackedSnapshot?['document_names']}',
                  ),
                if ('${row['matched_warning'] ?? ''}'.trim().isNotEmpty)
                  _trackingDetailRow('Match Warning', '${row['matched_warning']}'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final search = _searchCtrl.text.trim().toLowerCase();
    final filteredRows = _rows.where((row) {
      if (search.isEmpty) {
        return true;
      }
      final haystack = [
        '${row['name'] ?? ''}',
        '${row['contact'] ?? ''}',
        '${row['reference_code'] ?? ''}',
        '${row['title'] ?? ''}',
        '${row['status'] ?? ''}',
      ].join(' ').toLowerCase();
      return haystack.contains(search);
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _staffUseCompactScroll(constraints);
        final tableHeight = compact
            ? 320.0
            : _staffViewportTableHeight(constraints, reservedHeight: 144);

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: compact ? double.infinity : 280,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: _staffInputDecoration(
                      _isReporterMode
                          ? 'Search reporters / brought by'
                          : 'Search lost item owners',
                    ).copyWith(
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: tableHeight,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : PortalDataTable(
                      minWidth: 1180,
                      emptyLabel: _isReporterMode
                          ? 'No reporters / brought-by records found for the current cases.'
                          : 'No lost item owners found for the current lost reports.',
                      columns: const [
                        PortalTableColumn(label: 'Name'),
                        PortalTableColumn(label: 'Contact'),
                        PortalTableColumn(label: 'Stage'),
                        PortalTableColumn(label: 'Source'),
                        PortalTableColumn(label: 'Linked Item'),
                        PortalTableColumn(label: 'Item Type'),
                        PortalTableColumn(label: 'Status'),
                      ],
                      rows: filteredRows.map((row) {
                        return PortalTableRow(
                          onTap: () => _showTrackedDetails(row),
                          cells: [
                            Text(
                              '${row['name'] ?? '-'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${row['contact'] ?? '-'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text('${row['stage_label'] ?? '-'}'),
                            Text(
                              '${row['source_label'] ?? '-'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${row['linked_reference'] ?? row['reference_code'] ?? '-'} • ${row['title'] ?? '-'}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(_formatEnumLabel('${row['item_type'] ?? '-'}')),
                            _matchStatusCell(
                              '${row['status'] ?? '-'}',
                              warning: '${row['matched_warning'] ?? ''}'.trim().isEmpty
                                  ? null
                                  : '${row['matched_warning']}',
                            ),
                          ],
                        );
                      }).toList(),
                    ),
            ),
          ],
        );

        return _staffCard(
          title: _isReporterMode ? 'Reporters / Brought By' : 'Lost Item Owners',
          child: Expanded(
            child: compact ? SingleChildScrollView(child: content) : content,
          ),
        );
      },
    );
  }

  Map<String, dynamic> _parseJsonMap(String raw) {
    if (raw.trim().isEmpty) {
      return const {};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {}
    return const {};
  }
}

// ─── Profile ──────────────────────────────────────────────────────────────────

class _ProfilePage extends StatefulWidget {
  const _ProfilePage();

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  final _nameCtrl = TextEditingController();
  bool _editing = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_editing) {
      _nameCtrl.text = context.read<AuthController>().user?.fullName ?? '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final auth = context.read<AuthController>();
    final ok = await auth.updateOwnName(_nameCtrl.text);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _editing = !ok;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Profile updated.' : (auth.error ?? 'Profile update failed.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    return _staffCard(
      title: 'My Profile',
      action: !_editing
          ? TextButton.icon(
              onPressed: () => setState(() => _editing = true),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Edit Name'),
            )
          : null,
      child: _centeredPane(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_editing) ...[
              TextField(
                controller: _nameCtrl,
                decoration: _staffInputDecoration('Full Name'),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save, color: Colors.white, size: 16),
                    label: Text(
                      _saving ? 'Saving...' : 'Save Name',
                      style: const TextStyle(color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () {
                            setState(() {
                              _editing = false;
                              _nameCtrl.text = user?.fullName ?? '';
                            });
                          },
                    child: const Text('Cancel'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
            _profileRow(Icons.person, 'Name', user?.fullName ?? '-'),
            _profileRow(Icons.email, 'Email', user?.email ?? '-'),
            _profileRow(Icons.badge, 'Role', user?.role ?? '-'),
            _profileRow(Icons.location_city, 'District', user?.district ?? '-'),
          ],
        ),
        maxWidth: 620,
      ),
    );
  }

  Widget _profileRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
