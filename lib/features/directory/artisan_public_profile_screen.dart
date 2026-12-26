import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import '../../core/app_text.dart';

class ArtisanPublicProfileScreen extends StatefulWidget {
  const ArtisanPublicProfileScreen({super.key, required this.artisan});
  final Map<String, dynamic> artisan;
  @override
  State<ArtisanPublicProfileScreen> createState() => _ArtisanPublicProfileScreenState();
}

class _ArtisanPublicProfileScreenState extends State<ArtisanPublicProfileScreen> {
  SupabaseClient get _client => Supabase.instance.client;
  late Future<_PublicProfileData> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_PublicProfileData> _load() async {
    final id = widget.artisan['artisan_id'].toString();
    final results = await Future.wait([
      _client.from('artisan_services').select('id,title,description,price_min,price_max')
          .eq('artisan_id', id).eq('is_active', true).order('title'),
      _client.from('artisan_portfolio_items').select('id,media_type,storage_path,caption,sort_order')
          .eq('artisan_id', id).order('sort_order').order('created_at', ascending: false),
    ]);
    return _PublicProfileData(
      List<Map<String, dynamic>>.from(results[0]),
      List<Map<String, dynamic>>.from(results[1]),
    );
  }

  String _place(bool fr) {
    final commune = (widget.artisan[fr ? 'commune_name_fr' : 'commune_name_ar'] ?? '').toString();
    final wilaya = (widget.artisan[fr ? 'wilaya_name_fr' : 'wilaya_name_ar'] ?? '').toString();
    return [commune, wilaya].where((v) => v.isNotEmpty).join('، ');
  }

  String _price(Map<String, dynamic> service, bool fr) {
    final low = service['price_min'], high = service['price_max'];
    if (low == null && high == null) return fr ? 'Prix à convenir' : 'السعر حسب الاتفاق';
    if (low != null && high != null) return low.toString() + ' – ' + high.toString() + ' دج';
    if (low != null) return (fr ? 'À partir de ' : 'ابتداءً من ') + low.toString() + ' دج';
    return (fr ? 'Jusqu’à ' : 'إلى غاية ') + high.toString() + ' دج';
  }

  @override
  Widget build(BuildContext context) {
    final fr = AppText.isFrench(context);
    final artisan = widget.artisan;
    final name = (artisan['display_name'] ?? '').toString();
    final category = (artisan[fr ? 'category_name_fr' : 'category_name_ar'] ?? '').toString();
    final bio = (artisan['bio'] ?? '').toString();
    final phone = (artisan['phone'] ?? '').toString();
    final years = artisan['experience_years'];
    final rating = artisan['average_rating'];
    final reviews = artisan['review_count'] ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: FutureBuilder<_PublicProfileData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(snapshot.error.toString(), textAlign: TextAlign.center),
            ));
          }
          final data = snapshot.data!;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(radius: 30, child: Text(name.isEmpty ? 'ح' : name.substring(0, 1))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: Theme.of(context).textTheme.titleLarge),
                    if (category.isNotEmpty) Text(category),
                    if (artisan['is_verified'] == true)
                      Row(children: [
                        const Icon(Icons.verified, color: Colors.blue, size: 18),
                        const SizedBox(width: 4),
                        Text(fr ? 'Profil vérifié' : 'حساب موثّق'),
                      ]),
                  ])),
                ]),
                if (_place(fr).isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    const Icon(Icons.location_on_outlined, size: 18),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_place(fr))),
                  ]),
                ],
                if (years != null) ...[
                  const SizedBox(height: 6),
                  Text((fr ? 'Expérience: ' : 'الخبرة: ') + years.toString() + (fr ? ' ans' : ' سنة')),
                ],
                if (rating != null) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    const Icon(Icons.star, color: Colors.amber, size: 18),
                    const SizedBox(width: 4),
                    Text(rating.toString() + ' (' + reviews.toString() + ' ' + (fr ? 'avis' : 'تقييم') + ')'),
                  ]),
                ],
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(bio),
                ],
                if (phone.isNotEmpty) ...[
                  const Divider(height: 24),
                  SelectableText((fr ? 'Téléphone: ' : 'الهاتف: ') + phone),
                ],
              ]),
            )),
            const SizedBox(height: 16),
            Text(fr ? 'Services proposés' : 'الخدمات المقدمة',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (data.services.isEmpty)
              Text(fr ? 'Aucun service publié.' : 'لم ينشر الحرفي خدمات بعد.')
            else
              ...data.services.map((service) => Card(child: ListTile(
                leading: const Icon(Icons.handyman_outlined),
                title: Text(service['title'].toString()),
                subtitle: (service['description'] ?? '').toString().isEmpty
                    ? null : Text(service['description'].toString()),
                trailing: Text(_price(service, fr)),
              ))),
            const SizedBox(height: 16),
            Text(fr ? 'Réalisations' : 'الأعمال المنجزة',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (data.portfolio.isEmpty)
              Text(fr ? 'Aucun média publié.' : 'لا توجد أعمال منشورة في المعرض.')
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: data.portfolio.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, crossAxisSpacing: 8,
                  mainAxisSpacing: 8, childAspectRatio: 0.82,
                ),
                itemBuilder: (context, index) {
                  final item = data.portfolio[index];
                  final video = item['media_type'] == 'video';
                  final url = _client.storage.from('artisan-portfolio')
                      .getPublicUrl(item['storage_path'].toString());
                  return Card(clipBehavior: Clip.antiAlias, child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: video
                          ? PortfolioVideoPlayer(url: url)
                          : Image.network(url, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
                                child: Icon(Icons.broken_image_outlined, size: 38))),
                      ),
                      if ((item['caption'] ?? '').toString().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(item['caption'].toString(), maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                        ),
                    ],
                  ));
                },
              ),
          ]);
        },
      ),
    );
  }
}

class _PublicProfileData {
  const _PublicProfileData(this.services, this.portfolio);
  final List<Map<String, dynamic>> services;
  final List<Map<String, dynamic>> portfolio;
}


class PortfolioVideoPlayer extends StatefulWidget {
  const PortfolioVideoPlayer({super.key, required this.url});
  final String url;

  @override
  State<PortfolioVideoPlayer> createState() => _PortfolioVideoPlayerState();
}

class _PortfolioVideoPlayerState extends State<PortfolioVideoPlayer> {
  late final VideoPlayerController _controller;
  late final Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initialization = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Icon(Icons.broken_video_outlined, size: 38));
        }
        return Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: _controller.value.aspectRatio,
              child: VideoPlayer(_controller),
            ),
            IconButton.filled(
              onPressed: () {
                setState(() {
                  if (_controller.value.isPlaying) {
                    _controller.pause();
                  } else {
                    _controller.play();
                  }
                });
              },
              icon: Icon(_controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
            ),
            Positioned(
              left: 4,
              right: 4,
              bottom: 2,
              child: VideoProgressIndicator(
                _controller,
                allowScrubbing: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
              ),
            ),
          ],
        );
      },
    );
  }
}
