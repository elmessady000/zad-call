import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:collection/collection.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../config.dart';
import '../models/circle.dart';
import '../services/token_service.dart';

class CallScreen extends StatefulWidget {
  final Circle circle;
  final String myId;
  final String myName;
  final String peerName;
  final bool isVideo;
  final bool dataSaver;
  final bool walkieTalkieMode;

  const CallScreen({
    super.key,
    required this.circle,
    required this.myId,
    required this.myName,
    required this.peerName,
    required this.isVideo,
    this.dataSaver = false,
    this.walkieTalkieMode = false,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  bool _isMicMuted = false;
  bool _isCameraOff = false;
  bool _isSpeakerOn = true;
  CameraPosition _cameraPosition = CameraPosition.front;
  String _status = 'جاري تأمين الاتصال وتشفيره...';

  final List<Map<String, String>> _messages = [];
  final TextEditingController _chatController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _isCameraOff = !widget.isVideo;
    _isMicMuted = widget.walkieTalkieMode;
    _connectToRoom();
  }

  Future<void> _connectToRoom() async {
    try {
      final keyProvider = await BaseKeyProvider.create();
      await keyProvider.setSharedKey(widget.circle.e2eeKey);

      final room = Room(
        roomOptions: RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultAudioPublishOptions: AudioPublishOptions(
            dtx: true,
            audioBitrate: widget.dataSaver ? 16000 : 32000,
          ),
          defaultVideoPublishOptions: VideoPublishOptions(
            videoEncoding: widget.dataSaver
                ? const VideoEncoding(maxBitrate: 150000, maxFramerate: 15)
                : const VideoEncoding(maxBitrate: 800000, maxFramerate: 30),
          ),
          e2eeOptions: E2EEOptions(keyProvider: keyProvider),
        ),
      );

      _listener = room.createListener();
      _listener!.on<DataReceivedEvent>((event) {
        final decoded = utf8.decode(event.data);
        final map = jsonDecode(decoded);
        if (mounted) {
          setState(() {
            _messages.add({
              'sender': map['sender'] ?? 'عضو',
              'text': map['text'] ?? '',
            });
          });
        }
      });

      room.addListener(() {
        if (mounted) setState(() {});
      });

      final result = await TokenService.fetchToken(
        circle: widget.circle,
        participantId: widget.myId,
        participantName: widget.myName,
      );

      await room.connect(AppConfig.livekitUrl, result.token);
      await room.setSpeakerOn(_isSpeakerOn);

      if (!widget.walkieTalkieMode) {
        await room.localParticipant?.setMicrophoneEnabled(true);
      }
      if (widget.isVideo) {
        await room.localParticipant?.setCameraEnabled(true);
      }

      setState(() {
        _room = room;
        _status = widget.dataSaver
            ? 'متصل (مشفر E2EE • وضع توفير الباقة)'
            : 'متصل (مشفر E2EE • جودة فائقة)';
      });
    } catch (e) {
      final notMember = e.toString().contains('not_a_member');
      setState(() {
        _status = notMember
            ? 'أنت مش عضو في الدايرة دي'
            : 'تعذر الاتصال: تأكد من الإنترنت وسيرفر التوكن';
      });
    }
  }

  Future<void> _toggleMic() async {
    if (_room?.localParticipant == null) return;
    _isMicMuted = !_isMicMuted;
    await _room!.localParticipant!.setMicrophoneEnabled(!_isMicMuted);
    setState(() {});
  }

  Future<void> _setWalkieTalkieTalking(bool talking) async {
    if (_room?.localParticipant == null) return;
    HapticFeedback.mediumImpact();
    setState(() => _isMicMuted = !talking);
    await _room!.localParticipant!.setMicrophoneEnabled(talking);
  }

  Future<void> _toggleCamera() async {
    if (_room?.localParticipant == null) return;
    _isCameraOff = !_isCameraOff;
    await _room!.localParticipant!.setCameraEnabled(!_isCameraOff);
    setState(() {});
  }

  Future<void> _switchCamera() async {
    final track = _room?.localParticipant?.videoTrackPublications.firstOrNull?.track;
    if (track is LocalVideoTrack) {
      _cameraPosition = _cameraPosition == CameraPosition.front
          ? CameraPosition.back
          : CameraPosition.front;
      await track.setCameraPosition(_cameraPosition);
      setState(() {});
    }
  }

  Future<void> _toggleSpeaker() async {
    if (_room == null) return;
    _isSpeakerOn = !_isSpeakerOn;
    await _room!.setSpeakerOn(_isSpeakerOn);
    setState(() {});
  }

  Future<void> _sendChatMessage() async {
    final text = _chatController.text.trim();
    if (text.isEmpty || _room?.localParticipant == null) return;

    final payload = jsonEncode({'sender': widget.myName, 'text': text});
    await _room!.localParticipant!.publishData(utf8.encode(payload));

    setState(() {
      _messages.add({'sender': 'أنا', 'text': text});
      _chatController.clear();
    });
  }

  void _openChatSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SizedBox(
          height: 360,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(12.0),
                child: Text('دردشة نصية مشفرة أثناء المكالمة', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _messages.length,
                  itemBuilder: (_, i) => ListTile(
                    dense: true,
                    title: Text(_messages[i]['sender']!, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(_messages[i]['text']!),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _chatController,
                        decoration: const InputDecoration(hintText: 'اكتب رسالة مشفرة...'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.send, color: Color(0xFF0F766E)),
                      onPressed: () {
                        _sendChatMessage();
                        Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _listener?.dispose();
    _room?.disconnect();
    _room?.dispose();
    _chatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<VideoTrack> remoteVideos = [];
    if (_room != null) {
      for (final participant in _room!.remoteParticipants.values) {
        for (final pub in participant.videoTrackPublications) {
          if (pub.track != null && !pub.muted) {
            remoteVideos.add(pub.track as VideoTrack);
          }
        }
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFF111827),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.peerName, style: const TextStyle(fontSize: 17)),
            Text(_status, style: const TextStyle(fontSize: 11, color: Colors.tealAccent)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_isSpeakerOn ? Icons.volume_up : Icons.phone_in_talk),
            tooltip: 'مكبر الصوت',
            onPressed: _toggleSpeaker,
          ),
          if (!_isCameraOff)
            IconButton(
              icon: const Icon(Icons.flip_camera_ios),
              tooltip: 'تبديل الكاميرا',
              onPressed: _switchCamera,
            ),
          IconButton(
            icon: Badge(
              isLabelVisible: _messages.isNotEmpty,
              label: Text('${_messages.length}'),
              child: const Icon(Icons.chat_bubble_outline),
            ),
            tooltip: 'دردشة مشفرة',
            onPressed: _openChatSheet,
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            if (remoteVideos.isNotEmpty)
              GridView.builder(
                padding: const EdgeInsets.all(8),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: remoteVideos.length == 1 ? 1 : 2,
                  childAspectRatio: 0.75,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: remoteVideos.length,
                itemBuilder: (_, index) => ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: VideoTrackRenderer(remoteVideos[index]),
                ),
              )
            else
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircleAvatar(
                      radius: 55,
                      backgroundColor: Color(0xFF0F766E),
                      child: Icon(Icons.security, size: 55, color: Colors.white),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.peerName,
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.walkieTalkieMode
                          ? 'وضع الووكي توكي نشط: اضغط باستمرار للتحدث'
                          : 'في انتظار انضمام الطرف الآخر...',
                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  if (widget.walkieTalkieMode)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: GestureDetector(
                        onTapDown: (_) => _setWalkieTalkieTalking(true),
                        onTapUp: (_) => _setWalkieTalkieTalking(false),
                        onTapCancel: () => _setWalkieTalkieTalking(false),
                        child: Container(
                          width: 110,
                          height: 110,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: !_isMicMuted ? Colors.green : Colors.orange.shade800,
                            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12)],
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(!_isMicMuted ? Icons.mic : Icons.touch_app, color: Colors.white, size: 36),
                              const SizedBox(height: 4),
                              Text(
                                !_isMicMuted ? 'تحدث الآن' : 'اضغط وتحدث',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      if (!widget.walkieTalkieMode)
                        FloatingActionButton(
                          heroTag: 'mic',
                          backgroundColor: _isMicMuted ? Colors.red : Colors.white24,
                          onPressed: _toggleMic,
                          child: Icon(_isMicMuted ? Icons.mic_off : Icons.mic, color: Colors.white),
                        ),
                      FloatingActionButton(
                        heroTag: 'end',
                        backgroundColor: Colors.red,
                        onPressed: () => Navigator.pop(context),
                        child: const Icon(Icons.call_end, color: Colors.white),
                      ),
                      FloatingActionButton(
                        heroTag: 'cam',
                        backgroundColor: _isCameraOff ? Colors.red : Colors.white24,
                        onPressed: _toggleCamera,
                        child: Icon(_isCameraOff ? Icons.videocam_off : Icons.videocam, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
