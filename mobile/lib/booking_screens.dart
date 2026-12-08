import 'package:flutter/material.dart';

import 'api_client.dart';
import 'listing.dart';
import 'theme.dart';

class ListingDetailScreen extends StatefulWidget {
  const ListingDetailScreen({super.key, required this.api, required this.listing});
  final ApiClient api;
  final Listing listing;

  @override
  State<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends State<ListingDetailScreen> {
  late Future<List<Map<String, dynamic>>> _busyFuture;

  @override
  void initState() {
    super.initState();
    _busyFuture = _loadAvailability();
  }

  Future<List<Map<String, dynamic>>> _loadAvailability() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month + 4, 0);
    final result = await widget.api.get('listings/${widget.listing.id}/availability/', query: {
      'start': _date(start),
      'end': _date(end),
    }) as Map<String, dynamic>;
    return (result['busy'] as List<dynamic>).whereType<Map<String, dynamic>>().toList();
  }

  bool _isBusy(DateTime day, List<Map<String, dynamic>> ranges) {
    for (final range in ranges) {
      DateTime? start;
      DateTime? end;
      if (range['start_date'] != null) start = DateTime.tryParse(range['start_date'].toString());
      if (range['end_date'] != null) end = DateTime.tryParse(range['end_date'].toString());
      if (range['start_at'] != null) start = DateTime.tryParse(range['start_at'].toString());
      if (range['end_at'] != null) end = DateTime.tryParse(range['end_at'].toString());
      if (start != null && end != null) {
        final rangeStart = DateTime(start.year, start.month, start.day);
        final rangeEnd = DateTime(end.year, end.month, end.day);
        if (!day.isBefore(rangeStart) && !day.isAfter(rangeEnd)) return true;
      }
    }
    return false;
  }

  Future<void> _book() async {
    final created = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => BookingRequestScreen(api: widget.api, listing: widget.listing)));
    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request sent. It is pending manager confirmation.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    return Scaffold(
      appBar: AppBar(title: Text(listing.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _busyFuture,
        builder: (context, snapshot) {
          final busy = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.only(bottom: 100),
            children: [
              if (listing.imageUrl.isNotEmpty)
                Image.network(listing.imageUrl, height: 245, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _heroPlaceholder())
              else
                _heroPlaceholder(),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(listing.name, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Row(children: [const Icon(Icons.place_outlined, color: plum), const SizedBox(width: 6), Expanded(child: Text([listing.address, listing.city, listing.region].where((s) => s.isNotEmpty).join(', ')))]),
                  if (listing.priceFrom != null) ...[
                    const SizedBox(height: 14),
                    Text('Estimated from ₹${listing.priceFrom!.toStringAsFixed(0)}', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: plum)),
                  ],
                  if (listing.capacity != null) ...[
                    const SizedBox(height: 8),
                    _InfoRow(icon: Icons.groups_outlined, text: 'Up to ${listing.capacity} guests'),
                  ],
                  const SizedBox(height: 24),
                  Text('About this ${listing.kindLabel.toLowerCase()}', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(listing.description.isEmpty ? 'Contact the manager for more details about this listing.' : listing.description),
                  if (listing.facilities.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text('Facilities', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: listing.facilities.map((facility) => Chip(label: Text(facility), backgroundColor: const Color(0xFFF7EFF7))).toList()),
                  ],
                  if (listing.addOns.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text('Optional services', style: Theme.of(context).textTheme.titleLarge),
                    ...listing.addOns.map((item) => ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.add_circle_outline, color: plum), title: Text(item['name']?.toString() ?? 'Service'), trailing: Text(item['price'] == null ? '' : '₹${item['price']}'))),
                  ],
                  const SizedBox(height: 24),
                  Text('Availability', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 5),
                  Text('These dates are indicative. Your booking is only confirmed after the manager accepts your request.', style: TextStyle(color: Colors.grey.shade700)),
                  const SizedBox(height: 14),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                  else if (snapshot.hasError)
                    Text('Could not load availability: ${snapshot.error}', style: TextStyle(color: Theme.of(context).colorScheme.error))
                  else
                    _AvailabilityCalendar(busy: busy, isBusy: _isBusy),
                ]),
              ),
            ],
          );
        },
      ),
      bottomSheet: SafeArea(child: Container(padding: const EdgeInsets.fromLTRB(20, 12, 20, 12), color: Theme.of(context).scaffoldBackgroundColor, child: FilledButton(onPressed: _book, child: const Text('Request booking'))),),
    );
  }

  Widget _heroPlaceholder() => Container(height: 245, color: const Color(0xFFE9D9EB), child: const Center(child: Icon(Icons.celebration_outlined, color: plum, size: 64)));
}

class _AvailabilityCalendar extends StatelessWidget {
  const _AvailabilityCalendar({required this.busy, required this.isBusy});
  final List<Map<String, dynamic>> busy;
  final bool Function(DateTime, List<Map<String, dynamic>>) isBusy;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Column(children: [for (var offset = 0; offset < 3; offset++) _MonthGrid(month: DateTime(now.year, now.month + offset, 1), busy: busy, isBusy: isBusy)]);
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.busy, required this.isBusy});
  final DateTime month;
  final List<Map<String, dynamic>> busy;
  final bool Function(DateTime, List<Map<String, dynamic>>) isBusy;

  @override
  Widget build(BuildContext context) {
    final firstWeekday = month.weekday % 7;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final count = ((firstWeekday + days + 6) ~/ 7) * 7;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Text('${_monthName(month.month)} ${month.year}', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final day in ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                Expanded(
                  child: Center(
                    child: Text(day, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: count,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 2, crossAxisSpacing: 2),
            itemBuilder: (context, index) {
              final dateNum = index - firstWeekday + 1;
              if (dateNum < 1 || dateNum > days) return const SizedBox.shrink();
              final date = DateTime(month.year, month.month, dateNum);
              final unavailable = isBusy(date, busy);
              final isToday = date.year == DateTime.now().year && date.month == DateTime.now().month && date.day == DateTime.now().day;
              return Container(
                decoration: BoxDecoration(color: unavailable ? Colors.grey.shade200 : isToday ? plum.withValues(alpha: .12) : null, shape: BoxShape.circle),
                child: Center(child: Text('$dateNum', style: TextStyle(color: unavailable ? Colors.grey : plum, fontWeight: isToday ? FontWeight.w800 : FontWeight.normal, decoration: unavailable ? TextDecoration.lineThrough : null, fontSize: 12))),
              );
            },
          ),
          const SizedBox(height: 5),
          Row(children: [Container(width: 9, height: 9, decoration: const BoxDecoration(shape: BoxShape.circle, color: plum)), const SizedBox(width: 5), const Text('Available', style: TextStyle(fontSize: 11)), const SizedBox(width: 14), Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.grey.shade400)), const SizedBox(width: 5), const Text('Booked / blocked', style: TextStyle(fontSize: 11))]),
        ]),
      ),
    );
  }
}

class BookingRequestScreen extends StatefulWidget {
  const BookingRequestScreen({super.key, required this.api, required this.listing});
  final ApiClient api;
  final Listing listing;

  @override
  State<BookingRequestScreen> createState() => _BookingRequestScreenState();
}

class _BookingRequestScreenState extends State<BookingRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _guestsController = TextEditingController();
  final _messageController = TextEditingController();
  DateTime? _date;
  TimeOfDay? _time;
  TimeOfDay? _endTime;
  String _eventType = 'wedding';
  final Set<String> _selectedAddOns = {};
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _guestsController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _date ?? now.add(const Duration(days: 14)), firstDate: DateTime(now.year, now.month, now.day), lastDate: DateTime(now.year + 3));
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime({required bool end}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: end
          ? (_endTime ?? const TimeOfDay(hour: 23, minute: 0))
          : (_time ?? const TimeOfDay(hour: 18, minute: 0)),
    );
    if (picked != null) {
      setState(() {
        if (end) {
          _endTime = picked;
        } else {
          _time = picked;
        }
      });
    }
  }

  DateTime? _combine(DateTime date, TimeOfDay? time) => time == null
      ? null
      : DateTime(date.year, date.month, date.day, time.hour, time.minute);

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_date == null || _time == null || _endTime == null) {
      setState(() => _error = 'Choose an event date, start time and end time.');
      return;
    }
    final start = _combine(_date!, _time!)!;
    final end = _combine(_date!, _endTime!)!;
    if (!end.isAfter(start)) {
      setState(() => _error = 'End time must be after start time. Choose a later end time.');
      return;
    }
    setState(() { _submitting = true; _error = null; });
    try {
      await widget.api.post('bookings/', body: {
        'listing': widget.listing.id,
        'event_type': _eventType,
        'start_at': start.toUtc().toIso8601String(),
        'end_at': end.toUtc().toIso8601String(),
        'guests': int.parse(_guestsController.text),
        'add_ons': _selectedAddOns.toList(),
        'message': _messageController.text.trim(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not send request. Please try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    return Scaffold(
      appBar: AppBar(title: const Text('Request booking')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(listing.name, style: Theme.of(context).textTheme.titleMedium), const SizedBox(height: 5), Text('${listing.city}${listing.priceFrom == null ? '' : ' • Estimate from ₹${listing.priceFrom!.toStringAsFixed(0)}'}')]))),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            initialValue: _eventType,
            decoration: const InputDecoration(labelText: 'Event type', prefixIcon: Icon(Icons.celebration_outlined)),
            items: const [DropdownMenuItem(value: 'wedding', child: Text('Wedding')), DropdownMenuItem(value: 'reception', child: Text('Reception')), DropdownMenuItem(value: 'engagement', child: Text('Engagement')), DropdownMenuItem(value: 'birthday', child: Text('Birthday')), DropdownMenuItem(value: 'anniversary', child: Text('Anniversary')), DropdownMenuItem(value: 'other', child: Text('Other'))],
            onChanged: (value) => setState(() => _eventType = value ?? 'wedding'),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.calendar_month_outlined), label: Text(_date == null ? 'Choose event date' : _dateLabel(_date!))),
          const SizedBox(height: 10),
          Row(children: [Expanded(child: OutlinedButton.icon(onPressed: () => _pickTime(end: false), icon: const Icon(Icons.schedule), label: Text(_time?.format(context) ?? 'Start time'))), const SizedBox(width: 10), Expanded(child: OutlinedButton.icon(onPressed: () => _pickTime(end: true), icon: const Icon(Icons.schedule_outlined), label: Text(_endTime?.format(context) ?? 'End time')))]),
          const SizedBox(height: 14),
          TextFormField(controller: _guestsController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Number of guests', prefixIcon: Icon(Icons.groups_outlined)), validator: (value) { final count = int.tryParse(value ?? ''); if (count == null || count < 1) return 'Enter a valid guest count'; if (listing.capacity != null && count > listing.capacity!) return 'This listing fits up to ${listing.capacity} guests'; return null; }),
          if (listing.addOns.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Optional services', style: Theme.of(context).textTheme.titleMedium),
            ...listing.addOns.map((item) { final name = item['name']?.toString() ?? ''; return CheckboxListTile(contentPadding: EdgeInsets.zero, value: _selectedAddOns.contains(name), title: Text(name), subtitle: item['price'] == null ? null : Text('₹${item['price']}'), onChanged: (selected) => setState(() { if (selected == true) { _selectedAddOns.add(name); } else { _selectedAddOns.remove(name); } })); }),
          ],
          const SizedBox(height: 14),
          TextField(controller: _messageController, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'Message to the manager (optional)', alignLabelWithHint: true)),
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF7EFF7), borderRadius: BorderRadius.circular(16)), child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.info_outline, color: plum), SizedBox(width: 10), Expanded(child: Text('This sends a request, not a confirmed booking. The event manager will review it and send their decision.'))])),
          if (_error != null) ...[const SizedBox(height: 12), Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))],
          const SizedBox(height: 20),
          FilledButton(onPressed: _submitting ? null : _submit, child: _submitting ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Send booking request')),
          const SizedBox(height: 30),
        ]),
      ),
    );
  }
}

class CustomerBookingsScreen extends StatefulWidget {
  const CustomerBookingsScreen({super.key, required this.api});
  final ApiClient api;

  @override
  State<CustomerBookingsScreen> createState() => _CustomerBookingsScreenState();
}

class _CustomerBookingsScreenState extends State<CustomerBookingsScreen> {
  late Future<List<dynamic>> _future;
  int? _cancellingId;

  @override
  void initState() { super.initState(); _future = _load(); }

  Future<List<dynamic>> _load() async => await widget.api.get('bookings/') as List<dynamic>;

  Future<void> _cancelBooking(Map<String, dynamic> booking) async {
    final reason = await showCancellationDialog(
      context,
      isConfirmed: booking['status'] == 'confirmed',
      actorIsManager: false,
    );
    if (reason == null || !mounted) return;
    setState(() => _cancellingId = booking['id'] as int);
    try {
      await widget.api.post('bookings/${booking['id']}/cancel/', body: {'reason': reason});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking cancelled. The manager has been notified.')));
      setState(() => _future = _load());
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your bookings'), actions: [IconButton(onPressed: () => setState(() => _future = _load()), icon: const Icon(Icons.refresh))]),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(snapshot.error.toString())));
          final bookings = snapshot.data ?? [];
          if (bookings.isEmpty) return const _EmptyState(icon: Icons.event_note_outlined, title: 'No booking requests yet', message: 'When you request a venue or service, you can track it here.');
          return RefreshIndicator(onRefresh: () async => setState(() => _future = _load()), child: ListView.separated(padding: const EdgeInsets.all(18), itemCount: bookings.length, separatorBuilder: (_, __) => const SizedBox(height: 12), itemBuilder: (context, index) { final booking = bookings[index] as Map<String, dynamic>; final cancellable = booking['status'] == 'pending' || booking['status'] == 'confirmed'; return BookingCard(booking: booking, managerView: false, cancelling: _cancellingId == booking['id'], onCancel: cancellable ? () => _cancelBooking(booking) : null); }));
        },
      ),
    );
  }
}

/// Asks the user to confirm a cancellation and optionally give a reason.
/// Returns the reason (possibly empty), or null if the dialog was dismissed.
Future<String?> showCancellationDialog(
  BuildContext context, {
  required bool isConfirmed,
  required bool actorIsManager,
}) {
  final message = actorIsManager
      ? 'This will cancel the confirmed booking and free the date. The customer will be notified.'
      : isConfirmed
          ? 'This will cancel your confirmed booking and free the date. The manager will be notified.'
          : 'This will withdraw your booking request. The manager will be notified.';
  return showDialog<String>(
    context: context,
    builder: (context) => _CancellationDialog(message: message),
  );
}

class _CancellationDialog extends StatefulWidget {
  const _CancellationDialog({required this.message});
  final String message;

  @override
  State<_CancellationDialog> createState() => _CancellationDialogState();
}

class _CancellationDialogState extends State<_CancellationDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.message),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                  hintText: 'Share a short reason for the other party',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep booking')),
          FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Cancel booking'),
          ),
        ],
      );
}

class BookingCard extends StatelessWidget {
  const BookingCard({super.key, required this.booking, required this.managerView, this.onCancel, this.cancelling = false});
  final Map<String, dynamic> booking;
  final bool managerView;
  final VoidCallback? onCancel;
  final bool cancelling;

  @override
  Widget build(BuildContext context) {
    final status = booking['status']?.toString() ?? 'pending';
    final statusInfo = switch (status) {
      'confirmed' => (Colors.green.shade700, 'Confirmed'),
      'declined' => (Colors.red.shade700, 'Declined'),
      'cancelled' => (Colors.grey.shade700, 'Cancelled'),
      _ => (const Color(0xFF9A6B00), 'Awaiting manager')
    };
    final start = DateTime.tryParse(booking['start_at']?.toString() ?? '')?.toLocal();
    final cancellable = onCancel != null && (status == 'pending' || status == 'confirmed');
    final cancelledByRole = booking['cancelled_by_role']?.toString();
    final cancelledByLabel = switch (cancelledByRole) {
      'manager' => managerView ? 'Cancelled by you' : 'Cancelled by the manager',
      'customer' => managerView ? 'Cancelled by the customer' : 'Cancelled by you',
      _ => null
    };
    return Card(
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(booking['listing_name']?.toString() ?? 'Event listing', style: Theme.of(context).textTheme.titleMedium)), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: statusInfo.$1.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)), child: Text(statusInfo.$2, style: TextStyle(color: statusInfo.$1, fontSize: 12, fontWeight: FontWeight.w700)))]),
        const SizedBox(height: 10),
        if (start != null) _InfoRow(icon: Icons.calendar_month_outlined, text: '${_dateLabel(start)} • ${_timeLabel(start)}'),
        _InfoRow(icon: Icons.groups_outlined, text: '${booking['guests']} guests • ${booking['event_type']}'),
        if (managerView && booking['customer_email'] != null) _InfoRow(icon: Icons.mail_outline, text: booking['customer_email'].toString()),
        if ((booking['manager_response'] as String? ?? '').isNotEmpty) ...[const SizedBox(height: 8), Text('Manager note: ${booking['manager_response']}')],
        if (status == 'cancelled' && cancelledByLabel != null) ...[const SizedBox(height: 8), Text(cancelledByLabel)],
        if (status == 'cancelled' && (booking['cancellation_reason'] as String? ?? '').isNotEmpty) ...[const SizedBox(height: 4), Text('Cancellation note: ${booking['cancellation_reason']}')],
        if (!managerView && status == 'pending') ...[const SizedBox(height: 8), const Text('This is a request, not a confirmed booking. The manager will review it.')],
        if (cancellable) ...[
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: cancelling ? null : onCancel,
              icon: cancelling ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.cancel_outlined),
              label: Text(status == 'pending' && !managerView ? 'Cancel request' : 'Cancel booking'),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
            ),
          ),
        ],
      ])),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: plum, size: 50), const SizedBox(height: 14), Text(title, style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 7), Text(message, textAlign: TextAlign.center)])));
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(top: 7), child: Row(children: [Icon(icon, size: 18, color: plum), const SizedBox(width: 8), Expanded(child: Text(text))]));
}

String _date(DateTime date) => '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String _dateLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')} ${_monthName(date.month)} ${date.year}';
String _timeLabel(DateTime date) => '${(date.hour % 12 == 0 ? 12 : date.hour % 12).toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
String _monthName(int month) => const ['', 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][month];
