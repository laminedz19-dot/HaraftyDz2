import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/widgets/sticky_bottom_action.dart';

import '../../core/app_text.dart';

class ArtisanPortfolioScreen extends StatefulWidget {
  const ArtisanPortfolioScreen({super.key, required this.onLocaleChanged});

  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<ArtisanPortfolioScreen> createState() => _ArtisanPortfolioScreenState();
}

class _ArtisanPortfolioScreenState extends State<ArtisanPortfolioScreen> {
  final _client = Supabase.instance.client;
  final _picker = ImagePicker();
  late Future<List<dynamic>> _itemsFuture;
  bool _uploading = false;
  late final StreamSubscription<AuthState> _authSubscription;
  int _sessionRevision = 0;
  String? _activeUserId;
  bool get _fr => AppText.isFrench(context);

  bool _isCurrentSession(String userId, int revision) =>
      mounted &&
      _sessionRevision == revision &&
      _client.auth.currentUser?.id == userId;

  @override
  void initState() {
    super.initState();
    _activeUserId = _client.auth.currentUser?.id;
    _itemsFuture = _loadFor(_activeUserId, _sessionRevision);
    _authSubscription = _client.auth.onAuthStateChange.listen((data) {
      final nextUserId = data.session?.user.id;
      if (nextUserId == _activeUserId) return;
      _activeUserId = nextUserId;
      final revision = ++_sessionRevision;
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _itemsFuture = _loadFor(nextUserId, revision);
      });
    });
  }

  Future<List<dynamic>> _loadFor(String? userId, int revision) async {
    if (userId == null) return [];
    final rows = await _client
        .from('artisan_portfolio_items')
        .select('id,storage_path,caption,created_at')
        .eq('artisan_id', userId)
        .order('sort_order')
        .order('created_at', ascending: false);
    if (!_isCurrentSession(userId, revision)) return [];
    return rows;
  }

  @override
  void dispose() {
    _sessionRevision++;
    _authSubscription.cancel();
    super.dispose();
  }

  Future<String?> _askCaption() async {
    final controller = TextEditingController();
    final caption = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_fr ? 'Describe this work' : 'أضف وصفاً لهذا العمل'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          maxLength: 120,
          decoration: InputDecoration(
            hintText: _fr
                ? 'Example: Before renovation / After renovation'
                : 'مثال: قبل الترميم / بعد الترميم',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(null),
            child: Text(_fr ? 'Cancel' : 'إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text(_fr ? 'Continue' : 'متابعة'),
          ),
        ],
      ),
    );
    controller.dispose();
    return caption;
  }

  Future<void> _addImage() async {
    if (_uploading) return;
    final user = _client.auth.currentUser;
    if (user == null) return;
    final userId = user.id;
    final revision = _sessionRevision;
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1800,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'Could not open the photo picker: $error'
              : 'تعذّر فتح معرض الصور: $error'),
        ));
      }
      return;
    }
    if (picked == null || !_isCurrentSession(userId, revision)) return;
    final caption = await _askCaption();
    if (caption == null || !_isCurrentSession(userId, revision)) return;
    setState(() => _uploading = true);
    String? uploadedPath;
    bool metadataSaved = false;
    try {
      final bytes = await picked.readAsBytes();
      if (!_isCurrentSession(userId, revision)) return;
      if (bytes.isEmpty) {
        throw StateError('empty_image');
      }
      if (bytes.length > 15 * 1024 * 1024) {
        throw StateError('image_too_large');
      }

      // Keep the stored file extension and Content-Type aligned with the
      // actual image format. Never label an unsupported image as JPEG.
      final reportedMime = picked.mimeType?.split(';').first.trim().toLowerCase();
      final extension = picked.name.contains('.')
          ? picked.name.split('.').last.toLowerCase()
          : '';
      final format = switch (reportedMime) {
        'image/jpeg' => ('jpg', 'image/jpeg'),
        'image/png' => ('png', 'image/png'),
        'image/webp' => ('webp', 'image/webp'),
        null || '' => switch (extension) {
            'jpg' || 'jpeg' => ('jpg', 'image/jpeg'),
            'png' => ('png', 'image/png'),
            'webp' => ('webp', 'image/webp'),
            _ => null,
          },
        _ => null,
      };
      if (format == null) {
        throw StateError('unsupported_image_type');
      }
      final safeExtension = format.$1;
      final mime = format.$2;
      final path = '$userId/portfolio_${DateTime.now().microsecondsSinceEpoch}.$safeExtension';
      uploadedPath = path;
      await _client.storage.from('artisan-portfolio').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: mime, upsert: false),
          );
      if (!_isCurrentSession(userId, revision)) return;
      await _client.from('artisan_portfolio_items').insert({
        'artisan_id': userId,
        'media_type': 'image',
        'storage_path': path,
        'caption': caption.isEmpty ? null : caption,
      });
      metadataSaved = true;
      uploadedPath = null;
      if (_isCurrentSession(userId, revision)) {
        // Complete the upload state transition in one frame. Updating the
        // FutureBuilder and the loading action separately can cause the route
        // subtree to be deactivated while inherited dependents are still attached.
        setState(() {
          _itemsFuture = _loadFor(userId, revision);
          _uploading = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_isCurrentSession(userId, revision)) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
              _fr
                  ? 'Photo added to your portfolio.'
                  : 'تمت إضافة الصورة إلى معرض أعمالك.',
            ),
          ));
        });
      }
    } catch (error) {
      if (uploadedPath != null && !metadataSaved &&
          _isCurrentSession(userId, revision)) {
        try {
          await _client.storage.from('artisan-portfolio').remove([uploadedPath]);
        } catch (_) {
          // Preserve the original upload error; a later storage cleanup can remove the orphan.
        }
      }
      if (_isCurrentSession(userId, revision)) {
        final errorText = error.toString();
        final message = errorText.contains('image_too_large')
            ? (_fr ? 'Choose an image smaller than 15 MB.' : 'اختر صورة حجمها أقل من 15 ميغابايت.')
            : errorText.contains('empty_image')
                ? (_fr ? 'The selected image is empty. Choose another photo.' : 'الصورة المختارة فارغة. اختر صورة أخرى.')
                : errorText.contains('unsupported_image_type')
                    ? (_fr ? 'Use a JPG, PNG, or WebP image.' : 'استعمل صورة بصيغة JPG أو PNG أو WebP.')
                    : (_fr
                        ? 'Upload failed. Check your connection and permissions. Details: $error'
                        : 'فشل رفع الصورة. تحقق من الاتصال والصلاحيات. تفاصيل الخطأ: $error');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message, maxLines: 4, overflow: TextOverflow.ellipsis),
          duration: const Duration(seconds: 8),
        ));
      }
    } finally {
      if (_isCurrentSession(userId, revision) && _uploading) {
        setState(() => _uploading = false);
      }
    }
  }

  Widget _profileSetupNote(bool fr) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1F8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD2DFED)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFF193A63)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fr ? 'Before adding photos' : 'ملاحظة قبل إضافة الصور',
                    style: const TextStyle(color: Color(0xFF193A63), fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Text(
                  fr
                      ? 'Complete your professional profile first: choose your specialty, wilaya and commune, enter your experience, then save. After that, return here to add your work photos.'
                      : 'أكمل ملفك المهني أولاً: اختر تخصصك وولايتك وبلديتك، وأدخل سنوات خبرتك، ثم احفظ الملف. بعد ذلك ارجع إلى هنا لإضافة صور أعمالك.',
                  style: const TextStyle(color: Color(0xFF34465A), height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    final revision = _sessionRevision;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_fr ? 'Remove this photo?' : 'حذف هذه الصورة؟'),
        content: Text(_fr ? 'The photo will be removed from your portfolio.' : 'ستُحذف الصورة من معرض أعمالك.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(_fr ? 'Cancel' : 'إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(_fr ? 'Remove' : 'حذف')),
        ],
      ),
    );
    if (confirmed != true || !_isCurrentSession(userId, revision)) return;
    try {
      final path = item['storage_path'].toString();
      await _client
          .from('artisan_portfolio_items')
          .delete()
          .eq('id', item['id'])
          .eq('artisan_id', userId);
      if (!_isCurrentSession(userId, revision)) return;
      await _client.storage.from('artisan-portfolio').remove([path]);
      if (_isCurrentSession(userId, revision)) {
        setState(() => _itemsFuture = _loadFor(userId, revision));
      }
    } catch (_) {
      if (_isCurrentSession(userId, revision)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Could not remove this photo.' : 'تعذّر حذف الصورة.'),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fr = _fr;
    return Directionality(
      textDirection: fr ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: Text(fr ? 'My portfolio' : 'معرض أعمالي'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),

        body: FutureBuilder<List<dynamic>>(
          key: ValueKey(_sessionRevision),
          future: _itemsFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(child: Text(fr ? 'Could not load your portfolio.' : 'تعذّر تحميل معرض الأعمال.'));
            }
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final items = snapshot.data!;
            if (items.isEmpty) {
              return ListView(
                padding: const EdgeInsets.only(bottom: 100),
                children: [
                  _profileSetupNote(fr),
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.photo_library_outlined, size: 62, color: Color(0xFF193A63)),
                      const SizedBox(height: 14),
                      Text(fr ? 'Your portfolio is empty' : 'معرض أعمالك فارغ'),
                      const SizedBox(height: 7),
                      Text(
                        fr ? 'Add photos of completed work to help customers trust your services.' : 'أضف صوراً لأعمالك المنجزة حتى يتعرّف الزبائن على جودة خدماتك.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black54, height: 1.5),
                      ),
                    ]),
                  ),
                ],
              );
            }
            return RefreshIndicator(
              onRefresh: () async {
                final userId = _client.auth.currentUser?.id;
                final revision = _sessionRevision;
                if (userId == null) return;
                setState(() => _itemsFuture = _loadFor(userId, revision));
                await _itemsFuture;
              },
              child: ListView(
                padding: const EdgeInsets.only(bottom: 100),
                children: [
                  _profileSetupNote(fr),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.86,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index] as Map<String, dynamic>;
                  final url = _client.storage.from('artisan-portfolio').getPublicUrl(item['storage_path'].toString());
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        GestureDetector(
                          onTap: () => showDialog<void>(
                            context: context,
                            builder: (dialogContext) => Dialog(
                              backgroundColor: Colors.black,
                              insetPadding: const EdgeInsets.all(12),
                              child: Stack(
                                children: [
                                  InteractiveViewer(
                                    child: Image.network(url, fit: BoxFit.contain),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: IconButton.filledTonal(
                                      onPressed: () => Navigator.pop(dialogContext),
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          child: Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Color(0xFFEAF1F8),
                              child: Icon(Icons.broken_image_outlined, color: Color(0xFF193A63), size: 38),
                            ),
                          ),
                        ),
                        if ((item['caption']?.toString() ?? '').trim().isNotEmpty)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(9, 18, 9, 9),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.transparent, Colors.black87],
                                ),
                              ),
                              child: Text(
                                item['caption'].toString(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 5,
                          right: 5,
                          child: IconButton.filledTonal(
                            tooltip: fr ? 'Remove photo' : 'حذف الصورة',
                            onPressed: () => _delete(item),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                      ],
                    ),
                  );
                    },
                  ),
                ],
              ),
            );
          },
        ),
        bottomNavigationBar: StickyBottomAction(
          label: _uploading
              ? (fr ? 'Uploading...' : 'جارٍ الرفع...')
              : (fr ? 'Add photo' : 'إضافة صورة'),
          icon: Icons.add_photo_alternate_outlined,
          loading: _uploading,
          onPressed: _addImage,
        ),
      ),
    );
  }
}
