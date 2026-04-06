import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:app/core/constants/app_colors.dart';
import 'package:app/core/network/api_service.dart';
import 'package:app/features/public/client_auth_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

Future<void> showFloatingChatWindow(
  BuildContext context, {
  required int caseId,
  required String caseTitle,
  String? holderLocationText,
  bool isMyItem = false,
  String? initialCaseStatus,
  String? counterpartName,
  String? counterpartPhone,
  String? initialHandoverConfirmationRequestedAt,
  int? initialHandoverConfirmationRequestedByClientId,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierLabel: 'Item Chat',
    barrierDismissible: true,
    barrierColor: Colors.black.withAlpha(26),
    pageBuilder: (_, __, ___) => _FloatingChatWindow(
      caseId: caseId,
      caseTitle: caseTitle,
      holderLocationText: holderLocationText,
      isMyItem: isMyItem,
      initialCaseStatus: initialCaseStatus,
      counterpartName: counterpartName,
      counterpartPhone: counterpartPhone,
      initialHandoverConfirmationRequestedAt:
          initialHandoverConfirmationRequestedAt,
      initialHandoverConfirmationRequestedByClientId:
          initialHandoverConfirmationRequestedByClientId,
    ),
    transitionBuilder: (_, animation, __, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.08, 0.08),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

// ─── Chat Screen ──────────────────────────────────────────────────────────────

class ChatScreen extends StatefulWidget {
  final int caseId;
  final String caseTitle;
  final String? holderLocationText;
  final bool isMyItem;
  final String? initialCaseStatus;
  final String? counterpartName;
  final String? counterpartPhone;
  final String? initialHandoverConfirmationRequestedAt;
  final int? initialHandoverConfirmationRequestedByClientId;
  final bool embedded;

  const ChatScreen({
    super.key,
    required this.caseId,
    required this.caseTitle,
    this.holderLocationText,
    this.isMyItem = false,
    this.initialCaseStatus,
    this.counterpartName,
    this.counterpartPhone,
    this.initialHandoverConfirmationRequestedAt,
    this.initialHandoverConfirmationRequestedByClientId,
    this.embedded = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  WebSocketChannel? _channel;
  final _messages = <Map<String, dynamic>>[];
  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _connected = false;
  bool _loadingHistory = true;
  String? _error;
  bool _sendingImage = false;
  String _caseStatus = '';
  bool _actionBusy = false;
  String? _counterpartName;
  String? _counterpartPhone;
  String? _handoverConfirmationRequestedAt;
  int? _handoverConfirmationRequestedByClientId;
  bool _isTearingDown = false;
  bool? _isMyItemOverride;

  final _picker = ImagePicker();

  String? get _clientToken =>
      getClientAuth(context.read<ApiService>()).clientToken;

  int? get _myClientId =>
      getClientAuth(context.read<ApiService>()).clientUser?['id'] as int?;

  @override
  void initState() {
    super.initState();
    // Seed status immediately from navigation data (important for claimers who
    // can't call /client/items — it only returns items they posted themselves)
    if (widget.initialCaseStatus != null) {
      _caseStatus = widget.initialCaseStatus!.toUpperCase();
    }
    _counterpartName = widget.counterpartName;
    _counterpartPhone = widget.counterpartPhone;
    _handoverConfirmationRequestedAt = widget.initialHandoverConfirmationRequestedAt;
    _handoverConfirmationRequestedByClientId =
        widget.initialHandoverConfirmationRequestedByClientId;
    _loadHistoryAndConnect();
  }

  @override
  void dispose() {
    _isTearingDown = true;
    _channel?.sink.close();
    _channel = null;
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  bool get _canUpdateUi => mounted && !_isTearingDown;

  Future<void> _loadHistoryAndConnect() async {
    final api = context.read<ApiService>();
    final token = _clientToken;
    if (token == null) {
      if (_canUpdateUi) {
        setState(() {
          _error = 'Not logged in';
          _loadingHistory = false;
        });
      }
      return;
    }

    // Load case status + REST history in parallel
    await Future.wait([
      _fetchCaseStatus(api, token),
      _fetchHistory(api, token),
    ]);

    // Connect WebSocket
    if (mounted) _connectWs(api, token);
  }

  Future<void> _fetchCaseStatus(ApiService api, String token) async {
    try {
      final itemsRes = await api.client.get<List<dynamic>>(
        '/client/items',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final items = (itemsRes.data ?? []).map((e) => e as Map<String, dynamic>).toList();
      final match = items.where((i) => i['id'] == widget.caseId).firstOrNull;
      if (match != null && _canUpdateUi) {
        setState(() {
          _caseStatus = (match['status'] as String? ?? '').toUpperCase();
          _isMyItemOverride = true;
          _counterpartName ??= match['claimer_name'] as String?;
          _counterpartPhone ??= match['claimer_phone'] as String?;
          _handoverConfirmationRequestedAt ??=
              match['handover_confirmation_requested_at'] as String?;
          _handoverConfirmationRequestedByClientId ??=
              match['handover_confirmation_requested_by_client_id'] as int?;
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchHistory(ApiService api, String token) async {
    try {
      final res = await api.client.get<List<dynamic>>(
        '/client/chat/${widget.caseId}/messages',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final msgs = (res.data ?? []).map((m) => m as Map<String, dynamic>).toList();
      if (_canUpdateUi) {
        setState(() {
          _messages.addAll(msgs);
          _deriveCounterpartFromMessages(msgs);
          _loadingHistory = false;
        });
        _scrollToBottom();
      }
    } catch (_) {
      if (_canUpdateUi) setState(() => _loadingHistory = false);
    }
  }

  void _connectWs(ApiService api, String token) {
    final baseUrl = api.client.options.baseUrl;
    final wsUrl = baseUrl
        .replaceFirst('http://', 'ws://')
        .replaceFirst('https://', 'wss://');
    final uri = Uri.parse('$wsUrl/ws/chat?token=${Uri.encodeComponent(token)}&caseId=${widget.caseId}');

    try {
      _channel = WebSocketChannel.connect(uri);
      if (_canUpdateUi) {
        setState(() => _connected = true);
      }

      _channel!.stream.listen(
        (raw) {
          final parsed = jsonDecode(raw.toString());
          if (!_canUpdateUi) return;
          if (parsed['type'] == 'history') {
            final msgs = (parsed['messages'] as List)
                .map((m) => m as Map<String, dynamic>)
                .toList();
            setState(() {
              _messages.clear();
              _messages.addAll(msgs);
              _deriveCounterpartFromMessages(msgs);
            });
            _scrollToBottom();
          } else if (parsed['type'] == 'message') {
            final msg = parsed['message'] as Map<String, dynamic>;
            if (_messages.any((m) => m['id'] == msg['id'])) return;
            setState(() {
              _messages.add(msg);
              _deriveCounterpartFromMessages(_messages);
            });
            _scrollToBottom();
          } else if (parsed['type'] == 'status_change') {
            final newStatus = (parsed['status'] as String? ?? '').toUpperCase();
            if (_canUpdateUi) setState(() => _caseStatus = newStatus);
          } else if (parsed['type'] == 'handover_confirmation_requested') {
            if (_canUpdateUi) {
              setState(() {
                _handoverConfirmationRequestedAt =
                    parsed['requested_at']?.toString();
                _handoverConfirmationRequestedByClientId =
                    parsed['requested_by_client_id'] as int?;
              });
            }
          } else if (parsed['type'] == 'handover_confirmed') {
            if (_canUpdateUi) {
              setState(() {
                _caseStatus = 'RESOLVED';
                _handoverConfirmationRequestedAt = null;
              });
            }
          }
        },
        onError: (e) {
          if (_canUpdateUi) {
            setState(() {
              _connected = false;
              _error = 'Connection lost';
            });
          }
        },
        onDone: () {
          if (_canUpdateUi) {
            setState(() => _connected = false);
          }
        },
      );
    } catch (e) {
      if (_canUpdateUi) {
        setState(() {
          _connected = false;
          _error = 'Could not connect to chat';
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _deriveCounterpartFromMessages(List<Map<String, dynamic>> messages) {
    if (_counterpartName?.trim().isNotEmpty == true) {
      return;
    }
    if (widget.isMyItem) {
      for (final msg in messages) {
        final senderId = msg['sender_client_id'];
        final senderName = msg['sender_name']?.toString().trim();
        if (senderId != null && senderId != _myClientId && senderName != null && senderName.isNotEmpty) {
          _counterpartName = senderName;
          break;
        }
      }
      return;
    }
    for (final msg in messages) {
      final senderName = msg['sender_name']?.toString().trim();
      final senderId = msg['sender_client_id'];
      if (senderName != null && senderName.isNotEmpty && senderId != _myClientId) {
        _counterpartName = senderName;
        break;
      }
    }
  }

  void _sendText() {
    final text = _textCtrl.text.trim();
    if (text.isEmpty || !_connected) return;
    _channel?.sink.add(jsonEncode({'type': 'message', 'text': text}));
    _textCtrl.clear();
  }

  void _sendQuickText(String text) {
    final normalized = text.trim();
    if (normalized.isEmpty || !_connected) return;
    _channel?.sink.add(jsonEncode({'type': 'message', 'text': normalized}));
  }

  Future<void> _sendImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 80,
    );
    if (picked == null || !mounted) return;

    setState(() => _sendingImage = true);

    try {
      final api = context.read<ApiService>();
      final token = _clientToken!;
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(picked.path, filename: 'chat_image.jpg'),
      });
      final res = await api.client.post<Map<String, dynamic>>(
        '/client/chat/upload-image',
        data: formData,
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          contentType: 'multipart/form-data',
        ),
      );
      final imagePath = res.data?['image_path']?.toString();
      if (imagePath != null && _connected) {
        _channel?.sink.add(jsonEncode({'type': 'message', 'image_path': imagePath}));
      }
    } catch (_) {
      if (_canUpdateUi) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to upload image')),
        );
      }
    } finally {
      if (_canUpdateUi) setState(() => _sendingImage = false);
    }
  }

  void _sendLocation() {
    showDialog(
      context: context,
      builder: (_) => _LocationShareDialog(
        onShare: (lat, lng, label) {
          if (_connected) {
            _channel?.sink.add(jsonEncode({
              'type': 'message',
              'location_lat': lat,
              'location_lng': lng,
              'location_label': label,
            }));
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      return Material(
        color: const Color(0xFFF5F9FB),
        child: _buildChatBody(embedded: true),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FB),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.caseTitle,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              children: [
                Icon(
                  _connected ? Icons.circle : Icons.circle_outlined,
                  size: 8,
                  color: _connected ? Colors.greenAccent : Colors.grey[400],
                ),
                const SizedBox(width: 4),
                Text(
                  _connected ? 'Connected' : 'Disconnected',
                  style: TextStyle(fontSize: 11, color: Colors.grey[300]),
                ),
              ],
            ),
          ],
        ),
      ),
      body: _buildChatBody(embedded: false),
    );
  }

  Widget _buildChatBody({required bool embedded}) {
    return Column(
      children: [
        if (embedded)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: const BoxDecoration(
              color: Color(0xFFE7F1F8),
              border: Border(bottom: BorderSide(color: Color(0xFFD2E2EE))),
            ),
            child: Row(
              children: [
                Icon(
                  _connected ? Icons.circle : Icons.circle_outlined,
                  size: 10,
                  color: _connected ? AppColors.success : Colors.grey[500],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _counterpartName?.trim().isNotEmpty == true
                        ? 'Talking with $_counterpartName${_counterpartPhone?.trim().isNotEmpty == true ? ' • $_counterpartPhone' : ''}'
                        : (_connected
                            ? 'Live chat connected to this item'
                            : 'Trying to reconnect to this item chat'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (widget.holderLocationText != null && widget.holderLocationText!.isNotEmpty)
          Container(
            width: double.infinity,
            color: AppColors.lightBlueFill,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.place, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Meeting point: ${widget.holderLocationText}',
                    style: const TextStyle(fontSize: 13, color: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
        if (_error != null)
          Container(
            color: AppColors.danger.withAlpha(15),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.warning_amber, size: 16, color: AppColors.danger),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.danger, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: _loadingHistory
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey[300]),
                            const SizedBox(height: 16),
                            const Text(
                              'No messages yet.\nStart the conversation!',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey, fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      itemCount: _messages.length,
                      itemBuilder: (_, i) => _buildMessageBubble(_messages[i]),
                    ),
        ),
        if (_caseStatus.isNotEmpty) _buildPersistentActionArea(),
        _buildInputBar(embedded: embedded),
      ],
    );
  }

  // True when the logged-in citizen is the one who posted this case
  bool get _isFinder => _isMyItemOverride ?? widget.isMyItem;

  Future<void> _patchStatus(String action) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      final api = context.read<ApiService>();
      final token = _clientToken!;
      final res = await api.client.patch<Map<String, dynamic>>(
        '/client/items/${widget.caseId}/$action',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final newStatus = (res.data?['status'] as String? ?? '').toUpperCase();
      if (_canUpdateUi && newStatus.isNotEmpty) {
        setState(() {
          _caseStatus = newStatus;
          if (action == 'request-handover-confirmation') {
            _handoverConfirmationRequestedAt =
                res.data?['handover_confirmation_requested_at']?.toString();
            _handoverConfirmationRequestedByClientId = _myClientId;
          } else if (action == 'resolve') {
            _handoverConfirmationRequestedAt = null;
          }
        });
      }
    } on DioException catch (e) {
      if (_canUpdateUi) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.response?.data is Map
              ? e.response!.data['message']?.toString() ?? 'Failed'
              : 'Failed'),
          backgroundColor: AppColors.danger,
        ));
      }
    } finally {
      if (_canUpdateUi) {
        setState(() => _actionBusy = false);
      }
    }
  }

  Widget _buildPersistentActionArea() {
    final shouldPinConfirmation =
        _caseStatus == 'READY_FOR_PICKUP' &&
        (_isFinder || _handoverConfirmationRequestedAt != null);

    if (shouldPinConfirmation) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: Color(0xFFDCE7EF)),
            bottom: BorderSide(color: Color(0xFFEAF1F6)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isFinder
                  ? 'Host action for this item'
                  : 'Confirm item handover',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            _isFinder ? _buildHostConfirmationCard() : _buildHandoverPollCard(),
          ],
        ),
      );
    }

    return _buildFinderActionBar();
  }

  Widget _buildFinderActionBar() {
    // Only the finder sees action buttons
    if (!_isFinder) {
      if (_caseStatus == 'READY_FOR_PICKUP' &&
          _handoverConfirmationRequestedAt != null) {
        return Container(
          color: AppColors.success.withAlpha(16),
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined,
                  size: 15, color: AppColors.success),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'The finder requested confirmation. Confirm once you have received the item.',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textPrimary),
                ),
              ),
              const SizedBox(width: 8),
              _actionBusy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.primary))
                  : ElevatedButton(
                      onPressed: () => _patchStatus('resolve'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        elevation: 0,
                        textStyle: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      child: const Text('Confirm Received'),
                    ),
            ],
          ),
        );
      }

      final label = _statusBarLabel(_caseStatus);
      if (label == null) return const SizedBox.shrink();
      return Container(
        width: double.infinity,
        color: _statusBarColor(_caseStatus).withAlpha(20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: _statusBarColor(_caseStatus),
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    if (_caseStatus == 'CLAIM_SUBMITTED') {
      return Container(
        color: AppColors.accent.withAlpha(22),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Row(
          children: [
            const Icon(Icons.info_outline, size: 15, color: AppColors.accent),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Someone claimed this item. Verify via chat, then release.',
                style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            _actionBusy
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.success))
                : ElevatedButton(
                    onPressed: () => _patchStatus('release'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    child: const Text('Release'),
                  ),
          ],
        ),
      );
    }

    if (_caseStatus == 'READY_FOR_PICKUP') {
      return Container(
        color: AppColors.success.withAlpha(20),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Row(
          children: [
            const Icon(Icons.handshake_outlined, size: 15, color: AppColors.success),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Meet and hand over. Request owner confirmation after the meetup.',
                style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            _actionBusy
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                : ElevatedButton(
                    onPressed: _handoverConfirmationRequestedAt == null
                        ? () => _patchStatus('request-handover-confirmation')
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    child: Text(
                      _handoverConfirmationRequestedAt == null
                          ? 'Request Confirmation'
                          : 'Waiting for Owner',
                    ),
                  ),
          ],
        ),
      );
    }

    if (_caseStatus == 'RESOLVED') {
      return Container(
        color: AppColors.success.withAlpha(15),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: const Row(
          children: [
            Icon(Icons.check_circle, size: 15, color: AppColors.success),
            SizedBox(width: 8),
            Text('Item successfully handed over — case closed.',
                style: TextStyle(fontSize: 12, color: AppColors.success, fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildHandoverPollCard() {
    if (_isFinder) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F7FB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFC5DAE8)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.pending_actions, color: AppColors.primary, size: 18),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Confirmation Sent',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'A confirmation request has been sent to the claimant. Once they approve receipt, this item will close automatically.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.success.withAlpha(12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.success.withAlpha(90)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.success.withAlpha(18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.fact_check_outlined, color: AppColors.success, size: 18),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Delivery Confirmation Poll',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Did you receive this item from the host?',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _actionBusy ? null : () => _patchStatus('resolve'),
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text(
                    'Yes, Received',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _actionBusy
                      ? null
                      : () {
                          _sendQuickText('I have not received the item yet.');
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Host has been notified that handover is not complete yet.',
                                ),
                              ),
                            );
                          }
                        },
                  icon: const Icon(Icons.schedule, size: 16),
                  label: const Text(
                    'Not Yet',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHostConfirmationCard() {
    final waiting = _handoverConfirmationRequestedAt != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: waiting ? const Color(0xFFF0F7FB) : AppColors.primary.withAlpha(10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: waiting ? const Color(0xFFC5DAE8) : AppColors.primary.withAlpha(90),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: waiting ? AppColors.primary.withAlpha(18) : AppColors.success.withAlpha(18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              waiting ? Icons.pending_actions : Icons.verified_user_outlined,
              color: waiting ? AppColors.primary : AppColors.success,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  waiting ? 'Waiting For Owner Reply' : 'Ask Owner To Confirm Delivery',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  waiting
                      ? 'A confirmation request has already been sent in this chat. The owner must answer it to close the item.'
                      : 'After you meet and hand over the item, send a confirmation request here so the owner can approve receipt.',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ElevatedButton.icon(
                    onPressed: waiting || _actionBusy
                        ? null
                        : () => _patchStatus('request-handover-confirmation'),
                    icon: Icon(
                      waiting ? Icons.hourglass_top : Icons.send_outlined,
                      size: 16,
                    ),
                    label: Text(waiting ? 'Request Sent' : 'Request Confirmation'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _statusBarLabel(String status) {
    switch (status) {
      case 'CLAIM_SUBMITTED': return 'Your claim is under review by the finder.';
      case 'READY_FOR_PICKUP':
        return _handoverConfirmationRequestedAt != null
            ? 'Meeting done? Confirm receipt to close this item.'
            : 'The finder has released this item. Arrange a meetup!';
      case 'RESOLVED': return 'Item has been handed over — case closed.';
      default: return null;
    }
  }

  Color _statusBarColor(String status) {
    switch (status) {
      case 'CLAIM_SUBMITTED': return AppColors.accent;
      case 'READY_FOR_PICKUP': return AppColors.success;
      case 'RESOLVED': return AppColors.success;
      default: return AppColors.primary;
    }
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg) {
    final isMe = msg['sender_client_id'] == _myClientId;
    final senderName = msg['sender_name']?.toString() ?? msg['sender_type']?.toString() ?? '';
    final text = msg['message_text']?.toString();
    final imagePath = msg['image_path']?.toString();
    final lat = msg['location_lat'];
    final lng = msg['location_lng'];
    final locationLabel = msg['location_label']?.toString();
    final time = msg['created_at']?.toString().split('T').last.substring(0, 5) ?? '';

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 3),
                child: Text(senderName, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMe ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(isMe ? 14 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 14),
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black.withAlpha(12), blurRadius: 6, offset: const Offset(0, 2))
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (text != null && text.isNotEmpty)
                    Text(text, style: TextStyle(color: isMe ? Colors.white : AppColors.textPrimary, fontSize: 14, height: 1.4)),
                  if (imagePath != null && imagePath.isNotEmpty)
                    _buildImageMessage(imagePath, isMe),
                  if (lat != null && lng != null)
                    _buildLocationMessage(lat, lng, locationLabel, isMe),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                top: 3,
                left: isMe ? 0 : 4,
                right: isMe ? 4 : 0,
              ),
              child: Text(time, style: TextStyle(fontSize: 10, color: Colors.grey[500])),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageMessage(String imagePath, bool isMe) {
    final api = context.read<ApiService>();
    final baseUrl = api.client.options.baseUrl.replaceAll(RegExp(r'/$'), '');
    final url = imagePath.startsWith('http') ? imagePath : '$baseUrl/$imagePath';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          width: 220,
          fit: BoxFit.cover,
          errorBuilder: (ctx, e, s) => const Icon(Icons.broken_image, size: 40, color: Colors.grey),
        ),
      ),
    );
  }

  Widget _buildLocationMessage(dynamic lat, dynamic lng, String? label, bool isMe) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isMe ? Colors.white.withAlpha(30) : AppColors.lightBlueFill,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.place, color: isMe ? Colors.white : AppColors.primary, size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label?.isNotEmpty == true ? label! : 'Shared location',
                    style: TextStyle(
                      color: isMe ? Colors.white : AppColors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    'Lat: ${lat.toString()}, Lng: ${lng.toString()}',
                    style: TextStyle(
                      color: isMe ? Colors.white70 : Colors.grey[600],
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar({required bool embedded}) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: SafeArea(
        top: false,
        bottom: !embedded,
        child: Row(
          children: [
            IconButton(
              icon: _sendingImage
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.photo, color: AppColors.primary),
              onPressed: _sendingImage ? null : _sendImage,
              tooltip: 'Send image',
            ),
            IconButton(
              icon: const Icon(Icons.place, color: AppColors.primary),
              onPressed: _sendLocation,
              tooltip: 'Share location',
            ),
            Expanded(
              child: TextField(
                controller: _textCtrl,
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  hintStyle: const TextStyle(fontSize: 14),
                  filled: true,
                  fillColor: AppColors.lightBlueFill,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  isDense: true,
                ),
                maxLines: null,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendText(),
              ),
            ),
            const SizedBox(width: 6),
            Material(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: _sendText,
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: Icon(Icons.send, color: Colors.white, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingChatWindow extends StatefulWidget {
  const _FloatingChatWindow({
    required this.caseId,
    required this.caseTitle,
    this.holderLocationText,
    this.isMyItem = false,
    this.initialCaseStatus,
    this.counterpartName,
    this.counterpartPhone,
    this.initialHandoverConfirmationRequestedAt,
    this.initialHandoverConfirmationRequestedByClientId,
  });

  final int caseId;
  final String caseTitle;
  final String? holderLocationText;
  final bool isMyItem;
  final String? initialCaseStatus;
  final String? counterpartName;
  final String? counterpartPhone;
  final String? initialHandoverConfirmationRequestedAt;
  final int? initialHandoverConfirmationRequestedByClientId;

  @override
  State<_FloatingChatWindow> createState() => _FloatingChatWindowState();
}

class _FloatingChatWindowState extends State<_FloatingChatWindow> {
  static const double _minWidth = 360;
  static const double _minHeight = 420;
  static const double _frameMargin = 16;

  double? _width;
  double? _height;
  double? _left;
  double? _top;

  void _ensureLayout(Size viewport) {
    final maxWidth = math.max(320.0, viewport.width - (_frameMargin * 2));
    final maxHeight = math.max(360.0, viewport.height - (_frameMargin * 2));
    _width ??= math.min(viewport.width >= 1200 ? 540 : 480, maxWidth);
    _height ??= math.min(viewport.height >= 900 ? 700 : 620, maxHeight);
    _width = _width!.clamp(math.min(_minWidth, maxWidth), maxWidth).toDouble();
    _height = _height!.clamp(math.min(_minHeight, maxHeight), maxHeight).toDouble();
    _left ??= math.max(_frameMargin, viewport.width - _width! - _frameMargin);
    _top ??= math.max(_frameMargin, viewport.height - _height! - _frameMargin);
    _left = _left!.clamp(_frameMargin, math.max(_frameMargin, viewport.width - _width! - _frameMargin)).toDouble();
    _top = _top!.clamp(_frameMargin, math.max(_frameMargin, viewport.height - _height! - _frameMargin)).toDouble();
  }

  void _dragBy(DragUpdateDetails details, Size viewport) {
    setState(() {
      _left = (_left! + details.delta.dx).clamp(
        _frameMargin,
        math.max(_frameMargin, viewport.width - _width! - _frameMargin),
      ).toDouble();
      _top = (_top! + details.delta.dy).clamp(
        _frameMargin,
        math.max(_frameMargin, viewport.height - _height! - _frameMargin),
      ).toDouble();
    });
  }

  void _resizeBy(DragUpdateDetails details, Size viewport) {
    final maxWidth = math.max(320.0, viewport.width - (_frameMargin * 2));
    final maxHeight = math.max(360.0, viewport.height - (_frameMargin * 2));
    setState(() {
      _width = (_width! + details.delta.dx).clamp(math.min(_minWidth, maxWidth), maxWidth).toDouble();
      _height = (_height! + details.delta.dy).clamp(math.min(_minHeight, maxHeight), maxHeight).toDouble();
      _left = _left!.clamp(_frameMargin, math.max(_frameMargin, viewport.width - _width! - _frameMargin)).toDouble();
      _top = _top!.clamp(_frameMargin, math.max(_frameMargin, viewport.height - _height! - _frameMargin)).toDouble();
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    _ensureLayout(viewport);

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              behavior: HitTestBehavior.opaque,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: _left,
            top: _top,
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: _width,
                height: _height,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F9FB),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFBFD1DE)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(30),
                      blurRadius: 32,
                      offset: const Offset(0, 18),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      Column(
                        children: [
                          GestureDetector(
                            onPanUpdate: (details) => _dragBy(details, viewport),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                border: Border(bottom: BorderSide(color: Color(0xFF234863))),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withAlpha(26),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(
                                      Icons.chat_bubble_outline,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.caseTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Chat linked to item #${widget.caseId} • Drag this bar to move',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white.withAlpha(220),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Close chat',
                                    onPressed: () => Navigator.of(context).pop(),
                                    icon: const Icon(Icons.close, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: ChatScreen(
                              caseId: widget.caseId,
                              caseTitle: widget.caseTitle,
                              holderLocationText: widget.holderLocationText,
                              isMyItem: widget.isMyItem,
                              initialCaseStatus: widget.initialCaseStatus,
                              counterpartName: widget.counterpartName,
                              counterpartPhone: widget.counterpartPhone,
                              initialHandoverConfirmationRequestedAt:
                                  widget.initialHandoverConfirmationRequestedAt,
                              initialHandoverConfirmationRequestedByClientId:
                                  widget.initialHandoverConfirmationRequestedByClientId,
                              embedded: true,
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: GestureDetector(
                          onPanUpdate: (details) => _resizeBy(details, viewport),
                          child: Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.bottomRight,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDF5FA),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.only(right: 5, bottom: 5),
                              child: Icon(
                                Icons.drag_handle,
                                size: 15,
                                color: Colors.blueGrey.shade400,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Location Share Dialog ────────────────────────────────────────────────────

class _LocationShareDialog extends StatefulWidget {
  final void Function(double lat, double lng, String label) onShare;
  const _LocationShareDialog({required this.onShare});

  @override
  State<_LocationShareDialog> createState() => _LocationShareDialogState();
}

class _LocationShareDialogState extends State<_LocationShareDialog> {
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  void _share() {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());
    if (lat == null || lng == null) {
      setState(() => _error = 'Please enter valid latitude and longitude.');
      return;
    }
    widget.onShare(lat, lng, _labelCtrl.text.trim());
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: const Row(
        children: [
          Icon(Icons.place, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Share Location', style: TextStyle(fontSize: 17, color: AppColors.primary, fontWeight: FontWeight.bold)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Enter the meeting location coordinates and a label. This will be visible to both parties and admin for safety.',
            style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.5),
          ),
          const SizedBox(height: 14),
          _locationField(_labelCtrl, 'Location label (e.g. "KBC bus stop, Kimironko")', Icons.label),
          const SizedBox(height: 10),
          _locationField(_latCtrl, 'Latitude (e.g. -1.9706)', Icons.gps_fixed, keyboardType: TextInputType.number),
          const SizedBox(height: 10),
          _locationField(_lngCtrl, 'Longitude (e.g. 30.1044)', Icons.gps_not_fixed, keyboardType: TextInputType.number),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 12)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _share,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: const Text('Share', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _locationField(TextEditingController ctrl, String hint, IconData icon, {TextInputType? keyboardType}) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 12),
        prefixIcon: Icon(icon, size: 18, color: AppColors.primary),
        filled: true,
        fillColor: AppColors.lightBlueFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
        isDense: true,
      ),
    );
  }
}
