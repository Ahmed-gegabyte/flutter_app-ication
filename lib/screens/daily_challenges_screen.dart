import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/challenge_model.dart';
import '../models/user_progress_model.dart';
import '../models/user_profile_model.dart'; // Ensure this import exists
import '../services/firestore_service.dart';

class DailyChallengesScreen extends StatefulWidget {
  const DailyChallengesScreen({super.key});

  @override
  State<DailyChallengesScreen> createState() => _DailyChallengesScreenState();
}

class _DailyChallengesScreenState extends State<DailyChallengesScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final String _userId = FirebaseAuth.instance.currentUser?.uid ?? '';
  
  String _selectedCategory = 'All';
  final List<String> _categories = ['All', 'Coding', 'Drawing', 'Mindfulness', 'Fitness'];

  bool _isSameDay(DateTime? date1, DateTime? date2) {
    if (date1 == null || date2 == null) return false;
    return date1.year == date2.year && date1.month == date2.month && date1.day == date2.day;
  }
  
  bool _isYesterday(DateTime date1, DateTime date2) {
    final yesterday = date2.subtract(const Duration(days: 1));
    return _isSameDay(date1, yesterday);
  }

  Future<void> _markAsDone(Challenge challenge, UserProgress? currentProgress) async {
    if (_userId.isEmpty) return;

    final now = DateTime.now();
    int newStreak = 1;
    String docId = currentProgress?.id ?? '';

    if (currentProgress != null && currentProgress.lastCompletedDate != null) {
      if (_isSameDay(currentProgress.lastCompletedDate, now)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Challenge already completed today!')));
        return; 
      } else if (_isYesterday(currentProgress.lastCompletedDate!, now)) {
        newStreak = currentProgress.streakCount + 1;
      }
    }

    final newProgress = UserProgress(
      id: docId,
      userId: _userId,
      challengeId: challenge.id,
      completionStatus: true,
      streakCount: newStreak,
      lastCompletedDate: now,
    );

    try {
      await _firestoreService.updateUserProgress(newProgress);
      // Trigger global update (streak and total count)
      await _firestoreService.updateGlobalStats(_userId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Great job! Streak updated.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  void _showAddChallengeDialog() {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    final durationController = TextEditingController(text: '15');
    String difficulty = 'Easy';
    String category = _selectedCategory == 'All' ? 'Coding' : _selectedCategory;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Challenge'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Title')),
              const SizedBox(height: 8),
              TextField(controller: descController, decoration: const InputDecoration(labelText: 'Description')),
              const SizedBox(height: 8),
              TextField(
                controller: durationController, 
                decoration: const InputDecoration(labelText: 'Duration (mins)'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: difficulty,
                decoration: const InputDecoration(labelText: 'Difficulty'),
                items: ['Easy', 'Medium', 'Hard'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (val) => difficulty = val!,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: ['Coding', 'Drawing', 'Mindfulness', 'Fitness'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (val) => category = val!,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (titleController.text.isEmpty) return;
              final newChallenge = Challenge(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                title: titleController.text,
                description: descController.text,
                difficultyLevel: difficulty,
                category: category,
                durationMinutes: int.tryParse(durationController.text) ?? 15,
              );
              await _firestoreService.addChallenge(newChallenge);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // Helper widget for the Stats Header
  Widget _buildStatItem(IconData icon, String label, String value, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_userId.isEmpty) {
      return const Scaffold(body: Center(child: Text('Please log in.')));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Daily Challenges'), elevation: 0),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddChallengeDialog,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // --- NEW: User Stats Dashboard Section ---
          StreamBuilder<UserProfile>(
            stream: _firestoreService.getUserProfile(_userId),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()));
              final profile = snapshot.data!;
              return Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(Icons.local_fire_department, "Current Streak", "${profile.currentStreak} Days", Colors.orange),
                    Container(width: 1, height: 40, color: Colors.grey[200]),
                    _buildStatItem(Icons.task_alt, "Total Done", "${profile.totalCompletions}", Colors.blue),
                  ],
                ),
              );
            },
          ),

          // Category Filter
          SizedBox(
            height: 50,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = _categories[index];
                return ChoiceChip(
                  label: Text(category),
                  selected: _selectedCategory == category,
                  onSelected: (selected) {
                    if (selected) setState(() => _selectedCategory = category);
                  },
                );
              },
            ),
          ),
          
          Expanded(
            child: StreamBuilder<List<Challenge>>(
              stream: _firestoreService.getChallenges(category: _selectedCategory),
              builder: (context, challengeSnapshot) {
                if (challengeSnapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                final challenges = challengeSnapshot.data ?? [];

                if (challenges.isEmpty) return const Center(child: Text('No challenges yet.'));

                return StreamBuilder<List<UserProgress>>(
                  stream: _firestoreService.getUserAllProgress(_userId),
                  builder: (context, progressSnapshot) {
                    final userProgressList = progressSnapshot.data ?? [];
                    final progressMap = { for (var p in userProgressList) p.challengeId: p };

                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: challenges.length,
                      itemBuilder: (context, index) => _buildChallengeCard(challenges[index], progressMap[challenges[index].id]),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChallengeCard(Challenge challenge, UserProgress? progress) {
    final bool isCompletedToday = progress != null && 
        progress.lastCompletedDate != null && 
        _isSameDay(progress.lastCompletedDate, DateTime.now());
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        title: Text(challenge.title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(challenge.description),
            const SizedBox(height: 8),
            Text("Difficulty: ${challenge.difficultyLevel}", style: TextStyle(color: _getDifficultyColor(challenge.difficultyLevel))),
          ],
        ),
        trailing: IconButton(
          icon: Icon(isCompletedToday ? Icons.check_circle : Icons.circle_outlined, 
               color: isCompletedToday ? Colors.green : Colors.grey, size: 32),
          onPressed: isCompletedToday ? null : () => _markAsDone(challenge, progress),
        ),
      ),
    );
  }

  Color _getDifficultyColor(String level) {
    switch (level.toLowerCase()) {
      case 'easy': return Colors.green;
      case 'medium': return Colors.orange;
      case 'hard': return Colors.red;
      default: return Colors.blue;
    }
  }
}