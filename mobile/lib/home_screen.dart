import 'package:flutter/material.dart';

import 'api_client.dart';
import 'booking_screens.dart';
import 'listing.dart';
import 'theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api});
  final ApiClient api;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  String? _kind;
  String _query = '';
  late Future<List<Listing>> _listingsFuture;

  static const categories = [
    ('All', null, Icons.auto_awesome_outlined),
    ('Venues', 'venue', Icons.location_city_outlined),
    ('Catering', 'catering', Icons.restaurant_outlined),
    ('Decoration', 'decoration', Icons.local_florist_outlined),
    ('Photography', 'photography', Icons.camera_alt_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _listingsFuture = _loadListings();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Listing>> _loadListings() async {
    final result = await widget.api.get('listings/', query: {
      if (_kind != null) 'kind': _kind!,
      if (_query.trim().isNotEmpty) 'search': _query.trim(),
    });
    return (result as List<dynamic>).map((item) => Listing.fromJson(item as Map<String, dynamic>)).toList();
  }

  void _refresh() => setState(() {
        _query = _searchController.text.trim();
        _listingsFuture = _loadListings();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async => _refresh(),
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              floating: true,
              titleSpacing: 20,
              title: Row(
                children: [
                  Container(width: 38, height: 38, decoration: BoxDecoration(color: plum, borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.celebration_rounded, color: Colors.white, size: 21)),
                  const SizedBox(width: 10),
                  const Text('Gather', style: TextStyle(fontWeight: FontWeight.w800)),
                ],
              ),
              actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Make room for\na little magic.', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 31, height: 1.15)),
                    const SizedBox(height: 8),
                    Text('Find a place and team for the moments that matter.', style: TextStyle(color: Colors.grey.shade700)),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _refresh(),
                      decoration: InputDecoration(
                        hintText: 'Search venues and services',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(onPressed: _refresh, icon: const Icon(Icons.arrow_forward_rounded)),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [Text('Explore categories', style: Theme.of(context).textTheme.titleMedium), TextButton(onPressed: () { setState(() => _kind = null); _refresh(); }, child: const Text('See all'))],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 100,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: categories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          final selected = _kind == category.$2;
                          return InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () { setState(() => _kind = category.$2); _refresh(); },
                            child: Container(
                              width: 82,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: selected ? plum : const Color(0xFFF7EFF7), borderRadius: BorderRadius.circular(18)),
                              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(category.$3, color: selected ? Colors.white : plum), const SizedBox(height: 7), Text(category.$1, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: selected ? Colors.white : plum))]),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Places to celebrate', style: Theme.of(context).textTheme.titleLarge), TextButton(onPressed: _refresh, child: const Text('Refresh'))]),
                    const SizedBox(height: 12),
                    FutureBuilder<List<Listing>>(
                      future: _listingsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(44), child: Center(child: CircularProgressIndicator()));
                        if (snapshot.hasError) return _MessageCard(message: snapshot.error.toString(), action: 'Try again', onPressed: _refresh);
                        final listings = snapshot.data ?? [];
                        if (listings.isEmpty) return const _MessageCard(message: 'No listings yet. Once a manager publishes a venue or service, it will appear here.');
                        return Column(children: [for (final listing in listings) Padding(padding: const EdgeInsets.only(bottom: 14), child: ListingCard(listing: listing, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ListingDetailScreen(api: widget.api, listing: listing)))))]);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.listing, this.onTap});
  final Listing listing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (listing.imageUrl.isNotEmpty)
              Image.network(listing.imageUrl, height: 170, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _imagePlaceholder())
            else
              _imagePlaceholder(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text(listing.name, style: Theme.of(context).textTheme.titleMedium)), const Icon(Icons.arrow_forward_ios, size: 15, color: plum)]),
                const SizedBox(height: 6),
                Row(children: [const Icon(Icons.place_outlined, size: 17, color: plum), const SizedBox(width: 4), Text([listing.city, listing.region].where((part) => part.isNotEmpty).join(', ')), const Spacer(), Text(listing.kindLabel, style: const TextStyle(color: plum, fontWeight: FontWeight.w700))]),
                if (listing.priceFrom != null) ...[
                  const SizedBox(height: 8),
                  Text('From ₹${listing.priceFrom!.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                ],
                if (listing.capacity != null) ...[
                  const SizedBox(height: 7),
                  Text('Up to ${listing.capacity} guests', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() => Container(
        height: 170,
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFE9D9EB), Color(0xFFD4B6D9)])),
        child: const Center(child: Icon(Icons.celebration_outlined, color: plum, size: 52)),
      );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.action, this.onPressed});
  final String message;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [const Icon(Icons.event_available_outlined, size: 38, color: plum), const SizedBox(height: 10), Text(message, textAlign: TextAlign.center), if (action != null) TextButton(onPressed: onPressed, child: Text(action!))])));
}
