import 'package:app/core/constants/app_colors.dart';
import 'package:app/core/constants/rwanda_locations.dart';
import 'package:app/core/network/api_service.dart';
import 'package:app/core/utils/photo_url.dart';
import 'package:app/features/public/chat_screen.dart';
import 'package:app/features/public/client_auth_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

const List<String> _kCitizenItemTypes = [
  'WALLET', 'BAG', 'GLASSES', 'KEYS', 'PHONE', 'OTHER'
];

const Map<String, String> _kCitizenItemTypeLabels = {
  'WALLET': 'Wallet',
  'BAG': 'Bag',
  'GLASSES': 'Glasses',
  'KEYS': 'Keys',
  'PHONE': 'Phone',
  'OTHER': 'Other',
};

// ─── Nav item model ───────────────────────────────────────────────────────────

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

// ─── Shell ────────────────────────────────────────────────────────────────────

class CitizenDashboard extends StatefulWidget {
  const CitizenDashboard({super.key});

  @override
  State<CitizenDashboard> createState() => _CitizenDashboardState();
}

class _CitizenDashboardState extends State<CitizenDashboard> {
  int _selectedIndex = 0;
  bool _authReady = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAuth());
  }

  Future<void> _checkAuth() async {
    final clientAuth = getClientAuth(context.read<ApiService>());
    if (!clientAuth.isLoggedIn) {
      final loggedIn = await showClientAuthDialog(
        context,
        message: 'Sign in to access your dashboard.',
      );
      if (!loggedIn && mounted) {
        Navigator.of(context).maybePop();
        return;
      }
    }
    if (mounted) setState(() => _authReady = true);
  }

  void _signOut() {
    getClientAuth(context.read<ApiService>()).logout();
    if (mounted) context.go('/public');
  }

  @override
  Widget build(BuildContext context) {
    if (!_authReady) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    final clientAuth = getClientAuth(context.read<ApiService>());
    final user = clientAuth.clientUser;
    final name = user?['full_name'] as String? ?? 'Citizen';
    final phone = user?['phone'] as String? ?? '';
    final initials = name
        .trim()
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();

    final destinations = <_NavItem>[
      _NavItem(
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard,
        label: 'Overview',
        page: _CitizenOverviewPage(
          onGoToItems: () => setState(() => _selectedIndex = 1),
          onGoToChats: () => setState(() => _selectedIndex = 2),
          onPostItem: _pushPostItem,
        ),
      ),
      _NavItem(
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2,
        label: 'My Items',
        page: _CitizenMyItemsPage(onPostItem: _pushPostItem),
      ),
      _NavItem(
        icon: Icons.chat_bubble_outline,
        activeIcon: Icons.chat_bubble,
        label: 'Chats',
        page: const _CitizenChatsPage(),
      ),
      _NavItem(
        icon: Icons.notifications_none,
        activeIcon: Icons.notifications,
        label: 'Notices',
        page: const _CitizenNotificationsPage(),
      ),
      _NavItem(
        icon: Icons.person_outline,
        activeIcon: Icons.person,
        label: 'Profile',
        page: _CitizenProfilePage(onSignOut: _signOut),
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
                'My Dashboard',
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
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (phone.isNotEmpty)
                    Text(
                      phone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 11),
                    ),
                ],
              ),
            ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: ElevatedButton.icon(
              onPressed: _pushPostItem,
              icon: const Icon(Icons.add_circle_outline,
                  size: 16, color: Color(0xFF1C2B36)),
              label: const Text(
                'Post Found Item',
                style: TextStyle(
                    color: Color(0xFF1C2B36),
                    fontSize: 13,
                    fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: OutlinedButton.icon(
              onPressed: _signOut,
              icon: const Icon(Icons.logout, size: 16, color: Colors.white),
              label: const Text(
                'Sign Out',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.white54),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: isNarrow
          ? _buildContent(destinations)
          : _buildSideNavLayout(destinations, name, phone, initials),
      bottomNavigationBar: isNarrow
          ? NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) =>
                  setState(() => _selectedIndex = i),
              destinations: destinations
                  .map((d) => NavigationDestination(
                        icon: Icon(d.icon),
                        selectedIcon:
                            Icon(d.activeIcon, color: AppColors.primary),
                        label: d.label,
                      ))
                  .toList(),
            )
          : null,
    );
  }

  Future<void> _pushPostItem() async {
    await context.push('/post-item');
    if (mounted) setState(() {});
  }

  Widget _buildContent(List<_NavItem> destinations) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: KeyedSubtree(
        key: ValueKey<int>(_selectedIndex),
        child: destinations[_selectedIndex].page,
      ),
    );
  }

  Widget _buildSideNavLayout(
    List<_NavItem> destinations,
    String name,
    String phone,
    String initials,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Sidebar ──────────────────────────────────────────────────
        Container(
          width: 220,
          height: double.infinity,
          color: Colors.white,
          child: Column(
            children: [
              // User card
              Container(
                padding: const EdgeInsets.all(20),
                color: AppColors.lightBlueFill,
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.primary,
                      child: Text(
                        initials.isEmpty ? '?' : initials,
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
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (phone.isNotEmpty)
                            Text(
                              phone,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Nav items
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                      vertical: 4, horizontal: 8),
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
                            borderRadius: BorderRadius.circular(10)),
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
                        onTap: () =>
                            setState(() => _selectedIndex = i),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 0),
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
        // ── Main content ─────────────────────────────────────────────
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: KeyedSubtree(
              key: ValueKey<int>(_selectedIndex),
              child: destinations[_selectedIndex].page,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Status helpers ───────────────────────────────────────────────────────────

Color _statusColor(String status) {
  switch (status.toUpperCase()) {
    case 'UNMATCHED':
      return Colors.grey.shade600;
    case 'NOTIFIED':
      return AppColors.primary;
    case 'CLAIM_SUBMITTED':
      return AppColors.accent;
    case 'READY_FOR_PICKUP':
      return AppColors.success;
    case 'CLOSED':
      return Colors.grey.shade400;
    case 'DISPUTE':
      return AppColors.danger;
    default:
      return AppColors.textSecondary;
  }
}

String _statusLabel(String status) {
  switch (status.toUpperCase()) {
    case 'UNMATCHED':
      return 'Waiting for Claims';
    case 'NOTIFIED':
      return 'Owner Notified';
    case 'CLAIM_SUBMITTED':
      return 'Claim Submitted';
    case 'READY_FOR_PICKUP':
      return 'Ready for Pickup';
    case 'CLOSED':
      return 'Closed';
    case 'DISPUTE':
      return 'Under Dispute';
    default:
      return status
          .toLowerCase()
          .split('_')
          .map((w) =>
              w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');
  }
}

bool _canChat(String status) {
  const s = {'CLAIM_SUBMITTED', 'READY_FOR_PICKUP', 'DISPUTE'};
  return s.contains(status.toUpperCase());
}

bool _canDelete(String status) {
  return status.trim().isNotEmpty;
}

bool _isTruthy(dynamic value) {
  if (value == true) return true;
  if (value is num) return value != 0;
  final normalized = value?.toString().trim().toLowerCase();
  return normalized == '1' || normalized == 'true' || normalized == 'yes';
}

// ─── Overview Page ────────────────────────────────────────────────────────────

class _CitizenOverviewPage extends StatefulWidget {
  const _CitizenOverviewPage({
    required this.onGoToItems,
    required this.onGoToChats,
    required this.onPostItem,
  });

  final VoidCallback onGoToItems;
  final VoidCallback onGoToChats;
  final Future<void> Function() onPostItem;

  @override
  State<_CitizenOverviewPage> createState() => _CitizenOverviewPageState();
}

class _CitizenOverviewPageState extends State<_CitizenOverviewPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final api = context.read<ApiService>();
      final token = getClientAuth(api).clientToken;
      final res = await api.client.get<List<dynamic>>(
        '/client/items',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (mounted) {
        setState(() {
          _items = (res.data ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.length;
    final active = _items
        .where((i) => _canChat(i['status'] as String? ?? ''))
        .length;
    final waiting = _items
        .where((i) =>
            (i['status'] as String? ?? '').toUpperCase() == 'UNMATCHED')
        .length;
    final closed = _items
        .where((i) =>
            (i['status'] as String? ?? '').toUpperCase() == 'CLOSED')
        .length;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Welcome to your Dashboard',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Post items you found, track claims and chat with owners.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: widget.onPostItem,
                  icon: const Icon(Icons.add_circle_outline,
                      size: 16, color: Color(0xFF1C2B36)),
                  label: const Text(
                    'Post a Found Item',
                    style: TextStyle(
                        color: Color(0xFF1C2B36),
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Stats
          const Text(
            'Summary',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(
                child: Padding(
              padding: EdgeInsets.all(24),
              child:
                  CircularProgressIndicator(color: AppColors.primary),
            ))
          else
            Row(
              children: [
                _statCard('Total Posted', total, Icons.inventory_2_outlined,
                    AppColors.primary),
                const SizedBox(width: 10),
                _statCard('With Active Chat', active,
                    Icons.chat_bubble_outline, AppColors.secondary,
                    onTap: widget.onGoToChats),
                const SizedBox(width: 10),
                _statCard('Waiting', waiting, Icons.hourglass_top,
                    Colors.grey.shade600),
                const SizedBox(width: 10),
                _statCard(
                    'Closed', closed, Icons.check_circle_outline, AppColors.success),
              ],
            ),
          const SizedBox(height: 24),

          // Recent items
          if (_items.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent Items',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary),
                ),
                TextButton(
                  onPressed: widget.onGoToItems,
                  child: const Text('View All'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._items.take(3).map((item) => _MiniItemCard(
                  item: item,
                  onChat: () => _openChat(context, item),
                )),
          ],
        ],
      ),
    );
  }

  void _openChat(BuildContext context, Map<String, dynamic> item) {
    showFloatingChatWindow(
      context,
      caseId: item['id'] as int,
      caseTitle: item['title'] as String? ?? 'Chat',
      holderLocationText: item['holder_location_text'] as String?,
      isMyItem: true,
      initialCaseStatus: item['status'] as String?,
      counterpartName: item['claimer_name'] as String?,
      counterpartPhone: item['claimer_phone'] as String?,
      initialHandoverConfirmationRequestedAt:
          item['handover_confirmation_requested_at'] as String?,
      initialHandoverConfirmationRequestedByClientId:
          item['handover_confirmation_requested_by_client_id'] as int?,
    );
  }

  Widget _statCard(String label, int value, IconData icon, Color color,
      {VoidCallback? onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: onTap != null
                ? Border.all(color: color.withAlpha(60))
                : null,
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withAlpha(10),
                  blurRadius: 4,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 6),
              Text(
                '$value',
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold, color: color),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
              if (onTap != null) ...[
                const SizedBox(height: 4),
                Icon(Icons.arrow_forward_ios, size: 10, color: color.withAlpha(160)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ─── My Items Page ────────────────────────────────────────────────────────────

class _CitizenMyItemsPage extends StatefulWidget {
  const _CitizenMyItemsPage({required this.onPostItem});
  final Future<void> Function() onPostItem;

  @override
  State<_CitizenMyItemsPage> createState() => _CitizenMyItemsPageState();
}

class _CitizenMyItemsPageState extends State<_CitizenMyItemsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<ApiService>();
      final token = getClientAuth(api).clientToken;
      final res = await api.client.get<List<dynamic>>(
        '/client/items',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (mounted) {
        setState(() {
          _items = (res.data ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _loading = false;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.response?.data is Map
              ? e.response!.data['message']?.toString() ??
                  'Failed to load items'
              : 'Failed to load items';
          _loading = false;
        });
      }
    }
  }

  Future<void> _delete(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
        title: const Text('Remove Item',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content:
            const Text('Remove this posted item? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final api = context.read<ApiService>();
      final token = getClientAuth(api).clientToken;
      await api.client.delete(
        '/client/items/$id',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await _load();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.response?.data is Map
              ? e.response!.data['message']?.toString() ??
                  'Could not remove item'
              : 'Could not remove item'),
          backgroundColor: AppColors.danger,
        ));
      }
    }
  }

  Future<void> _editItem(Map<String, dynamic> item) async {
    final titleCtrl = TextEditingController(text: item['title'] as String? ?? '');
    final descCtrl = TextEditingController(text: item['description'] as String? ?? '');
    final locationCtrl = TextEditingController(text: item['holder_location_text'] as String? ?? '');
    var selectedType = item['item_type'] as String? ?? 'WALLET';
    var selectedProvince = '';
    var selectedDistrict = item['district'] as String? ?? '';
    var selectedSector = item['sector'] as String? ?? '';
    var foundDate = item['found_date'] as String? ?? '';
    String? dialogError;
    var saving = false;

    for (final entry in kRwandaProvinces.entries) {
      if (entry.value.contains(selectedDistrict)) {
        selectedProvince = entry.key;
        break;
      }
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: !saving,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final availableDistricts = selectedProvince.isEmpty
                ? const <String>[]
                : (kRwandaProvinces[selectedProvince] ?? const <String>[]);
            final availableSectors = selectedDistrict.isEmpty
                ? const <String>[]
                : (kRwandaDistricts[selectedDistrict] ?? const <String>[]);

            Future<void> save() async {
              if (titleCtrl.text.trim().isEmpty ||
                  selectedDistrict.isEmpty ||
                  foundDate.isEmpty) {
                setDialogState(() {
                  dialogError = 'Title, district, and found date are required.';
                });
                return;
              }

              setDialogState(() {
                saving = true;
                dialogError = null;
              });

              try {
                final api = context.read<ApiService>();
                final token = getClientAuth(api).clientToken;
                await api.client.patch<Map<String, dynamic>>(
                  '/client/items/${item['id']}',
                  data: {
                    'title': titleCtrl.text.trim(),
                    'description': descCtrl.text.trim(),
                    'item_type': selectedType,
                    'district': selectedDistrict,
                    'sector': selectedSector,
                    'found_date': foundDate,
                    'holder_location_text': locationCtrl.text.trim(),
                  },
                  options: Options(headers: {'Authorization': 'Bearer $token'}),
                );
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                await _load();
              } on DioException catch (e) {
                final msg = e.response?.data is Map
                    ? e.response!.data['message']?.toString() ?? 'Failed to update item'
                    : 'Failed to update item';
                if (dialogContext.mounted) {
                  setDialogState(() {
                    dialogError = msg;
                    saving = false;
                  });
                }
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text(
                'Edit Hosted Item',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _editField(titleCtrl, 'Item title'),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: selectedType,
                        decoration: _editDecoration('Item type'),
                        items: _kCitizenItemTypes
                            .map((type) => DropdownMenuItem(
                                  value: type,
                                  child: Text(_kCitizenItemTypeLabels[type] ?? type),
                                ))
                            .toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                setDialogState(() {
                                  selectedType = value ?? selectedType;
                                });
                              },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: selectedProvince.isEmpty ? null : selectedProvince,
                        decoration: _editDecoration('Province'),
                        items: kRwandaProvinces.keys
                            .map((province) => DropdownMenuItem(
                                  value: province,
                                  child: Text(province),
                                ))
                            .toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                setDialogState(() {
                                  selectedProvince = value ?? '';
                                  selectedDistrict = '';
                                  selectedSector = '';
                                });
                              },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: selectedDistrict.isEmpty ? null : selectedDistrict,
                        decoration: _editDecoration('District'),
                        items: availableDistricts
                            .map((district) => DropdownMenuItem(
                                  value: district,
                                  child: Text(district),
                                ))
                            .toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                setDialogState(() {
                                  selectedDistrict = value ?? '';
                                  selectedSector = '';
                                });
                              },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: selectedSector.isEmpty ? null : selectedSector,
                        decoration: _editDecoration('Sector'),
                        items: availableSectors
                            .map((sector) => DropdownMenuItem(
                                  value: sector,
                                  child: Text(sector),
                                ))
                            .toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                setDialogState(() {
                                  selectedSector = value ?? '';
                                });
                              },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        readOnly: true,
                        controller: TextEditingController(text: foundDate),
                        decoration: _editDecoration('Found date').copyWith(
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.calendar_today_outlined),
                            onPressed: saving
                                ? null
                                : () async {
                                    final now = DateTime.now();
                                    final initialDate = DateTime.tryParse(foundDate) ?? now;
                                    final picked = await showDatePicker(
                                      context: dialogContext,
                                      initialDate: initialDate.isAfter(now) ? now : initialDate,
                                      firstDate: DateTime(now.year - 1),
                                      lastDate: now,
                                    );
                                    if (picked != null && dialogContext.mounted) {
                                      setDialogState(() {
                                        foundDate =
                                            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                                      });
                                    }
                                  },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _editField(descCtrl, 'Additional details', maxLines: 3),
                      const SizedBox(height: 10),
                      _editField(locationCtrl, 'Meeting point / holder location'),
                      if (dialogError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          dialogError!,
                          style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: saving ? null : save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    descCtrl.dispose();
    locationCtrl.dispose();
  }

  InputDecoration _editDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      isDense: true,
    );
  }

  Widget _editField(TextEditingController controller, String label, {int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: _editDecoration(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header row
        Row(
          children: [
            const Text(
              'My Posted Items',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary),
            ),
            const Spacer(),
            ElevatedButton.icon(
              onPressed: () async {
                await widget.onPostItem();
                _load();
              },
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Post New',
                  style: TextStyle(fontSize: 13)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh, color: AppColors.primary),
              onPressed: _load,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                      color: AppColors.primary))
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline,
                              color: AppColors.danger, size: 40),
                          const SizedBox(height: 10),
                          Text(_error!,
                              style: const TextStyle(
                                  color: AppColors.danger)),
                          const SizedBox(height: 12),
                          TextButton(
                              onPressed: _load,
                              child: const Text('Retry')),
                        ],
                      ),
                    )
                  : _items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.inbox_outlined,
                                  size: 56,
                                  color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text(
                                'No items posted yet.',
                                style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Found something? Post it here so the owner can contact you.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade500),
                              ),
                              const SizedBox(height: 20),
                              ElevatedButton.icon(
                                onPressed: widget.onPostItem,
                                icon: const Icon(Icons.add, size: 18),
                                label:
                                    const Text('Post a Found Item'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: AppColors.primary,
                          onRefresh: _load,
                          child: ListView.builder(
                            itemCount: _items.length,
                            itemBuilder: (ctx, i) {
                              final st = (_items[i]['status'] as String? ?? '').toUpperCase();
                              return _ItemCard(
                                item: _items[i],
                                onChat: () => _openChat(_items[i]),
                                onReviewClaims: () => _reviewClaims(_items[i]),
                                onEdit: () => _editItem(_items[i]),
                                onDelete: _canDelete(st)
                                    ? () => _delete(_items[i]['id'] as int)
                                    : null,
                                onRelease: st == 'CLAIM_SUBMITTED'
                                    ? () => _patchStatus(_items[i]['id'] as int, 'release')
                                    : null,
                                onResolve: st == 'READY_FOR_PICKUP' &&
                                        _items[i]['handover_confirmation_requested_at'] == null
                                    ? () => _patchStatus(
                                          _items[i]['id'] as int,
                                          'request-handover-confirmation',
                                        )
                                    : null,
                              );
                            },
                          ),
                        ),
        ),
      ],
    );
  }

  void _openChat(Map<String, dynamic> item) {
    showFloatingChatWindow(
      context,
      caseId: item['id'] as int,
      caseTitle: item['title'] as String? ?? 'Chat',
      holderLocationText: item['holder_location_text'] as String?,
      isMyItem: true,
      initialCaseStatus: item['status'] as String?,
      counterpartName: item['claimer_name'] as String?,
      counterpartPhone: item['claimer_phone'] as String?,
      initialHandoverConfirmationRequestedAt:
          item['handover_confirmation_requested_at'] as String?,
      initialHandoverConfirmationRequestedByClientId:
          item['handover_confirmation_requested_by_client_id'] as int?,
    );
  }

  Future<void> _patchStatus(int id, String action) async {
    try {
      final api = context.read<ApiService>();
      final token = getClientAuth(api).clientToken;
      await api.client.patch<dynamic>(
        '/client/items/$id/$action',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      await _load();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.response?.data is Map
              ? e.response!.data['message']?.toString() ?? 'Failed'
              : 'Failed'),
          backgroundColor: AppColors.danger,
        ));
      }
    }
  }

  Future<void> _reviewClaims(Map<String, dynamic> item) async {
    final itemId = item['id'] as int;
    final itemTitle = (item['title'] as String?)?.trim().isNotEmpty == true
        ? item['title'] as String
        : 'Item';
    var claims = <Map<String, dynamic>>[];
    var loading = true;
    var busyClaimId = -1;
    String? error;
    var initialized = false;

    Future<void> loadClaims(StateSetter setDialogState) async {
      setDialogState(() {
        loading = true;
        error = null;
      });
      try {
        final api = context.read<ApiService>();
        final token = getClientAuth(api).clientToken;
        final res = await api.client.get<List<dynamic>>(
          '/client/items/$itemId/claims',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        claims = (res.data ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      } on DioException catch (e) {
        error = e.response?.data is Map
            ? e.response!.data['message']?.toString() ?? 'Failed to load claims'
            : 'Failed to load claims';
      } finally {
        setDialogState(() => loading = false);
      }
    }

    Future<void> actOnClaim(
      StateSetter setDialogState, {
      required int claimId,
      required String action,
    }) async {
      setDialogState(() {
        busyClaimId = claimId;
        error = null;
      });
      try {
        final api = context.read<ApiService>();
        final token = getClientAuth(api).clientToken;
        await api.client.patch<dynamic>(
          '/client/items/$itemId/claims/$claimId/$action',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        await loadClaims(setDialogState);
        await _load();
      } on DioException catch (e) {
        setDialogState(() {
          error = e.response?.data is Map
              ? e.response!.data['message']?.toString() ?? 'Failed to update claim'
              : 'Failed to update claim';
        });
      } finally {
        setDialogState(() => busyClaimId = -1);
      }
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            if (!initialized) {
              initialized = true;
              loadClaims(setDialogState);
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(
                'Claim Review: $itemTitle',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
              content: SizedBox(
                width: 560,
                height: 440,
                child: loading
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(color: AppColors.primary),
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.max,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            claims.isEmpty
                                ? 'No claimants yet.'
                                : '${claims.length} claimant(s) submitted ownership details.',
                            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 10),
                          Expanded(
                            child: claims.isEmpty
                                ? const SizedBox.shrink()
                                : ListView.builder(
                                    shrinkWrap: true,
                                    itemCount: claims.length,
                                    itemBuilder: (ctx, index) {
                                      final claim = claims[index];
                                      final proofRaw = claim['proof_answers'];
                                      final proof = proofRaw is Map
                                          ? Map<String, dynamic>.from(proofRaw)
                                          : <String, dynamic>{};
                                      final status = (claim['status'] as String? ?? '').toUpperCase();
                                      final claimId = claim['id'] as int;
                                      final isBusy = busyClaimId == claimId;
                                      final createdAt = claim['created_at']?.toString() ?? '';
                                      final appearance = proof['item_appearance']?.toString() ??
                                          proof['details']?.toString() ??
                                          '';
                                      final lostLocation = proof['lost_location']?.toString() ?? '';
                                      final colors = proof['item_colors']?.toString() ?? '';
                                      final evidence = proof['ownership_evidence']?.toString() ?? '';
                                      final extra = proof['extra_notes']?.toString() ?? '';

                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 10),
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: AppColors.lightBlueFill),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    claim['claimer_name']?.toString() ?? 'Citizen',
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      color: AppColors.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: _statusColor(status).withAlpha(20),
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(color: _statusColor(status).withAlpha(80)),
                                                  ),
                                                  child: Text(
                                                    _statusLabel(status),
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: _statusColor(status),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${claim['claimer_phone'] ?? ''} • ${_formatClaimTime(createdAt)}',
                                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                            ),
                                            if (appearance.trim().isNotEmpty) ...[
                                              const SizedBox(height: 8),
                                              Text('Appearance: $appearance', style: const TextStyle(fontSize: 12.5)),
                                            ],
                                            if (lostLocation.trim().isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text('Lost from: $lostLocation', style: const TextStyle(fontSize: 12.5)),
                                            ],
                                            if (colors.trim().isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text('Colors: $colors', style: const TextStyle(fontSize: 12.5)),
                                            ],
                                            if (evidence.trim().isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text('Evidence: $evidence', style: const TextStyle(fontSize: 12.5)),
                                            ],
                                            if (extra.trim().isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text('Extra: $extra', style: const TextStyle(fontSize: 12.5)),
                                            ],
                                            const SizedBox(height: 10),
                                            if (status == 'PENDING' || status == 'APPROVED')
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: OutlinedButton.icon(
                                                      onPressed: isBusy
                                                          ? null
                                                          : () => actOnClaim(
                                                                setDialogState,
                                                                claimId: claimId,
                                                                action: 'reject',
                                                              ),
                                                      icon: const Icon(Icons.close, size: 14),
                                                      label: Text(
                                                        status == 'APPROVED' ? 'Revoke' : 'Reject',
                                                        style: const TextStyle(fontSize: 12),
                                                      ),
                                                      style: OutlinedButton.styleFrom(
                                                        foregroundColor: AppColors.danger,
                                                        side: const BorderSide(color: AppColors.danger),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: ElevatedButton.icon(
                                                      onPressed: isBusy || status == 'APPROVED'
                                                          ? null
                                                          : () => actOnClaim(
                                                                setDialogState,
                                                                claimId: claimId,
                                                                action: 'approve-chat',
                                                              ),
                                                      icon: isBusy
                                                          ? const SizedBox(
                                                              width: 12,
                                                              height: 12,
                                                              child: CircularProgressIndicator(
                                                                strokeWidth: 2,
                                                                color: Colors.white,
                                                              ),
                                                            )
                                                          : const Icon(Icons.chat, size: 14),
                                                      label: Text(
                                                        status == 'APPROVED'
                                                            ? 'Chat Allowed'
                                                            : 'Allow Chat',
                                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                                      ),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: AppColors.primary,
                                                        foregroundColor: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                          ),
                          if (error != null) ...[
                            const SizedBox(height: 8),
                            Text(error!, style: const TextStyle(color: AppColors.danger, fontSize: 12.5)),
                          ],
                        ],
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _formatClaimTime(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }
}

// ─── Chats Page ───────────────────────────────────────────────────────────────

class _CitizenChatsPage extends StatefulWidget {
  const _CitizenChatsPage();

  @override
  State<_CitizenChatsPage> createState() => _CitizenChatsPageState();
}

class _CitizenChatsPageState extends State<_CitizenChatsPage> {
  List<Map<String, dynamic>> _chats = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final api = context.read<ApiService>();
      final token = getClientAuth(api).clientToken;
      final res = await api.client.get<List<dynamic>>(
        '/client/chats',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (mounted) {
        setState(() {
          _chats = (res.data ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _loading = false;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.response?.data is Map
              ? e.response!.data['message']?.toString() ?? 'Failed to load chats'
              : 'Failed to load chats';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Chats',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh, color: AppColors.primary),
              onPressed: _load,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Active chats unlocked after you approve a claimant.',
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.danger, size: 40),
                          const SizedBox(height: 10),
                          Text(_error!, style: const TextStyle(color: AppColors.danger)),
                          const SizedBox(height: 12),
                          TextButton(onPressed: _load, child: const Text('Retry')),
                        ],
                      ),
                    )
                  : _chats.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.chat_bubble_outline, size: 56, color: Colors.grey.shade400),
                              const SizedBox(height: 16),
                              Text(
                                'No chats yet.',
                                style: TextStyle(fontSize: 16, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'After you approve a claimant, your chat with them appears here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: AppColors.primary,
                          onRefresh: _load,
                          child: ListView.builder(
                            itemCount: _chats.length,
                            itemBuilder: (ctx, i) => _ChatPreviewCard(
                              chat: _chats[i],
                              onOpen: () {
                                final c = _chats[i];
                                showFloatingChatWindow(
                                  context,
                                  caseId: c['case_id'] as int,
                                  caseTitle: c['title'] as String? ?? 'Chat',
                                  holderLocationText:
                                      c['holder_location_text'] as String?,
                                  isMyItem: _isTruthy(c['is_my_item']),
                                  initialCaseStatus: c['status'] as String?,
                                  counterpartName: c['counterpart_name'] as String?,
                                  counterpartPhone: c['counterpart_phone'] as String?,
                                  initialHandoverConfirmationRequestedAt:
                                      c['handover_confirmation_requested_at'] as String?,
                                  initialHandoverConfirmationRequestedByClientId:
                                      c['handover_confirmation_requested_by_client_id'] as int?,
                                );
                              },
                            ),
                          ),
                        ),
        ),
      ],
    );
  }
}

class _ChatPreviewCard extends StatelessWidget {
  const _ChatPreviewCard({required this.chat, required this.onOpen});
  final Map<String, dynamic> chat;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final status = (chat['status'] as String? ?? '').toUpperCase();
    final lastText = chat['last_message_text'] as String?;
    final lastSender = (chat['last_sender_type'] as String? ?? '').toUpperCase();
    final msgCount = chat['message_count'];
    final claimers = chat['unique_claimers'];
    final lastAt = chat['last_message_at'] as String? ?? '';
    final counterpartName =
        (chat['counterpart_name'] as String?) ?? (chat['claimer_name'] as String?);
    final counterpartPhone =
        (chat['counterpart_phone'] as String?) ?? (chat['claimer_phone'] as String?);
    final counterpartRole = (chat['counterpart_role'] as String? ?? '').toUpperCase();
    final isMyItem = chat['is_my_item'] == 1 || chat['is_my_item'] == true;

    String preview = lastText ?? '';
    if (preview.isEmpty) preview = '— image or location —';
    if (preview.length > 60) preview = '${preview.substring(0, 60)}…';
    final senderPrefix = lastSender == 'CLIENT'
        ? (isMyItem ? 'Claimer: ' : 'You: ')
        : (lastSender == 'STAFF' || lastSender == 'ADMIN' ? 'Staff: ' : 'Host: ');

    final initials = counterpartName != null && counterpartName.isNotEmpty
        ? counterpartName.trim().split(' ').map((w) => w.isEmpty ? '' : w[0].toUpperCase()).take(2).join()
        : '?';

    return GestureDetector(
      onTap: onOpen,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 4, offset: const Offset(0, 2))
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.primary.withAlpha(20),
              child: Text(initials,
                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          chat['title'] as String? ?? 'Item',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (lastAt.isNotEmpty)
                        Text(
                          _formatTime(lastAt),
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        ),
                    ],
                  ),
                  if (counterpartName != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.person, size: 13, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(counterpartName,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                        if (counterpartRole.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            '· ${counterpartRole == 'CLAIMER' ? 'Claiming owner' : 'Host'}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                        if (counterpartPhone != null) ...[
                          const SizedBox(width: 6),
                          Text('· $counterpartPhone',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _statusColor(status).withAlpha(20),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: _statusColor(status).withAlpha(70)),
                        ),
                        child: Text(
                          _statusLabel(status),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _statusColor(status)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${chat['district'] ?? ''}',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$senderPrefix$preview',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.4),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.message_outlined, size: 12, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text('$msgCount messages', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                      if (claimers != null && int.tryParse('$claimers') != null && int.parse('$claimers') > 0) ...[
                        const SizedBox(width: 10),
                        Icon(Icons.people_outline, size: 12, color: AppColors.secondary),
                        const SizedBox(width: 4),
                        Text('$claimers claimer(s)', style: const TextStyle(fontSize: 11, color: AppColors.secondary)),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
          ],
        ),
      ),
    );
  }

  String _formatTime(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return 'just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return '';
    }
  }
}

// ─── Notifications Page ───────────────────────────────────────────────────────

class _CitizenNotificationsPage extends StatefulWidget {
  const _CitizenNotificationsPage();

  @override
  State<_CitizenNotificationsPage> createState() =>
      _CitizenNotificationsPageState();
}

class _CitizenNotificationsPageState extends State<_CitizenNotificationsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _notifications = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<ApiService>();
    final token = getClientAuth(api).clientToken;
    if (token == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Please sign in again to load notifications.';
          _notifications = const [];
        });
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await api.client.get<Map<String, dynamic>>(
        '/client/notifications',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final rows = (res.data?['data'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();
      if (mounted) {
        setState(() {
          _notifications = rows;
          _loading = false;
        });
      }
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Failed to load notifications')
          : 'Failed to load notifications';
      if (mounted) {
        setState(() {
          _loading = false;
          _error = msg.toString();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Failed to load notifications';
        });
      }
    }
  }

  Future<void> _markOneAsRead(int notificationId) async {
    final api = context.read<ApiService>();
    final token = getClientAuth(api).clientToken;
    if (token == null) return;

    try {
      await api.client.patch<Map<String, dynamic>>(
        '/client/notifications/$notificationId/read',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      setState(() {
        _notifications = _notifications.map((row) {
          if (row['id'] == notificationId) {
            return {
              ...row,
              'is_read': true,
              'read_at': DateTime.now().toIso8601String(),
            };
          }
          return row;
        }).toList();
      });
    } catch (_) {}
  }

  Future<void> _markAllAsRead() async {
    final api = context.read<ApiService>();
    final token = getClientAuth(api).clientToken;
    if (token == null) return;

    try {
      await api.client.patch<Map<String, dynamic>>(
        '/client/notifications/read-all',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      setState(() {
        _notifications = _notifications
            .map((row) => {
                  ...row,
                  'is_read': true,
                  'read_at':
                      row['read_at'] ?? DateTime.now().toIso8601String(),
                })
            .toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All notifications marked as read.')),
      );
    } on DioException catch (e) {
      final msg = (e.response?.data is Map)
          ? (e.response!.data['message'] ?? 'Failed to update notifications')
          : 'Failed to update notifications';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.toString())),
        );
      }
    }
  }

  String _timeLabel(String? rawIso) {
    if (rawIso == null || rawIso.isEmpty) return '-';
    final dt = DateTime.tryParse(rawIso);
    if (dt == null) return rawIso;
    final local = dt.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${local.day}/${local.month}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications
        .where((row) => !(row['is_read'] == true || row['is_read'] == 1))
        .length;

    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: AppColors.danger)),
            const SizedBox(height: 8),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Notifications',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (unreadCount > 0)
              OutlinedButton.icon(
                onPressed: _markAllAsRead,
                icon: const Icon(Icons.done_all, size: 16),
                label: Text('Mark All Read ($unreadCount)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                ),
              ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 18),
              tooltip: 'Refresh',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _notifications.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 60),
                      Center(
                        child: Text(
                          'No notifications yet.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    itemCount: _notifications.length,
                    itemBuilder: (context, index) {
                      final row = _notifications[index];
                      final isRead =
                          row['is_read'] == true || row['is_read'] == 1;
                      final title = '${row['title'] ?? 'Admin Notice'}';
                      final message = '${row['message'] ?? ''}';
                      final sentBy = '${row['sent_by_name'] ?? 'Admin'}';
                      final sentAt = _timeLabel(row['created_at']?.toString());
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isRead
                                ? Colors.grey.shade300
                                : AppColors.primary.withAlpha(90),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(10),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: isRead
                                          ? AppColors.textPrimary
                                          : AppColors.primary,
                                    ),
                                  ),
                                ),
                                if (!isRead)
                                  const Icon(
                                    Icons.fiber_manual_record,
                                    color: AppColors.primary,
                                    size: 10,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              message,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textPrimary,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'From: $sentBy • $sentAt',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                if (!isRead)
                                  TextButton(
                                    onPressed: () {
                                      final notificationId =
                                          (row['id'] as num?)?.toInt();
                                      if (notificationId != null) {
                                        _markOneAsRead(notificationId);
                                      }
                                    },
                                    child: const Text('Mark read'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

// ─── Profile Page ─────────────────────────────────────────────────────────────

class _CitizenProfilePage extends StatelessWidget {
  const _CitizenProfilePage({required this.onSignOut});
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final clientAuth = getClientAuth(context.read<ApiService>());
    final user = clientAuth.clientUser;
    final name = user?['full_name'] as String? ?? '–';
    final phone = user?['phone'] as String? ?? '–';
    final email = user?['email'] as String?;
    final initials = name
        .trim()
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'My Profile',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withAlpha(10),
                    blurRadius: 6,
                    offset: const Offset(0, 2))
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    initials.isEmpty ? '?' : initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      _infoRow(Icons.phone_outlined, phone),
                      if (email != null && email.isNotEmpty)
                        _infoRow(Icons.email_outlined, email),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withAlpha(10),
                    blurRadius: 6,
                    offset: const Offset(0, 2))
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Account',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(Icons.logout, color: AppColors.danger),
                  title: const Text('Sign Out',
                      style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600)),
                  subtitle: const Text('You can sign back in at any time.'),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  onTap: onSignOut,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(
                  fontSize: 13, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

// ─── Mini Item Card (overview) ────────────────────────────────────────────────

class _MiniItemCard extends StatelessWidget {
  const _MiniItemCard({required this.item, required this.onChat});
  final Map<String, dynamic> item;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final status = (item['status'] as String? ?? '').toUpperCase();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 4,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['title'] as String? ?? '',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.textPrimary),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item['district'] ?? ''} · ${item['found_date'] ?? ''}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _statusColor(status).withAlpha(20),
              borderRadius: BorderRadius.circular(6),
              border:
                  Border.all(color: _statusColor(status).withAlpha(80)),
            ),
            child: Text(
              _statusLabel(status),
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _statusColor(status)),
            ),
          ),
          if (_canChat(status)) ...[
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Open Chat',
              icon: const Icon(Icons.chat_bubble_outline,
                  color: AppColors.primary, size: 20),
              onPressed: onChat,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Full Item Card (my items list) ──────────────────────────────────────────

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.onChat,
    this.onReviewClaims,
    this.onEdit,
    this.onDelete,
    this.onRelease,
    this.onResolve,
  });

  final Map<String, dynamic> item;
  final VoidCallback onChat;
  final VoidCallback? onReviewClaims;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onRelease;
  final VoidCallback? onResolve;

  @override
  Widget build(BuildContext context) {
    final api = context.read<ApiService>();
    final status = (item['status'] as String? ?? '').toUpperCase();
    final photoPath = item['photo_path'] as String?;
    final photoUrl = photoPath != null
        ? resolvePhotoUrl(api.client.options.baseUrl, photoPath)
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(12),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Photo
                if (photoUrl != null && photoUrl.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      photoUrl,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      errorBuilder: (ctx, e, s) => _placeholder(),
                    ),
                  )
                else
                  _placeholder(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title'] as String? ?? '',
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      _typeChip(item['item_type'] as String? ?? ''),
                      const SizedBox(height: 5),
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            size: 13, color: AppColors.textSecondary),
                        const SizedBox(width: 2),
                        Text(item['district'] as String? ?? '',
                            style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary)),
                        if ((item['sector'] as String? ?? '').isNotEmpty)
                          Text(
                              ' · ${item['sector']}',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary)),
                      ]),
                      const SizedBox(height: 3),
                      Row(children: [
                        const Icon(Icons.calendar_today_outlined,
                            size: 12, color: AppColors.textSecondary),
                        const SizedBox(width: 3),
                        Text(
                            'Found: ${item['found_date'] as String? ?? ''}',
                            style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary)),
                      ]),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onEdit != null)
                      IconButton(
                        icon: const Icon(Icons.edit_outlined,
                            size: 18, color: AppColors.primary),
                        tooltip: 'Edit',
                        onPressed: onEdit,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    if (onDelete != null) ...[
                      if (onEdit != null) const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.red),
                        tooltip: 'Remove',
                        onPressed: onDelete,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          // Ref + status
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlueFill,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Ref: ${item['reference_code'] as String? ?? '-'}',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _statusColor(status).withAlpha(20),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: _statusColor(status).withAlpha(80)),
                  ),
                  child: Text(
                    _statusLabel(status),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _statusColor(status)),
                  ),
                ),
              ],
            ),
          ),
          // Actions — status-driven
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: _buildActions(status),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(String status) {
    final pendingClaims = (item['pending_claim_count'] as num?)?.toInt() ?? 0;

    // Waiting/review states where host should still process claimant submissions.
    if (status == 'UNMATCHED' ||
        status == 'NOTIFIED' ||
        status == 'MATCHED' ||
        status == 'ESCALATED' ||
        status == 'VERIFIED') {
      if (pendingClaims > 0) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.accent.withAlpha(20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.accent.withAlpha(80)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.fact_check_outlined, size: 15, color: AppColors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$pendingClaims claim${pendingClaims == 1 ? '' : 's'} waiting for your review',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onReviewClaims,
                icon: const Icon(Icons.rule_folder_outlined, size: 14),
                label: const Text(
                  'Review Claimants',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  elevation: 0,
                ),
              ),
            ),
          ],
        );
      }

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.hourglass_top, size: 14, color: Colors.grey.shade500),
            const SizedBox(width: 6),
            Text('Waiting for someone to claim this item',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    // CLAIM_SUBMITTED — host approved one claimer for chat
    if (status == 'CLAIM_SUBMITTED') {
      final claimerName = item['claimer_name'] as String?;
      final claimerPhone = item['claimer_phone'] as String?;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.accent.withAlpha(20),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.accent.withAlpha(80)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (claimerName != null) ...[
                  Row(
                    children: [
                      const Icon(Icons.person, size: 14, color: AppColors.accent),
                      const SizedBox(width: 6),
                      Text(claimerName,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    ],
                  ),
                  if (claimerPhone != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2),
                      child: Text(claimerPhone,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ),
                  const SizedBox(height: 6),
                ],
                const Text(
                  'You approved this claimant for chat. Verify ownership and release only when satisfied.',
                  style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
          if (pendingClaims > 0) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onReviewClaims,
              icon: const Icon(Icons.rule_folder_outlined, size: 14),
              label: Text(
                'Review Other Claims ($pendingClaims)',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onChat,
                  icon: const Icon(Icons.chat_bubble_outline, size: 14),
                  label: const Text('Open Chat',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onRelease,
                  icon: const Icon(Icons.check_circle_outline, size: 14),
                  label: const Text('Release for Pickup',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    // READY_FOR_PICKUP — released, waiting for physical handover
    if (status == 'READY_FOR_PICKUP') {
      final claimerName = item['claimer_name'] as String?;
      final claimerPhone = item['claimer_phone'] as String?;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.success.withAlpha(18),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.success.withAlpha(80)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (claimerName != null) ...[
                  Row(
                    children: [
                      const Icon(Icons.person, size: 14, color: AppColors.success),
                      const SizedBox(width: 6),
                      Text(claimerName,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    ],
                  ),
                  if (claimerPhone != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2),
                      child: Text(claimerPhone,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ),
                  const SizedBox(height: 6),
                ],
                Text(
                  item['handover_confirmation_requested_at'] != null
                      ? 'Confirmation requested. Wait for the owner to confirm receipt in chat.'
                      : 'Item released. Meet the claimer and hand it over. Then request their confirmation in chat.',
                  style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onChat,
                  icon: const Icon(Icons.chat_bubble_outline, size: 14),
                  label: const Text('Open Chat',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onResolve,
                  icon: const Icon(Icons.handshake_outlined, size: 14),
                  label: Text(
                    item['handover_confirmation_requested_at'] != null
                        ? 'Waiting for Confirmation'
                        : 'Request Confirmation',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    // RESOLVED / CLOSED — done
    if (status == 'RESOLVED' || status == 'CLOSED') {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: AppColors.success.withAlpha(15),
            borderRadius: BorderRadius.circular(8)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, size: 16, color: AppColors.success),
            const SizedBox(width: 6),
            Text('Item successfully handed over',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }

    // DISPUTE — show chat button to communicate with the active party
    if (status == 'DISPUTE') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: onChat,
          icon: const Icon(Icons.chat_bubble_outline, size: 14),
          label: const Text('Open Chat',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            elevation: 0,
          ),
        ),
      );
    }

    // Any other unknown status — no action available
    return const SizedBox.shrink();
  }

  Widget _placeholder() => Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: AppColors.lightBlueFill,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.inventory_2_outlined,
            color: AppColors.textSecondary, size: 24),
      );

  Widget _typeChip(String itemType) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.secondary.withAlpha(20),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: AppColors.secondary.withAlpha(60)),
        ),
        child: Text(
          itemType
              .toLowerCase()
              .split('_')
              .map((w) => w.isEmpty
                  ? w
                  : '${w[0].toUpperCase()}${w.substring(1)}')
              .join(' '),
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.secondary),
        ),
      );
}
