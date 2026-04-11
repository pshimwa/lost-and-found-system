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
import 'package:provider/provider.dart';

// ─── Shell ────────────────────────────────────────────────────────────────────

class AdminPortal extends StatefulWidget {
  const AdminPortal({super.key});

  @override
  State<AdminPortal> createState() => _AdminPortalState();
}

class _AdminPortalState extends State<AdminPortal> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final isAdmin = auth.role == 'ADMIN';
    const portalTitle = 'Admin/Supervisor Portal';

    final destinations = <_NavItem>[
      _NavItem(
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard,
        label: 'Dashboard',
        page: const _AdminDashboardPage(),
      ),
      _NavItem(
        icon: Icons.assignment_outlined,
        activeIcon: Icons.assignment,
        label: 'All Cases',
        page: const _AdminCasesPage(),
      ),
      _NavItem(
        icon: Icons.archive_outlined,
        activeIcon: Icons.archive,
        label: 'Archived',
        page: const _ArchivedCasesPage(),
      ),
      if (isAdmin)
        _NavItem(
          icon: Icons.delete_sweep_outlined,
          activeIcon: Icons.delete_sweep,
          label: 'Deleted Backups',
          page: const _DeletedBackupsPage(),
        ),
      _NavItem(
        icon: Icons.fact_check_outlined,
        activeIcon: Icons.fact_check,
        label: 'Claims Review',
        page: const _ClaimsReviewPage(),
      ),
      _NavItem(
        icon: Icons.analytics_outlined,
        activeIcon: Icons.analytics,
        label: 'Reports',
        page: const _ReportsPage(),
      ),
      _NavItem(
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2,
        label: 'Inventory',
        page: const _InventoryReportPage(),
      ),
      if (isAdmin)
        _NavItem(
          icon: Icons.manage_accounts_outlined,
          activeIcon: Icons.manage_accounts,
          label: 'Users',
          page: const _UserManagementPage(),
        ),
      _NavItem(
        icon: Icons.contacts_outlined,
        activeIcon: Icons.contacts,
        label: 'Registry',
        page: const _RegistryManagementPage(),
      ),
      _NavItem(
        icon: Icons.history_outlined,
        activeIcon: Icons.history,
        label: 'Audit Logs',
        page: const _AuditLogPage(),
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
            Flexible(
              child: Text(
                portalTitle,
                style: const TextStyle(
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
                    auth.role ?? '–',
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
        // Sidebar
        Container(
          width: 220,
          height: double.infinity,
          color: Colors.white,
          child: Column(
            children: [
              // User info card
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
                            auth.role ?? '–',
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
        // Content
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child:
                destinations[_selectedIndex > destinations.length - 1
                        ? 0
                        : _selectedIndex]
                    .page,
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
      child:
          destinations[_selectedIndex > destinations.length - 1
                  ? 0
                  : _selectedIndex]
              .page,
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

String _adminFormatLabel(String value) {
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

String _adminStatusLabel(String? value) {
  final raw = (value ?? '').trim();
  if (raw.isEmpty) {
    return '-';
  }

  final upper = raw.toUpperCase();
  if (upper == 'DELETED_BACKUP' || upper == 'DELETED') {
    return 'Deleted';
  }

  return _adminFormatLabel(upper);
}

bool _isDeletedInventoryRow(Map<String, dynamic> row) {
  final status = '${row['status'] ?? ''}'.toUpperCase();
  return row['backup_id'] != null ||
      status == 'DELETED_BACKUP' ||
      status == 'DELETED';
}

String _inventoryStatusLabel(Map<String, dynamic> row) {
  return _isDeletedInventoryRow(row)
      ? 'Deleted'
      : _adminStatusLabel('${row['status'] ?? '-'}');
}

double _adminViewportTableHeight(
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

bool _adminUseCompactScroll(BoxConstraints constraints) {
  return constraints.maxHeight < 620 || constraints.maxWidth < 760;
}

// ─── Shared themed card ───────────────────────────────────────────────────────

Widget _adminCard({
  required String title,
  required Widget child,
  Widget? action,
}) {
  return Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withAlpha(8),
          blurRadius: 12,
          offset: const Offset(0, 3),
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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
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

Widget _statTile(String label, String value, {Color? valueColor}) {
  return ListTile(
    dense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
    title: Text(label, style: TextStyle(fontSize: 13, color: Colors.grey[700])),
    trailing: Text(
      value,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: valueColor ?? AppColors.textPrimary,
      ),
    ),
  );
}

String _formatAdminDateTimeValue(dynamic value) {
  final raw = value?.toString();
  if (raw == null || raw.isEmpty) {
    return '-';
  }

  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    return raw;
  }

  final local = parsed.toLocal();
  final two = (int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
}

String _adminPhotoUrl(BuildContext context, String? rawPath) {
  final baseUrl = context
      .read<AuthController>()
      .apiService
      .client
      .options
      .baseUrl;
  return resolvePhotoUrl(baseUrl, rawPath);
}

Widget _adminCasePhotoPreview(
  BuildContext context,
  String? rawPath, {
  double height = 190,
}) {
  final url = _adminPhotoUrl(context, rawPath);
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

class _AdminDashboardPage extends StatefulWidget {
  const _AdminDashboardPage();
  @override
  State<_AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<_AdminDashboardPage> {
  static const List<String> _allStatuses = [
    'UNMATCHED',
    'MATCHED',
    'NOTIFIED',
    'CLAIM_SUBMITTED',
    'VERIFIED',
    'READY_FOR_PICKUP',
    'RESOLVED',
    'ESCALATED',
    'ARCHIVED',
  ];

  bool _loading = true;
  List<Map<String, dynamic>> _statusBreakdown = const [];
  List<Map<String, dynamic>> _casesByDistrict = const [];
  List<Map<String, dynamic>> _inventory = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<AuthController>().apiService.client;
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        api.get<Map<String, dynamic>>(
          '/reports/cases',
          queryParameters: {'groupBy': 'status'},
        ),
        api.get<Map<String, dynamic>>(
          '/reports/cases',
          queryParameters: {'groupBy': 'district'},
        ),
        api.get<List<dynamic>>('/reports/inventory'),
      ]);
      final statusRes = results[0] as Response<Map<String, dynamic>>;
      final caseRes = results[1] as Response<Map<String, dynamic>>;
      final invRes = results[2] as Response<List<dynamic>>;
      if (!mounted) return;
      setState(() {
        _statusBreakdown = _buildStatusBreakdown(
          ((statusRes.data?['results'] ?? []) as List)
              .map((e) => e as Map<String, dynamic>)
              .toList(),
        );
        _casesByDistrict = ((caseRes.data?['results'] ?? []) as List)
            .map((e) => e as Map<String, dynamic>)
            .toList();
        _inventory = (invRes.data ?? [])
            .map((e) => e as Map<String, dynamic>)
            .toList();
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Failed to load dashboard')
          : 'Failed to load dashboard';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg.toString())),
      );
      setState(() {
        _statusBreakdown = const [];
        _casesByDistrict = const [];
        _inventory = const [];
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _buildStatusBreakdown(
    List<Map<String, dynamic>> raw,
  ) {
    final counts = <String, int>{for (final status in _allStatuses) status: 0};

    for (final row in raw) {
      final label = row['label']?.toString().toUpperCase();
      final countValue = row['count'];
      final count = countValue is num
          ? countValue.toInt()
          : int.tryParse('$countValue') ?? 0;
      if (label != null && counts.containsKey(label)) {
        counts[label] = count;
      }
    }

    return _allStatuses
        .map((status) => {'label': status, 'count': counts[status] ?? 0})
        .toList();
  }

  int get _totalCases => _statusBreakdown.fold<int>(
    0,
    (sum, row) => sum + (row['count'] as int? ?? 0),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(
      children: [
        const Text(
          'System Overview',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 16),
        _adminCard(
          title: 'Case Status Overview',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Total: $_totalCases',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              IconButton(
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 18),
                tooltip: 'Refresh',
              ),
            ],
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _statusBreakdown
                .map(
                  (row) => _statusSummaryCard(
                    row['label']?.toString() ?? '-',
                    row['count']?.toString() ?? '0',
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 16),
        _adminCard(
          title: 'Cases by District',
          action: IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
            tooltip: 'Refresh',
          ),
          child: Column(
            children: _casesByDistrict
                .map(
                  (r) => _statTile(
                    r['label']?.toString() ?? '–',
                    r['count'].toString(),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 16),
        _adminCard(
          title: 'Inventory Reconciliation',
          child: Column(
            children: _inventory
                .map(
                  (r) => HoverListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      _adminFormatLabel(r['item_type']?.toString() ?? '–'),
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      'IN ${r['in_count']} • OUT ${r['out_count']} • ${r['total_movements'] ?? 0} moves',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lightBlueFill,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${r['currently_in_storage']} in stock',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _statusSummaryCard(String status, String count) {
    return SizedBox(
      width: 170,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.lightBlueFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withAlpha(25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusChip(status: status),
            const SizedBox(height: 12),
            Text(
              count,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'cases',
              style: TextStyle(fontSize: 12, color: Colors.grey[700]),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── All Cases ────────────────────────────────────────────────────────────────

class _AdminCasesPage extends StatefulWidget {
  const _AdminCasesPage();
  @override
  State<_AdminCasesPage> createState() => _AdminCasesPageState();
}

class _AdminCasesPageState extends State<_AdminCasesPage> {
  bool _loading = true;
  String _caseMode = 'FOUND';
  List<FoundCase> _cases = const [];
  List<Map<String, dynamic>> _lostCases = const [];
  String? _status;
  String? _district;
  final _searchCtrl = TextEditingController();
  Timer? _refreshTimer;
  static const List<String> _foundStatusOptions = [
    'UNMATCHED',
    'MATCHED',
    'NOTIFIED',
    'CLAIM_SUBMITTED',
    'VERIFIED',
    'READY_FOR_PICKUP',
    'RESOLVED',
    'ESCALATED',
    'ARCHIVED',
  ];
  static const List<String> _lostStatusOptions = [
    'OPEN',
    'MATCHED',
    'NOTIFIED',
    'RESOLVED',
    'ARCHIVED',
  ];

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
          if (_district != null && _district!.isNotEmpty) 'district': _district,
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
                    entry.district.toLowerCase().contains(query);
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
        if (_district != null && _district!.isNotEmpty) 'district': _district,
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
                  '${entry['district'] ?? ''}'.toLowerCase().contains(query) ||
                  '${entry['reporter_name'] ?? ''}'.toLowerCase().contains(
                    query,
                  );
            }).toList();
      _loading = false;
    });
  }

  Future<List<Map<String, dynamic>>> _searchRegistryOptions({
    String? query,
    String? documentType,
    int? collectionId,
  }) async {
    final normalizedQuery = query?.trim() ?? '';
    final sensitiveTypes = {
      'NATIONAL_ID',
      'PASSPORT',
      'DRIVING_LICENCE',
      'BANK_CARD',
      'STUDENT_CARD',
    };
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>(
          '/admin/registry',
          queryParameters: {
            'pageSize': 30,
            if (normalizedQuery.isNotEmpty) 'q': normalizedQuery,
            if (documentType != null &&
                sensitiveTypes.contains(documentType.toUpperCase()))
              'document_type': documentType,
            if (collectionId != null) 'collection_id': collectionId,
          },
        );

    return ((res.data?['data'] ?? []) as List)
        .map((e) => e as Map<String, dynamic>)
        .toList();
  }

  String _dateLabel(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '-';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    return '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
  }

  String _dateTimeLabel(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '-';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    final local = parsed.toLocal();
    final date =
        '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$date $time';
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
    final icon = isCitizenHosted
        ? Icons.person_pin_circle_outlined
        : Icons.apartment_outlined;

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
    final finderNameCtrl = TextEditingController(
      text:
          '${_personSnapshot(data['finder_details'])?['name'] ?? data['finder_name'] ?? ''}',
    );
    final finderPhoneCtrl = TextEditingController(
      text:
          '${_personSnapshot(data['finder_details'])?['phone'] ?? data['finder_phone'] ?? ''}',
    );
    final finderEmailCtrl = TextEditingController(
      text:
          '${_personSnapshot(data['finder_details'])?['email'] ?? data['finder_email'] ?? ''}',
    );
    final finderNoteCtrl = TextEditingController(
      text:
          '${_personSnapshot(data['finder_details'])?['note'] ?? data['finder_note'] ?? ''}',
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

    InputDecoration inputDecoration(String label, {String? helperText}) {
      return InputDecoration(
        labelText: label,
        helperText: helperText,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
      );
    }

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
                width: 640,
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
                                decoration: inputDecoration('Category'),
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
                                decoration: inputDecoration('Item Type'),
                                items: itemTypeOptions
                                    .map(
                                      (value) => DropdownMenuItem(
                                        value: value,
                                        child: Text(
                                          _adminFormatLabel(value),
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
                          Builder(builder: (ctx) {
                            final rules = DocumentTypeRules.forType(itemType);
                            return TextFormField(
                              controller: documentNumberCtrl,
                              autovalidateMode: AutovalidateMode.onUserInteraction,
                              keyboardType: rules.keyboardType,
                              inputFormatters: rules.formatters,
                              maxLength: rules.maxLength,
                              decoration: inputDecoration('Document Number').copyWith(
                                hintText: rules.hint,
                                counterText: '',
                              ),
                              validator: rules.validate,
                            );
                          }),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: documentNamesCtrl,
                            decoration: inputDecoration('Names on Document'),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          if (itemType == 'PASSPORT') ...[
                            TextFormField(
                              controller: passportExpiryCtrl,
                              decoration: inputDecoration(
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
                              decoration: inputDecoration(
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
                            if (drivingCategories.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'Select at least one category.',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 12),
                          ],
                          if (itemType == 'STUDENT_CARD') ...[
                            TextFormField(
                              controller: studentInstitutionCtrl,
                              decoration: inputDecoration(
                                'Institution Name (optional)',
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                        TextFormField(
                          controller: titleCtrl,
                          decoration: inputDecoration('Title'),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: descriptionCtrl,
                          maxLines: 3,
                          decoration: inputDecoration('Description'),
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
                          _adminCasePhotoPreview(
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
                                decoration: inputDecoration('District'),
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
                                decoration: inputDecoration('Sector'),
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
                            decoration: inputDecoration(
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
                            decoration: inputDecoration('Pickup Point'),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: finderNameCtrl,
                            decoration: inputDecoration('Found / Brought By'),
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
                                  decoration: inputDecoration(
                                    'Finder Phone (optional)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: finderEmailCtrl,
                                  decoration: inputDecoration(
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
                            decoration: inputDecoration('Finder Note'),
                          ),
                        ] else ...[
                          TextFormField(
                            controller: reporterNameCtrl,
                            decoration: inputDecoration('Reporter Name'),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: reporterPhoneCtrl,
                            decoration: inputDecoration('Reporter Phone'),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: reporterEmailCtrl,
                            decoration: inputDecoration(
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
                    elevation: 0,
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

  Widget _personStageCard(
    String title,
    Map<String, dynamic>? snapshot, {
    String emptyLabel = 'No information recorded.',
  }) {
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
          else
            _caseDetailTable([
              MapEntry('Name', _personSnapshotLabel(snapshot)),
              MapEntry('Contact', _personSnapshotContact(snapshot)),
              MapEntry(
                'Source',
                '${snapshot['source_label'] ?? snapshot['source'] ?? '-'}',
              ),
              if ('${snapshot['reference_code'] ?? ''}'.trim().isNotEmpty)
                MapEntry('Reference', '${snapshot['reference_code']}'),
              if ('${snapshot['note'] ?? ''}'.trim().isNotEmpty)
                MapEntry('Note', '${snapshot['note']}'),
            ]),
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

  Future<void> _printCaseDetails(
    Map<String, dynamic> data,
    Map<String, dynamic>? latestClaim,
  ) async {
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
              .map((entry) => '${_adminFormatLabel(entry.key)}: ${entry.value}')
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
              'Item Type',
              _adminFormatLabel('${data['item_type'] ?? '-'}'),
            ),
            MapEntry('Status', '${data['status'] ?? '-'}'),
            MapEntry(
              'Location',
              '${data['district'] ?? '-'} / ${data['sector'] ?? '-'}',
            ),
            MapEntry('Found Date', _dateLabel(data['found_date']?.toString())),
            MapEntry(
              'Submitted At',
              _dateTimeLabel(data['created_at']?.toString()),
            ),
            MapEntry('Hosted Through', _hostTypeLabel(data)),
            MapEntry('Host Location', _hostLocationLabel(data)),
            MapEntry('Pickup Point', '${data['pickup_point_name'] ?? '-'}'),
            MapEntry(
              'Matched Lost Report',
              '${data['matched_lost_reference'] ?? '-'}',
            ),
            MapEntry('Matched Person', '${data['matched_full_name'] ?? '-'}'),
            MapEntry('Description', '${data['description'] ?? '-'}'),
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
            MapEntry(
              'Resolved At',
              _dateTimeLabel(data['resolved_at']?.toString()),
            ),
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
                    '${_personSnapshotLabel(_personSnapshot(row['recipient_details']))} | ${row['channel'] ?? '-'} | ${_dateTimeLabel(row['sent_at']?.toString())} | ${row['status'] ?? '-'}',
                  );
                }).toList(),
        ),
      ],
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(printed ? 'Print dialog opened.' : 'Printing failed.'),
      ),
    );
  }

  Widget _caseSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _caseDetailTable(List<MapEntry<String, String>> rows) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.lightBlueFill),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: rows.asMap().entries.map((entry) {
          final index = entry.key;
          final row = entry.value;
          final isLast = index == rows.length - 1;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: isLast
                  ? null
                  : const Border(
                      bottom: BorderSide(color: AppColors.lightBlueFill),
                    ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 126,
                  child: Text(
                    row.key,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    row.value,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Map<String, dynamic> _claimProofAnswers(Map<String, dynamic> claim) {
    final proofRaw = claim['proof_answers'];
    if (proofRaw is String && proofRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(proofRaw);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      } catch (_) {}
    } else if (proofRaw is Map<String, dynamic>) {
      return proofRaw;
    }

    return const {};
  }

  String _claimProofSummary(Map<String, dynamic> claim) {
    final proof = _claimProofAnswers(claim);
    if (proof.isEmpty) {
      return '-';
    }
    return proof.entries
        .map((entry) => '${_adminFormatLabel(entry.key)}: ${entry.value}')
        .join('\n');
  }

  Widget _claimantsSection(
    List<Map<String, dynamic>> claims, {
    required bool canRejectClaims,
    required Future<void> Function(Map<String, dynamic> claim) onRejectClaim,
    Future<void> Function()? onRejectAllClaims,
  }) {
    final activeClaims = claims
        .where((claim) => '${claim['status'] ?? ''}' != 'REJECTED')
        .toList();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightBlueFill),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        initiallyExpanded: claims.length > 1,
        title: Text(
          'All Claimants (${claims.length})',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        subtitle: Text(
          canRejectClaims
              ? 'Reject invalid claimants one by one, or reject all active claimants on this case.'
              : 'Review every claimant on this case.',
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        trailing: canRejectClaims && activeClaims.isNotEmpty
            ? TextButton(
                onPressed: onRejectAllClaims,
                child: const Text('Reject All'),
              )
            : null,
        children: claims.map((claim) {
          final proofSummary = _claimProofSummary(claim);
          return Container(
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FBFD),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.lightBlueFill),
            ),
            child: Column(
              children: [
                _caseDetailTable([
                  MapEntry('Claimant Name', '${claim['claimer_name'] ?? '-'}'),
                  MapEntry('Phone', '${claim['claimer_phone'] ?? '-'}'),
                  MapEntry('Claim Status', '${claim['status'] ?? '-'}'),
                  MapEntry(
                    'OTP Verified',
                    claim['otp_verified'] == true ? 'Yes' : 'No',
                  ),
                  MapEntry(
                    'Claimed At',
                    _dateTimeLabel(claim['created_at']?.toString()),
                  ),
                  MapEntry('Ownership Proof', proofSummary),
                ]),
                if (canRejectClaims && claim['status'] != 'REJECTED')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => onRejectClaim(claim),
                        icon: const Icon(
                          Icons.person_remove_outlined,
                          size: 16,
                        ),
                        label: const Text('Reject Claimant'),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _loadDeletedBackups({
    int pageSize = 200,
  }) async {
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>(
          '/admin/deleted-backups',
          queryParameters: {'pageSize': pageSize},
        );

    return ((res.data?['data'] as List?) ?? const [])
        .map((entry) => entry as Map<String, dynamic>)
        .toList();
  }

  Future<void> _restoreDeletedBackup(int backupId) async {
    try {
      final res = await context.read<AuthController>().apiService.client.post(
        '/admin/deleted-backups/$backupId/restore',
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${res.data?['reference_code'] ?? 'Item'} returned to the case list.',
          ),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Restore failed')
          : 'Restore failed';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<bool> _permanentlyDeleteDeletedBackup(
    int backupId,
    String referenceCode,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Permanently'),
        content: Text(
          '$referenceCode will be removed from deleted backups permanently and cannot be restored.',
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
      return false;
    }

    try {
      final res = await context.read<AuthController>().apiService.client.delete(
        '/admin/deleted-backups/$backupId',
      );
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${res.data?['reference_code'] ?? referenceCode} permanently deleted from backups.',
          ),
        ),
      );
      return true;
    } on DioException catch (e) {
      if (!mounted) return false;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Permanent delete failed')
          : 'Permanent delete failed';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg.toString())));
      return false;
    }
  }

  Future<bool> _showDeletedBackupDetailsById(int backupId) async {
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>('/admin/deleted-backups/$backupId');
    final data = res.data ?? const <String, dynamic>{};
    final payload = (data['payload'] as Map<String, dynamic>? ?? const {});
    final caseData = payload['case'] as Map<String, dynamic>? ?? const {};
    final claims = (payload['claims'] as List<dynamic>? ?? const []).length;
    final notifications =
        (payload['notifications'] as List<dynamic>? ?? const []).length;
    final inventory =
        (payload['inventory'] as List<dynamic>? ?? const []).length;
    final audits = (payload['audits'] as List<dynamic>? ?? const []).length;

    if (!mounted) return false;

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Deleted Backup ${data['reference_code'] ?? '-'}'),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statTile('Reference', '${data['reference_code'] ?? '-'}'),
                _statTile(
                  'Deleted At',
                  _dateTimeLabel(data['deleted_at']?.toString()),
                ),
                _statTile('Deleted By', '${data['deleted_by_name'] ?? '-'}'),
                _statTile('Reason', '${data['delete_reason'] ?? '-'}'),
                const SizedBox(height: 12),
                Text(
                  'Backed Up Case',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 8),
                _statTile('Title', '${caseData['title'] ?? '-'}'),
                _statTile(
                  'Item Type',
                  _adminFormatLabel('${caseData['item_type'] ?? '-'}'),
                ),
                _statTile(
                  'Status Before Delete',
                  '${caseData['status'] ?? '-'}',
                ),
                _statTile(
                  'Location',
                  '${caseData['district'] ?? '-'} / ${caseData['sector'] ?? '-'}',
                ),
                _statTile('Claims Saved', '$claims'),
                _statTile('Notifications Saved', '$notifications'),
                _statTile('Inventory Rows Saved', '$inventory'),
                _statTile('Audit Rows Saved', '$audits'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'delete'),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            icon: const Icon(Icons.delete_forever, size: 16),
            label: const Text('Delete Permanently'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'restore'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.restore, size: 16),
            label: const Text('Return to Case List'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'close'),
            child: const Text('Close'),
          ),
        ],
      ),
    );

    if (action == 'restore') {
      await _restoreDeletedBackup(backupId);
      return true;
    }

    if (action == 'delete') {
      return _permanentlyDeleteDeletedBackup(
        backupId,
        '${data['reference_code'] ?? 'Item'}',
      );
    }

    return false;
  }

  Future<void> _showDeletedBackupsBrowser() async {
    final rows = await _loadDeletedBackups();
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (browserDialogContext) => AlertDialog(
        title: Text('Deleted Backups (${rows.length})'),
        content: SizedBox(
          width: 920,
          height: 480,
          child: rows.isEmpty
              ? Center(
                  child: Text(
                    'No deleted backups found.',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                )
              : PortalDataTable(
                  minWidth: 860,
                  emptyLabel: 'No deleted backups found.',
                  columns: const [
                    PortalTableColumn(label: 'Reference'),
                    PortalTableColumn(label: 'Deleted At'),
                    PortalTableColumn(label: 'Deleted By'),
                    PortalTableColumn(label: 'Reason'),
                  ],
                  rows: rows.map((row) {
                    return PortalTableRow(
                      onTap: () async {
                        final removed = await _showDeletedBackupDetailsById(
                          (row['id'] as num).toInt(),
                        );
                        if (!mounted || !removed) return;
                        Navigator.pop(browserDialogContext);
                        await _showDeletedBackupsBrowser();
                      },
                      cells: [
                        Text('${row['reference_code'] ?? '-'}'),
                        Text(_dateTimeLabel(row['deleted_at']?.toString())),
                        Text('${row['deleted_by_name'] ?? '-'}'),
                        Text(
                          '${row['delete_reason'] ?? '-'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    );
                  }).toList(),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(browserDialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteCaseWithBackup(FoundCase item) async {
    try {
      final res = await context.read<AuthController>().apiService.client.delete(
        '/cases/${item.id}',
        data: {'reason': 'Deleted from admin portal'},
      );
      final backupId = (res.data is Map && res.data['backup_id'] is num)
          ? (res.data['backup_id'] as num).toInt()
          : null;

      if (!mounted) return;
      Navigator.pop(context);
      await _load();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            backupId == null
                ? 'Case deleted and backed up.'
                : 'Case deleted and backed up as #$backupId.',
          ),
        ),
      );

      if (backupId != null) {
        await _showDeletedBackupDetailsById(backupId);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Delete failed')
          : 'Delete failed';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<void> _showCaseDetails(FoundCase item) async {
    final api = context.read<AuthController>().apiService.client;
    final res = await api.get<Map<String, dynamic>>('/cases/${item.id}');
    final data = res.data ?? {};
    final notifications = (data['notifications'] as List<dynamic>? ?? const [])
        .map((entry) => entry as Map<String, dynamic>)
        .toList();
    final claims = (data['claims'] as List<dynamic>? ?? const [])
        .map((entry) => entry as Map<String, dynamic>)
        .toList();
    final latestClaim = claims.isNotEmpty ? claims.first : null;
    final finderDetails = _personSnapshot(data['finder_details']);
    final latestClaimDetails = _personSnapshot(data['latest_claim_details']);
    final lastNotifiedDetails = _personSnapshot(data['last_notified_details']);
    final resolutionDetails = _personSnapshot(data['resolution_details']);
    final proofSummary = latestClaim == null
        ? '-'
        : _claimProofSummary(latestClaim);
    final status = '${data['status'] ?? item.status}';
    final isFrozen = data['is_frozen'] == true || data['is_frozen'] == 1;
    final matchedName = data['matched_full_name']?.toString();
    final matchedPhone = data['matched_phone']?.toString();
    final matchedEmail = data['matched_email']?.toString();
    final hasMatchedContact =
        (matchedPhone != null && matchedPhone.trim().isNotEmpty) ||
        (matchedEmail != null && matchedEmail.trim().isNotEmpty);
    final canNotify =
        matchedName != null &&
        hasMatchedContact &&
        !isFrozen &&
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
    final canRejectClaims =
        !const {'RESOLVED', 'ARCHIVED'}.contains(status) &&
        claims.any((claim) => '${claim['status'] ?? ''}' != 'REJECTED');
    final canEdit =
        !const {'RESOLVED', 'ARCHIVED'}.contains(status) &&
        !claims.any((claim) => '${claim['status'] ?? ''}' != 'REJECTED');
    final activeClaimsCount = claims
        .where((claim) => '${claim['status'] ?? ''}' != 'REJECTED')
        .length;
    final canDelete = context.read<AuthController>().role == 'ADMIN';
    final currentMatchedPersonId = data['matched_person_id'] is num
        ? (data['matched_person_id'] as num).toInt()
        : null;
    final hasCurrentMatch =
        currentMatchedPersonId != null ||
        (data['matched_lost_reference']?.toString().trim().isNotEmpty ?? false);
    final registrySearchCtrl = TextEditingController(
      text: matchedName ?? data['document_number']?.toString() ?? '',
    );
    // Load collections for the filter
    List<Map<String, dynamic>> registryCollections = [];
    try {
      final colRes = await context.read<AuthController>().apiService.client
          .get<List<dynamic>>('/admin/registry/collections');
      registryCollections = (colRes.data ?? []).map((e) => e as Map<String, dynamic>).toList();
    } catch (_) {}
    int? selectedCollectionId;
    List<Map<String, dynamic>> registryOptions = await _searchRegistryOptions(
      query: registrySearchCtrl.text,
      documentType: data['item_type']?.toString(),
    );
    int? selectedRegistryId = currentMatchedPersonId;
    bool registryLoading = false;
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
        final dialogWidth = screenWidth < 960 ? screenWidth - 24 : 900.0;
        final dialogHeight = screenHeight < 840 ? screenHeight * 0.84 : 700.0;
        final isStacked = dialogWidth < 780;
        String selectedStatus = status;

        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> reloadRegistryOptions() async {
              setModalState(() => registryLoading = true);
              final results = await _searchRegistryOptions(
                query: registrySearchCtrl.text,
                documentType: data['item_type']?.toString(),
                collectionId: selectedCollectionId,
              );
              setModalState(() {
                registryOptions = results;
                registryLoading = false;
              });
            }

            final detailsPane = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Case ${data['reference_code'] ?? item.referenceCode}',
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
                        _caseSectionTitle('Item Details'),
                        if ((data['photo_path']?.toString().isNotEmpty ??
                            false)) ...[
                          _adminCasePhotoPreview(
                            context,
                            data['photo_path']?.toString(),
                          ),
                          const SizedBox(height: 14),
                        ],
                        _caseDetailTable([
                          MapEntry(
                            'Reference',
                            '${data['reference_code'] ?? item.referenceCode}',
                          ),
                          MapEntry('Item Name', '${data['title'] ?? '-'}'),
                          MapEntry(
                            'Item Type',
                            _adminFormatLabel(
                              '${data['item_type'] ?? item.itemType}',
                            ),
                          ),
                          MapEntry(
                            'Status',
                            '${data['status'] ?? item.status}',
                          ),
                          MapEntry(
                            'Location',
                            '${data['district'] ?? item.district} / ${data['sector'] ?? item.sector}',
                          ),
                          MapEntry(
                            'Found Date',
                            _dateLabel(data['found_date']?.toString()),
                          ),
                          MapEntry(
                            'Submitted',
                            _dateTimeLabel(data['created_at']?.toString()),
                          ),
                          MapEntry(
                            'Hosted Through',
                            _hostTypeLabel(data),
                          ),
                          MapEntry(
                            'Host Location',
                            _hostLocationLabel(data),
                          ),
                          if (_isCitizenHostedData(data))
                            MapEntry(
                              'Citizen Account',
                              '${data['posted_by_client_name'] ?? _personSnapshot(data['finder_details'])?['name'] ?? '-'}',
                            ),
                          MapEntry(
                            'Pickup Point',
                            '${data['pickup_point_name'] ?? '-'}',
                          ),
                          MapEntry(
                            'Matched Lost Report',
                            '${data['matched_lost_reference'] ?? '-'}',
                          ),
                          if ('${data['matched_lost_name_warning'] ?? ''}'
                              .trim()
                              .isNotEmpty)
                            MapEntry(
                              'Match Review',
                              '${data['matched_lost_name_warning']}',
                            ),
                          MapEntry(
                            'Matched Person',
                            '${data['matched_full_name'] ?? '-'}',
                          ),
                          MapEntry('Workflow Freeze', isFrozen ? 'Frozen' : 'Active'),
                          if (isFrozen &&
                              '${data['freeze_reason'] ?? ''}'.trim().isNotEmpty)
                            MapEntry('Freeze Reason', '${data['freeze_reason']}'),
                          MapEntry(
                            'Description',
                            '${data['description'] ?? '-'}',
                          ),
                        ]),
                        const SizedBox(height: 18),
                        const Divider(height: 1),
                        const SizedBox(height: 18),
                        _caseSectionTitle('People Flow'),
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
                        const SizedBox(height: 8),
                        _caseSectionTitle('Claimant Details'),
                        if (latestClaim == null)
                          Text(
                            'No claim has been submitted yet.',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
                          )
                        else ...[
                          _caseDetailTable([
                            MapEntry(
                              'Latest Claimant',
                              '${latestClaim['claimer_name'] ?? '-'}',
                            ),
                            MapEntry(
                              'Phone',
                              '${latestClaim['claimer_phone'] ?? '-'}',
                            ),
                            MapEntry(
                              'Claim Status',
                              '${latestClaim['status'] ?? '-'}',
                            ),
                            MapEntry(
                              'OTP Verified',
                              latestClaim['otp_verified'] == true
                                  ? 'Yes'
                                  : 'No',
                            ),
                            MapEntry(
                              'Claimed At',
                              _dateTimeLabel(
                                latestClaim['created_at']?.toString(),
                              ),
                            ),
                            MapEntry('Ownership Proof', proofSummary),
                          ]),
                          const SizedBox(height: 12),
                          _claimantsSection(
                            claims,
                            canRejectClaims: canRejectClaims,
                            onRejectClaim: (claim) => _runCaseAction(
                              action: () => api.delete(
                                '/cases/${item.id}/claims/${claim['id']}',
                              ),
                              successMessage:
                                  'Claimant rejected. Case status recalculated.',
                            ),
                            onRejectAllClaims: canRejectClaims
                                ? () async {
                                    try {
                                      for (final claim in claims.where(
                                        (entry) =>
                                            '${entry['status'] ?? ''}' !=
                                            'REJECTED',
                                      )) {
                                        await api.delete(
                                          '/cases/${item.id}/claims/${claim['id']}',
                                        );
                                      }
                                      if (!mounted) return;
                                      Navigator.pop(context);
                                      await _load();
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(this.context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'All active claimants rejected. Case status recalculated.',
                                              ),
                                            ),
                                          );
                                    } on DioException catch (e) {
                                      if (!mounted) return;
                                      final msg = (e.response?.data is Map)
                                          ? (e.response!.data['message'] ??
                                              'Action failed')
                                          : 'Action failed';
                                      ScaffoldMessenger.of(this.context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(msg.toString()),
                                            ),
                                          );
                                    }
                                  }
                                : null,
                          ),
                        ],
                        const SizedBox(height: 18),
                        const Divider(height: 1),
                        const SizedBox(height: 18),
                        _caseSectionTitle('Resolution Details'),
                        if (status != 'RESOLVED')
                          Text(
                            'This item has not been resolved yet.',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
                          )
                        else
                          _caseDetailTable([
                            MapEntry(
                              'Resolved To',
                              _personSnapshotLabel(resolutionDetails),
                            ),
                            MapEntry(
                              'Resolved At',
                              _dateTimeLabel(data['resolved_at']?.toString()),
                            ),
                            MapEntry(
                              'Resolved By',
                              '${data['resolved_by_name'] ?? '-'}',
                            ),
                            MapEntry(
                              'Final Status',
                              '${data['status'] ?? '-'}',
                            ),
                          ]),
                        const SizedBox(height: 18),
                        const Divider(height: 1),
                        const SizedBox(height: 18),
                        _caseSectionTitle('Notification History'),
                        if (notifications.isEmpty)
                          Text(
                            'No notifications yet.',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 13,
                            ),
                          )
                        else
                          ...notifications.map(
                            (entry) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _caseDetailTable([
                                MapEntry(
                                  'Recipient',
                                  _personSnapshotLabel(
                                    _personSnapshot(entry['recipient_details']),
                                  ),
                                ),
                                MapEntry(
                                  'Contact',
                                  _personSnapshotContact(
                                    _personSnapshot(entry['recipient_details']),
                                  ),
                                ),
                                MapEntry(
                                  'Channel',
                                  '${entry['channel'] ?? '-'}',
                                ),
                                MapEntry(
                                  'Sent At',
                                  _dateTimeLabel(entry['sent_at']?.toString()),
                                ),
                                MapEntry('Status', '${entry['status'] ?? '-'}'),
                              ]),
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
                            final messenger = ScaffoldMessenger.of(
                              this.context,
                            );
                            detailNavigator.pop();
                            await Future<void>.delayed(Duration.zero);
                            if (!mounted) return;
                            final updated = await _showEditRecordDialog(
                              isFoundCase: true,
                              recordId: item.id,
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
                    onPressed: () => _printCaseDetails(data, latestClaim),
                    icon: const Icon(Icons.print_outlined, size: 16),
                    label: const Text('Print'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _runCaseAction(
                      action: () => api.post(
                        '/cases/${item.id}/freeze',
                        data: {
                          'frozen': !isFrozen,
                          'reason': !isFrozen
                              ? 'Frozen from admin portal'
                              : 'Unfrozen from admin portal',
                        },
                      ),
                      successMessage: !isFrozen
                          ? 'Case frozen. Public visibility and automatic matching are paused.'
                          : 'Case unfrozen. Automatic matching is active again.',
                    ),
                    icon: Icon(
                      isFrozen ? Icons.play_circle_outline : Icons.pause_circle_outline,
                      size: 16,
                    ),
                    label: Text(isFrozen ? 'Unfreeze Item' : 'Freeze Item'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: canNotify
                        ? () => _runCaseAction(
                            action: () => api.post('/cases/${item.id}/notify'),
                            successMessage: 'Notification sent.',
                          )
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.notification_add, size: 16),
                    label: const Text('Notify'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: canVerify
                        ? () => _runCaseAction(
                            action: () => api.post(
                              '/cases/${item.id}/verify',
                              data: {'method': 'MANUAL'},
                            ),
                            successMessage: 'Case verified.',
                          )
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.verified, size: 16),
                    label: const Text('Verify'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: canResolve
                        ? () => _showResolveDialog(item, data, claims)
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.check_circle, size: 16),
                    label: const Text('Resolve'),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: canRevert
                        ? () async {
                            if (activeClaimsCount > 0 && !hasCurrentMatch) {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (confirmContext) {
                                  return AlertDialog(
                                    title: const Text('Reject Active Claimants?'),
                                    content: Text(
                                      'Reverting this case will send it back to Unmatched and reject all $activeClaimsCount active claimant(s).',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(
                                          confirmContext,
                                          false,
                                        ),
                                        child: const Text('Cancel'),
                                      ),
                                      ElevatedButton(
                                        onPressed: () => Navigator.pop(
                                          confirmContext,
                                          true,
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          foregroundColor: Colors.white,
                                        ),
                                        child: const Text('Continue'),
                                      ),
                                    ],
                                  );
                                },
                              );
                              if (confirmed != true) {
                                return;
                              }
                            }
                            await _runCaseAction(
                              action: () => api.post(
                                '/cases/${item.id}/revert',
                                data: {
                                  'reason': 'Manual revert from admin portal',
                                },
                              ),
                              successMessage: 'Case reverted.',
                            );
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.undo, size: 16),
                    label: const Text('Revert'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: canEscalate
                        ? () => _runCaseAction(
                            action: () => api.post(
                              '/cases/${item.id}/escalate',
                              data: {
                                'reason': 'Manual escalation from admin portal',
                              },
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
                    onPressed: () => _runCaseAction(
                      action: () => api.post(
                        '/cases/${item.id}/status',
                        data: {
                          'status': 'ARCHIVED',
                          'reason': 'Archived from all cases',
                        },
                      ),
                      successMessage: 'Case archived.',
                    ),
                    icon: const Icon(Icons.archive_outlined, size: 16),
                    label: const Text('Archive'),
                  ),
                  if (canDelete) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _deleteCaseWithBackup(item),
                      icon: const Icon(
                        Icons.backup_outlined,
                        size: 16,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'Backup Selected Item',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _showDeletedBackupsBrowser,
                      icon: const Icon(
                        Icons.delete_sweep_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      label: const Text('Open Backups'),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text(
                    'Admin Status Override',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selectedStatus,
                    decoration: InputDecoration(
                      labelText: 'Status',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      isDense: true,
                    ),
                    items: _foundStatusOptions
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(
                              _adminFormatLabel(value),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setModalState(() => selectedStatus = value);
                      }
                    },
                  ),
                  if (selectedStatus == 'RESOLVED')
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Use the Resolve action above so the recipient details are recorded.',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ),
                  if (selectedStatus == 'UNMATCHED' && activeClaimsCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Warning: setting this case to Unmatched will reject all active claimants on this case.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange[800],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (selectedStatus == 'MATCHED' ||
                      selectedStatus == 'NOTIFIED') ...[
                    const SizedBox(height: 12),
                    if (registryCollections.isNotEmpty)
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        value: selectedCollectionId,
                        decoration: InputDecoration(
                          labelText: 'Filter by Collection',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          isDense: true,
                        ),
                        hint: const Text('All collections', overflow: TextOverflow.ellipsis),
                        items: [
                          const DropdownMenuItem<int>(value: null, child: Text('All collections', overflow: TextOverflow.ellipsis)),
                          ...registryCollections.map((c) => DropdownMenuItem<int>(
                            value: (c['id'] as num).toInt(),
                            child: Text('${c['name']} (${c['item_type']})', overflow: TextOverflow.ellipsis),
                          )),
                        ],
                        onChanged: (v) {
                          setModalState(() => selectedCollectionId = v);
                          reloadRegistryOptions();
                        },
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: registrySearchCtrl,
                            decoration: InputDecoration(
                              labelText: 'Search Registry Person',
                              hintText: 'Name or document number',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              isDense: true,
                            ),
                            onSubmitted: (_) => reloadRegistryOptions(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: reloadRegistryOptions,
                          icon: const Icon(Icons.search, size: 16),
                          label: const Text('Search'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 180,
                      child: registryLoading
                          ? const Center(child: CircularProgressIndicator())
                          : registryOptions.isEmpty
                          ? Center(
                              child: Text(
                                'No registry match found.',
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            )
                          : ListView.separated(
                              itemCount: registryOptions.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, index) {
                                final row = registryOptions[index];
                                final rowId = (row['id'] as num).toInt();
                                return RadioListTile<int>(
                                  value: rowId,
                                  groupValue: selectedRegistryId,
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    '${row['full_name'] ?? '-'}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  subtitle: Text(
                                    '${row['collection_name'] ?? row['document_type'] ?? '-'} • ${row['document_number'] ?? '-'}',
                                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                                  ),
                                  onChanged: (value) {
                                    setModalState(() => selectedRegistryId = value);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: selectedStatus == 'RESOLVED'
                        ? null
                        : ((selectedStatus == status) &&
                                  ((selectedStatus != 'MATCHED' &&
                                          selectedStatus != 'NOTIFIED') ||
                                      selectedRegistryId ==
                                          currentMatchedPersonId)) ||
                              ((selectedStatus == 'MATCHED' ||
                                      selectedStatus == 'NOTIFIED') &&
                                  selectedRegistryId == null)
                        ? null
                        : () async {
                            if (selectedStatus == 'UNMATCHED' &&
                                activeClaimsCount > 0) {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (confirmContext) {
                                  return AlertDialog(
                                    title: const Text('Reject Active Claimants?'),
                                    content: Text(
                                      'This will set the case to Unmatched and reject all $activeClaimsCount active claimant(s).',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(confirmContext, false),
                                        child: const Text('Cancel'),
                                      ),
                                      ElevatedButton(
                                        onPressed: () =>
                                            Navigator.pop(confirmContext, true),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primary,
                                          foregroundColor: Colors.white,
                                        ),
                                        child: const Text('Continue'),
                                      ),
                                    ],
                                  );
                                },
                              );
                              if (confirmed != true) {
                                return;
                              }
                            }
                            await _runCaseAction(
                              action: () => api.post(
                                '/cases/${item.id}/status',
                                data: {
                                  'status': selectedStatus,
                                  if (selectedStatus == 'MATCHED' ||
                                      selectedStatus == 'NOTIFIED')
                                    'matched_person_id': selectedRegistryId,
                                  'reason':
                                      'Admin status override from All Cases',
                                },
                              ),
                              successMessage: 'Case status updated.',
                            );
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    child: const Text('Apply Status'),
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
                            SizedBox(height: 300, child: actionsPane),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 3, child: detailsPane),
                            const VerticalDivider(width: 24),
                            SizedBox(width: 240, child: actionsPane),
                          ],
                        ),
                ),
              ),
            );
          },
        );
      },
    );
    await Future<void>.delayed(kThemeAnimationDuration);
    registrySearchCtrl.dispose();
  }

  Future<void> _showResolveDialog(
    FoundCase item,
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
              '${data['matched_collection_name'] != null ? '${data['matched_collection_name']} • ' : 'Registry match • '}${data['matched_phone'] ?? data['matched_email'] ?? '-'}',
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
                          decoration: InputDecoration(
                            labelText: 'Recipient Name',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: manualPhoneCtrl,
                          decoration: InputDecoration(
                            labelText: 'Recipient Phone',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: manualEmailCtrl,
                          decoration: InputDecoration(
                            labelText: 'Recipient Email',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            isDense: true,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: noteCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'Resolution Note',
                          helperText:
                              'Optional handover note, ID check note, or explanation.',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          isDense: true,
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
                        '/cases/${item.id}/resolve',
                        data: {
                          'notes': noteCtrl.text.trim().isEmpty
                              ? 'Released by admin'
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
                    elevation: 0,
                  ),
                  child: const Text('Resolve'),
                ),
              ],
            );
          },
        );
      },
    );

    await Future<void>.delayed(kThemeAnimationDuration);
    manualNameCtrl.dispose();
    manualPhoneCtrl.dispose();
    manualEmailCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showLostCaseDetails(Map<String, dynamic> item) async {
    final api = context.read<AuthController>().apiService.client;
    final res = await api.get<Map<String, dynamic>>(
      '/lost-cases/${item['id']}',
    );
    final data = res.data ?? item;
    if (!mounted) return;

    final status = '${data['status'] ?? 'OPEN'}';
    final canEdit = !const {'RESOLVED', 'ARCHIVED'}.contains(status);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Lost Report ${data['reference_code'] ?? '-'}'),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((data['photo_path']?.toString().isNotEmpty ?? false)) ...[
                  _adminCasePhotoPreview(
                    context,
                    data['photo_path']?.toString(),
                    height: 170,
                  ),
                  const SizedBox(height: 14),
                ],
                _caseDetailTable([
                  MapEntry('Reference', '${data['reference_code'] ?? '-'}'),
                  MapEntry('Title', '${data['title'] ?? '-'}'),
                  MapEntry(
                    'Category',
                    _adminFormatLabel('${data['category'] ?? '-'}'),
                  ),
                  MapEntry(
                    'Item Type',
                    _adminFormatLabel('${data['item_type'] ?? '-'}'),
                  ),
                  MapEntry('Status', status),
                  MapEntry(
                    'Location',
                    '${data['district'] ?? '-'} / ${data['sector'] ?? '-'}',
                  ),
                  MapEntry(
                    'Lost Date',
                    _dateLabel(data['lost_date']?.toString()),
                  ),
                  MapEntry('Reporter', '${data['reporter_name'] ?? '-'}'),
                  MapEntry('Phone', '${data['reporter_phone'] ?? '-'}'),
                  MapEntry('Email', '${data['reporter_email'] ?? '-'}'),
                  MapEntry('Document', '${data['document_number'] ?? '-'}'),
                  MapEntry(
                    'Matched Found Case',
                    '${data['matched_found_reference'] ?? '-'}',
                  ),
                  if ('${data['matched_found_name_warning'] ?? ''}'
                      .trim()
                      .isNotEmpty)
                    MapEntry(
                      'Match Review',
                      '${data['matched_found_name_warning']}',
                    ),
                  MapEntry('Description', '${data['description'] ?? '-'}'),
                ]),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: canEdit
                ? () async {
                    final detailNavigator = Navigator.of(dialogContext);
                    final messenger = ScaffoldMessenger.of(this.context);
                    detailNavigator.pop();
                    await Future<void>.delayed(Duration.zero);
                    if (!mounted) return;
                    final updated = await _showEditRecordDialog(
                      isFoundCase: false,
                      recordId: (data['id'] as num).toInt(),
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
              elevation: 0,
            ),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: const Text('Edit & Resubmit'),
          ),
        ],
      ),
    );
  }

  Future<void> _runCaseAction({
    required Future<Response<dynamic>> Function() action,
    required String successMessage,
  }) async {
    try {
      await action();
      if (!mounted) return;
      Navigator.pop(context);
      await _load();
      if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _adminUseCompactScroll(constraints);
        final tableHeight = compact
            ? 320.0
            : _adminViewportTableHeight(constraints, reservedHeight: 220);
        final table = _caseMode == 'FOUND'
            ? PortalDataTable(
                minWidth: 1420,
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
                rows: _cases.map((c) {
                  return PortalTableRow(
                    onTap: () => _showCaseDetails(c),
                    cells: [
                      Text(c.referenceCode),
                      Text(c.title, overflow: TextOverflow.ellipsis),
                      Text(_adminFormatLabel(c.itemType)),
                      Text(c.district),
                      Text(c.sector),
                      _hostInfoCell(
                        isCitizenHosted: c.postedByClientId != null,
                        label: c.postedByClientId != null
                            ? 'Citizen Host'
                            : 'Office / Station',
                        detail: c.postedByClientId != null
                            ? ((c.holderLocationText?.trim().isNotEmpty ?? false)
                                  ? c.holderLocationText!.trim()
                                  : ((c.postedByClientName?.trim().isNotEmpty ?? false)
                                        ? c.postedByClientName!.trim()
                                        : 'Citizen-held item'))
                            : ((c.pickupPointName?.trim().isNotEmpty ?? false)
                                  ? c.pickupPointName!.trim()
                                  : 'District office / station'),
                      ),
                      _peopleSummaryCell(
                        status: c.status,
                        finder: c.finderDetails,
                        claim: c.latestClaimDetails,
                        notified: c.lastNotifiedDetails,
                        resolved: c.resolutionDetails,
                      ),
                      _matchStatusCell(
                        c.status,
                        warning: c.matchedLostNameWarning,
                      ),
                    ],
                  );
                }).toList(),
                emptyLabel: 'No cases match the current filters.',
              )
            : PortalDataTable(
                minWidth: 1120,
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
                    onTap: () => _showLostCaseDetails(item),
                    cells: [
                      Text('${item['reference_code'] ?? '-'}'),
                      Text(
                        '${item['title'] ?? '-'}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _adminFormatLabel('${item['item_type'] ?? '-'}'),
                      ),
                      Text('${item['district'] ?? '-'}'),
                      Text(
                        '${item['reporter_name'] ?? '-'}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      _matchReferenceCell(
                        '${item['matched_found_reference'] ?? '-'}',
                        warning: item['matched_found_name_warning']?.toString(),
                      ),
                      _matchStatusCell('${item['status'] ?? 'OPEN'}'),
                    ],
                  );
                }).toList(),
                emptyLabel: 'No lost reports match the current filters.',
              );
        final header = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      labelText: _caseMode == 'FOUND'
                          ? 'Search case'
                          : 'Search lost report',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _load(),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _status ?? '',
                    decoration: InputDecoration(
                      labelText: 'Status',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text(
                          'All statuses',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...(_caseMode == 'FOUND'
                              ? _foundStatusOptions
                              : _lostStatusOptions)
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(
                                _adminFormatLabel(value),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                    ],
                    onChanged: (value) {
                      setState(
                        () => _status = (value == null || value.isEmpty)
                            ? null
                            : value,
                      );
                      _load();
                    },
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _district ?? '',
                    decoration: InputDecoration(
                      labelText: 'District',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text(
                          'All districts',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ...kRwandaDistricts.keys.map(
                        (district) => DropdownMenuItem(
                          value: district,
                          child: Text(
                            district,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(
                        () => _district = (value == null || value.isEmpty)
                            ? null
                            : value,
                      );
                      _load();
                    },
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _load,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.search),
                  label: const Text('Apply'),
                ),
              ],
            ),
          ],
        );
        return _adminCard(
          title: _caseMode == 'FOUND'
              ? 'All Cases (${_cases.length})'
              : 'Lost Reports (${_lostCases.length})',
          action: IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          child: Expanded(
            child: compact
                ? SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        header,
                        const SizedBox(height: 16),
                        SizedBox(height: tableHeight, child: table),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      header,
                      const SizedBox(height: 16),
                      Expanded(child: table),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

// ─── Archived ────────────────────────────────────────────────────────────────

class _ArchivedCasesPage extends StatefulWidget {
  const _ArchivedCasesPage();

  @override
  State<_ArchivedCasesPage> createState() => _ArchivedCasesPageState();
}

class _ArchivedCasesPageState extends State<_ArchivedCasesPage> {
  bool _loading = true;
  List<Map<String, dynamic>> _archived = const [];
  List<Map<String, dynamic>> _candidates = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool _isOlderThanTwoYears(String? rawDate) {
    final parsed = DateTime.tryParse(rawDate ?? '');
    if (parsed == null) {
      return false;
    }
    final threshold = DateTime.now().subtract(const Duration(days: 365 * 2));
    return parsed.isBefore(threshold);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>(
          '/cases',
          queryParameters: {'pageSize': 500},
        );

    final rows = ((res.data?['data'] as List?) ?? [])
        .map((e) => e as Map<String, dynamic>)
        .toList();

    setState(() {
      _archived = rows.where((row) => row['status'] == 'ARCHIVED').toList();
      _candidates = rows.where((row) {
        return row['status'] != 'ARCHIVED' &&
            _isOlderThanTwoYears(row['created_at']?.toString());
      }).toList();
      _loading = false;
    });
  }

  String _dateLabel(String? rawDate) {
    final parsed = DateTime.tryParse(rawDate ?? '');
    if (parsed == null) {
      return '-';
    }
    final month = parsed.month.toString().padLeft(2, '0');
    final day = parsed.day.toString().padLeft(2, '0');
    return '${parsed.year}-$month-$day';
  }

  Future<void> _showCaseInfo(Map<String, dynamic> item) async {
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>('/cases/${item['id']}');
    final data = res.data ?? item;
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Case ${data['reference_code'] ?? item['reference_code']}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((data['photo_path']?.toString().isNotEmpty ?? false)) ...[
                  _adminCasePhotoPreview(
                    context,
                    data['photo_path']?.toString(),
                    height: 170,
                  ),
                  const SizedBox(height: 12),
                ],
                _statTile('Status', '${data['status'] ?? '-'}'),
                _statTile(
                  'Item Type',
                  _adminFormatLabel('${data['item_type'] ?? '-'}'),
                ),
                _statTile('Title', '${data['title'] ?? '-'}'),
                _statTile('District', '${data['district'] ?? '-'}'),
                _statTile('Sector', '${data['sector'] ?? '-'}'),
                _statTile(
                  'Created',
                  _dateLabel(data['created_at']?.toString()),
                ),
                _statTile(
                  'Updated',
                  _dateLabel(data['updated_at']?.toString()),
                ),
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
          if ((data['status']?.toString() ?? item['status']?.toString()) ==
              'ARCHIVED')
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _revertArchivedCase(item);
              },
              child: const Text('Revert Archive'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _archiveCandidate(Map<String, dynamic> item) async {
    await context.read<AuthController>().apiService.client.post(
      '/cases/${item['id']}/archive',
      data: {'reason': 'Archived after 2 years of inactivity'},
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${item['reference_code']} archived.')),
    );
    _load();
  }

  Future<void> _revertArchivedCase(Map<String, dynamic> item) async {
    await context.read<AuthController>().apiService.client.post(
      '/cases/${item['id']}/revert',
      data: {'reason': 'Reverted from archive in admin portal'},
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${item['reference_code']} restored from archive.'),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return ListView(
      children: [
        _adminCard(
          title: 'Archive Candidates (${_candidates.length})',
          action: IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          child: SizedBox(
            height: 360,
            child: PortalDataTable(
              minWidth: 980,
              emptyLabel: 'No archive candidates older than 2 years.',
              columns: const [
                PortalTableColumn(label: 'Reference'),
                PortalTableColumn(label: 'Status'),
                PortalTableColumn(label: 'Item Type'),
                PortalTableColumn(label: 'District'),
                PortalTableColumn(label: 'Created'),
                PortalTableColumn(label: 'Archive'),
              ],
              rows: _candidates.map((item) {
                return PortalTableRow(
                  onTap: () => _showCaseInfo(item),
                  cells: [
                    Text('${item['reference_code'] ?? '-'}'),
                    StatusChip(status: '${item['status'] ?? '-'}'),
                    Text(_adminFormatLabel('${item['item_type'] ?? '-'}')),
                    Text('${item['district'] ?? '-'}'),
                    Text(_dateLabel(item['created_at']?.toString())),
                    ElevatedButton(
                      onPressed: () => _archiveCandidate(item),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Archive'),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _adminCard(
          title: 'Archived Cases (${_archived.length})',
          child: SizedBox(
            height: 420,
            child: PortalDataTable(
              minWidth: 980,
              emptyLabel: 'No archived cases yet.',
              columns: const [
                PortalTableColumn(label: 'Reference'),
                PortalTableColumn(label: 'Item Type'),
                PortalTableColumn(label: 'District'),
                PortalTableColumn(label: 'Sector'),
                PortalTableColumn(label: 'Archived Status'),
                PortalTableColumn(label: 'Updated'),
                PortalTableColumn(label: 'Restore'),
              ],
              rows: _archived.map((item) {
                return PortalTableRow(
                  onTap: () => _showCaseInfo(item),
                  cells: [
                    Text('${item['reference_code'] ?? '-'}'),
                    Text(_adminFormatLabel('${item['item_type'] ?? '-'}')),
                    Text('${item['district'] ?? '-'}'),
                    Text('${item['sector'] ?? '-'}'),
                    StatusChip(status: '${item['status'] ?? 'ARCHIVED'}'),
                    Text(_dateLabel(item['updated_at']?.toString())),
                    ElevatedButton(
                      onPressed: () => _revertArchivedCase(item),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Revert'),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}

class _DeletedBackupsPage extends StatefulWidget {
  const _DeletedBackupsPage();

  @override
  State<_DeletedBackupsPage> createState() => _DeletedBackupsPageState();
}

class _DeletedBackupsPageState extends State<_DeletedBackupsPage> {
  bool _loading = true;
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>(
          '/admin/deleted-backups',
          queryParameters: {'pageSize': 500},
        );

    setState(() {
      _rows = ((res.data?['data'] as List?) ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .toList();
      _loading = false;
    });
  }

  String _dateTimeLabel(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '-';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    final local = parsed.toLocal();
    final date =
        '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }

  Future<void> _restoreDeletedBackup(Map<String, dynamic> row) async {
    try {
      final res = await context.read<AuthController>().apiService.client.post(
        '/admin/deleted-backups/${row['id']}/restore',
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${res.data?['reference_code'] ?? row['reference_code'] ?? 'Item'} returned to the case list.',
          ),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Restore failed')
          : 'Restore failed';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<bool> _permanentlyDeleteBackup(Map<String, dynamic> row) async {
    final reference = '${row['reference_code'] ?? 'Item'}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Permanently'),
        content: Text(
          '$reference will be removed from deleted backups permanently and cannot be restored.',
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
      return false;
    }

    try {
      final res = await context.read<AuthController>().apiService.client.delete(
        '/admin/deleted-backups/${row['id']}',
      );
      await _load();
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${res.data?['reference_code'] ?? reference} permanently deleted from backups.',
          ),
        ),
      );
      return true;
    } on DioException catch (e) {
      if (!mounted) return false;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Permanent delete failed')
          : 'Permanent delete failed';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg.toString())));
      return false;
    }
  }

  Future<void> _showBackupDetails(Map<String, dynamic> row) async {
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>('/admin/deleted-backups/${row['id']}');
    final data = res.data ?? row;
    final payload = (data['payload'] as Map<String, dynamic>? ?? const {});
    final caseData = payload['case'] as Map<String, dynamic>? ?? const {};
    final claims = (payload['claims'] as List<dynamic>? ?? const []).length;
    final notifications =
        (payload['notifications'] as List<dynamic>? ?? const []).length;
    final inventory =
        (payload['inventory'] as List<dynamic>? ?? const []).length;
    final audits = (payload['audits'] as List<dynamic>? ?? const []).length;

    if (!mounted) return;

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Deleted Backup ${data['reference_code'] ?? '-'}'),
        content: SizedBox(
          width: 640,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statTile('Reference', '${data['reference_code'] ?? '-'}'),
                _statTile(
                  'Deleted At',
                  _dateTimeLabel(data['deleted_at']?.toString()),
                ),
                _statTile('Deleted By', '${data['deleted_by_name'] ?? '-'}'),
                _statTile('Reason', '${data['delete_reason'] ?? '-'}'),
                const SizedBox(height: 12),
                Text(
                  'Backed Up Case',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 8),
                _statTile('Title', '${caseData['title'] ?? '-'}'),
                _statTile(
                  'Item Type',
                  _adminFormatLabel('${caseData['item_type'] ?? '-'}'),
                ),
                _statTile(
                  'Status Before Delete',
                  '${caseData['status'] ?? '-'}',
                ),
                _statTile(
                  'Location',
                  '${caseData['district'] ?? '-'} / ${caseData['sector'] ?? '-'}',
                ),
                _statTile('Claims Saved', '$claims'),
                _statTile('Notifications Saved', '$notifications'),
                _statTile('Inventory Rows Saved', '$inventory'),
                _statTile('Audit Rows Saved', '$audits'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'delete'),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            icon: const Icon(Icons.delete_forever, size: 16),
            label: const Text('Delete Permanently'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'restore'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.restore, size: 16),
            label: const Text('Return to Case List'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'close'),
            child: const Text('Close'),
          ),
        ],
      ),
    );

    if (action == 'restore') {
      await _restoreDeletedBackup(row);
      return;
    }

    if (action == 'delete') {
      await _permanentlyDeleteBackup(row);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _adminUseCompactScroll(constraints);
        final tableHeight = compact
            ? 320.0
            : _adminViewportTableHeight(constraints, reservedHeight: 100);

        return _adminCard(
          title: 'Deleted Backups (${_rows.length})',
          action: IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          child: SizedBox(
            height: tableHeight,
            child: PortalDataTable(
              minWidth: 920,
              emptyLabel: 'No deleted backups found.',
              columns: const [
                PortalTableColumn(label: 'Reference'),
                PortalTableColumn(label: 'Deleted At'),
                PortalTableColumn(label: 'Deleted By'),
                PortalTableColumn(label: 'Reason'),
              ],
              rows: _rows.map((row) {
                return PortalTableRow(
                  onTap: () => _showBackupDetails(row),
                  cells: [
                    Text('${row['reference_code'] ?? '-'}'),
                    Text(_dateTimeLabel(row['deleted_at']?.toString())),
                    Text('${row['deleted_by_name'] ?? '-'}'),
                    Text(
                      '${row['delete_reason'] ?? '-'}',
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

// ─── Claims Review ────────────────────────────────────────────────────────────

class _ClaimsReviewPage extends StatefulWidget {
  const _ClaimsReviewPage();
  @override
  State<_ClaimsReviewPage> createState() => _ClaimsReviewPageState();
}

class _ClaimsReviewPageState extends State<_ClaimsReviewPage> {
  bool _loading = true;
  List<FoundCase> _pending = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>(
          '/cases',
          queryParameters: {'pageSize': 300},
        );
    setState(() {
      _pending = ((res.data?['data'] as List?) ?? [])
          .map((e) => FoundCase.fromJson(e as Map<String, dynamic>))
          .where((c) => c.status == 'CLAIM_SUBMITTED' || c.status == 'VERIFIED')
          .toList();
      _loading = false;
    });
  }

  Future<void> _approve(FoundCase item) async {
    await context.read<AuthController>().apiService.client.post(
      '/cases/${item.id}/claims/approve',
    );
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Claim approved.')));
      _load();
    }
  }

  Future<void> _reject(FoundCase item) async {
    await context.read<AuthController>().apiService.client.post(
      '/cases/${item.id}/claims/reject',
      data: {'reason': 'Rejected by supervisor'},
    );
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Claim rejected.')));
      _load();
    }
  }

  Future<void> _reviewClaim(FoundCase item) async {
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<Map<String, dynamic>>('/cases/${item.id}');
    final data = res.data ?? {};
    final claim =
        ((data['claims'] as List<dynamic>? ?? const [])
                .cast<Map<String, dynamic>>())
            .isNotEmpty
        ? ((data['claims'] as List<dynamic>).first as Map<String, dynamic>)
        : null;
    Map<String, dynamic> proof = const {};
    final proofRaw = claim?['proof_answers'];
    if (proofRaw is String && proofRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(proofRaw);
        if (decoded is Map<String, dynamic>) {
          proof = decoded;
        }
      } catch (_) {}
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Review ${data['reference_code'] ?? item.referenceCode}'),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statTile(
                  'Item',
                  _adminFormatLabel('${data['item_type'] ?? item.itemType}'),
                ),
                _statTile('Status', '${data['status'] ?? item.status}'),
                _statTile('Claimant', '${claim?['claimer_name'] ?? '-'}'),
                _statTile('Phone', '${claim?['claimer_phone'] ?? '-'}'),
                _statTile(
                  'OTP',
                  claim?['otp_verified'] == true ? 'Verified' : 'Pending',
                ),
                const SizedBox(height: 12),
                Text(
                  'Staff Description',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 6),
                Text('${data['description'] ?? '-'}'),
                const SizedBox(height: 12),
                Text(
                  'Ownership Proof',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 6),
                if (proof.isEmpty)
                  const Text('No proof answers provided.')
                else
                  ...proof.entries.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '${_adminFormatLabel(entry.key)}: ${entry.value}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _reject(item);
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              side: const BorderSide(color: Colors.red),
            ),
            child: const Text('Reject'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _approve(item);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Approve'),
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
        final compact = _adminUseCompactScroll(constraints);
        final tableHeight = compact
            ? 320.0
            : _adminViewportTableHeight(constraints, reservedHeight: 100);
        return _adminCard(
          title: 'Pending Claims (${_pending.length})',
          action: IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          child: compact
              ? SingleChildScrollView(
                  child: _pending.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              'No pending claims.',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ),
                        )
                      : SizedBox(
                          height: tableHeight,
                          child: PortalDataTable(
                            minWidth: 1020,
                            columns: const [
                              PortalTableColumn(label: 'Reference'),
                              PortalTableColumn(label: 'Item Type'),
                              PortalTableColumn(label: 'Title'),
                              PortalTableColumn(label: 'Review'),
                              PortalTableColumn(label: 'Reject'),
                              PortalTableColumn(label: 'Approve'),
                            ],
                            rows: _pending.map((c) {
                              return PortalTableRow(
                                onTap: () => _reviewClaim(c),
                                cells: [
                                  Text(c.referenceCode),
                                  Text(_adminFormatLabel(c.itemType)),
                                  Text(
                                    c.title,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  TextButton(
                                    onPressed: () => _reviewClaim(c),
                                    child: const Text('Review'),
                                  ),
                                  OutlinedButton(
                                    onPressed: () => _reject(c),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.red,
                                      side: const BorderSide(color: Colors.red),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    child: const Text('Reject'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () => _approve(c),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      visualDensity: VisualDensity.compact,
                                      elevation: 0,
                                    ),
                                    child: const Text('Approve'),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                )
              : (_pending.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No pending claims.',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ),
                      )
                    : SizedBox(
                        height: tableHeight,
                        child: PortalDataTable(
                          minWidth: 1020,
                          columns: const [
                            PortalTableColumn(label: 'Reference'),
                            PortalTableColumn(label: 'Item Type'),
                            PortalTableColumn(label: 'Title'),
                            PortalTableColumn(label: 'Review'),
                            PortalTableColumn(label: 'Reject'),
                            PortalTableColumn(label: 'Approve'),
                          ],
                          rows: _pending.map((c) {
                            return PortalTableRow(
                              onTap: () => _reviewClaim(c),
                              cells: [
                                Text(c.referenceCode),
                                Text(_adminFormatLabel(c.itemType)),
                                Text(c.title, overflow: TextOverflow.ellipsis),
                                TextButton(
                                  onPressed: () => _reviewClaim(c),
                                  child: const Text('Review'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _reject(c),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                    side: const BorderSide(color: Colors.red),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: const Text('Reject'),
                                ),
                                ElevatedButton(
                                  onPressed: () => _approve(c),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                    elevation: 0,
                                  ),
                                  child: const Text('Approve'),
                                ),
                              ],
                            );
                          }).toList(),
                        ),
                      )),
        );
      },
    );
  }
}

// ─── Reports ─────────────────────────────────────────────────────────────────

class _ReportsPage extends StatefulWidget {
  const _ReportsPage();
  @override
  State<_ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<_ReportsPage> {
  static const List<String> _reportStatuses = [
    'UNMATCHED',
    'MATCHED',
    'NOTIFIED',
    'CLAIM_SUBMITTED',
    'VERIFIED',
    'READY_FOR_PICKUP',
    'RESOLVED',
    'ESCALATED',
    'ARCHIVED',
  ];

  bool _loading = true;
  List<Map<String, dynamic>> _statusReport = const [];
  Map<String, dynamic>? _resolution;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<AuthController>().apiService.client;
    final results = await Future.wait([
      api.get<Map<String, dynamic>>(
        '/reports/cases',
        queryParameters: {'groupBy': 'status'},
      ),
      api.get<Map<String, dynamic>>('/reports/resolution-time'),
    ]);
    setState(() {
      final rawRows = ((results[0].data?['results'] ?? []) as List)
          .map((e) => e as Map<String, dynamic>)
          .toList();
      final countsByStatus = <String, int>{
        for (final row in rawRows)
          '${row['label'] ?? 'UNKNOWN'}': (row['count'] as num?)?.toInt() ?? 0,
      };
      _statusReport = _reportStatuses
          .map(
            (status) => {
              'label': status,
              'count': countsByStatus[status] ?? 0,
            },
          )
          .toList();
      _resolution = results[1].data;
      _loading = false;
    });
  }

  String _reportDateTimeLabel(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '-';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    final local = parsed.toLocal();
    final date =
        '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }

  Map<String, dynamic>? _reportSnapshot(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return raw.map((key, value) => MapEntry('$key', value));
    }
    return null;
  }

  String _reportSnapshotName(Map<String, dynamic>? snapshot) {
    if (snapshot == null) {
      return '-';
    }
    return '${snapshot['name'] ?? snapshot['claimer_name'] ?? snapshot['reporter_name'] ?? snapshot['full_name'] ?? snapshot['recipient'] ?? '-'}';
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
    final icon = isCitizenHosted
        ? Icons.person_pin_circle_outlined
        : Icons.apartment_outlined;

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

  String _reportPeopleSummary(Map<String, dynamic> row) {
    final status = '${row['status'] ?? ''}'.toUpperCase();
    Map<String, dynamic>? snapshot = _reportSnapshot(row['finder_details']);
    var label = 'Found';

    switch (status) {
      case 'RESOLVED':
        snapshot = _reportSnapshot(row['resolution_details']);
        label = 'Resolved';
        break;
      case 'NOTIFIED':
        snapshot = _reportSnapshot(row['last_notified_details']);
        label = 'Notified';
        break;
      case 'CLAIM_SUBMITTED':
      case 'VERIFIED':
      case 'READY_FOR_PICKUP':
      case 'ESCALATED':
        snapshot = _reportSnapshot(row['latest_claim_details']);
        label = 'Claimed';
        break;
      default:
        break;
    }

    return '$label: ${_reportSnapshotName(snapshot)}';
  }

  Future<void> _showStatusReportDetails(String status) async {
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await api.get<Map<String, dynamic>>(
        '/cases',
        queryParameters: {
          'status': status,
          'pageSize': 500,
        },
      );
      final rows = (((res.data?['data']) as List?) ?? const [])
          .map((entry) => entry as Map<String, dynamic>)
          .toList();

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('${_adminFormatLabel(status)} Cases (${rows.length})'),
          content: SizedBox(
            width: 1180,
            height: 560,
            child: rows.isEmpty
                ? Center(
                    child: Text(
                      'No cases are currently in this status.',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  )
                : PortalDataTable(
                    minWidth: 1640,
                    columns: const [
                      PortalTableColumn(label: 'Reference'),
                      PortalTableColumn(label: 'Title'),
                      PortalTableColumn(label: 'Item Type'),
                      PortalTableColumn(label: 'District'),
                      PortalTableColumn(label: 'Sector'),
                      PortalTableColumn(label: 'Host'),
                      PortalTableColumn(label: 'People'),
                      PortalTableColumn(label: 'Pickup Point'),
                      PortalTableColumn(label: 'Created'),
                      PortalTableColumn(label: 'Created By'),
                      PortalTableColumn(label: 'Document'),
                    ],
                    rows: rows.map((row) {
                      return PortalTableRow(
                        cells: [
                          Text('${row['reference_code'] ?? '-'}'),
                          Text(
                            '${row['title'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _adminFormatLabel('${row['item_type'] ?? '-'}'),
                          ),
                          Text('${row['district'] ?? '-'}'),
                          Text('${row['sector'] ?? '-'}'),
                          _hostInfoCell(
                            isCitizenHosted: _isCitizenHostedData(row),
                            label: _hostTypeLabel(row),
                            detail: _hostLocationLabel(row),
                          ),
                          Text(
                            _reportPeopleSummary(row),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${row['pickup_point_name'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(_reportDateTimeLabel(row['created_at']?.toString())),
                          Text(
                            '${row['created_by_name'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text('${row['document_number'] ?? '-'}'),
                        ],
                      );
                    }).toList(),
                    emptyLabel: 'No cases are currently in this status.',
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
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Failed to load status report')
          : 'Failed to load status report';
      messenger.showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(
      children: [
        _adminCard(
          title: 'Cases by Status',
          action: IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          child: PortalDataTable(
            minWidth: 420,
            columns: const [
              PortalTableColumn(label: 'Status'),
              PortalTableColumn(label: 'Count', numeric: true),
            ],
            rows: _statusReport.map((r) {
              return PortalTableRow(
                onTap: () => _showStatusReportDetails(
                  '${r['label'] ?? 'UNKNOWN'}',
                ),
                cells: [
                  StatusChip(status: r['label']?.toString() ?? '–'),
                  Text(r['count'].toString()),
                ],
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        _adminCard(
          title: 'Average Resolution Time',
          child: Column(
            children: [
              PortalDataTable(
                minWidth: 420,
                columns: const [
                  PortalTableColumn(label: 'Metric'),
                  PortalTableColumn(label: 'Value'),
                ],
                rows: [
                  PortalTableRow(
                    cells: [
                      const Text('Overall average days to resolution'),
                      Text('${_resolution?['overall_avg_days'] ?? 0} days'),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PortalDataTable(
                minWidth: 720,
                columns: const [
                  PortalTableColumn(label: 'District'),
                  PortalTableColumn(label: 'Average Days'),
                  PortalTableColumn(label: 'Resolved Cases'),
                ],
                rows:
                    ((_resolution?['by_district'] as List<dynamic>?) ??
                            const [])
                        .map((row) => row as Map<String, dynamic>)
                        .map(
                          (row) => PortalTableRow(
                            cells: [
                              Text('${row['district'] ?? '-'}'),
                              Text('${row['avg_days'] ?? 0}'),
                              Text('${row['count'] ?? 0}'),
                            ],
                          ),
                        )
                        .toList(),
                emptyLabel: 'No resolution analytics yet.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Inventory ────────────────────────────────────────────────────────────────

class _InventoryReportPage extends StatefulWidget {
  const _InventoryReportPage();
  @override
  State<_InventoryReportPage> createState() => _InventoryReportPageState();
}

class _InventoryReportPageState extends State<_InventoryReportPage> {
  bool _loading = true;
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<List<dynamic>>('/reports/inventory');
    setState(() {
      _rows = ((res.data ?? []) as List)
          .map((e) => e as Map<String, dynamic>)
          .toList();
      _loading = false;
    });
  }

  String _dateLabel(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '-';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    return '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
  }

  Future<void> _printInventorySummary() async {
    final api = context.read<AuthController>().apiService.client;
    final res = await api.get<List<dynamic>>('/reports/inventory/items');
    final items = ((res.data ?? []) as List)
        .map((e) => e as Map<String, dynamic>)
        .toList();

    final printed = await printDetails(
      title: 'Storage Inventory',
      landscape: true,
      wideLandscape: true,
      tables: [
        PrintTable(
          title: 'Inventory Movements',
          columns: const [
            'Reference',
            'Title',
            'Item Type',
            'Movement',
            'Status',
            'District',
            'Sector',
            'Moved At',
            'Handled By',
          ],
          columnFlexes: const [1.25, 2.5, 1.25, 0.9, 1.15, 1.2, 1.2, 1.15, 1.4],
          headerFontSize: 7.4,
          cellFontSize: 6.9,
          rows: items.map((row) {
            return [
              '${row['reference_code'] ?? '-'}',
              _truncateInventoryPrintValue('${row['title'] ?? '-'}', 42),
              _adminFormatLabel('${row['item_type'] ?? '-'}'),
              '${row['movement_type'] ?? '-'}',
              _inventoryStatusLabel(row),
              '${row['district'] ?? '-'}',
              '${row['sector'] ?? '-'}',
              _dateLabel(row['timestamp']?.toString()),
              _truncateInventoryPrintValue('${row['handled_by_name'] ?? '-'}', 24),
            ];
          }).toList(),
        ),
      ],
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      SnackBar(
        content: Text(printed ? 'Print dialog opened.' : 'Printing failed.'),
      ),
    );
  }

  String _truncateInventoryPrintValue(String value, int maxLength) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLength) {
      return trimmed;
    }
    return '${trimmed.substring(0, maxLength - 1)}…';
  }

  Future<void> _showInventoryCaseDetails(Map<String, dynamic> item) async {
    final isDeletedRow = _isDeletedInventoryRow(item);
    final data = isDeletedRow && item['backup_id'] != null
        ? ((await context
                          .read<AuthController>()
                          .apiService
                          .client
                          .get<Map<String, dynamic>>(
                            '/admin/deleted-backups/${item['backup_id']}',
                          ))
                      .data?['payload']?['case']
                  as Map<String, dynamic>? ??
              item)
        : ((await context
                      .read<AuthController>()
                      .apiService
                      .client
                      .get<Map<String, dynamic>>('/cases/${item['case_id']}'))
                  .data ??
              item);
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          'Case ${data['reference_code'] ?? item['reference_code'] ?? '-'}',
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statTile(
                  'Status',
                  isDeletedRow
                      ? 'Deleted'
                      : _adminStatusLabel('${data['status'] ?? '-'}'),
                ),
                if (isDeletedRow)
                  _statTile(
                    'Status Before Delete',
                    _adminStatusLabel('${data['status'] ?? '-'}'),
                  ),
                _statTile(
                  'Item Type',
                  _adminFormatLabel('${data['item_type'] ?? '-'}'),
                ),
                _statTile('Title', '${data['title'] ?? '-'}'),
                _statTile('District', '${data['district'] ?? '-'}'),
                _statTile('Sector', '${data['sector'] ?? '-'}'),
                _statTile(
                  'Found Date',
                  _dateLabel(data['found_date']?.toString()),
                ),
                _statTile(
                  'Created',
                  _dateLabel(data['created_at']?.toString()),
                ),
                _statTile(
                  'Pickup Point',
                  '${data['pickup_point_name'] ?? '-'}',
                ),
                _statTile(
                  'Matched Person',
                  '${data['matched_full_name'] ?? '-'}',
                ),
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
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showInventoryItems(Map<String, dynamic> summaryRow) async {
    final itemType = '${summaryRow['item_type'] ?? ''}';
    final res = await context
        .read<AuthController>()
        .apiService
        .client
        .get<List<dynamic>>(
          '/reports/inventory/items',
          queryParameters: {'item_type': itemType},
        );
    final allRows = ((res.data ?? []) as List)
        .map((e) => e as Map<String, dynamic>)
        .toList();

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${_adminFormatLabel(itemType)} in Storage'),
        content: SizedBox(
          width: 900,
          height: 520,
          child: allRows.isEmpty
              ? Center(
                  child: Text(
                    'No inventory movements found for this type.',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                )
              : PortalDataTable(
                  minWidth: 1040,
                  columns: const [
                    PortalTableColumn(label: 'Reference'),
                    PortalTableColumn(label: 'Title'),
                    PortalTableColumn(label: 'Movement'),
                    PortalTableColumn(label: 'Status'),
                    PortalTableColumn(label: 'District'),
                    PortalTableColumn(label: 'Sector'),
                    PortalTableColumn(label: 'Moved At'),
                  ],
                  rows: allRows.map((row) {
                    return PortalTableRow(
                      onTap: () => _showInventoryCaseDetails(row),
                      cells: [
                        Text('${row['reference_code'] ?? '-'}'),
                        Text(
                          '${row['title'] ?? '-'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text('${row['movement_type'] ?? '-'}'),
                        StatusChip(status: _inventoryStatusLabel(row)),
                        Text('${row['district'] ?? '-'}'),
                        Text('${row['sector'] ?? '-'}'),
                        Text(_dateLabel(row['timestamp']?.toString())),
                      ],
                    );
                  }).toList(),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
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
        final compact = _adminUseCompactScroll(constraints);
        final tableHeight = compact
            ? 300.0
            : _adminViewportTableHeight(constraints, reservedHeight: 100);
        return _adminCard(
          title: 'Storage Inventory',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: _rows.isEmpty ? null : _printInventorySummary,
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
                      minWidth: 720,
                      columns: const [
                        PortalTableColumn(label: 'Item Type'),
                        PortalTableColumn(label: 'IN'),
                        PortalTableColumn(label: 'OUT'),
                        PortalTableColumn(label: 'In Storage'),
                        PortalTableColumn(label: 'Movements'),
                        PortalTableColumn(label: 'Last Activity'),
                      ],
                      rows: _rows.map((r) {
                        return PortalTableRow(
                          onTap: () => _showInventoryItems(r),
                          cells: [
                            Text(_adminFormatLabel('${r['item_type'] ?? '-'}')),
                            Text('${r['in_count'] ?? 0}'),
                            Text('${r['out_count'] ?? 0}'),
                            Text('${r['currently_in_storage'] ?? 0}'),
                            Text('${r['total_movements'] ?? 0}'),
                            Text(_dateLabel(r['last_movement_at']?.toString())),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                )
              : SizedBox(
                  height: tableHeight,
                  child: PortalDataTable(
                    minWidth: 720,
                    columns: const [
                      PortalTableColumn(label: 'Item Type'),
                      PortalTableColumn(label: 'IN'),
                      PortalTableColumn(label: 'OUT'),
                      PortalTableColumn(label: 'In Storage'),
                      PortalTableColumn(label: 'Movements'),
                      PortalTableColumn(label: 'Last Activity'),
                    ],
                    rows: _rows.map((r) {
                      return PortalTableRow(
                        onTap: () => _showInventoryItems(r),
                        cells: [
                          Text(_adminFormatLabel('${r['item_type'] ?? '-'}')),
                          Text('${r['in_count'] ?? 0}'),
                          Text('${r['out_count'] ?? 0}'),
                          Text('${r['currently_in_storage'] ?? 0}'),
                          Text('${r['total_movements'] ?? 0}'),
                          Text(_dateLabel(r['last_movement_at']?.toString())),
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

// ─── User Management ──────────────────────────────────────────────────────────

class _UserManagementPage extends StatefulWidget {
  const _UserManagementPage();
  @override
  State<_UserManagementPage> createState() => _UserManagementPageState();
}

class _UserManagementPageState extends State<_UserManagementPage> {
  bool _loading = true;
  List<Map<String, dynamic>> _users = const [];
  List<Map<String, dynamic>> _citizens = const [];
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final api = context.read<AuthController>().apiService.client;
      final results = await Future.wait([
        api.get<Map<String, dynamic>>('/admin/users'),
        api.get<Map<String, dynamic>>('/admin/client-users'),
      ]);
      final usersRes = results[0];
      final citizensRes = results[1];
      if (!mounted) return;
      setState(() {
        _users = ((usersRes.data?['data'] ?? []) as List)
            .map((e) => e as Map<String, dynamic>)
            .toList();
        _citizens = ((citizensRes.data?['data'] ?? []) as List)
            .map((e) => e as Map<String, dynamic>)
            .toList();
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Failed to load user data')
          : 'Failed to load user data';
      setState(() {
        _loading = false;
        _loadError = msg.toString();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Failed to load user data';
      });
    }
  }

  String _userDateTimeLabel(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '-';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    final local = parsed.toLocal();
    final date =
        '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) {
      return const [];
    }
    return value
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }

  String _meetingLocationLabel(Map<String, dynamic> row) {
    final label = '${row['latest_meeting_label'] ?? ''}'.trim();
    final lat = row['latest_meeting_lat'];
    final lng = row['latest_meeting_lng'];
    final hasCoords = lat != null && lng != null;

    if (label.isNotEmpty && hasCoords) {
      return '$label ($lat, $lng)';
    }
    if (label.isNotEmpty) {
      return label;
    }
    if (hasCoords) {
      return '$lat, $lng';
    }
    return '-';
  }

  String _proofSummary(dynamic rawProof) {
    Map<String, dynamic> proof = const {};
    if (rawProof is Map<String, dynamic>) {
      proof = rawProof;
    } else if (rawProof is Map) {
      proof = Map<String, dynamic>.from(rawProof);
    }
    if (proof.isEmpty) {
      return '-';
    }

    final entries = proof.entries
        .where((entry) => '${entry.value}'.trim().isNotEmpty)
        .take(3)
        .map((entry) {
      final key = entry.key.replaceAll('_', ' ');
      return '$key: ${entry.value}';
    }).toList();

    if (entries.isEmpty) {
      return '-';
    }
    return entries.join(' | ');
  }

  Future<void> _showSendNotificationDialog({Map<String, dynamic>? citizen}) async {
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    final titleCtrl = TextEditingController(text: 'Admin Notice');
    final messageCtrl = TextEditingController();
    var toAll = citizen == null;
    var sendSms = false;
    var sending = false;
    String? successMessage;

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setModalState) => AlertDialog(
          title: Text(citizen == null ? 'Notify All Citizens' : 'Send Citizen Notification'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (citizen != null) ...[
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: toAll,
                      title: const Text('Send to all citizens'),
                      subtitle: Text(
                        toAll
                            ? 'This notice will be sent to every citizen account.'
                            : 'This notice will only be sent to ${citizen['full_name'] ?? 'this citizen'}.',
                      ),
                      onChanged: sending
                          ? null
                          : (value) => setModalState(() => toAll = value),
                    ),
                    const SizedBox(height: 8),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.lightBlueFill,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'This will create an in-app notification for all citizens.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: titleCtrl,
                    enabled: !sending,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: 'Title',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: messageCtrl,
                    enabled: !sending,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: 'Message',
                      hintText: 'Safety advice, next steps, or a general announcement',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: sendSms,
                    title: const Text('Also send SMS when phone is available'),
                    onChanged: sending
                        ? null
                        : (value) => setModalState(() => sendSms = value == true),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: sending
                  ? null
                  : () async {
                      final title = titleCtrl.text.trim();
                      final message = messageCtrl.text.trim();
                      if (message.isEmpty) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          const SnackBar(content: Text('Message cannot be empty.')),
                        );
                        return;
                      }
                      setModalState(() => sending = true);
                      try {
                        final res = await api.post<Map<String, dynamic>>(
                          '/admin/client-notifications',
                          data: {
                            'title': title.isEmpty ? 'Admin Notice' : title,
                            'message': message,
                            'to_all': toAll,
                            if (!toAll && citizen != null)
                              'recipient_client_id': citizen['id'],
                            'send_sms': sendSms,
                          },
                        );
                        final count = res.data?['recipient_count'] ?? 0;
                        successMessage = 'Notification sent to $count citizen account(s).';
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } on DioException catch (e) {
                        final msg = (e.response?.data is Map)
                            ? (e.response!.data['message'] ?? 'Failed to send notification')
                            : 'Failed to send notification';
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(content: Text(msg.toString())),
                          );
                        }
                        if (dialogContext.mounted) {
                          setModalState(() => sending = false);
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              icon: sending
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.notifications_active_outlined, size: 16),
              label: const Text('Send'),
            ),
          ],
        ),
      ),
    );

    titleCtrl.dispose();
    messageCtrl.dispose();

    if (sent == true && mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(successMessage ?? 'Notification sent.')),
      );
    }
  }

  Future<void> _showUserFormDialog({Map<String, dynamic>? user}) async {
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    final formKey = GlobalKey<FormState>();
    final fullNameCtrl = TextEditingController(text: '${user?['full_name'] ?? ''}');
    final emailCtrl = TextEditingController(text: '${user?['email'] ?? ''}');
    final passwordCtrl = TextEditingController();
    var role = '${user?['role'] ?? 'STAFF'}';
    final districtOptions = kRwandaDistricts.keys.toSet().toList()..sort();
    final storedDistrict = '${user?['district'] ?? ''}'.trim();
    var district = districtOptions.contains(storedDistrict) ? storedDistrict : '';
    var saving = false;
    final isEditing = user != null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setModalState) => AlertDialog(
          title: Text(isEditing ? 'Edit User' : 'Create User'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: fullNameCtrl,
                      enabled: !saving,
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                      ),
                      validator: (value) => (value == null || value.trim().isEmpty)
                          ? 'Full name is required'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: emailCtrl,
                      enabled: !saving,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                      ),
                      validator: (value) => (value == null || value.trim().isEmpty)
                          ? 'Email is required'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: passwordCtrl,
                      enabled: !saving,
                      decoration: InputDecoration(
                        labelText: isEditing
                            ? 'New Password (optional)'
                            : 'Password',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                      ),
                      validator: (value) {
                        if (!isEditing && (value == null || value.trim().isEmpty)) {
                          return 'Password is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: role,
                      decoration: InputDecoration(
                        labelText: 'Role',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'STAFF', child: Text('STAFF')),
                        DropdownMenuItem(
                          value: 'SUPERVISOR',
                          child: Text('SUPERVISOR'),
                        ),
                        DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN')),
                      ],
                      onChanged: saving
                          ? null
                          : (value) {
                              if (value != null) {
                                setModalState(() => role = value);
                              }
                            },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: district,
                      decoration: InputDecoration(
                        labelText: 'District',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('No district'),
                        ),
                        ...districtOptions.map(
                          (entry) => DropdownMenuItem(
                            value: entry,
                            child: Text(entry, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: saving
                          ? null
                          : (value) => setModalState(
                                () => district = value ?? '',
                              ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving
                  ? null
                  : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) {
                        return;
                      }
                      setModalState(() => saving = true);
                      try {
                        final payload = {
                          'full_name': fullNameCtrl.text.trim(),
                          'email': emailCtrl.text.trim(),
                          'role': role,
                          'district': district.isEmpty ? null : district,
                          if (passwordCtrl.text.trim().isNotEmpty)
                            'password': passwordCtrl.text.trim(),
                        };

                        if (isEditing) {
                          await api.patch(
                            '/admin/users/${user['id']}',
                            data: payload,
                          );
                        } else {
                          await api.post('/admin/users', data: payload);
                        }

                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } on DioException catch (e) {
                        final msg = (e.response?.data is Map)
                            ? (e.response!.data['message'] ?? 'Save failed')
                            : 'Save failed';
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(content: Text(msg.toString())),
                          );
                        }
                        setModalState(() => saving = false);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isEditing ? 'Save Changes' : 'Create User'),
            ),
          ],
        ),
      ),
    );

    // Let the dialog route finish detaching its field listeners before disposal.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    fullNameCtrl.dispose();
    emailCtrl.dispose();
    passwordCtrl.dispose();

    if (saved == true) {
      await _load();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            isEditing ? 'User updated.' : 'User created.',
          ),
        ),
      );
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete User'),
        content: Text(
          '${user['full_name'] ?? 'This user'} will be permanently deleted.',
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

    if (confirmed != true) {
      return;
    }

    try {
      await api.delete('/admin/users/${user['id']}');
      await _load();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('${user['full_name'] ?? 'User'} deleted.'),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Delete failed')
          : 'Delete failed';
      messenger.showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<void> _toggleCitizenSuspension(
    Map<String, dynamic> citizen, {
    required bool suspend,
  }) async {
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    String reason = '';

    if (suspend) {
      final reasonCtrl = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Suspend Citizen Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Suspend ${citizen['full_name'] ?? 'this account'}?',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: InputDecoration(
                  labelText: 'Reason (optional)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  isDense: true,
                ),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Suspend'),
            ),
          ],
        ),
      );
      reason = reasonCtrl.text.trim();
      reasonCtrl.dispose();
      if (confirmed != true) return;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Unsuspend Citizen Account'),
          content: Text('Allow ${citizen['full_name'] ?? 'this account'} to log in again?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Unsuspend'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      await api.patch(
        '/admin/client-users/${citizen['id']}/suspension',
        data: {
          'suspended': suspend,
          if (suspend && reason.isNotEmpty) 'reason': reason,
        },
      );
      await _load();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            suspend
                ? '${citizen['full_name'] ?? 'Citizen'} suspended.'
                : '${citizen['full_name'] ?? 'Citizen'} unsuspended.',
          ),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Update failed')
          : 'Update failed';
      messenger.showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<void> _deleteCitizen(Map<String, dynamic> citizen) async {
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Citizen Account'),
        content: Text(
          '${citizen['full_name'] ?? 'This citizen'} will be permanently removed from the database.',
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
    if (confirmed != true) return;

    try {
      await api.delete('/admin/client-users/${citizen['id']}');
      await _load();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('${citizen['full_name'] ?? 'Citizen'} deleted.'),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Delete failed')
          : 'Delete failed';
      messenger.showSnackBar(SnackBar(content: Text(msg.toString())));
    }
  }

  Future<void> _showCitizenDetails(Map<String, dynamic> citizen) async {
    final api = context.read<AuthController>().apiService.client;
    final messenger = ScaffoldMessenger.of(context);
    Map<String, dynamic> detailClient = Map<String, dynamic>.from(citizen);
    var postedItems = <Map<String, dynamic>>[];
    var claimedItems = <Map<String, dynamic>>[];
    var notifications = <Map<String, dynamic>>[];

    try {
      final res = await api.get<Map<String, dynamic>>('/admin/client-users/${citizen['id']}');
      final payload = res.data ?? const <String, dynamic>{};
      final loadedClient = payload['client'];
      if (loadedClient is Map) {
        detailClient = Map<String, dynamic>.from(loadedClient);
      }
      postedItems = _asMapList(payload['posted_items']);
      claimedItems = _asMapList(payload['claimed_items']);
      notifications = _asMapList(payload['notifications']);
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Failed to load citizen details')
          : 'Failed to load citizen details';
      messenger.showSnackBar(SnackBar(content: Text(msg.toString())));
      return;
    }

    final isSuspended =
        detailClient['is_suspended'] == true || detailClient['is_suspended'] == 1;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${detailClient['full_name'] ?? 'Citizen'}'),
        content: SizedBox(
          width: 760,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statTile('Full Name', '${detailClient['full_name'] ?? '-'}'),
                _statTile('Phone', '${detailClient['phone'] ?? '-'}'),
                _statTile('Email', '${detailClient['email'] ?? '-'}'),
                _statTile('Status', isSuspended ? 'Suspended' : 'Active'),
                _statTile('Citizen ID', '${detailClient['id'] ?? '-'}'),
                _statTile(
                  'Created',
                  _userDateTimeLabel(detailClient['created_at']?.toString()),
                ),
                if (isSuspended) ...[
                  _statTile(
                    'Suspended At',
                    _userDateTimeLabel(detailClient['suspended_at']?.toString()),
                  ),
                  _statTile(
                    'Reason',
                    '${detailClient['suspended_reason'] ?? '-'}',
                  ),
                ],
                const SizedBox(height: 8),
                ExpansionTile(
                  initiallyExpanded: postedItems.isNotEmpty,
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  title: Text(
                    'Posted Items (${postedItems.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Items hosted by this citizen and latest meeting location from chat.',
                    style: TextStyle(fontSize: 12),
                  ),
                  children: postedItems.isEmpty
                      ? const [
                          Padding(
                            padding: EdgeInsets.only(bottom: 10),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'No posted items found.',
                                style: TextStyle(color: AppColors.secondary),
                              ),
                            ),
                          ),
                        ]
                      : postedItems.map((item) {
                          final approvedName = '${item['approved_claimer_name'] ?? ''}'.trim();
                          final approvedPhone = '${item['approved_claimer_phone'] ?? ''}'.trim();
                          final approvedLabel = approvedName.isEmpty
                              ? '-'
                              : '$approvedName${approvedPhone.isEmpty ? '' : ' • $approvedPhone'}';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${item['reference_code'] ?? '-'} • ${item['title'] ?? '-'}',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text('Status: ${item['status'] ?? '-'}'),
                                Text(
                                  'Hosted by: ${detailClient['full_name'] ?? '-'}',
                                ),
                                Text(
                                  'Claim approved for: $approvedLabel',
                                ),
                                Text(
                                  'Handover location: ${item['holder_location_text'] ?? '-'}',
                                ),
                                Text(
                                  'Latest chat meeting location: ${_meetingLocationLabel(item)}',
                                ),
                                Text(
                                  'Latest location shared at: ${_userDateTimeLabel(item['latest_meeting_at']?.toString())}',
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                ),
                const SizedBox(height: 8),
                ExpansionTile(
                  initiallyExpanded: claimedItems.isNotEmpty,
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  title: Text(
                    'Claimed Items (${claimedItems.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Items this citizen claimed, including who hosted them and where meeting is planned.',
                    style: TextStyle(fontSize: 12),
                  ),
                  children: claimedItems.isEmpty
                      ? const [
                          Padding(
                            padding: EdgeInsets.only(bottom: 10),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'No claimed items found.',
                                style: TextStyle(color: AppColors.secondary),
                              ),
                            ),
                          ),
                        ]
                      : claimedItems.map((item) {
                          final hostName = '${item['hosted_by_name'] ?? '-'}';
                          final hostPhone = '${item['hosted_by_phone'] ?? ''}'.trim();
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${item['reference_code'] ?? '-'} • ${item['title'] ?? '-'}',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Claim status: ${item['claim_status'] ?? '-'} | Case status: ${item['case_status'] ?? '-'}',
                                ),
                                Text(
                                  'Hosted by: $hostName${hostPhone.isEmpty ? '' : ' • $hostPhone'}',
                                ),
                                Text(
                                  'Handover location: ${item['holder_location_text'] ?? '-'}',
                                ),
                                Text(
                                  'Latest chat meeting location: ${_meetingLocationLabel(item)}',
                                ),
                                Text(
                                  'Claim details: ${_proofSummary(item['proof_answers'])}',
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                ),
                const SizedBox(height: 8),
                ExpansionTile(
                  initiallyExpanded: notifications.isNotEmpty,
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  title: Text(
                    'Admin Notifications (${notifications.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Messages sent to this citizen (separate from chat).',
                    style: TextStyle(fontSize: 12),
                  ),
                  children: notifications.isEmpty
                      ? const [
                          Padding(
                            padding: EdgeInsets.only(bottom: 10),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'No admin notifications yet.',
                                style: TextStyle(color: AppColors.secondary),
                              ),
                            ),
                          ),
                        ]
                      : notifications.map((notification) {
                          final title = '${notification['title'] ?? 'Admin Notice'}';
                          final sentAt =
                              _userDateTimeLabel(notification['created_at']?.toString());
                          final isRead = notification['is_read'] == true ||
                              notification['is_read'] == 1;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text('${notification['message'] ?? '-'}'),
                                const SizedBox(height: 4),
                                Text('Sent by: ${notification['sent_by_name'] ?? '-'}'),
                                Text('Sent at: $sentAt'),
                                Text('Read: ${isRead ? 'Yes' : 'No'}'),
                              ],
                            ),
                          );
                        }).toList(),
                ),
              ],
            ),
          ),
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'notify'),
            icon: const Icon(Icons.notifications_active_outlined, size: 16),
            label: const Text('Send Notice'),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'delete'),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            icon: const Icon(Icons.delete_forever, size: 16),
            label: const Text('Delete'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dialogContext, isSuspended ? 'unsuspend' : 'suspend'),
            style: ElevatedButton.styleFrom(
              backgroundColor: isSuspended ? AppColors.primary : Colors.orange,
              foregroundColor: Colors.white,
            ),
            icon: Icon(isSuspended ? Icons.lock_open : Icons.block, size: 16),
            label: Text(isSuspended ? 'Unsuspend' : 'Suspend'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'close'),
            child: const Text('Close'),
          ),
        ],
      ),
    );

    if (action == 'suspend') {
      await _toggleCitizenSuspension(detailClient, suspend: true);
      return;
    }
    if (action == 'unsuspend') {
      await _toggleCitizenSuspension(detailClient, suspend: false);
      return;
    }
    if (action == 'notify') {
      await _showSendNotificationDialog(citizen: detailClient);
      return;
    }
    if (action == 'delete') {
      await _deleteCitizen(detailClient);
    }
  }

  Future<void> _showUserDetails(Map<String, dynamic> user) async {
    final currentUserId = context.read<AuthController>().user?.id;
    final activeAdminCount = _users.where((entry) {
      return '${entry['role'] ?? ''}'.toUpperCase() == 'ADMIN' &&
          entry['is_active'] == true;
    }).length;
    final isSelectedUserAdmin = '${user['role'] ?? ''}'.toUpperCase() == 'ADMIN';
    final isSelectedUserActive = user['is_active'] == true;
    final isCurrentUser = user['id'] == currentUserId;
    final canDeleteUser =
        !isCurrentUser &&
        !(isSelectedUserAdmin && isSelectedUserActive && activeAdminCount <= 1);

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${user['full_name'] ?? 'User'}'),
        content: SizedBox(
          width: 540,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statTile('Full Name', '${user['full_name'] ?? '-'}'),
                _statTile('Email', '${user['email'] ?? '-'}'),
                _statTile('Role', '${user['role'] ?? '-'}'),
                _statTile('District', '${user['district'] ?? '-'}'),
                _statTile(
                  'Status',
                  user['is_active'] == true ? 'Active' : 'Inactive',
                ),
                _statTile('User ID', '${user['id'] ?? '-'}'),
                _statTile(
                  'Created',
                  _userDateTimeLabel(user['created_at']?.toString()),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (canDeleteUser)
            TextButton.icon(
              onPressed: () => Navigator.pop(dialogContext, 'delete'),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              icon: const Icon(Icons.delete_forever, size: 16),
              label: const Text('Delete'),
            ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'edit'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Edit'),
            ),
          if (!canDeleteUser)
            Text(
              isCurrentUser
                  ? 'Current user cannot be deleted'
                  : 'Last active admin cannot be deleted',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'close'),
            child: const Text('Close'),
          ),
        ],
      ),
    );

    if (action == 'edit') {
      await _showUserFormDialog(user: user);
      return;
    }

    if (action == 'delete') {
      await _deleteUser(user);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final compact = _adminUseCompactScroll(constraints);
        final userListHeight = compact
            ? 320.0
            : _adminViewportTableHeight(constraints, reservedHeight: 120);
        final citizenListHeight = compact
            ? 320.0
            : _adminViewportTableHeight(constraints, reservedHeight: 120);
        final userList = _adminCard(
          title: 'All Users (${_users.length})',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton.icon(
                onPressed: () => _showUserFormDialog(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                icon: const Icon(Icons.person_add_alt_1, size: 16),
                label: const Text('Create User'),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 18),
              ),
            ],
          ),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : SizedBox(
                  height: userListHeight,
                  child: PortalDataTable(
                    minWidth: 980,
                    columns: const [
                      PortalTableColumn(label: 'Full Name'),
                      PortalTableColumn(label: 'Email'),
                      PortalTableColumn(label: 'Role'),
                      PortalTableColumn(label: 'District'),
                      PortalTableColumn(label: 'Status'),
                      PortalTableColumn(label: 'Created'),
                    ],
                    rows: _users.map((u) {
                      return PortalTableRow(
                        onTap: () => _showUserDetails(u),
                        cells: [
                          Text(
                            '${u['full_name'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${u['email'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text('${u['role'] ?? '-'}'),
                          Text(
                            '${u['district'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(u['is_active'] == true ? 'Active' : 'Inactive'),
                          Text(_userDateTimeLabel(u['created_at']?.toString())),
                        ],
                      );
                    }).toList(),
                    emptyLabel: 'No users found.',
                  ),
                ),
        );

        final citizenList = _adminCard(
          title: 'Citizen Accounts (${_citizens.length})',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton.icon(
                onPressed: () => _showSendNotificationDialog(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                icon: const Icon(Icons.notifications_active_outlined, size: 16),
                label: const Text('Notify All'),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 18),
              ),
            ],
          ),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : SizedBox(
                  height: citizenListHeight,
                  child: PortalDataTable(
                    minWidth: 1040,
                    columns: const [
                      PortalTableColumn(label: 'Full Name'),
                      PortalTableColumn(label: 'Phone'),
                      PortalTableColumn(label: 'Email'),
                      PortalTableColumn(label: 'Status'),
                      PortalTableColumn(label: 'Suspended'),
                      PortalTableColumn(label: 'Created'),
                    ],
                    rows: _citizens.map((c) {
                      final isSuspended =
                          c['is_suspended'] == true || c['is_suspended'] == 1;
                      return PortalTableRow(
                        onTap: () => _showCitizenDetails(c),
                        cells: [
                          Text(
                            '${c['full_name'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text('${c['phone'] ?? '-'}'),
                          Text(
                            '${c['email'] ?? '-'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(isSuspended ? 'Suspended' : 'Active'),
                          Text(
                            isSuspended
                                ? _userDateTimeLabel(c['suspended_at']?.toString())
                                : '-',
                          ),
                          Text(_userDateTimeLabel(c['created_at']?.toString())),
                        ],
                      );
                    }).toList(),
                    emptyLabel: 'No citizen accounts found.',
                  ),
                ),
        );

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_loadError != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withAlpha(15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.danger.withAlpha(80)),
                  ),
                  child: Text(
                    _loadError!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              userList,
              const SizedBox(height: 14),
              citizenList,
            ],
          ),
        );
      },
    );
  }
}

// ─── Registry (Collections + Entries) ────────────────────────────────────────

class _RegistryManagementPage extends StatefulWidget {
  const _RegistryManagementPage();
  @override
  State<_RegistryManagementPage> createState() => _RegistryManagementPageState();
}

class _RegistryManagementPageState extends State<_RegistryManagementPage> {
  // null = collections list; non-null = drilled into a collection
  Map<String, dynamic>? _selectedCollection;

  @override
  Widget build(BuildContext context) {
    if (_selectedCollection != null) {
      return _RegistryEntriesView(
        collection: _selectedCollection!,
        onBack: () => setState(() => _selectedCollection = null),
      );
    }
    return _RegistryCollectionsView(
      onOpen: (col) => setState(() => _selectedCollection = col),
    );
  }
}

// ── Collections list ──────────────────────────────────────────────────────────

class _RegistryCollectionsView extends StatefulWidget {
  const _RegistryCollectionsView({required this.onOpen});
  final void Function(Map<String, dynamic> col) onOpen;

  @override
  State<_RegistryCollectionsView> createState() => _RegistryCollectionsViewState();
}

class _RegistryCollectionsViewState extends State<_RegistryCollectionsView> {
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
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AuthController>().apiService.client
          .get<List<dynamic>>('/admin/registry/collections');
      if (mounted) {
        setState(() {
          _collections = (res.data ?? []).map((e) => e as Map<String, dynamic>).toList();
          _loading = false;
        });
      }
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
      String? documentNumberCharset,
      bool? requiresPassportExpiry,
      bool? requiresDrivingCategories,
      bool? requiresBankAccountNumber,
    }) {
      return RegistryCollectionRules(
        itemType: rules.itemType,
        documentNumberMaxLength: rules.documentNumberMaxLength,
        documentNumberCharset:
            documentNumberCharset ?? rules.documentNumberCharset,
        requiresPassportExpiry:
            requiresPassportExpiry ?? rules.requiresPassportExpiry,
        requiresDrivingCategories:
            requiresDrivingCategories ?? rules.requiresDrivingCategories,
        requiresBankAccountNumber:
            requiresBankAccountNumber ?? rules.requiresBankAccountNumber,
        bankAccountNumberMaxLength: rules.bankAccountNumberMaxLength,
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

  Future<void> _createCollection() async {
    final api = context.read<AuthController>().apiService.client;
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String itemType = 'NATIONAL_ID';
    var collectionRules = RegistryCollectionRules.defaultsForType(itemType);
    final docLimitCtrl = TextEditingController(
      text: '${collectionRules.documentNumberMaxLength}',
    );
    final bankNumberLimitCtrl = TextEditingController(
      text: '${collectionRules.bankAccountNumberMaxLength ?? 16}',
    );
    bool saving = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
        title: const Text('New Registry Collection'),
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
                  hintText: 'e.g. University of Rwanda Student Cards 2024',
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
                decoration: InputDecoration(
                  labelText: 'Description (optional)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  isDense: true,
                ),
                maxLines: 2,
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
            child: saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Create'),
          ),
        ],
      )),
    );

    nameCtrl.dispose();
    descCtrl.dispose();
    docLimitCtrl.dispose();
    bankNumberLimitCtrl.dispose();
    if (created == true) _load();
  }

  Future<void> _editCollection(Map<String, dynamic> col) async {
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

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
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
            child: saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
          ),
        ],
      )),
    );

    nameCtrl.dispose();
    descCtrl.dispose();
    docLimitCtrl.dispose();
    bankNumberLimitCtrl.dispose();
    if (updated == true) _load();
  }

  Future<void> _manageCollectionAccess(Map<String, dynamic> col) async {
    final api = context.read<AuthController>().apiService.client;
    List<Map<String, dynamic>> users = const [];
    try {
      final res = await api.get<Map<String, dynamic>>('/admin/users');
      users = ((res.data?['data'] ?? []) as List)
          .map((entry) => entry as Map<String, dynamic>)
          .where((entry) =>
              '${entry['role'] ?? ''}'.toUpperCase() == 'STAFF' &&
              (entry['is_active'] == true || entry['is_active'] == 1))
          .toList()
        ..sort((left, right) => '${left['full_name'] ?? ''}'
            .toLowerCase()
            .compareTo('${right['full_name'] ?? ''}'.toLowerCase()));
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.response?.data is Map)
          ? e.response!.data['message'] ?? 'Failed to load staff'
          : 'Failed to load staff';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg.toString())),
      );
      return;
    }

    final selectedIds = ((col['allowed_user_ids'] as List?) ?? const [])
        .map((entry) => int.tryParse('$entry'))
        .whereType<int>()
        .toSet();
    bool saving = false;

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text('Access for "${col['name']}"'),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlueFill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Leave this empty to keep the collection open to all staff. Checked staff are allowed to open this collection. Unchecked staff will not see or open it. Matching still remains global.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.primary,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 320,
                  child: SingleChildScrollView(
                    child: Column(
                      children: users.map((user) {
                        final userId = (user['id'] as num).toInt();
                        final checked = selectedIds.contains(userId);
                        return CheckboxListTile(
                          value: checked,
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text('${user['full_name'] ?? 'Staff'}'),
                          subtitle: Text('${user['email'] ?? '-'}'),
                          onChanged: saving
                              ? null
                              : (value) {
                                  setModalState(() {
                                    if (value == true) {
                                      selectedIds.add(userId);
                                    } else {
                                      selectedIds.remove(userId);
                                    }
                                  });
                                },
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setModalState(() => saving = true);
                      try {
                        await api.patch('/admin/registry/collections/${col['id']}', data: {
                          'allowed_user_ids': selectedIds.toList()..sort(),
                        });
                        if (ctx.mounted) {
                          Navigator.pop(ctx, true);
                        }
                      } on DioException catch (e) {
                        final msg = (e.response?.data is Map)
                            ? e.response!.data['message'] ?? 'Failed'
                            : 'Failed';
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(msg.toString())),
                          );
                        }
                        setModalState(() => saving = false);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save Access'),
            ),
          ],
        ),
      ),
    );

    if (updated == true) {
      _load();
    }
  }

  Future<void> _deleteCollection(Map<String, dynamic> col) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${col['name']}"?'),
        content: const Text('This collection must be empty before it can be deleted.'),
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
    return _adminCard(
      title: 'Registry Collections',
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh, size: 18), tooltip: 'Refresh'),
          const SizedBox(width: 4),
          ElevatedButton.icon(
            onPressed: _createCollection,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('New Collection'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
          ),
        ],
      ),
      child: Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _collections.isEmpty
            ? const Center(child: Text('No collections yet. Create one above.', style: TextStyle(color: Colors.grey)))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Collections keep student cards and other sensitive documents separated by organisation, school, or batch.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: LayoutBuilder(builder: (ctx, constraints) {
                      final width = constraints.maxWidth;
                      final columns = width >= 1360
                          ? 4
                          : width >= 1080
                          ? 3
                          : width >= 700
                          ? 2
                          : 1;
                      final ratio = columns == 1
                          ? 3.0
                          : columns == 4
                          ? 1.22
                          : 1.42;
                      return GridView.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: ratio,
                        ),
                        itemCount: _collections.length,
                        itemBuilder: (ctx, index) {
                           final col = _collections[index];
                           final count = (col['entry_count'] ?? 0) as num;
                           final type = (col['item_type'] as String? ?? '').toUpperCase();
                           final color = _typeColors[type] ?? AppColors.primary;
                           final owner = (col['created_by_name'] as String? ?? '').trim();
                           final canEdit = _canEditCollection(col);
                           final canDelete = _canDeleteCollection(col);
                           final allowedUserNames = ((col['allowed_user_names'] as List?) ?? const [])
                               .map((entry) => '$entry')
                               .where((entry) => entry.trim().isNotEmpty)
                               .toList();
                           final isRestricted = col['is_restricted'] == true;
                           return InkWell(
                             borderRadius: BorderRadius.circular(12),
                             onTap: () => _openCollection(col),
                             child: Container(
                               padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: color.withAlpha(60)),
                                boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 6, offset: const Offset(0, 2))],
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
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(color: color.withAlpha(18), borderRadius: BorderRadius.circular(6)),
                                              child: Text(
                                                type,
                                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (isRestricted)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFFF4E5),
                                                  borderRadius: BorderRadius.circular(6),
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
                                      PopupMenuButton<String>(
                                        onSelected: (v) {
                                          if (v == 'access') _manageCollectionAccess(col);
                                          if (v == 'edit') _editCollection(col);
                                          if (v == 'delete') _deleteCollection(col);
                                        },
                                        itemBuilder: (_) => [
                                          const PopupMenuItem(
                                            value: 'access',
                                            child: Row(
                                              children: [
                                                Icon(Icons.lock_outline, size: 16),
                                                SizedBox(width: 8),
                                                Text('Access'),
                                              ],
                                            ),
                                          ),
                                          if (canEdit)
                                            const PopupMenuItem(
                                              value: 'edit',
                                              child: Row(
                                                children: [
                                                  Icon(Icons.edit_outlined, size: 16),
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
                                                  Icon(Icons.delete_outline, size: 16, color: Colors.red),
                                                  SizedBox(width: 8),
                                                  Text('Delete', style: TextStyle(color: Colors.red)),
                                                ],
                                              ),
                                            ),
                                        ],
                                        child: const Icon(Icons.more_vert, size: 18, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    col['name'] as String? ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if ((col['description'] as String? ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      col['description'] as String,
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  if (owner.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      'Owner: $owner',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  if (isRestricted && allowedUserNames.isNotEmpty) ...[
                                    const SizedBox(height: 6),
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
                                      Icon(Icons.people_outline, size: 14, color: color),
                                      const SizedBox(width: 6),
                                      Text('$count entries', style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w600)),
                                      const Spacer(),
                                      const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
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

// ── Entries within a collection ───────────────────────────────────────────────

class _RegistryEntriesView extends StatefulWidget {
  const _RegistryEntriesView({required this.collection, required this.onBack});
  final Map<String, dynamic> collection;
  final VoidCallback onBack;

  @override
  State<_RegistryEntriesView> createState() => _RegistryEntriesViewState();
}

class _RegistryEntriesViewState extends State<_RegistryEntriesView> {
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
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int get _collectionId => (widget.collection['id'] as num).toInt();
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
        'collection_id': _collectionId,
        'pageSize': 300,
        if (_searchCtrl.text.trim().isNotEmpty) 'q': _searchCtrl.text.trim(),
      });
      if (mounted) {
        setState(() {
          _rows = ((res.data?['data'] ?? []) as List).map((e) => e as Map<String, dynamic>).toList();
          _loading = false;
        });
      }
    } on DioException catch (e) {
      if (mounted) setState(() { _error = (e.response?.data is Map) ? e.response!.data['message'] ?? 'Failed' : 'Failed'; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Failed to load entries'; _loading = false; });
    }
  }

  Future<void> _addEntry() async {
    final api = context.read<AuthController>().apiService.client;
    final formKey = GlobalKey<FormState>();
    final docNumCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final expiryCtrl = TextEditingController();
    final bankAccountCtrl = TextEditingController();
    final institutionCtrl = TextEditingController();
    final drivingCategories = <String>{};
    bool saving = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
        title: Text('Add Entry to "${widget.collection['name']}"'),
        content: SizedBox(
          width: 480,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.lightBlueFill, borderRadius: BorderRadius.circular(8)),
                    child: Text('Type: $_itemType', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                  ),
                  const SizedBox(height: 12),
                  Builder(builder: (bCtx) {
                    final rules = _collectionRules;
                    return TextFormField(
                      controller: docNumCtrl,
                      enabled: !saving,
                      keyboardType: rules.documentKeyboardType,
                      inputFormatters: rules.documentInputFormatters,
                      maxLength: rules.documentNumberMaxLength,
                      decoration: InputDecoration(
                        labelText: 'Document Number *',
                        hintText: rules.documentHint,
                        counterText: '',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        isDense: true,
                      ),
                      validator: rules.validateDocumentNumber,
                    );
                  }),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    enabled: !saving,
                    decoration: InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneCtrl,
                    enabled: !saving,
                    decoration: InputDecoration(labelText: 'Phone *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailCtrl,
                    enabled: !saving,
                    decoration: InputDecoration(labelText: 'Email (optional)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                  ),
                  if (_itemType == 'PASSPORT' &&
                      _collectionRules.requiresPassportExpiry) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: expiryCtrl,
                      enabled: !saving,
                      decoration: InputDecoration(labelText: 'Passport Expiry Date *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'Required' : null,
                    ),
                  ],
                  if (_itemType == 'BANK_CARD' &&
                      _collectionRules.requiresBankAccountNumber) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: bankAccountCtrl,
                      enabled: !saving,
                      maxLength: _collectionRules.bankAccountNumberMaxLength,
                      decoration: InputDecoration(labelText: 'Bank Number *', counterText: '', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'Required' : null,
                    ),
                  ],
                  if (_itemType == 'DRIVING_LICENCE' &&
                      _collectionRules.requiresDrivingCategories) ...[
                    const SizedBox(height: 12),
                    const Text('Driving Categories *', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: ['A', 'B', 'C', 'D', 'E', 'F'].map((value) {
                        return FilterChip(
                          selected: drivingCategories.contains(value),
                          label: Text(value),
                          onSelected: saving
                              ? null
                              : (selected) {
                                  set(() {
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
                  ],
                  if (_itemType == 'STUDENT_CARD') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: institutionCtrl,
                      enabled: !saving,
                      decoration: InputDecoration(labelText: 'Institution Name (optional)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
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
                rules: _collectionRules,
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
                  'collection_id': _collectionId,
                  'document_type': _itemType,
                  'document_number': docNumCtrl.text.trim(),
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
      )),
    );

    if (created == true) _load();
  }

  Future<void> _editEntry(Map<String, dynamic> row) async {
    final api = context.read<AuthController>().apiService.client;
    final formKey = GlobalKey<FormState>();
    final docNumCtrl = TextEditingController(text: '${row['document_number'] ?? ''}');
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

    final updated = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
        title: Text('Edit Entry in "${widget.collection['name']}"'),
        content: SizedBox(
          width: 480,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.lightBlueFill, borderRadius: BorderRadius.circular(8)),
                    child: Text('Type: $_itemType', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                  ),
                  const SizedBox(height: 12),
                  Builder(builder: (bCtx) {
                    final rules = _collectionRules;
                    return TextFormField(
                      controller: docNumCtrl,
                      enabled: !saving,
                      keyboardType: rules.documentKeyboardType,
                      inputFormatters: rules.documentInputFormatters,
                      maxLength: rules.documentNumberMaxLength,
                      decoration: InputDecoration(
                        labelText: 'Document Number *',
                        hintText: rules.documentHint,
                        counterText: '',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        isDense: true,
                      ),
                      validator: rules.validateDocumentNumber,
                    );
                  }),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    enabled: !saving,
                    decoration: InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneCtrl,
                    enabled: !saving,
                    decoration: InputDecoration(labelText: 'Phone *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailCtrl,
                    enabled: !saving,
                    decoration: InputDecoration(labelText: 'Email (optional)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                  ),
                  if (_itemType == 'PASSPORT' &&
                      _collectionRules.requiresPassportExpiry) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: expiryCtrl,
                      enabled: !saving,
                      decoration: InputDecoration(labelText: 'Passport Expiry Date *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'Required' : null,
                    ),
                  ],
                  if (_itemType == 'BANK_CARD' &&
                      _collectionRules.requiresBankAccountNumber) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: bankAccountCtrl,
                      enabled: !saving,
                      maxLength: _collectionRules.bankAccountNumberMaxLength,
                      decoration: InputDecoration(labelText: 'Bank Number *', counterText: '', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
                      validator: (value) => (value == null || value.trim().isEmpty) ? 'Required' : null,
                    ),
                  ],
                  if (_itemType == 'DRIVING_LICENCE' &&
                      _collectionRules.requiresDrivingCategories) ...[
                    const SizedBox(height: 12),
                    const Text('Driving Categories *', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: ['A', 'B', 'C', 'D', 'E', 'F'].map((value) {
                        return FilterChip(
                          selected: drivingCategories.contains(value),
                          label: Text(value),
                          onSelected: saving
                              ? null
                              : (selected) {
                                  set(() {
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
                  ],
                  if (_itemType == 'STUDENT_CARD') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: institutionCtrl,
                      enabled: !saving,
                      decoration: InputDecoration(labelText: 'Institution Name (optional)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true),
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
                rules: _collectionRules,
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
                  'document_number': docNumCtrl.text.trim(),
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
      )),
    );

    if (updated == true) _load();
  }

  Future<void> _deleteEntry(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entry'),
        content: Text('Remove ${row['full_name'] ?? 'this entry'} from the registry?'),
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
          width: 480,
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
                _detailRow('Created At', _formatAdminDateTimeValue(row['created_at'])),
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
      final compact = _adminUseCompactScroll(constraints);
      final tableHeight = compact ? 320.0 : _adminViewportTableHeight(constraints, reservedHeight: 200);

      final tableBody = _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
          : PortalDataTable(
              minWidth: 860,
              columns: const [
                PortalTableColumn(label: 'Full Name'),
                PortalTableColumn(label: 'Document Number'),
                PortalTableColumn(label: 'Phone'),
                PortalTableColumn(label: 'Email'),
                PortalTableColumn(label: 'Source'),
                PortalTableColumn(label: ''),
              ],
              rows: _rows.map((r) => PortalTableRow(
                onTap: () => _showEntryDetails(r),
                cells: [
                  Text('${r['full_name'] ?? '-'}'),
                  Text('${r['document_number'] ?? '-'}'),
                  Text('${r['phone'] ?? '-'}'),
                  Text('${r['email'] ?? '-'}'),
                  Text('${r['source'] ?? '-'}'),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 16, color: AppColors.primary),
                        tooltip: 'Edit entry',
                        onPressed: () => _editEntry(r),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                        tooltip: 'Delete entry',
                        onPressed: () => _deleteEntry(r),
                      ),
                    ],
                  ),
                ],
              )).toList(),
              emptyLabel: 'No entries in this collection.',
            );

      final header = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TextButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('All Collections'),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
              const SizedBox(width: 8),
              Expanded(child: Text(widget.collection['name'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    labelText: 'Search entries',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 18),
                  ),
                  onSubmitted: (_) => _load(),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.search, size: 16),
                label: const Text('Search'),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              ),
              ElevatedButton.icon(
                onPressed: _addEntry,
                icon: const Icon(Icons.person_add, size: 16),
                label: const Text('Add Entry'),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('${_rows.length} entries · Type: $_itemType', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          const Text('Hover a row and click it to view full entry details.', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 8),
        ],
      );

      return _adminCard(
        title: '${widget.collection['name']}',
        action: IconButton(onPressed: _load, icon: const Icon(Icons.refresh, size: 18)),
        child: compact
            ? SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [header, SizedBox(height: tableHeight, child: tableBody)]))
            : Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    header,
                    const SizedBox(height: 8),
                    Expanded(child: tableBody),
                  ],
                ),
              ),
      );
    });
  }
}

// ─── Audit Logs ───────────────────────────────────────────────────────────────

class _AuditLogPage extends StatefulWidget {
  const _AuditLogPage();
  @override
  State<_AuditLogPage> createState() => _AuditLogPageState();
}

class _AuditLogPageState extends State<_AuditLogPage> {
  final _caseIdCtrl = TextEditingController();
  bool _loading = false;
  List<Map<String, dynamic>> _logs = const [];
  String? _caseReference;
  String? _caseTitle;
  String? _searchError;

  String _formatAuditDetails(dynamic value) {
    if (value == null) {
      return '-';
    }
    if (value is Map || value is List) {
      final text = const JsonEncoder.withIndent('  ').convert(value);
      return text.trim().isEmpty ? '-' : text;
    }
    final text = value.toString().trim();
    return text.isEmpty ? '-' : text;
  }

  Future<void> _search() async {
    final query = _caseIdCtrl.text.trim();
    if (query.isEmpty) return;
    setState(() => _loading = true);
    final api = context.read<AuthController>().apiService.client;
    try {
      final res = await api.get<Map<String, dynamic>>('/cases/$query/audit');
      final caseData = res.data?['case'] as Map<String, dynamic>?;
      setState(() {
        _caseReference = caseData?['reference_code']?.toString();
        _caseTitle = caseData?['title']?.toString();
        _searchError = null;
        _logs = (((res.data?['logs']) as List?) ?? const [])
            .map((e) => e as Map<String, dynamic>)
            .toList();
      });
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'No logs found.')
          : 'No logs found.';
      setState(() {
        _caseReference = null;
        _caseTitle = null;
        _logs = const [];
        _searchError = msg.toString();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _adminUseCompactScroll(constraints);
        final listHeight = compact
            ? 300.0
            : _adminViewportTableHeight(constraints, reservedHeight: 180);
        final header = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _caseIdCtrl,
                    decoration: InputDecoration(
                      labelText: 'Case ID or Reference Code',
                      hintText: 'Example: 5 or RWF-2026-00005',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: _search,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Load'),
                ),
              ],
            ),
            if (_caseReference != null || _caseTitle != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.lightBlueFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_caseReference ?? '-'}${_caseTitle == null ? '' : ' • ${_caseTitle!}'}',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (_searchError != null) ...[
              const SizedBox(height: 12),
              Text(
                _searchError!,
                style: const TextStyle(color: Colors.red),
              ),
            ],
            const SizedBox(height: 16),
          ],
        );
        final list = _loading
            ? const Center(child: CircularProgressIndicator())
            : _logs.isEmpty
            ? Center(
                child: Text(
                  _searchError ?? 'No logs found.',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              )
            : ListView.separated(
                itemCount: _logs.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final l = _logs[i];
                  final details = _formatAuditDetails(l['details']);
                  return HoverListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.history,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      l['action']?.toString() ?? '–',
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        Text(
                          l['timestamp']?.toString() ?? '–',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                        ),
                        if ((l['user_name']?.toString().isNotEmpty ?? false))
                          Text(
                            'By ${l['user_name']}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[700],
                            ),
                          ),
                        if (details != '-') ...[
                          const SizedBox(height: 4),
                          Text(
                            details,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[800],
                            ),
                          ),
                        ],
                      ],
                    ),
                    trailing: (l['ip_address']?.toString().isNotEmpty ?? false)
                        ? Text(
                            l['ip_address'].toString(),
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[600],
                            ),
                          )
                        : null,
                  );
                },
              );
        return _adminCard(
          title: 'Audit Logs',
          child: Expanded(
            child: compact
                ? SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        header,
                        SizedBox(height: listHeight, child: list),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      header,
                      Expanded(child: list),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
