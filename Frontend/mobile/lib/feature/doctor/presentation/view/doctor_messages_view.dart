import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/conversation_preview.dart';
import '../../widgets/conversation_tile.dart';
import '../../widgets/screen_header.dart';
import 'doctor_routes.dart';

/// تاب Messages: قايمة المحادثات، وكل واحدة بتفتح شاشة الشات (ChatView)
class DoctorMessagesView extends StatefulWidget {
  const DoctorMessagesView({
    super.key,
    this.onBack,
    this.conversations = ConversationPreview.samples, // TODO: من الـ API
  });

  final VoidCallback? onBack;
  final List<ConversationPreview> conversations;

  @override
  State<DoctorMessagesView> createState() => _DoctorMessagesViewState();
}

class _DoctorMessagesViewState extends State<DoctorMessagesView> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final items = widget.conversations
        .where((c) =>
            q.isEmpty ||
            c.name.toLowerCase().contains(q) ||
            c.lastMessage.toLowerCase().contains(q))
        .toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              ScreenHeader(
                title: 'Messages',
                onBack: widget.onBack,
                onBellTap: () => DoctorRoutes.notifications(context),
              ),
              const SizedBox(height: 20),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search messages...',
                  hintStyle:
                      const TextStyle(fontSize: 13, color: AppColors.dashText),
                  prefixIcon: const Icon(Icons.search,
                      size: 20, color: AppColors.dashText),
                  suffixIcon: const Icon(Icons.tune,
                      size: 20, color: AppColors.dashValue),
                  filled: true,
                  fillColor: AppColors.dashStatBg,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.dashBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.dashBorder),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Text('No conversations found',
                            style: TextStyle(
                                fontSize: 14, color: AppColors.dashText)),
                      )
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (_, i) => ConversationTile(
                          conversation: items[i],
                          onTap: () =>
                              DoctorRoutes.chat(context, name: items[i].name),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
