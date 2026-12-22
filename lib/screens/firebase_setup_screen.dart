import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

class FirebaseSetupScreen extends StatelessWidget {
  const FirebaseSetupScreen({super.key});

  static const String _firestoreRulesSnippet = '''rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /auction_rooms/{roomId} {
      allow read, write: if request.auth != null;
    }
  }
}''';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Online Real-Time Setup')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.16),
                  AppColors.surface,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.cloud_sync_rounded, color: AppColors.primary, size: 22),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Plug-and-Play Firebase Sync',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'PitchHammer already includes full Cloud Firestore real-time transactional bidding. '
                  'Right now it runs in Local Test Mode so you can test every feature immediately on one phone. '
                  'Follow these steps whenever you want multi-phone live online auctions:',
                  style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _stepCard(
            step: '1',
            title: 'Create a free Firebase Project',
            body: 'Open console.firebase.google.com, create a project (Spark free plan is plenty), '
                'and enable:\n• Authentication → Sign-in method → Anonymous\n• Firestore Database → Create database (production or test mode).',
          ),
          const SizedBox(height: 12),
          _stepCard(
            step: '2',
            title: 'Register Android App & Download Config',
            body: 'In Firebase Project Settings → Add App → Android:\n'
                '• Package name: com.pitchhammer.pitchhammer\n'
                '• Download google-services.json\n'
                '• Place it at android/app/google-services.json in the GitHub repo.',
          ),
          const SizedBox(height: 12),
          _stepCard(
            step: '3',
            title: 'Rebuild APK on GitHub Actions',
            body: 'Push google-services.json to GitHub. Gradle automatically detects it and enables '
                'Google Services & real-time Firestore rooms. Share the new APK with all team owners!',
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recommended Firestore Rules',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(const ClipboardData(text: _firestoreRulesSnippet));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Firestore rules copied to clipboard.')),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const SelectableText(
                      _firestoreRulesSnippet,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: AppColors.info,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepCard({required String step, required String title, required String body}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
              ),
              alignment: Alignment.center,
              child: Text(
                step,
                style: const TextStyle(
                  color: AppColors.gold,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 5),
                  Text(
                    body,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.45),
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
