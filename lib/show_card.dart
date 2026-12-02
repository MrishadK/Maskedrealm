import 'package:flutter/material.dart';
import 'models/show_model.dart';
import 'widgets/otaku_widgets.dart';

class ShowCard extends StatelessWidget {
  final ShowModel show;

  const ShowCard({super.key, required this.show});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        leading: OtakuPosterImage(
          imageUrl: show.posterUrl,
          width: 48,
          height: 60,
          borderRadius: BorderRadius.circular(10),
        ),
        title: Text(show.title),
        subtitle: Text('${show.genre} · ${show.status}'),
      ),
    );
  }
}
