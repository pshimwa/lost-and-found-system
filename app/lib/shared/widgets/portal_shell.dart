import 'package:app/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class PortalDestination {
  const PortalDestination({
    required this.label,
    required this.icon,
    required this.page,
  });

  final String label;
  final IconData icon;
  final Widget page;
}

class PortalShell extends StatefulWidget {
  const PortalShell({
    super.key,
    required this.title,
    required this.destinations,
    this.onLogout,
    this.header,
  });

  final String title;
  final List<PortalDestination> destinations;
  final VoidCallback? onLogout;
  final Widget? header;

  @override
  State<PortalShell> createState() => _PortalShellState();
}

class _PortalShellState extends State<PortalShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final destination = widget.destinations[_index];

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.title} • ${destination.label}'),
        actions: [
          if (widget.onLogout != null)
            TextButton.icon(
              onPressed: widget.onLogout,
              icon: const Icon(Icons.logout, color: Colors.white),
              label: const Text(
                'Logout',
                style: TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: Row(
        children: [
          Container(
            width: 260,
            color: AppColors.surface,
            child: Column(
              children: [
                if (widget.header != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: widget.header,
                  ),
                Expanded(
                  child: NavigationRail(
                    backgroundColor: AppColors.surface,
                    selectedIconTheme: const IconThemeData(
                      color: AppColors.primary,
                    ),
                    selectedLabelTextStyle: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    selectedIndex: _index,
                    labelType: NavigationRailLabelType.all,
                    onDestinationSelected: (newIndex) {
                      setState(() {
                        _index = newIndex;
                      });
                    },
                    destinations: widget.destinations
                        .map(
                          (item) => NavigationRailDestination(
                            icon: Icon(item.icon),
                            label: Text(item.label),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: destination.page,
            ),
          ),
        ],
      ),
    );
  }
}
