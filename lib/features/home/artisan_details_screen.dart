import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_text.dart';

class ArtisanDetailsScreen extends StatefulWidget {
  const ArtisanDetailsScreen({
    super.key,
    required this.artisanId,
    required this.artisanName,
    required this.categoryName,
    required this.location,
    this.artisanPhone,
    required this.onLocaleChanged,
    this.isGuest = false,
    this.onRequireSignIn,
  });

  final String artisanId;
  final String artisanName;
  final String categoryName;
  final String location;
  final String? artisanPhone;
  final ValueChanged<Locale> onLocaleChanged;
  final bool isGuest;
  final VoidCallback? onRequireSignIn;

  @override
  State<ArtisanDetailsScreen> createState() => _ArtisanDetailsScreenState();
}

class _ArtisanDetailsScreenState extends State<ArtisanDetailsScreen> {
  final _client = Supabase.instance.client;
  late Future<List<dynamic>> _servicesFuture;
  late Future<List<dynamic>> _portfolioFuture;
  late Future<List<dynamic>> _reviewsFuture;
  late Future<List<dynamic>> _availabilityFuture;
  bool _sending = false;
  bool get _fr => AppText.isFrench(context);

  @override
  void initState() {
    super.initState();
    _servicesFuture = _loadServices();
    _portfolioFuture = _loadPortfolio();
    _reviewsFuture = _loadReviews();
    _availabilityFuture = _loadAvailability();
  }

  Future<List<dynamic>> _loadServices() async => await _client
      .from('artisan_services')
      .select('id,title,description,price_min,price_max')
      .eq('artisan_id', widget.artisanId)
      .eq('is_active', true)
      .order('title');

  Future<List<dynamic>> _loadPortfolio() async {
    try {
      final rows = await _client
          .from('artisan_portfolio_items')
          .select('id,storage_path,caption')
          .eq('artisan_id', widget.artisanId)
          .eq('media_type', 'image')
          .order('sort_order')
          .order('created_at', ascending: false);
      debugPrint('Customer portfolio query returned ${rows.length} image records.');
      return rows;
    } catch (error) {
      debugPrint('Customer portfolio query failed: $error');
      rethrow;
    }
  }

  Future<List<dynamic>> _loadReviews() async => await _client
      .from('reviews')
      .select('rating,body,created_at')
      .eq('artisan_id', widget.artisanId)
      .order('created_at', ascending: false)
      .limit(30);

  Future<List<dynamic>> _loadAvailability() async => await _client
      .from('artisan_availability_slots')
      .select('weekday,starts_at,ends_at')
      .eq('artisan_id', widget.artisanId)
      .eq('is_active', true)
      .order('weekday')
      .order('starts_at');

  String _price(Map<String, dynamic> service) {
    final low = service['price_min']?.toString();
    final high = service['price_max']?.toString();
    if (low == null && high == null) return _fr ? 'Sur devis' : 'السعر حسب الاتفاق';
    if (low != null && high != null) return '$low - $high دج';
    return '${low ?? high} دج';
  }

  String? get _normalizedPhone {
    final raw = widget.artisanPhone?.trim() ?? '';
    if (raw.isEmpty) return null;
    var digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    digits = digits.replaceAll('+', '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.startsWith('0')) digits = '213${digits.substring(1)}';
    if (digits.length < 8 || digits.length > 15) return null;
    return digits;
  }

  Future<void> _contactArtisan({required bool whatsapp}) async {
    final phone = _normalizedPhone;
    if (phone == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_fr ? 'No public phone number is available.' : 'رقم الهاتف غير متوفر حالياً.'),
      ));
      return;
    }
    final uri = whatsapp
        ? Uri.parse('https://wa.me/$phone')
        : Uri(scheme: 'tel', path: phone);
    try {
      final launched = await launchUrl(uri, mode: whatsapp ? LaunchMode.externalApplication : LaunchMode.platformDefault);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to open the contact app.' : 'تعذّر فتح تطبيق الاتصال.'),
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr ? 'Unable to open the contact app.' : 'تعذّر فتح تطبيق الاتصال.'),
        ));
      }
    }
  }

  Future<void> _requestService(Map<String, dynamic> service) async {
    final requestUserId = _client.auth.currentUser?.id;
    if (widget.isGuest || requestUserId == null) {
      widget.onRequireSignIn?.call();
      return;
    }
    if (_sending) return;

    final description = TextEditingController();
    DateTime? proposedAt;
    TimeOfDay? proposedTime;
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => AlertDialog(
          title: Text(_fr ? 'Demander ce service' : 'طلب هذه الخدمة'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(service['title'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextFormField(
                  controller: description,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 1000,
                  decoration: InputDecoration(labelText: _fr ? 'Describe your need *' : 'اشرح طلبك *', border: const OutlineInputBorder()),
                  validator: (value) => value == null || value.trim().isEmpty ? (_fr ? 'Required field' : 'هذا الحقل إجباري') : null,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: now.add(const Duration(days: 1)),
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: now.add(const Duration(days: 365)),
                    );
                    if (picked != null) refreshDialog(() {
                      proposedAt = picked;
                      proposedTime ??= const TimeOfDay(hour: 9, minute: 0);
                    });
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(proposedAt == null
                      ? (_fr ? 'Suggest a date (optional)' : 'اقترح تاريخاً (اختياري)')
                      : '${proposedAt!.day.toString().padLeft(2, '0')}/${proposedAt!.month.toString().padLeft(2, '0')}/${proposedAt!.year}'),
                ),
                if (proposedAt != null)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: proposedTime ?? const TimeOfDay(hour: 9, minute: 0),
                      );
                      if (picked != null) refreshDialog(() => proposedTime = picked);
                    },
                    icon: const Icon(Icons.access_time_outlined),
                    label: Text(proposedTime == null
                        ? (_fr ? 'Choose a time' : 'اختر التوقيت')
                        : '${proposedTime!.format(context)}'),
                  ),
                if (proposedAt != null)
                  TextButton(
                    onPressed: () => refreshDialog(() {
                      proposedAt = null;
                      proposedTime = null;
                    }),
                    child: Text(_fr ? 'Remove suggested date' : 'إزالة الموعد المقترح'),
                  ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_fr ? 'Cancel' : 'إلغاء')),
            FilledButton(
              onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); },
              child: Text(_fr ? 'Send request' : 'إرسال الطلب'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted || _client.auth.currentUser?.id != requestUserId) {
      description.dispose();
      return;
    }

    setState(() => _sending = true);
    try {
      if (_client.auth.currentUser?.id != requestUserId) return;
      final payload = <String, dynamic>{
        'customer_id': requestUserId,
        'artisan_id': widget.artisanId,
        'description': 'الخدمة: ${service['title']}\n${description.text.trim()}',
        if (proposedAt != null && proposedTime != null)
          'proposed_at': DateTime(proposedAt!.year, proposedAt!.month, proposedAt!.day, proposedTime!.hour, proposedTime!.minute).toUtc().toIso8601String(),
      };
      if (_client.auth.currentUser?.id != requestUserId) return;
      await _client.from('service_requests').insert(payload);
      if (mounted && _client.auth.currentUser?.id == requestUserId) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_fr ? 'Your request was sent successfully.' : 'تم إرسال طلبك للحرفي بنجاح.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_fr ? 'Unable to send the request. Please try again.' : 'تعذّر إرسال الطلب. حاول مرة أخرى.')));
      }
    } finally {
      description.dispose();
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _reportArtisan() async {
    final user = _client.auth.currentUser;
    if (widget.isGuest || user == null) {
      widget.onRequireSignIn?.call();
      return;
    }
    if (user.id == widget.artisanId || _sending) return;

    final reporterUserId = user.id;
    final details = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_fr ? 'Report this artisan' : 'الإبلاغ عن هذا الحرفي'),
        content: TextField(
          controller: details,
          minLines: 2,
          maxLines: 5,
          maxLength: 1000,
          decoration: InputDecoration(
            hintText: _fr
                ? 'Explain the reason (optional)'
                : 'اشرح سبب البلاغ (اختياري)',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_fr ? 'Cancel' : 'إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_fr ? 'Send report' : 'إرسال البلاغ'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      details.dispose();
      return;
    }
    if (!mounted || _client.auth.currentUser?.id != reporterUserId) {
      details.dispose();
      return;
    }

    setState(() => _sending = true);
    try {
      if (_client.auth.currentUser?.id != reporterUserId) return;
      await _client.from('reports').insert({
        'reporter_id': reporterUserId,
        'target_user_id': widget.artisanId,
        'reason': 'artisan_profile',
        'details': details.text.trim().isEmpty ? null : details.text.trim(),
      });
      if (mounted && _client.auth.currentUser?.id == reporterUserId) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'Your report was sent to the moderation team.'
              : 'تم إرسال بلاغك إلى فريق الإشراف.'),
        ));
      }
    } catch (_) {
      if (mounted && _client.auth.currentUser?.id == reporterUserId) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_fr
              ? 'Unable to send the report. Please try again.'
              : 'تعذّر إرسال البلاغ. حاول مرة أخرى.'),
        ));
      }
    } finally {
      details.dispose();
      if (mounted) setState(() => _sending = false);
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
          title: Text(fr ? 'Artisan details' : 'ملف الحرفي'),
          backgroundColor: const Color(0xFF193A63),
          foregroundColor: Colors.white,
          actions: [
            if (!widget.isGuest && _client.auth.currentUser?.id != widget.artisanId)
              IconButton(
                onPressed: _sending ? null : _reportArtisan,
                tooltip: fr ? 'Report artisan' : 'الإبلاغ عن الحرفي',
                icon: const Icon(Icons.flag_outlined),
              ),
            TextButton(
              onPressed: () => widget.onLocaleChanged(fr ? const Locale('ar') : const Locale('fr')),
              child: Text(fr ? 'العربية' : 'Français', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const CircleAvatar(radius: 28, backgroundColor: Color(0xFFEAF1F8), child: Icon(Icons.handyman_outlined, size: 30, color: Color(0xFF193A63))),
                    const SizedBox(width: 12),
                    Expanded(child: Text(widget.artisanName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                  ]),
                  if (widget.categoryName.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(widget.categoryName, style: const TextStyle(color: Color(0xFF193A63), fontWeight: FontWeight.w600)),
                  ],
                  if (widget.location.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(widget.location, style: const TextStyle(color: Colors.black54)),
                  ],
                  if (_normalizedPhone != null) ...[
                    const SizedBox(height: 16),
                    Text(_fr ? 'Contact the artisan directly' : 'تواصل مباشرة مع الحرفي', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 9),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _contactArtisan(whatsapp: false),
                          icon: const Icon(Icons.call_outlined),
                          label: Text(_fr ? 'Call' : 'اتصال هاتفي'),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _contactArtisan(whatsapp: true),
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('WhatsApp'),
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF245B91)),
                        ),
                      ),
                    ]),
                  ],
                ]),
              ),
            ),
            FutureBuilder<List<dynamic>>(
              future: _availabilityFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _ServiceMessage(
                    text: fr ? 'Working hours could not be loaded.' : 'تعذّر تحميل أوقات عمل الحرفي.',
                    action: fr ? 'Retry' : 'إعادة المحاولة',
                    onPressed: () => setState(() => _availabilityFuture = _loadAvailability()),
                  );
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final slots = snapshot.data!;
                if (slots.isEmpty) return const SizedBox.shrink();
                final days = fr
                    ? const ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche']
                    : const ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
                String time(dynamic value) {
                  final raw = value?.toString() ?? '';
                  return raw.length >= 5 ? raw.substring(0, 5) : raw;
                }
                return Card(
                  margin: const EdgeInsets.only(top: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.schedule_outlined, color: Color(0xFF193A63)),
                          const SizedBox(width: 8),
                          Text(fr ? 'Weekly working hours' : 'أوقات العمل الأسبوعية',
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                        ]),
                        const SizedBox(height: 6),
                        Text(
                          fr ? 'Indicative hours only; confirm the appointment with the artisan.'
                              : 'هذه الأوقات إرشادية فقط؛ يرجى تأكيد الموعد مع الحرفي.',
                          style: const TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        for (var day = 1; day <= 7; day++)
                          if (slots.any((slot) => slot['weekday'].toString() == day.toString()))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 88,
                                    child: Text(days[day - 1], style: const TextStyle(fontWeight: FontWeight.w600)),
                                  ),
                                  Expanded(
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: slots
                                          .where((slot) => slot['weekday'].toString() == day.toString())
                                          .map((slot) => Chip(
                                                visualDensity: VisualDensity.compact,
                                                label: Text('${time(slot['starts_at'])} – ${time(slot['ends_at'])}'),
                                              ))
                                          .toList(),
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
            ),
            FutureBuilder<List<dynamic>>(
              future: _portfolioFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _ServiceMessage(
                    text: fr ? 'Completed work could not be loaded.' : 'تعذّر تحميل صور الأعمال المنجزة.',
                    action: fr ? 'Retry' : 'إعادة المحاولة',
                    onPressed: () => setState(() => _portfolioFuture = _loadPortfolio()),
                  );
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.data!.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _ServiceMessage(
                      text: fr
                          ? 'No completed-work photos have been published yet.'
                          : 'لم ينشر الحرفي صوراً لأعماله المنجزة بعد.',
                    ),
                  );
                }
                final photos = snapshot.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(fr ? 'Completed work' : 'نماذج من الأعمال المنجزة', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 150,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: photos.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final photo = photos[index] as Map<String, dynamic>;
                          final url = _client.storage.from('artisan-portfolio').getPublicUrl(photo['storage_path'].toString());
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: GestureDetector(
                              onTap: () => showDialog<void>(
                                context: context,
                                builder: (dialogContext) => Dialog(
                                  backgroundColor: Colors.black,
                                  insetPadding: const EdgeInsets.all(12),
                                  child: Stack(
                                    children: [
                                      InteractiveViewer(
                                        child: Image.network(
                                          url,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => Center(
                                            child: Text(
                                              fr ? 'Image could not be loaded.' : 'تعذّر تحميل الصورة.',
                                              style: const TextStyle(color: Colors.white),
                                            ),
                                          ),
                                        ),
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
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.network(
                                    url,
                                    width: 190,
                                    height: 150,
                                    fit: BoxFit.cover,
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;
                                      final total = progress.expectedTotalBytes;
                                      return SizedBox(
                                        width: 190,
                                        height: 150,
                                        child: const ColoredBox(
                                          color: Color(0xFFEAF1F8),
                                          child: Center(child: CircularProgressIndicator()),
                                        ),
                                      );
                                    },
                                    errorBuilder: (_, __, ___) => SizedBox(
                                      width: 190,
                                      height: 150,
                                      child: ColoredBox(
                                        color: const Color(0xFFEAF1F8),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            const Icon(Icons.broken_image_outlined, color: Color(0xFF193A63)),
                                            const SizedBox(height: 6),
                                            Text(
                                              fr ? 'Image unavailable' : 'الصورة غير متاحة',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(fontSize: 11, color: Color(0xFF193A63)),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if ((photo['caption']?.toString() ?? '').trim().isNotEmpty)
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        padding: const EdgeInsets.fromLTRB(8, 14, 8, 7),
                                        decoration: const BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [Colors.transparent, Colors.black87],
                                          ),
                                        ),
                                        child: Text(
                                          photo['caption'].toString(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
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
                    ),
                    const SizedBox(height: 18),
                  ],
                );
              },
            ),
            FutureBuilder<List<dynamic>>(
              future: _reviewsFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _ServiceMessage(
                    text: fr ? 'Customer reviews could not be loaded.' : 'تعذّر تحميل تقييمات الزبائن.',
                    action: fr ? 'Retry' : 'إعادة المحاولة',
                    onPressed: () => setState(() => _reviewsFuture = _loadReviews()),
                  );
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final reviews = snapshot.data!;
                if (reviews.isEmpty) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.rate_review_outlined, color: Color(0xFF193A63), size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              fr ? 'No customer reviews yet.' : 'لا توجد تقييمات من الزبائن حتى الآن.',
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final average = reviews.fold<double>(0, (sum, item) => sum + ((item['rating'] as num?)?.toDouble() ?? 0)) / reviews.length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: Text(fr ? 'Customer reviews' : 'آراء الزبائن', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
                      const Icon(Icons.star_rounded, color: Color(0xFFE0A52B)),
                      Text('${average.toStringAsFixed(1)} / 5 · ${reviews.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ]),
                    const SizedBox(height: 9),
                    ...reviews.map((review) {
                      final rating = (review['rating'] as num?)?.toInt() ?? 0;
                      final comment = review['body']?.toString().trim() ?? '';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              ...List.generate(5, (index) => Icon(
                                index < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                                size: 17,
                                color: const Color(0xFFE0A52B),
                              )),
                            ]),
                            if (comment.isNotEmpty) ...[
                              const SizedBox(height: 7),
                              Text(comment, style: const TextStyle(height: 1.45)),
                            ],
                          ]),
                        ),
                      );
                    }),
                    const SizedBox(height: 12),
                  ],
                );
              },
            ),
            Text(fr ? 'Available services' : 'الخدمات المتاحة', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            FutureBuilder<List<dynamic>>(
              future: _servicesFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) return _ServiceMessage(
                  text: fr ? 'Could not load services.' : 'تعذّر تحميل الخدمات.',
                  action: fr ? 'Retry' : 'إعادة المحاولة',
                  onPressed: () => setState(() => _servicesFuture = _loadServices()),
                );
                if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
                final services = snapshot.data!;
                if (services.isEmpty) return _ServiceMessage(text: fr ? 'No active services at the moment.' : 'لا توجد خدمات منشورة حالياً.');
                return Column(
                  children: services.map((item) {
                    final service = item as Map<String, dynamic>;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(service['title'].toString(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                          if ((service['description'] ?? '').toString().trim().isNotEmpty) ...[
                            const SizedBox(height: 7),
                            Text(service['description'].toString(), style: const TextStyle(height: 1.45)),
                          ],
                          const SizedBox(height: 10),
                          Text(_price(service), style: const TextStyle(color: Color(0xFF193A63), fontWeight: FontWeight.w700)),
                          const SizedBox(height: 12),
                          if (!widget.isGuest || _normalizedPhone != null)
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _sending
                                    ? null
                                    : widget.isGuest
                                        ? () => _contactArtisan(whatsapp: true)
                                        : () => _requestService(service),
                                icon: Icon(widget.isGuest ? Icons.chat_outlined : Icons.send_rounded),
                                label: Text(widget.isGuest
                                    ? (fr ? 'Request via WhatsApp' : 'اطلبها عبر واتساب')
                                    : (fr ? 'Request this service' : 'اطلب هذه الخدمة')),
                                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF193A63)),
                              ),
                            ),
                        ]),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            if (_sending) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _ServiceMessage extends StatelessWidget {
  const _ServiceMessage({required this.text, this.action, this.onPressed});
  final String text;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
    child: Column(children: [
      Text(text, textAlign: TextAlign.center),
      if (onPressed != null) ...[
        const SizedBox(height: 10),
        OutlinedButton(onPressed: onPressed, child: Text(action ?? 'Retry')),
      ],
    ]),
  );
}
