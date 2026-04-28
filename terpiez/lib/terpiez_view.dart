import 'package:flutter/material.dart';
import 'package:terpiez/shader_widget.dart';
import 'package:terpiez/terpie.dart';

class TerpiezView extends StatelessWidget {
  const TerpiezView({super.key});

  @override
  Widget build(BuildContext context) {
    Terpie terpie = ModalRoute.of(context)!.settings.arguments as Terpie;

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
                        tag: terpie.id,
                        child: FutureBuilder<Image>(
                          future: terpie.getFullImage(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                    ConnectionState.done &&
                                snapshot.hasData) {
                              return SizedBox(
                                height: orientation == Orientation.portrait
                                    ? constraint.biggest.shortestSide / 2
                                    : constraint.biggest.shortestSide / 1.5,
                                child: snapshot.data,
                              );
                            }
                            return SizedBox(
                              height: orientation == Orientation.portrait
                                  ? constraint.biggest.shortestSide / 2
                                  : constraint.biggest.shortestSide / 1.5,
                              child: Center(child: CircularProgressIndicator()),
                            );
                          },
                        ),
                      );
                    },
                  ),

                  Padding(
                    padding: EdgeInsets.all(35.0),
                    child: Text(
                      terpie.name,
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
