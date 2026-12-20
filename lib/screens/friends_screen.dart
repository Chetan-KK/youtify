import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../services/room_service.dart';
import '../widgets/media_tiles.dart';
import '../widgets/spotify_ui.dart';
import 'auth_screens.dart';
import 'room_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final Set<String> _busyAcceptIds = {};
  final Set<String> _busyRemoveIds = {};
  final Set<String> _invitingFriendIds = {};
  final Set<String> _invitedFriendIds = {};
  String? _lastRoomCode;
  bool _startingSharedRoom = false;

  Future<void> _startSharedRoom() async {
    if (_startingSharedRoom) return;
    if (RoomService.instance.inRoom) {
      await showRoomSheet(context);
      return;
    }
    setState(() => _startingSharedRoom = true);
    try {
      final userName = AuthService.instance.currentUser?.name ?? 'My';
      await RoomService.instance.createRoom(
        title: "$userName's Shared Room",
        tracks: const [],
        isShared: true,
      );
      if (!mounted) return;
      await showRoomSheet(context);
    } on RoomException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not start shared room.')),
        );
    } finally {
      if (mounted) setState(() => _startingSharedRoom = false);
    }
  }

  Future<void> _openFriendInfoSheet(FriendUser friend) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xff1e1e1e),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: const Color(0xff4a4a4a),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ProfileAvatar(
                avatarUrl: friend.avatarUrl,
                initials: friend.initials,
                radius: 30,
                fontSize: 22,
              ),
              const SizedBox(height: 12),
              Text(
                friend.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Friend',
                style: TextStyle(color: spotifyMuted, fontSize: 13),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    _confirmRemoveFriend(friend);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.person_remove_outlined, size: 19),
                  label: const Text(
                    'Remove as friend',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _inviteFriend(FriendUser friend) async {
    if (_invitingFriendIds.contains(friend.id) ||
        _invitedFriendIds.contains(friend.id)) {
      return;
    }
    setState(() => _invitingFriendIds.add(friend.id));
    try {
      await RoomService.instance.inviteFriend(friend.id);
      if (!mounted) return;
      setState(() => _invitedFriendIds.add(friend.id));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('RoomException: ', '')),
          ),
        );
    } finally {
      if (mounted) setState(() => _invitingFriendIds.remove(friend.id));
    }
  }

  @override
  void initState() {
    super.initState();
    if (AuthService.instance.isAuthenticated) {
      FriendsService.instance.load();
    }
  }

  Future<void> _acceptRequest(String id) async {
    if (_busyAcceptIds.contains(id) || _busyRemoveIds.contains(id)) return;
    setState(() => _busyAcceptIds.add(id));
    try {
      await FriendsService.instance.acceptRequest(id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
    } finally {
      if (mounted) setState(() => _busyAcceptIds.remove(id));
    }
  }

  Future<void> _removeOrDecline(String id) async {
    if (_busyAcceptIds.contains(id) || _busyRemoveIds.contains(id)) return;
    setState(() => _busyRemoveIds.add(id));
    try {
      await FriendsService.instance.removeOrDecline(id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
    } finally {
      if (mounted) setState(() => _busyRemoveIds.remove(id));
    }
  }

  void _openAddFriendSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xff1e1e1e),
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => const _AddFriendSheet(),
    );
  }

  Future<void> _confirmRemoveFriend(FriendUser friend) async {
    final friendshipId = friend.friendshipId;
    if (friendshipId == null) return;
    final confirmed = await showAppConfirmSheet(
      context,
      title: 'Remove friend?',
      message: 'Remove ${friend.name} from your friends list?',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _removeOrDecline(friendshipId);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        AuthService.instance,
        FriendsService.instance,
        RoomService.instance,
      ]),
      builder: (context, _) {
        final isAuthed = AuthService.instance.isAuthenticated;
        final service = FriendsService.instance;
        final room = RoomService.instance.room;
        final inOwnRoom =
            RoomService.instance.inRoom && RoomService.instance.isOwner;
        if (_lastRoomCode != room?.code) {
          _lastRoomCode = room?.code;
          _invitedFriendIds.clear();
        }
        final friends = service.friends;
        final incoming = service.incomingRequests;
        final outgoing = service.outgoingRequests;

        if (!isAuthed) {
          return Scaffold(
            backgroundColor: spotifyBlack,
            appBar: AppBar(
              backgroundColor: spotifyBlack,
              title: const Text(
                'Friends',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.people_outline_rounded,
                      size: 56,
                      color: spotifyMuted,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Connect with friends',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Log in to search usernames, send friend requests, and manage your friends.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: spotifyMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    SpotifyPrimaryButton(
                      label: 'Create account or log in',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const AccountAccessScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            backgroundColor: spotifyBlack,
            appBar: AppBar(
              backgroundColor: spotifyBlack,
              title: const Text(
                'Friends',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              actions: [
                IconButton(
                  onPressed: _openAddFriendSheet,
                  tooltip: 'Add friend',
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                ),
              ],
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _startingSharedRoom ? null : _startSharedRoom,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: spotifyGreen,
                        disabledBackgroundColor: spotifyGreen.withValues(
                          alpha: 0.7,
                        ),
                        foregroundColor: spotifyBlack,
                        padding: const EdgeInsets.symmetric(
                          vertical: 13,
                          horizontal: 18,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      icon: _startingSharedRoom
                          ? const SpotifyButtonLoader(size: 18, strokeWidth: 2.2)
                          : Icon(
                              RoomService.instance.inRoom
                                  ? Icons.headphones_rounded
                                  : Icons.group_add_rounded,
                              size: 20,
                            ),
                      label: Text(
                        _startingSharedRoom
                            ? 'Starting Shared Room...'
                            : RoomService.instance.inRoom
                            ? 'Open Active Room'
                            : 'Start Shared Room',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ),
                ),
                TabBar(
                  indicatorColor: spotifyGreen,
                  labelColor: Colors.white,
                  unselectedLabelColor: spotifyMuted,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  tabs: [
                    Tab(text: 'Friends (${friends.length})'),
                    Tab(
                      text: incoming.isNotEmpty
                          ? 'Requests (${incoming.length})'
                          : 'Requests',
                    ),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                RefreshIndicator(
                  color: spotifyGreen,
                  onRefresh: () async {
                    setState(() => _invitedFriendIds.clear());
                    await service.load();
                  },
                  child: service.isLoading && friends.isEmpty
                      ? ListView.builder(
                          padding: const EdgeInsets.only(top: 12),
                          itemCount: 5,
                          itemBuilder: (_, _) => const TrackSkeletonRow(),
                        )
                      : friends.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(28),
                          children: [
                            const SizedBox(height: 48),
                            const Icon(
                              Icons.people_outline_rounded,
                              size: 52,
                              color: spotifyMuted,
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'No friends yet',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Tap the add friend icon in the top right to search by username.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: spotifyMuted,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Center(
                              child: FilledButton.icon(
                                onPressed: _openAddFriendSheet,
                                style: FilledButton.styleFrom(
                                  backgroundColor: spotifyGreen,
                                  foregroundColor: spotifyBlack,
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 12,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Add friend',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
                          itemCount: friends.length,
                          itemBuilder: (context, i) {
                            final friend = friends[i];
                            return ListTile(
                              onLongPress: () => _openFriendInfoSheet(friend),
                              leading: ProfileAvatar(
                                avatarUrl: friend.avatarUrl,
                                initials: friend.initials,
                                radius: 22,
                              ),
                              title: Text(
                                friend.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              subtitle: const Text(
                                'Friend',
                                style: TextStyle(
                                  color: spotifyMuted,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: inOwnRoom
                                  ? Builder(
                                      builder: (context) {
                                        final sending = _invitingFriendIds
                                            .contains(friend.id);
                                        final invited = _invitedFriendIds
                                            .contains(friend.id);
                                        final disabled = sending || invited;
                                        return FilledButton(
                                          onPressed: disabled
                                              ? null
                                              : () => _inviteFriend(friend),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: invited
                                                ? spotifySurface
                                                : spotifyGreen,
                                            disabledBackgroundColor: invited
                                                ? spotifySurface
                                                : spotifyGreen.withValues(
                                                    alpha: 0.6,
                                                  ),
                                            foregroundColor: invited
                                                ? spotifyMuted
                                                : spotifyBlack,
                                            disabledForegroundColor:
                                                spotifyMuted,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 6,
                                            ),
                                            minimumSize: const Size(70, 32),
                                            shape: const StadiumBorder(),
                                          ),
                                          child: sending
                                              ? const SpotifyButtonLoader(
                                                  size: 14,
                                                  strokeWidth: 2,
                                                )
                                              : Text(
                                                  invited
                                                      ? 'Invited'
                                                      : 'Invite',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                        );
                                      },
                                    )
                                  : null,
                            );
                          },
                        ),
                ),
                RefreshIndicator(
                  color: spotifyGreen,
                  onRefresh: () async {
                    setState(() => _invitedFriendIds.clear());
                    await service.load();
                  },
                  child: incoming.isEmpty && outgoing.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(28),
                          children: const [
                            SizedBox(height: 48),
                            Icon(
                              Icons.mark_email_read_outlined,
                              size: 48,
                              color: spotifyMuted,
                            ),
                            SizedBox(height: 14),
                            Text(
                              'No friend requests',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Incoming and sent friend requests will appear here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: spotifyMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(0, 8, 0, 120),
                          children: [
                            if (incoming.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.fromLTRB(16, 10, 16, 6),
                                child: Text(
                                  'Incoming requests',
                                  style: TextStyle(
                                    color: spotifyMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              for (final req in incoming)
                                Builder(
                                  builder: (context) {
                                    final accepting =
                                        _busyAcceptIds.contains(req.id);
                                    final declining =
                                        _busyRemoveIds.contains(req.id);
                                    final rowBusy = accepting || declining;
                                    return ListTile(
                                      leading: ProfileAvatar(
                                        avatarUrl: req.user.avatarUrl,
                                        initials: req.user.initials,
                                        radius: 22,
                                      ),
                                      title: Text(
                                        req.user.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            onPressed: rowBusy
                                                ? null
                                                : () =>
                                                    _removeOrDecline(req.id),
                                            tooltip: 'Decline',
                                            icon: declining
                                                ? const SpotifyLoader(
                                                    size: 18,
                                                    strokeWidth: 2,
                                                  )
                                                : const Icon(
                                                    Icons.close,
                                                    color: spotifyMuted,
                                                    size: 20,
                                                  ),
                                          ),
                                          FilledButton(
                                            onPressed: rowBusy
                                                ? null
                                                : () => _acceptRequest(req.id),
                                            style: FilledButton.styleFrom(
                                              backgroundColor: spotifyGreen,
                                              disabledBackgroundColor:
                                                  spotifyGreen.withValues(
                                                    alpha: 0.6,
                                                  ),
                                              foregroundColor: spotifyBlack,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 6,
                                                  ),
                                              minimumSize: const Size(68, 32),
                                              shape: const StadiumBorder(),
                                            ),
                                            child: accepting
                                                ? const SpotifyButtonLoader(
                                                    size: 14,
                                                    strokeWidth: 2,
                                                  )
                                                : const Text(
                                                    'Accept',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                            ],
                            if (outgoing.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
                                child: Text(
                                  'Sent requests',
                                  style: TextStyle(
                                    color: spotifyMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              for (final req in outgoing)
                                Builder(
                                  builder: (context) {
                                    final cancelling =
                                        _busyRemoveIds.contains(req.id);
                                    return ListTile(
                                      leading: ProfileAvatar(
                                        avatarUrl: req.user.avatarUrl,
                                        initials: req.user.initials,
                                        radius: 22,
                                      ),
                                      title: Text(
                                        req.user.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      subtitle: const Text(
                                        'Pending',
                                        style: TextStyle(
                                          color: spotifyMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                      trailing: OutlinedButton(
                                        onPressed: cancelling
                                            ? null
                                            : () => _removeOrDecline(req.id),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          side: const BorderSide(
                                            color: Colors.white24,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          minimumSize: const Size(64, 30),
                                          shape: const StadiumBorder(),
                                        ),
                                        child: cancelling
                                            ? const SpotifyLoader(
                                                size: 14,
                                                strokeWidth: 2,
                                              )
                                            : const Text(
                                                'Cancel',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ],
                        ),
                ),
              ],
            ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AddFriendSheet extends StatefulWidget {
  const _AddFriendSheet();

  @override
  State<_AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends State<_AddFriendSheet> {
  final _controller = TextEditingController();
  FriendUser? _matchedUser;
  bool _hasSearched = false;
  bool _searching = false;
  String? _error;
  bool _actionBusy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String _) {
    if (_hasSearched || _matchedUser != null || _error != null) {
      setState(() {
        _hasSearched = false;
        _matchedUser = null;
        _error = null;
      });
    }
  }

  Future<void> _search() async {
    final query = _controller.text.trim();
    if (query.isEmpty) {
      setState(() => _error = 'Please enter a username.');
      return;
    }
    setState(() {
      _searching = true;
      _hasSearched = false;
      _matchedUser = null;
      _error = null;
    });
    try {
      final users = await FriendsService.instance.searchUsers(query);
      if (!mounted) return;
      setState(() {
        _matchedUser = users.isNotEmpty ? users.first : null;
        _hasSearched = true;
        _searching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _searching = false;
      });
    }
  }

  Future<void> _handleAction(FriendUser user) async {
    setState(() {
      _actionBusy = true;
      _error = null;
    });
    try {
      if (user.relationStatus == 'incoming' && user.friendshipId != null) {
        await FriendsService.instance.acceptRequest(user.friendshipId!);
      } else {
        await FriendsService.instance.sendRequest(user.id);
      }
      if (!mounted) return;
      await _search();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Add friend',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Enter the exact username to find and add a friend.',
            style: TextStyle(color: spotifyMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  onChanged: _onQueryChanged,
                  onSubmitted: (_) => _searching ? null : _search(),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Enter exact username',
                    hintStyle: const TextStyle(
                      color: spotifyMuted,
                      fontSize: 13.5,
                    ),
                    prefixIcon: const Icon(Icons.search, color: spotifyMuted),
                    filled: true,
                    fillColor: spotifyFieldBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _searching ? null : _search,
                style: FilledButton.styleFrom(
                  backgroundColor: spotifyGreen,
                  disabledBackgroundColor: spotifyGreen.withValues(alpha: 0.6),
                  foregroundColor: spotifyBlack,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  minimumSize: const Size(84, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: _searching
                    ? const SpotifyButtonLoader(size: 16, strokeWidth: 2.2)
                    : const Text(
                        'Search',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12.5),
            ),
          ],
          if (!_searching && _hasSearched && _matchedUser == null) ...[
            const SizedBox(height: 18),
            const Text(
              'No account with this username.',
              textAlign: TextAlign.center,
              style: TextStyle(color: spotifyMuted, fontSize: 13.5),
            ),
          ] else if (_matchedUser != null) ...[
            const SizedBox(height: 14),
            Builder(
              builder: (context) {
                final user = _matchedUser!;
                Widget trailing;
                switch (user.relationStatus) {
                  case 'friends':
                    trailing = const Text(
                      'Friends',
                      style: TextStyle(
                        color: spotifyGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    );
                  case 'outgoing':
                    trailing = const Text(
                      'Requested',
                      style: TextStyle(
                        color: spotifyMuted,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    );
                  case 'incoming':
                    trailing = FilledButton(
                      onPressed: _actionBusy ? null : () => _handleAction(user),
                      style: FilledButton.styleFrom(
                        backgroundColor: spotifyGreen,
                        disabledBackgroundColor:
                            spotifyGreen.withValues(alpha: 0.6),
                        foregroundColor: spotifyBlack,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        minimumSize: const Size(68, 32),
                        shape: const StadiumBorder(),
                      ),
                      child: _actionBusy
                          ? const SpotifyButtonLoader(
                              size: 14,
                              strokeWidth: 2,
                            )
                          : const Text(
                              'Accept',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                    );
                  default:
                    trailing = FilledButton(
                      onPressed: _actionBusy ? null : () => _handleAction(user),
                      style: FilledButton.styleFrom(
                        backgroundColor: spotifyGreen,
                        disabledBackgroundColor:
                            spotifyGreen.withValues(alpha: 0.6),
                        foregroundColor: spotifyBlack,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        minimumSize: const Size(64, 32),
                        shape: const StadiumBorder(),
                      ),
                      child: _actionBusy
                          ? const SpotifyButtonLoader(
                              size: 14,
                              strokeWidth: 2,
                            )
                          : const Text(
                              'Add',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                    );
                }
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ProfileAvatar(
                    avatarUrl: user.avatarUrl,
                    initials: user.initials,
                    radius: 20,
                  ),
                  title: Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  trailing: trailing,
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
