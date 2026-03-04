import 'package:flutter/material.dart';
import 'package:terpiez/shader_widget.dart';

class TerpiezView extends StatelessWidget {
  const TerpiezView({super.key});

  @override
  Widget build(BuildContext context) {
    final (name, icon) =
        ModalRoute.of(context)!.settings.arguments as (String, IconData);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Details',
          style: Theme.of(context).textTheme.displayMedium,
        ),
        backgroundColor: const Color.fromARGB(255, 183, 93, 199),
        centerTitle: true,
        toolbarHeight: 100.0,
      ),
      body: ShaderWidget(
        child: Center(
          child: OrientationBuilder(
            builder: (context, orientation) {
              return Flex(
                direction: orientation == Orientation.portrait
                    ? Axis.vertical
                    : Axis.horizontal,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  LayoutBuilder(
                    builder: (context, constraint) {
                      return Hero(
                        tag: name,
                        child: Icon(
                          icon,
                          size: orientation == Orientation.portrait
                              ? constraint.biggest.shortestSide / 2
                              : constraint.biggest.shortestSide / 1.5,
                        ),
                      );
                    },
                  ),

                  Padding(
                    padding: EdgeInsets.all(35.0),
                    child: Text(
                      name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
