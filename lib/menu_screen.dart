import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'game_mode.dart';
import 'game_screen.dart';
import 'p2p_service.dart';
import 'theme_controller.dart';
import 'ultimate_game_screen.dart';

enum BotGameVariant {
  classic,
  fifo,
  relocate,
  ultimate,
}

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with TickerProviderStateMixin {
  OxoThemePalette get _p => OxoThemeController.instance.palette;

  BotDifficulty _selectedDifficulty = BotDifficulty.medium;
  String _playerSymbol = 'X'; // 'X' = Play 1st, 'O' = Play 2nd
  BotGameVariant _botGameVariant = BotGameVariant.classic;
  BotGameVariant _onlineVariant = BotGameVariant.classic;

  late AnimationController _headerController;
  late Animation<double> _headerScale;

  @override
  void initState() {
    super.initState();
    _headerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _headerScale = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _headerController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final urlRoom = P2PService.instance.getInitialRoomFromUrl();
      if (urlRoom.length == 6 && mounted) {
        P2PService.instance.clearRoomFromUrl();
        _showOnlinePvPDialog(initialJoinCode: urlRoom);
      }
    });
  }

  @override
  void dispose() {
    _headerController.dispose();
    super.dispose();
  }

  void _startGame(
    GameMode mode, {
    BoardRule initialRule = BoardRule.classic,
    String? roomCode,
    bool isOnlineHost = true,
    String? onlineSymbol,
  }) async {
    Widget targetScreen;
    final symbolToUse = onlineSymbol ?? _playerSymbol;
    if (mode == GameMode.ultimateVsBot ||
        mode == GameMode.ultimateOnlineMultiplayer) {
      targetScreen = UltimateGameScreen(
        gameMode: mode,
        difficulty: _selectedDifficulty,
        playerSymbol: symbolToUse,
        roomCode: roomCode,
        isOnlineHost: isOnlineHost,
      );
    } else {
      targetScreen = GameScreen(
        gameMode: mode,
        difficulty: _selectedDifficulty,
        playerSymbol: symbolToUse,
        initialRule: initialRule,
        roomCode: roomCode,
        isOnlineHost: isOnlineHost,
      );
    }

    final nextSymbol = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => targetScreen),
    );
    if (nextSymbol != null && mounted) {
      setState(() {
        _playerSymbol = nextSymbol;
      });
    }
  }

  void _launchOnlineMatch({
    required BotGameVariant variant,
    required String roomCode,
    required bool isHost,
  }) {
    final assignedSymbol = isHost ? 'X' : 'O';
    if (variant == BotGameVariant.ultimate) {
      _startGame(
        GameMode.ultimateOnlineMultiplayer,
        roomCode: roomCode,
        isOnlineHost: isHost,
        onlineSymbol: assignedSymbol,
      );
    } else {
      BoardRule rule = BoardRule.classic;
      if (variant == BotGameVariant.fifo) {
        rule = BoardRule.fifo;
      } else if (variant == BotGameVariant.relocate) {
        rule = BoardRule.relocate;
      }
      _startGame(
        GameMode.onlineMultiplayer,
        initialRule: rule,
        roomCode: roomCode,
        isOnlineHost: isHost,
        onlineSymbol: assignedSymbol,
      );
    }
  }

  String _variantLabelFromString(String rawVariant) {
    switch (rawVariant) {
      case 'fifo':
        return '3-Piece FIFO';
      case 'relocate':
        return '3-Piece Relocate';
      case 'ultimate':
        return 'Ultimate 9×9';
      case 'classic':
      default:
        return 'Classic 3×3';
    }
  }

  String _formatRoomAge(int updatedAtMs) {
    if (updatedAtMs <= 0) return 'Recently';
    final diffMs = DateTime.now().millisecondsSinceEpoch - updatedAtMs;
    if (diffMs < 45000) return 'Just now';
    final mins = diffMs ~/ 60000;
    if (mins < 60) return '${mins}m ago';
    final hours = mins ~/ 60;
    if (hours < 24) return '${hours}h ago';
    final days = hours ~/ 24;
    return '${days}d ago';
  }

  void _showOnlinePvPDialog({String? initialJoinCode}) {
    bool isCreateTab = false;
    String? activeRoomCode;
    String? joiningRoomCode =
        (initialJoinCode != null && initialJoinCode.length == 6)
            ? initialJoinCode
            : null;
    String? deletingRoomCode;
    bool isClearingUnused = false;
    bool isLoadingRooms = true;
    bool didInitModal = false;
    bool isModalClosed = false;
    bool hasLaunchedMatch = false;
    String? feedbackText;
    bool isFeedbackError = false;
    List<OnlineRoomSummary> rooms = <OnlineRoomSummary>[];

    final TextEditingController joinController =
        TextEditingController(text: initialJoinCode ?? '');
    StreamSubscription<P2PConnectionStatus>? statusSub;
    StreamSubscription<P2PMessage>? msgSub;

    void safeSetModalState(
      void Function(void Function()) setModalState,
      void Function() fn,
    ) {
      if (!isModalClosed) {
        setModalState(fn);
      }
    }

    Future<void> refreshRoomList(
      void Function(void Function()) setModalState,
    ) async {
      safeSetModalState(setModalState, () {
        isLoadingRooms = true;
      });
      final fetched = await P2PService.instance.fetchRooms();
      safeSetModalState(setModalState, () {
        rooms = fetched;
        isLoadingRooms = false;
      });
    }

    void startHosting(void Function(void Function()) setModalState) {
      final code = P2PService.instance.createRoom(
        variantName: _onlineVariant.name,
      );
      safeSetModalState(setModalState, () {
        activeRoomCode = code;
        joiningRoomCode = null;
        feedbackText = null;
        isFeedbackError = false;
      });
    }

    Future<void> handleDeleteRoom(
      String code,
      void Function(void Function()) setModalState,
    ) async {
      safeSetModalState(setModalState, () {
        deletingRoomCode = code;
        feedbackText = null;
        isFeedbackError = false;
      });
      final res = await P2PService.instance.deleteRoom(code);
      safeSetModalState(setModalState, () {
        deletingRoomCode = null;
        if (res.ok) {
          if (activeRoomCode == code) {
            activeRoomCode = null;
          }
          rooms = rooms.where((r) => r.roomCode != code).toList();
          feedbackText = 'Deleted room $code';
          isFeedbackError = false;
        } else {
          feedbackText = res.message ?? 'Could not delete room $code.';
          isFeedbackError = true;
        }
      });
      if (!res.ok) {
        await refreshRoomList(setModalState);
      }
    }

    Future<void> handleClearClosedAndStale(
      void Function(void Function()) setModalState,
    ) async {
      final targets = rooms.where((r) => !r.isJoinable && r.isUnused).toList();
      if (targets.isEmpty) return;
      safeSetModalState(setModalState, () {
        isClearingUnused = true;
        feedbackText = null;
        isFeedbackError = false;
      });
      int removedCount = 0;
      for (final room in targets) {
        final res = await P2PService.instance.deleteRoom(room.roomCode);
        if (res.ok) removedCount++;
      }
      await refreshRoomList(setModalState);
      safeSetModalState(setModalState, () {
        isClearingUnused = false;
        feedbackText = removedCount > 0
            ? 'Removed $removedCount unused ${removedCount == 1 ? 'room' : 'rooms'}'
            : 'No unused rooms removed';
        isFeedbackError = false;
      });
    }

    void joinSpecificRoom(
      String code,
      void Function(void Function()) setModalState,
    ) {
      final cleaned = P2PService.normalizeRoomCode(code);
      safeSetModalState(setModalState, () {
        joiningRoomCode = cleaned;
        joinController.text = cleaned;
        feedbackText = null;
        isFeedbackError = false;
      });
      P2PService.instance.joinRoom(cleaned);
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (!didInitModal) {
              didInitModal = true;
              statusSub = P2PService.instance.statusStream.listen((status) {
                if (hasLaunchedMatch || isModalClosed) return;
                if (status == P2PConnectionStatus.connected) {
                  if (P2PService.instance.isHost && activeRoomCode != null) {
                    P2PService.instance.send('match_init', <String, dynamic>{
                      'variant': _onlineVariant.name,
                      'roomCode': activeRoomCode,
                    });
                    hasLaunchedMatch = true;
                    final code = activeRoomCode!;
                    if (modalContext.mounted) {
                      Navigator.of(modalContext).pop();
                    }
                    _launchOnlineMatch(
                      variant: _onlineVariant,
                      roomCode: code,
                      isHost: true,
                    );
                  } else if (!P2PService.instance.isHost) {
                    P2PService.instance
                        .send('guest_ready', <String, dynamic>{});
                    safeSetModalState(setModalState, () {});
                  }
                } else if (status == P2PConnectionStatus.error) {
                  final errMsg = P2PService.instance.errorMessage ?? '';
                  safeSetModalState(setModalState, () {
                    joiningRoomCode = null;
                    if (activeRoomCode != null &&
                        errMsg.toLowerCase().contains('deleted')) {
                      activeRoomCode = null;
                      feedbackText = errMsg;
                      isFeedbackError = true;
                    }
                  });
                  refreshRoomList(setModalState);
                } else {
                  safeSetModalState(setModalState, () {});
                }
              });

              msgSub = P2PService.instance.messages.listen((msg) {
                if (hasLaunchedMatch || isModalClosed) return;
                if (msg.type == 'guest_ready' &&
                    P2PService.instance.isHost &&
                    activeRoomCode != null) {
                  P2PService.instance.send('match_init', <String, dynamic>{
                    'variant': _onlineVariant.name,
                    'roomCode': activeRoomCode,
                  });
                } else if (msg.type == 'match_init' &&
                    !P2PService.instance.isHost) {
                  final vName = msg.data['variant'] as String? ?? 'classic';
                  BotGameVariant resolved = BotGameVariant.classic;
                  for (final v in BotGameVariant.values) {
                    if (v.name == vName) {
                      resolved = v;
                      break;
                    }
                  }
                  final code = P2PService.instance.roomCode ??
                      joiningRoomCode ??
                      P2PService.normalizeRoomCode(joinController.text);
                  hasLaunchedMatch = true;
                  if (modalContext.mounted) {
                    Navigator.of(modalContext).pop();
                  }
                  _launchOnlineMatch(
                    variant: resolved,
                    roomCode: code,
                    isHost: false,
                  );
                }
              });

              WidgetsBinding.instance.addPostFrameCallback((_) {
                refreshRoomList(setModalState);
                if (initialJoinCode != null && initialJoinCode.length == 6) {
                  P2PService.instance.joinRoom(initialJoinCode);
                }
              });
            }

            final status = P2PService.instance.status;
            final inviteUrl = activeRoomCode != null
                ? P2PService.instance.buildInviteUrl(activeRoomCode!)
                : '';
            final closedOrStaleCount =
                rooms.where((r) => !r.isJoinable && r.isUnused).length;

            final p = _p;
            return SingleChildScrollView(
              child: Container(
                padding: EdgeInsets.only(
                  left: 24,
                  right: 24,
                  top: 24,
                  bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border.all(color: p.lineColor, width: 1),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.accentOnline.withAlpha(28),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.wifi_tethering_rounded,
                            color: p.accentOnline,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Online PvP Room',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: p.textPrimary,
                                ),
                              ),
                              Text(
                                'Join an open room, remove unused rooms, or create one',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Segmented navigation: Browse Rooms (default) | Create Room
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: p.bgColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.lineColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              key: const ValueKey('tab_browse_rooms'),
                              onTap: () {
                                if (isCreateTab) {
                                  if (activeRoomCode != null) {
                                    P2PService.instance.disconnect();
                                  }
                                  safeSetModalState(setModalState, () {
                                    isCreateTab = false;
                                    activeRoomCode = null;
                                    feedbackText = null;
                                    isFeedbackError = false;
                                  });
                                  refreshRoomList(setModalState);
                                }
                              },
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: !isCreateTab
                                      ? p.accentOnline.withAlpha(32)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: !isCreateTab
                                        ? p.accentOnline
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'Browse Rooms',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: !isCreateTab
                                          ? p.textPrimary
                                          : p.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: GestureDetector(
                              key: const ValueKey('tab_create_room'),
                              onTap: () {
                                if (!isCreateTab) {
                                  if (status ==
                                      P2PConnectionStatus.connecting) {
                                    P2PService.instance.disconnect();
                                  }
                                  safeSetModalState(setModalState, () {
                                    isCreateTab = true;
                                    joiningRoomCode = null;
                                    feedbackText = null;
                                    isFeedbackError = false;
                                  });
                                }
                              },
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: isCreateTab
                                      ? p.accentOnline.withAlpha(32)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isCreateTab
                                        ? p.accentOnline
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'Create Room',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: isCreateTab
                                          ? p.textPrimary
                                          : p.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    if (!isCreateTab) ...[
                      // Room Browser Toolbar
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isLoadingRooms
                                  ? 'Database Rooms · Loading...'
                                  : 'Database Rooms · ${rooms.length}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: p.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          if (closedOrStaleCount > 0)
                            TextButton.icon(
                              key: const ValueKey('clear_unused_rooms_button'),
                              onPressed: isClearingUnused
                                  ? null
                                  : () =>
                                      handleClearClosedAndStale(setModalState),
                              icon: Icon(
                                Icons.cleaning_services_rounded,
                                size: 15,
                                color: p.accentO,
                              ),
                              label: Text(
                                isClearingUnused
                                    ? 'Clearing...'
                                    : 'Clear Unused',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: p.accentO,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                              ),
                            ),
                          IconButton(
                            key: const ValueKey('refresh_rooms_button'),
                            onPressed: isLoadingRooms
                                ? null
                                : () => refreshRoomList(setModalState),
                            tooltip: 'Refresh rooms',
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.refresh_rounded,
                              size: 20,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Room List / Loading / Empty State
                      if (isLoadingRooms && rooms.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 28,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: p.bgColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.lineColor),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    p.accentOnline,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(
                                  'Checking rooms in database...',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (rooms.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 22,
                            horizontal: 18,
                          ),
                          decoration: BoxDecoration(
                            color: p.bgColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.lineColor),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'No waiting or unused rooms in the database.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                key: const ValueKey('empty_create_room_button'),
                                onPressed: () {
                                  safeSetModalState(setModalState, () {
                                    isCreateTab = true;
                                    feedbackText = null;
                                    isFeedbackError = false;
                                  });
                                },
                                icon: const Icon(
                                  Icons.add_rounded,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Create New Room',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: p.accentOnline,
                                  foregroundColor: p.buttonFgOnOnline,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 260),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: rooms.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final room = rooms[index];
                              final isJoiningThis =
                                  status == P2PConnectionStatus.connecting &&
                                      joiningRoomCode == room.roomCode;
                              final isDeletingThis =
                                  deletingRoomCode == room.roomCode;
                              final statusLabel = room.isJoinable
                                  ? 'Waiting'
                                  : (room.status == 'closed'
                                      ? 'Unused · Closed'
                                      : 'Unused · Idle');

                              return Container(
                                key: ValueKey('room_item_${room.roomCode}'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: p.bgColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: room.isJoinable
                                        ? p.accentOnline.withAlpha(90)
                                        : p.lineColor,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            room.roomCode,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 2.5,
                                              color: room.isJoinable
                                                  ? p.textPrimary
                                                  : p.textMuted,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text.rich(
                                            TextSpan(
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: p.textMuted,
                                              ),
                                              children: [
                                                TextSpan(
                                                  text: _variantLabelFromString(
                                                    room.variant,
                                                  ),
                                                ),
                                                const TextSpan(text: ' · '),
                                                TextSpan(
                                                  text: statusLabel,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color: room.isJoinable
                                                        ? p.accentOnline
                                                        : p.textSecondary,
                                                  ),
                                                ),
                                                const TextSpan(text: ' · '),
                                                TextSpan(
                                                  text: _formatRoomAge(
                                                    room.updatedAt,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (room.isJoinable) ...[
                                      ElevatedButton(
                                        key: ValueKey(
                                          'join_existing_${room.roomCode}',
                                        ),
                                        onPressed: (isJoiningThis ||
                                                isDeletingThis)
                                            ? null
                                            : () => joinSpecificRoom(
                                                  room.roomCode,
                                                  setModalState,
                                                ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: p.accentOnline,
                                          foregroundColor: p.buttonFgOnOnline,
                                          minimumSize: const Size(64, 40),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                        child: Text(
                                          isJoiningThis ? 'Joining' : 'Join',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    if (room.isUnused)
                                      IconButton(
                                        key: ValueKey(
                                          'delete_room_${room.roomCode}',
                                        ),
                                        onPressed: (isDeletingThis ||
                                                isClearingUnused)
                                            ? null
                                            : () => handleDeleteRoom(
                                                  room.roomCode,
                                                  setModalState,
                                                ),
                                        tooltip: 'Delete unused room',
                                        constraints: const BoxConstraints(
                                          minWidth: 40,
                                          minHeight: 40,
                                        ),
                                        icon: isDeletingThis
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  valueColor:
                                                      AlwaysStoppedAnimation<
                                                          Color>(p.accentO),
                                                ),
                                              )
                                            : Icon(
                                                Icons.delete_outline_rounded,
                                                size: 20,
                                                color: p.accentO,
                                              ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),

                      if (feedbackText != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          feedbackText!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isFeedbackError ? p.accentO : p.accentOnline,
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),
                      Divider(color: p.lineColor, height: 1),
                      const SizedBox(height: 14),

                      // Direct 6-character key entry
                      Text(
                        'Have a 6-character room key?',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const ValueKey('room_code_input'),
                              controller: joinController,
                              textCapitalization: TextCapitalization.characters,
                              maxLength: 6,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 3,
                                color: p.textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              textAlign: TextAlign.center,
                              decoration: InputDecoration(
                                counterText: '',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 13,
                                ),
                                hintText: 'K7M9P2',
                                hintStyle: TextStyle(
                                  color: p.hintText,
                                  letterSpacing: 3,
                                ),
                                filled: true,
                                fillColor: p.bgColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: p.lineColor),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: p.lineColor),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: p.accentOnline,
                                    width: 1.8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            key: const ValueKey('join_room_button'),
                            onPressed: status == P2PConnectionStatus.connecting
                                ? null
                                : () => joinSpecificRoom(
                                      joinController.text,
                                      setModalState,
                                    ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: p.accentOnline,
                              foregroundColor: p.buttonFgOnOnline,
                              minimumSize: const Size(104, 46),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              status == P2PConnectionStatus.connecting
                                  ? 'Joining...'
                                  : 'Join Key',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (status == P2PConnectionStatus.error &&
                          P2PService.instance.errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          P2PService.instance.errorMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: p.accentO,
                          ),
                        ),
                      ],
                    ] else ...[
                      // Create Room View
                      Text(
                        'Select Game Mode',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildOnlineVariantChip(
                            label: 'Classic 3×3',
                            variant: BotGameVariant.classic,
                            setModalState: setModalState,
                          ),
                          _buildOnlineVariantChip(
                            label: '3-Piece FIFO',
                            variant: BotGameVariant.fifo,
                            setModalState: setModalState,
                          ),
                          _buildOnlineVariantChip(
                            label: '3-Piece Relocate',
                            variant: BotGameVariant.relocate,
                            setModalState: setModalState,
                          ),
                          _buildOnlineVariantChip(
                            label: 'Ultimate 9×9',
                            variant: BotGameVariant.ultimate,
                            setModalState: setModalState,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      if (activeRoomCode == null) ...[
                        Text(
                          'A room is only saved to the database when you click Create New Room below.',
                          style: TextStyle(
                            fontSize: 13,
                            color: p.textMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            key: const ValueKey('create_new_room_button'),
                            onPressed: () => startHosting(setModalState),
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: const Text(
                              'Create New Room',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: p.accentOnline,
                              foregroundColor: p.buttonFgOnOnline,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        if (feedbackText != null) ...[
                          const SizedBox(height: 12),
                          Center(
                            child: Text(
                              feedbackText!,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isFeedbackError
                                    ? p.accentO
                                    : p.accentOnline,
                              ),
                            ),
                          ),
                        ],
                      ] else ...[
                        Text(
                          'Active Room Key',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 18,
                            horizontal: 20,
                          ),
                          decoration: BoxDecoration(
                            color: p.bgColor,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: p.accentOnline.withAlpha(110),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                activeRoomCode!,
                                key: const ValueKey('generated_room_code'),
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 6,
                                  color: p.accentOnline,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: const ValueKey(
                                        'copy_room_code_button',
                                      ),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: activeRoomCode!),
                                        );
                                        safeSetModalState(setModalState, () {
                                          feedbackText =
                                              'Copied room key $activeRoomCode';
                                          isFeedbackError = false;
                                        });
                                      },
                                      icon: Icon(
                                        Icons.copy_rounded,
                                        size: 16,
                                        color: p.textPrimary,
                                      ),
                                      label: Text(
                                        'Copy Key',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(color: p.lineColor),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: const ValueKey(
                                        'copy_invite_link_button',
                                      ),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: inviteUrl),
                                        );
                                        safeSetModalState(setModalState, () {
                                          feedbackText =
                                              'Copied shareable invite link';
                                          isFeedbackError = false;
                                        });
                                      },
                                      icon: Icon(
                                        Icons.link_rounded,
                                        size: 16,
                                        color: p.accentOnline,
                                      ),
                                      label: Text(
                                        'Invite Link',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: p.accentOnline,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(
                                          color: p.accentOnline.withAlpha(120),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (feedbackText != null) ...[
                          const SizedBox(height: 10),
                          Center(
                            child: Text(
                              feedbackText!,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isFeedbackError
                                    ? p.accentO
                                    : p.accentOnline,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  p.accentOnline,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                status == P2PConnectionStatus.error
                                    ? (P2PService.instance.errorMessage ??
                                        'Connection error')
                                    : 'Waiting for opponent in Browse Rooms or via key...',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const ValueKey('delete_hosted_room_button'),
                            onPressed: deletingRoomCode == activeRoomCode
                                ? null
                                : () => handleDeleteRoom(
                                      activeRoomCode!,
                                      setModalState,
                                    ),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: p.accentO,
                            ),
                            label: Text(
                              deletingRoomCode == activeRoomCode
                                  ? 'Deleting Room...'
                                  : 'Delete Unused Room',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: p.accentO,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: p.accentO.withAlpha(110)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      isModalClosed = true;
      statusSub?.cancel();
      msgSub?.cancel();
      if (!hasLaunchedMatch) {
        P2PService.instance.disconnect();
      }
    });
  }

  Widget _buildOnlineVariantChip({
    required String label,
    required BotGameVariant variant,
    required void Function(void Function()) setModalState,
  }) {
    final p = _p;
    final isSelected = _onlineVariant == variant;
    return GestureDetector(
      key: ValueKey('online_variant_${variant.name}'),
      onTap: () {
        P2PService.instance.setRoomVariant(variant.name);
        setModalState(() {
          _onlineVariant = variant;
        });
        setState(() {
          _onlineVariant = variant;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? p.accentOnline.withAlpha(30) : p.bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? p.accentOnline : p.lineColor,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? p.textPrimary : p.textSecondary,
          ),
        ),
      ),
    );
  }

  void _showBotDifficultyDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final p = _p;
          return SingleChildScrollView(
            child: Container(
              padding: EdgeInsets.only(
                left: 28,
                right: 28,
                top: 28,
                bottom: 28 + MediaQuery.of(context).viewInsets.bottom,
              ),
              decoration: BoxDecoration(
                color: p.surfaceColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: p.lineColor, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: p.shadowColor,
                    blurRadius: 20,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: p.accentO.withAlpha(30),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.smart_toy_rounded, color: p.accentO, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'VS Bot Settings',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              'Configure variant, difficulty & turn order',
                              style: TextStyle(
                                fontSize: 13,
                                color: p.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Section 1: Game Variant Selection (Classic 3x3 vs Ultimate 9x9)
                  Text(
                    'GAME VARIANT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      color: p.textSubtle,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSideCard(
                          symbol: '3×3',
                          title: 'Classic',
                          subtitle: 'Standard grid',
                          color: p.accentX,
                          isSelected: _botGameVariant == BotGameVariant.classic,
                          onTap: () {
                            setModalState(() {
                              _botGameVariant = BotGameVariant.classic;
                            });
                            setState(() {
                              _botGameVariant = BotGameVariant.classic;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSideCard(
                          symbol: '9×9',
                          title: 'Ultimate',
                          subtitle: '9 boards in 1',
                          color: p.accentUltimate,
                          isSelected: _botGameVariant == BotGameVariant.ultimate,
                          onTap: () {
                            setModalState(() {
                              _botGameVariant = BotGameVariant.ultimate;
                            });
                            setState(() {
                              _botGameVariant = BotGameVariant.ultimate;
                            });
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Section 2: Play Order Selection (Play 1st as X or Play 2nd as O)
                  Text(
                    'PLAY ORDER',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      color: p.textSubtle,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSideCard(
                          symbol: 'X',
                          title: 'Play 1st',
                          subtitle: 'You start as X',
                          color: p.accentX,
                          isSelected: _playerSymbol == 'X',
                          onTap: () {
                            setModalState(() {
                              _playerSymbol = 'X';
                            });
                            setState(() {
                              _playerSymbol = 'X';
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSideCard(
                          symbol: 'O',
                          title: 'Play 2nd',
                          subtitle: 'Bot starts as X',
                          color: p.accentO,
                          isSelected: _playerSymbol == 'O',
                          onTap: () {
                            setModalState(() {
                              _playerSymbol = 'O';
                            });
                            setState(() {
                              _playerSymbol = 'O';
                            });
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Section 3: Bot Difficulty Selection
                  Text(
                    'BOT DIFFICULTY',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      color: p.textSubtle,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...BotDifficulty.values.map((diff) {
                    final isSelected = _selectedDifficulty == diff;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        onTap: () {
                          setModalState(() {
                            _selectedDifficulty = diff;
                          });
                          setState(() {
                            _selectedDifficulty = diff;
                          });
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                          decoration: BoxDecoration(
                            color: isSelected ? p.accentO.withAlpha(25) : p.bgColor,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected ? p.accentO : p.lineColor,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                                color: isSelected ? p.accentO : p.textSubtle,
                                size: 22,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      diff.label,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: isSelected ? p.textPrimary : p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      diff.description,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isSelected ? p.accentO.withAlpha(210) : p.textSubtle,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        if (_botGameVariant == BotGameVariant.ultimate) {
                          _startGame(GameMode.ultimateVsBot);
                        } else if (_botGameVariant == BotGameVariant.fifo) {
                          _startGame(GameMode.vsBot, initialRule: BoardRule.fifo);
                        } else if (_botGameVariant == BotGameVariant.relocate) {
                          _startGame(GameMode.vsBot, initialRule: BoardRule.relocate);
                        } else {
                          _startGame(GameMode.vsBot, initialRule: BoardRule.classic);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.accentO,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 4,
                      ),
                      child: const Text(
                        'Start Match',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSideCard({
    required String symbol,
    required String title,
    required String subtitle,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final p = _p;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? color.withAlpha(25) : p.bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : p.lineColor,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withAlpha(isSelected ? 50 : 25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Text(
                      symbol,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? p.textPrimary : p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: isSelected ? color.withAlpha(220) : p.textSubtle,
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: OxoThemeController.instance,
      builder: (context, _) {
        final p = _p;
        return Scaffold(
          backgroundColor: p.bgColor,
          body: SafeArea(
            child: Stack(
              children: [
                // Background ambient glow circles
                Positioned(
                  top: -60,
                  left: -60,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.accentX.withAlpha(p.isDark ? 20 : 16),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -60,
                  right: -60,
                  child: Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.accentO.withAlpha(p.isDark ? 20 : 16),
                    ),
                  ),
                ),

                // Main menu content
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Animated Logo
                        ScaleTransition(
                          scale: _headerScale,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'O',
                                style: TextStyle(
                                  fontSize: 54,
                                  fontWeight: FontWeight.w900,
                                  color: p.accentO,
                                  shadows: [
                                    Shadow(
                                      color: p.accentO.withAlpha(p.isDark ? 150 : 75),
                                      blurRadius: 20,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'X',
                                style: TextStyle(
                                  fontSize: 54,
                                  fontWeight: FontWeight.w900,
                                  color: p.accentX,
                                  shadows: [
                                    Shadow(
                                      color: p.accentX.withAlpha(p.isDark ? 150 : 75),
                                      blurRadius: 20,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'O',
                                style: TextStyle(
                                  fontSize: 54,
                                  fontWeight: FontWeight.w900,
                                  color: p.accentO,
                                  shadows: [
                                    Shadow(
                                      color: p.accentO.withAlpha(p.isDark ? 150 : 75),
                                      blurRadius: 20,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          decoration: BoxDecoration(
                            color: p.badgeBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.badgeBorder),
                          ),
                          child: Text(
                            'TIC TAC TOE',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 3,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 50),

                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'SELECT GAME MODE',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                              color: p.textSubtle,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Option 1: VS Bot
                        _buildModeCard(
                          title: 'VS Bot',
                          subtitle: 'Challenge smart AI (${_selectedDifficulty.label} • ${_playerSymbol == 'X' ? 'Play 1st' : 'Play 2nd'})',
                          icon: Icons.smart_toy_rounded,
                          gradientColors: [p.accentO, const Color(0xFFFF8E53)],
                          badgeText: '${_selectedDifficulty.label} • $_playerSymbol',
                          badgeColor: p.accentO,
                          onTap: _showBotDifficultyDialog,
                        ),

                        const SizedBox(height: 20),

                        // Option 2: Online PvP (Room Browser & Pair-up Key)
                        _buildModeCard(
                          title: 'Online PvP',
                          subtitle: 'Browse open rooms, create a new room, or join with a key',
                          icon: Icons.wifi_tethering_rounded,
                          gradientColors: [p.accentOnline, p.accentUltimate],
                          badgeText: 'Rooms • P2P',
                          badgeColor: p.accentOnline,
                          onTap: _showOnlinePvPDialog,
                        ),
                      ],
                    ),
                  ),
                ),

                // Top-right theme toggle button
                const Positioned(
                  top: 14,
                  right: 20,
                  child: ThemeToggleButton(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildModeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> gradientColors,
    required String badgeText,
    Color? badgeColor,
    required VoidCallback onTap,
  }) {
    final p = _p;
    return Container(
      decoration: BoxDecoration(
        color: p.surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.lineColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: p.isDark
                ? gradientColors[0].withAlpha(35)
                : p.shadowColor,
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          highlightColor: gradientColors[0].withAlpha(30),
          splashColor: gradientColors[0].withAlpha(40),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                // Icon Avatar
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: gradientColors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: gradientColors[0].withAlpha(70),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 18),

                // Text details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: p.textPrimary,
                              letterSpacing: 0.3,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: (badgeColor ?? gradientColors[0]).withAlpha(24),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: (badgeColor ?? gradientColors[0]).withAlpha(100),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              badgeText,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: badgeColor ?? gradientColors[0],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),

                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: p.hintText,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
