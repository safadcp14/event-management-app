import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api_client.dart';
import 'booking_screens.dart';
import 'listing.dart';
import 'theme.dart';

class ManagerScreen extends StatefulWidget {
  const ManagerScreen({super.key, required this.api});
  final ApiClient api;

  @override
  State<ManagerScreen> createState() => _ManagerScreenState();
}

class _ManagerScreenState extends State<ManagerScreen> {
  int _tab = 0;
  String _status = 'pending';
  int? _cancellingId;
  late Future<List<dynamic>> _bookingsFuture;
  late Future<List<Listing>> _listingsFuture;

  @override
  void initState() {
    super.initState();
    _bookingsFuture = _loadBookings();
    _listingsFuture = _loadListings();
  }

  Future<List<dynamic>> _loadBookings() async => await widget.api.get('manager/bookings/', query: {'status': _status}) as List<dynamic>;

  Future<List<Listing>> _loadListings() async {
    final result = await widget.api.get('manager/listings/') as List<dynamic>;
    return result.map((item) => Listing.fromJson(item as Map<String, dynamic>)).toList();
  }

  void _refresh() => setState(() {
        _bookingsFuture = _loadBookings();
        _listingsFuture = _loadListings();
      });

  Future<void> _decide(Map<String, dynamic> booking, String decision) async {
    String? response;
    if (decision == 'decline') {
      response = await showDialog<String>(context: context, builder: (context) => const _DecisionNoteDialog());
      if (response == null) return;
    } else {
      final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Confirm this booking?'), content: const Text('The customer will be notified. The app will check for booking conflicts before confirming.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Accept request'))]));
      if (confirm != true) return;
    }
    try {
      await widget.api.post('manager/bookings/${booking['id']}/decision/', body: {'decision': decision, if (response != null) 'response': response});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(decision == 'accept' ? 'Booking confirmed.' : 'Request declined.')));
      _refresh();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update this request.')));
    }
  }

  Future<void> _cancelBooking(Map<String, dynamic> booking) async {
    final reason = await showCancellationDialog(
      context,
      isConfirmed: booking['status'] == 'confirmed',
      actorIsManager: true,
    );
    if (reason == null || !mounted) return;
    setState(() => _cancellingId = booking['id'] as int);
    try {
      await widget.api.post('manager/bookings/${booking['id']}/cancel/', body: {'reason': reason});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking cancelled. The customer has been notified.')));
      _refresh();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not cancel this booking.')));
    } finally {
      if (mounted) setState(() => _cancellingId = null);
    }
  }

  Future<void> _addListing() async {
    final listing = await showDialog<_NewListing>(context: context, builder: (_) => const _ListingDialog());
    if (listing == null) return;
    try {
      await widget.api.sendMultipart('POST', 'listings/',
          fields: {
            for (final entry in listing.fields.entries)
              if (entry.value != null) entry.key: entry.value.toString(),
          },
          filePaths: {if (listing.photoPath != null) 'photo': listing.photoPath!});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listing created. Publish it from Django admin to show it to customers.')));
      _refresh();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not create listing.')));
    }
  }

  Future<void> _blockDates(Listing listing) async {
    final dates = await showDialog<({DateTime start, DateTime end, String reason})>(context: context, builder: (_) => _BlockDatesDialog(listingName: listing.name));
    if (dates == null) return;
    try {
      await widget.api.post('manager/availability-blocks/', body: {'listing': listing.id, 'start_date': _date(dates.start), 'end_date': _date(dates.end), 'reason': dates.reason});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dates blocked.')));
      _refresh();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not block these dates.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manager dashboard'),
        actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Requests'), icon: Icon(Icons.inbox_outlined)),
                ButtonSegment(value: 1, label: Text('My listings'), icon: Icon(Icons.storefront_outlined)),
              ],
              selected: {_tab},
              onSelectionChanged: (selected) => setState(() => _tab = selected.first),
            ),
          ),
          if (_tab == 0) ...[
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final state in const [
                    ('pending', 'Pending'),
                    ('confirmed', 'Confirmed'),
                    ('declined', 'Declined'),
                    ('cancelled', 'Cancelled'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(state.$2),
                        selected: _status == state.$1,
                        onSelected: (_) => setState(() {
                          _status = state.$1;
                          _bookingsFuture = _loadBookings();
                        }),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<dynamic>>(
                future: _bookingsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(snapshot.error.toString())));
                  }
                  final bookings = snapshot.data ?? [];
                  if (bookings.isEmpty) {
                    return _ManagerEmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'No $_status requests',
                      message: 'Booking requests for your listings will appear here.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async => setState(() => _bookingsFuture = _loadBookings()),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(18),
                      itemCount: bookings.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final booking = bookings[index] as Map<String, dynamic>;
                        return Column(
                          children: [
                            BookingCard(
                              booking: booking,
                              managerView: true,
                              cancelling: _cancellingId == booking['id'],
                              onCancel: booking['status'] == 'confirmed' ? () => _cancelBooking(booking) : null,
                            ),
                            if (booking['status'] == 'pending')
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => _decide(booking, 'decline'),
                                        style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
                                        child: const Text('Decline'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: () => _decide(booking, 'accept'),
                                        child: const Text('Accept & confirm'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ] else ...[
            Expanded(
              child: FutureBuilder<List<Listing>>(
                future: _listingsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(snapshot.error.toString())));
                  }
                  final listings = snapshot.data ?? [];
                  if (listings.isEmpty) {
                    return _ManagerEmptyState(
                      icon: Icons.storefront_outlined,
                      title: 'No listings yet',
                      message: 'Add a venue or service to start receiving booking requests.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async => setState(() => _listingsFuture = _loadListings()),
                    child: ListView(
                      padding: const EdgeInsets.all(18),
                      children: [
                        for (final listing in listings)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(15),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(listing.name, style: Theme.of(context).textTheme.titleMedium),
                                    const SizedBox(height: 5),
                                    Text('${listing.kindLabel} • ${listing.city}'),
                                    if (listing.capacity != null) Text('Capacity: ${listing.capacity} guests'),
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: () => _blockDates(listing),
                                      icon: const Icon(Icons.event_busy_outlined),
                                      label: const Text('Block unavailable dates'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
      floatingActionButton: _tab == 1
          ? FloatingActionButton.extended(
              onPressed: _addListing,
              icon: const Icon(Icons.add),
              label: const Text('Add listing'),
            )
          : null,
    );
  }
}

class _ManagerEmptyState extends StatelessWidget {
  const _ManagerEmptyState({required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: plum, size: 50), const SizedBox(height: 14), Text(title, style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 7), Text(message, textAlign: TextAlign.center)])));
}

class _DecisionNoteDialog extends StatefulWidget {
  const _DecisionNoteDialog();
  @override
  State<_DecisionNoteDialog> createState() => _DecisionNoteDialogState();
}

class _DecisionNoteDialogState extends State<_DecisionNoteDialog> {
  final controller = TextEditingController();
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(title: const Text('Decline request'), content: TextField(controller: controller, maxLines: 3, decoration: const InputDecoration(labelText: 'Note to customer (optional)')), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Decline'))]);
}

class _NewListing {
  const _NewListing(this.fields, this.photoPath);
  final Map<String, dynamic> fields;
  final String? photoPath;
}

class _ListingDialog extends StatefulWidget {
  const _ListingDialog();
  @override
  State<_ListingDialog> createState() => _ListingDialogState();
}

class _ListingDialogState extends State<_ListingDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  final _capacity = TextEditingController();
  final _price = TextEditingController();
  final _imagePicker = ImagePicker();
  XFile? _photo;
  String _kind = 'venue';

  Future<void> _pickPhoto() async {
    final photo = await _imagePicker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (photo != null && mounted) setState(() => _photo = photo);
  }

  @override
  void dispose() { _name.dispose(); _description.dispose(); _city.dispose(); _capacity.dispose(); _price.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New listing'),
        content: SizedBox(width: 420, child: Form(key: _formKey, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(initialValue: _kind, decoration: const InputDecoration(labelText: 'Type'), items: const [DropdownMenuItem(value: 'venue', child: Text('Venue')), DropdownMenuItem(value: 'catering', child: Text('Catering')), DropdownMenuItem(value: 'decoration', child: Text('Decoration')), DropdownMenuItem(value: 'photography', child: Text('Photography')), DropdownMenuItem(value: 'other', child: Text('Other service'))], onChanged: (value) => setState(() => _kind = value ?? 'venue')),
          const SizedBox(height: 12),
          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Name'), validator: (value) => (value?.trim().isEmpty ?? true) ? 'Name is required' : null),
          const SizedBox(height: 12),
          TextFormField(controller: _description, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          TextFormField(controller: _city, decoration: const InputDecoration(labelText: 'City'), validator: (value) => (value?.trim().isEmpty ?? true) ? 'City is required' : null),
          const SizedBox(height: 12),
          TextFormField(controller: _capacity, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Guest capacity (optional)')),
          const SizedBox(height: 12),
          TextFormField(controller: _price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Starting price ₹ (optional)')),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _pickPhoto, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(_photo == null ? 'Add listing photo' : 'Change listing photo')),
          if (_photo != null) ...[
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(_photo!.path), height: 120, width: double.infinity, fit: BoxFit.cover)),
          ],
          const SizedBox(height: 8),
          const Text('New listings are private until an admin publishes them.', style: TextStyle(fontSize: 12)),
        ])))),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () { if (!_formKey.currentState!.validate()) return; final price = double.tryParse(_price.text); final capacity = int.tryParse(_capacity.text); Navigator.pop(context, _NewListing({'kind': _kind, 'name': _name.text.trim(), 'description': _description.text.trim(), 'city': _city.text.trim(), 'capacity': capacity, 'price_from': price?.toStringAsFixed(2), 'is_published': false}, _photo?.path)); }, child: const Text('Create'))],
      );
}

class _BlockDatesDialog extends StatefulWidget {
  const _BlockDatesDialog({required this.listingName});
  final String listingName;
  @override
  State<_BlockDatesDialog> createState() => _BlockDatesDialogState();
}

class _BlockDatesDialogState extends State<_BlockDatesDialog> {
  DateTime? start;
  DateTime? end;
  final reason = TextEditingController();
  @override
  void dispose() { reason.dispose(); super.dispose(); }
  Future<DateTime?> _pick(DateTime? initial) => showDatePicker(context: context, initialDate: initial ?? DateTime.now(), firstDate: DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day), lastDate: DateTime(DateTime.now().year + 4));
  @override
  Widget build(BuildContext context) => AlertDialog(title: Text('Block ${widget.listingName}'), content: Column(mainAxisSize: MainAxisSize.min, children: [OutlinedButton.icon(onPressed: () async { final picked = await _pick(start); if (picked != null) setState(() => start = picked); }, icon: const Icon(Icons.calendar_today), label: Text(start == null ? 'Start date' : _dateLabel(start!))), const SizedBox(height: 8), OutlinedButton.icon(onPressed: () async { final picked = await _pick(end ?? start); if (picked != null) setState(() => end = picked); }, icon: const Icon(Icons.event), label: Text(end == null ? 'End date' : _dateLabel(end!))), const SizedBox(height: 10), TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason (optional)'))]), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: start == null || end == null || end!.isBefore(start!) ? null : () => Navigator.pop(context, (start: start!, end: end!, reason: reason.text.trim())), child: const Text('Block dates'))]);
}

String _date(DateTime date) => '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String _dateLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
