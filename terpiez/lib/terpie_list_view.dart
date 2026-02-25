import 'package:flutter/material.dart';
import 'package:terpiez/terpiez_view.dart';

class TerpieView extends StatelessWidget {
  final List<String> items;
  final List<IconData> icons;
  const TerpieView({super.key, required this.items, required this.icons});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final terpie = items[index];
          final icon = icons[index];

          return ListTile(
            title: Text(terpie),
            leading: Hero(tag: terpie, child: Icon(icon)),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TerpiezView(),
                  settings: RouteSettings(arguments: (terpie, icon)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
