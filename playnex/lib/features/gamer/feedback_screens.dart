import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

class Stars extends StatelessWidget {
  final num value;
  final double size;
  const Stars(this.value, {super.key, this.size = 18});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
            5, (i) => Icon(i < value.round() ? Icons.star_rounded : Icons.star_border_rounded, size: size, color: PX.warning)),
      );
}

class FeedbackFormScreen extends ConsumerStatefulWidget {
  final String bookingId;
  const FeedbackFormScreen({super.key, required this.bookingId});
  @override
  ConsumerState<FeedbackFormScreen> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends ConsumerState<FeedbackFormScreen> {
  int _rating = 5;
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final ok = await guard(
        context,
        () => Api.i.post('/feedback', body: {
              'bookingId': widget.bookingId,
              'rating': _rating,
              if (_comment.text.trim().isNotEmpty) 'comment': _comment.text.trim(),
            }),
        ok: 'Thanks for your feedback!');
    if (mounted) setState(() => _busy = false);
    if (ok) {
      ref.invalidate(feedbackSummaryProvider);
      ref.invalidate(myFeedbackProvider);
      if (mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Rate your session')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 42,
                onPressed: () => setState(() => _rating = i),
                icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_border_rounded, color: PX.warning),
              ),
          ]),
          const SizedBox(height: 16),
          PxField(_comment, 'Comment (optional)', maxLines: 4),
          PxButton('Submit feedback', loading: _busy, onPressed: _submit),
          const SizedBox(height: 10),
          Text('Only completed bookings can be reviewed, once each. New reviews may need approval before they appear publicly.',
              style: TextStyle(color: PX.muted, fontSize: 12)),
        ]),
      );
}

class ReviewsScreen extends ConsumerWidget {
  const ReviewsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(feedbackSummaryProvider);
    final list = ref.watch(feedbackListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Ratings & reviews')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        summary.when(
          data: (s) => PxCard(
            child: Row(children: [
              Text(numOf(s['averageRating']).toStringAsFixed(1), style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w900)),
              const SizedBox(width: 16),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Stars(numOf(s['averageRating']), size: 22),
                Text('${s['totalReviews']} reviews', style: TextStyle(color: PX.muted)),
              ]),
            ]),
          ),
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(e.toString()),
        ),
        list.when(
          data: (items) => items.isEmpty
              ? const EmptyState(Icons.rate_review_rounded, 'No reviews yet')
              : Column(
                  children: items
                      .map((f) => PxCard(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text(sv(f['user'] == null ? 'Gamer' : f['user']['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
                                Stars(numOf(f['rating'])),
                              ]),
                              if (sv(f['comment']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(sv(f['comment']))),
                              const SizedBox(height: 6),
                              Text(fmtDate(f['createdAt']), style: TextStyle(color: PX.muted, fontSize: 11)),
                            ]),
                          ))
                      .toList()),
          loading: () => const SizedBox.shrink(),
          error: (e, _) => ErrorView(e.toString()),
        ),
      ]),
    );
  }
}
