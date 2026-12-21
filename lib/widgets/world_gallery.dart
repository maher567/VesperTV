// SPDX-License-Identifier: GPL-3.0-only
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

const worldScenes = [
  WorldScene('أفق نيويورك', '1480714378408-67cf0d13bc1b'),
  WorldScene('بحيرة بين الجبال', '1470770841072-f978cf4d019e'),
  WorldScene('أضواء اليابان', '1513407030348-c983a97b98d8'),
  WorldScene('قمم الثلج', '1464822759023-fed622ff2c3b'),
];

class WorldScene {
  const WorldScene(this.title, this.id);
  final String title, id;

  String url(int width) =>
      'https://images.unsplash.com/photo-$id?w=$width&h=${width * 9 ~/ 16}&fit=crop&fm=webp&q=75';

  void open(BuildContext context) {
    var index = worldScenes.indexOf(this);
    int revision = 0;
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => StatefulBuilder(
          builder: (context, update) {
            final scene = worldScenes[index];
            void step(int n) =>
                update(() => index = (index + n) % worldScenes.length);
            return Scaffold(
              backgroundColor: Colors.black,
              appBar: AppBar(
                title: Text(scene.title),
                actions: [
                  IconButton(
                    tooltip: 'السابق',
                    onPressed: () => step(-1),
                    icon: const Icon(Icons.arrow_back_ios_new),
                  ),
                  IconButton(
                    tooltip: 'التالي',
                    onPressed: () => step(1),
                    icon: const Icon(Icons.arrow_forward_ios),
                  ),
                ],
              ),
              body: InteractiveViewer(
                key: ValueKey((scene.id, revision)),
                maxScale: 6,
                child: SizedBox.expand(
                  child: CachedNetworkImage(
                    imageUrl: scene.url(3840),
                    fit: BoxFit.contain,
                    placeholder: (_, __) =>
                        const Center(child: CircularProgressIndicator()),
                    errorWidget: (_, __, ___) => Center(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('إعادة تحميل الصورة'),
                        onPressed: () => update(() => revision++),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
