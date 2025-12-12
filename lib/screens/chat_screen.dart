import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'dart:convert';
import '../services/ai_service.dart';
import '../models/crop.dart';
import '../services/mongodb_service.dart';
import 'package:mongo_dart/mongo_dart.dart' as mongo;

class ChatScreen extends StatefulWidget {
  final Crop? crop;
  const ChatScreen({super.key, this.crop});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AIService _aiService = AIService();
  final ImagePicker _picker = ImagePicker();
  
  List<ChatMessage> _messages = [];
  bool _isLoading = false;

  String get _historyKey => 'chat_history_${widget.crop?.id ?? 'global'}';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    // Try MongoDB first
    try {
      final mongoService = await MongoDBService.getInstance();
      final collection = mongoService.collection(MongoDBService.chatCollection);
      final doc = await collection.findOne(mongo.where.eq('chatId', _historyKey));
      
      if (doc != null && doc['messages'] != null) {
        final List<dynamic> msgs = doc['messages'];
        setState(() {
          _messages = msgs.map((map) {
            return ChatMessage(
              text: map['text'],
              isUser: map['isUser'],
              timestamp: DateTime.parse(map['timestamp']),
              imagePath: map['imagePath'],
            );
          }).toList();
        });
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
        return;
      }
    } catch (e) {
      // print('Error loading chat history from MongoDB: $e');
    }

    // Fallback to local & Migrate
    final prefs = await SharedPreferences.getInstance();
    final history = prefs.getStringList(_historyKey) ?? [];
    
    if (history.isNotEmpty) {
      setState(() {
        _messages = history.map((item) {
          final map = jsonDecode(item);
          return ChatMessage(
            text: map['text'],
            isUser: map['isUser'],
            timestamp: DateTime.parse(map['timestamp']),
            imagePath: map['imagePath'],
          );
        }).toList();
      });
      
      // Migrate to MongoDB
      _saveHistory();
    }
    
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  Future<void> _saveHistory() async {
    // Save to local (backup)
    final prefs = await SharedPreferences.getInstance();
    final history = _messages.map((msg) => jsonEncode({
      'text': msg.text,
      'isUser': msg.isUser,
      'timestamp': msg.timestamp.toIso8601String(),
      'imagePath': msg.imagePath,
    })).toList();
    await prefs.setStringList(_historyKey, history);
    
    // Save to MongoDB
    try {
      final mongoService = await MongoDBService.getInstance();
      final collection = mongoService.collection(MongoDBService.chatCollection);
      
      final messagesList = _messages.map((msg) => {
        'text': msg.text,
        'isUser': msg.isUser,
        'timestamp': msg.timestamp.toIso8601String(),
        'imagePath': msg.imagePath,
      }).toList();
      
      await collection.update(
        mongo.where.eq('chatId', _historyKey),
        mongo.modify.set('messages', messagesList).set('updatedAt', DateTime.now().toIso8601String()),
        upsert: true,
      );
    } catch (e) {
      // print('Error saving chat history to MongoDB: $e');
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _sendMessage({String? text, File? image}) async {
    if ((text == null || text.trim().isEmpty) && image == null) return;

    final userMsg = ChatMessage(
      text: text ?? '',
      isUser: true,
      timestamp: DateTime.now(),
      imagePath: image?.path,
    );

    setState(() {
      _messages.add(userMsg);
      _isLoading = true;
    });
    _controller.clear();
    _scrollToBottom();
    _saveHistory();

    try {
      final responseText = await _aiService.sendMessage(userMsg.text, image: image, crop: widget.crop);
      
      // Remove <think> blocks from response
      final cleanText = responseText.replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '').trim();

      final aiMsg = ChatMessage(
        text: cleanText,
        isUser: false,
        timestamp: DateTime.now(),
      );

      setState(() {
        _messages.add(aiMsg);
        _isLoading = false;
      });
      _saveHistory();
      _scrollToBottom();
    } catch (e) {
      setState(() {
        _messages.add(ChatMessage(
          text: "Lỗi: ${e.toString().replaceAll('Exception:', '').trim()}",
          isUser: false,
          timestamp: DateTime.now(),
        ));
        _isLoading = false;
      });
      _saveHistory();
      _scrollToBottom();
    }
  }

  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024, // Resize image to avoid payload too large
      imageQuality: 70, // Compress image
    );
    if (pickedFile != null) {
      _sendMessage(text: "Hãy phân tích hình ảnh này và cho tôi biết cây trồng đang gặp vấn đề gì, cách xử lý (thuốc, phân bón) phù hợp.", image: File(pickedFile.path));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.crop != null ? 'Trợ lý: ${widget.crop!.name}' : 'Trợ lý Canh tác AI'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove(_historyKey);
              setState(() {
                _messages.clear();
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                return _buildMessageBubble(msg);
              },
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: CircularProgressIndicator(),
            ),
          _buildInputArea(),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    return Align(
      alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        decoration: BoxDecoration(
          color: msg.isUser ? Colors.green[100] : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[300]!),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.1),
              spreadRadius: 1,
              blurRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (msg.imagePath != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(File(msg.imagePath!), height: 150, fit: BoxFit.cover),
                ),
              ),
            MarkdownBody(
              data: msg.text,
              styleSheet: MarkdownStyleSheet(
                p: const TextStyle(fontSize: 16),
                strong: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              DateFormat('HH:mm dd/MM').format(msg.timestamp),
              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.2),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.image, color: Colors.green),
            onPressed: _pickImage,
          ),
          Expanded(
            child: TextField(
              controller: _controller,
              decoration: const InputDecoration(
                hintText: 'Nhập câu hỏi hoặc mô tả triệu chứng...',
                border: InputBorder.none,
              ),
              onSubmitted: (value) => _sendMessage(text: value),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.send, color: Colors.green),
            onPressed: () => _sendMessage(text: _controller.text),
          ),
        ],
      ),
    );
  }
}
