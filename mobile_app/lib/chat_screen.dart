import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_sound/flutter_sound.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:convert';
import 'dart:io';
import '../config.dart';

class ChatScreen extends StatefulWidget {
  final int currentUserId;
  final int receiverId;
  final String receiverName;
  final int? jobId;

  const ChatScreen({
    super.key,
    required this.currentUserId,
    required this.receiverId,
    required this.receiverName,
    this.jobId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late io.Socket socket;
  final TextEditingController _messageController = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();

  FlutterSoundRecorder? _recorder;
  FlutterSoundPlayer? _player;
  bool _isRecorderInitialized = false;
  bool _isRecording = false;
  String? _currentlyPlayingUrl;

  @override
  void initState() {
    super.initState();
    _connectSocket();
    _initAudio();
  }

  Future<void> _initAudio() async {
    _recorder = FlutterSoundRecorder();
    _player = FlutterSoundPlayer();

    final status = await Permission.microphone.request();
    if (status == PermissionStatus.granted) {
      await _recorder!.openRecorder();
      await _player!.openPlayer();
      setState(() => _isRecorderInitialized = true);
    }
  }

  void _connectSocket() {
    // Nettoyage de l'URL pour Socket.io
    String socketUrl = Config.baseUrl.replaceAll('/api', '');

    socket = io.io(
      socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setQuery({'userId': widget.currentUserId.toString()})
          .enableAutoConnect()
          .build(),
    );

    socket.onConnect((_) => debugPrint('Connecté au serveur de Chat'));

    socket.on('receiveMessage', (data) {
      if (mounted) {
        setState(() => _messages.add(data));
        _scrollToBottom();
      }
    });

    socket.on('messageSent', (data) {
      if (mounted) {
        setState(() => _messages.add(data));
        _scrollToBottom();
      }
    });
  }

  // --- LOGIQUE VOCALE ---
  Future<void> _startRecording() async {
    if (!_isRecorderInitialized) return;
    Directory tempDir = await getTemporaryDirectory();
    String path =
        '${tempDir.path}/chat_voice_${DateTime.now().millisecondsSinceEpoch}.aac';
    await _recorder!.startRecorder(toFile: path);
    setState(() => _isRecording = true);
  }

  Future<void> _stopAndSendVoice() async {
    if (!_isRecording) return;
    String? path = await _recorder!.stopRecorder();
    setState(() => _isRecording = false);
    if (path != null) _uploadMedia(File(path), 'audio');
  }

  Future<void> _playVoice(String url) async {
    if (_currentlyPlayingUrl == url) {
      await _player!.stopPlayer();
      setState(() => _currentlyPlayingUrl = null);
    } else {
      await _player!.startPlayer(
        fromURI: url,
        whenFinished: () => setState(() => _currentlyPlayingUrl = null),
      );
      setState(() => _currentlyPlayingUrl = url);
    }
  }

  // --- LOGIQUE ENVOI MÉDIAS ---
  Future<void> _uploadMedia(File file, String type) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${Config.baseUrl}/chat/upload'),
      );
      request.files.add(await http.MultipartFile.fromPath('file', file.path));
      var response = await request.send();

      if (response.statusCode == 201) {
        var data = jsonDecode(await response.stream.bytesToString());
        _sendMessage(type: type, mediaUrl: data['filename']);
      }
    } catch (e) {
      debugPrint("Upload error: $e");
    }
  }

  // --- LOGIQUE ENVOI GÉNÉRAL ---
  void _sendMessage({String? content, String type = 'text', String? mediaUrl}) {
    if ((content == null || content.trim().isEmpty) && mediaUrl == null) return;

    socket.emit('sendMessage', {
      'senderId': widget.currentUserId,
      'receiverId': widget.receiverId,
      'content': content,
      'type': type,
      'mediaUrl': mediaUrl,
      'jobId': widget.jobId,
    });

    _messageController.clear();
    setState(() {}); // Rafraîchit l'état du bouton mic/send
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 100,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _recorder?.closeRecorder();
    _player?.closePlayer();
    socket.disconnect();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.receiverName, style: const TextStyle(fontSize: 16)),
            if (widget.jobId != null)
              Text(
                "Chantier #${widget.jobId}",
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                bool isMe = msg['senderId'] == widget.currentUserId;
                return _buildMessageBubble(msg, isMe);
              },
            ),
          ),
          _buildInputArea(),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMe) {
    String mediaBaseUrl =
        '${Config.baseUrl.replaceAll('/api', '')}/uploads/chat/';

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMe ? Colors.blueAccent : Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isMe
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (msg['type'] == 'text')
              Text(
                msg['content'] ?? "",
                style: TextStyle(color: isMe ? Colors.white : Colors.black87),
              ),

            if (msg['type'] == 'image')
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  '$mediaBaseUrl${msg['mediaUrl']}',
                  fit: BoxFit.cover,
                ),
              ),

            if (msg['type'] == 'audio')
              InkWell(
                onTap: () => _playVoice('$mediaBaseUrl${msg['mediaUrl']}'),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _currentlyPlayingUrl == '$mediaBaseUrl${msg['mediaUrl']}'
                          ? Icons.stop
                          : Icons.play_arrow,
                      color: isMe ? Colors.white : Colors.blueAccent,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      "Message vocal",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Text(
              "Vu",
              style: TextStyle(
                fontSize: 9,
                color: isMe ? Colors.white70 : Colors.black45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
      ),
      child: SafeArea(
        child: Row(
          children: [
            IconButton(
              icon: const Icon(
                Icons.camera_alt_outlined,
                color: Colors.blueAccent,
              ),
              onPressed: () async {
                final XFile? img = await _picker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 70,
                );
                if (img != null) _uploadMedia(File(img.path), 'image');
              },
            ),
            Expanded(
              child: TextField(
                controller: _messageController,
                onChanged: (val) =>
                    setState(() {}), // Pour basculer entre mic et send
                decoration: InputDecoration(
                  hintText: _isRecording ? "Enregistrement..." : "Écrire...",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(25),
                    borderSide: BorderSide.none,
                  ),
                  fillColor: Colors.grey.shade100,
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                if (_messageController.text.isNotEmpty) {
                  _sendMessage(content: _messageController.text);
                }
              },
              onLongPress: _startRecording,
              onLongPressUp: _stopAndSendVoice,
              child: CircleAvatar(
                backgroundColor: _isRecording ? Colors.red : Colors.blueAccent,
                child: Icon(
                  _isRecording
                      ? Icons.stop
                      : (_messageController.text.isEmpty
                            ? Icons.mic
                            : Icons.send),
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
