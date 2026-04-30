import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:terpiez/shader_widget.dart';
import 'package:terpiez/terpie.dart';

class TerpiezView extends StatelessWidget {
  const TerpiezView({super.key, this.terpie});

  final Terpie? terpie;

  @override
  Widget build(BuildContext context) {
    final currentTerpie = terpie;
    if (currentTerpie == null) {
      return const Scaffold(body: Center(child: Text('Missing Terpie data.')));
    }

    double totLat = 0;
    double totLon = 0;

    for (LatLng loc in currentTerpie.locations) {
      totLat += loc.latitude;
      totLon += loc.longitude;
    }

    LatLng mapCenter = LatLng(
      totLat / currentTerpie.locations.length,
      totLon / currentTerpie.locations.length,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          currentTerpie.name,
          style: TextStyle(fontSize: 32.0, letterSpacing: 2.0),
        ),
        backgroundColor: const Color.fromARGB(255, 183, 93, 199),
        centerTitle: true,
        toolbarHeight: 100.0,
      ),
      body: ShaderWidget(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraint) {
              return OrientationBuilder(
                builder: (context, orientation) {
                  final maxHeight = constraint.maxHeight * 0.4;
                  return Flex(
                    direction: orientation == Orientation.portrait
                        ? Axis.vertical
                        : Axis.horizontal,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: maxHeight,
                        child: Flex(
                          direction: orientation == Orientation.portrait
                              ? Axis.horizontal
                              : Axis.vertical,
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Hero(
                              tag: currentTerpie.id,
                              child: FutureBuilder<Image>(
                                future: currentTerpie.getFullImage(),
                                builder: (context, snapshot) {
                                  if (snapshot.connectionState ==
                                          ConnectionState.done &&
                                      snapshot.hasData) {
                                    return SizedBox(
                                      width: orientation == Orientation.portrait
                                          ? constraint.biggest.shortestSide /
                                                2.5
                                          : constraint.biggest.shortestSide / 2,
                                      child: snapshot.data,
                                    );
                                  }
                                  return SizedBox(
                                    height: orientation == Orientation.portrait
                                        ? constraint.biggest.shortestSide / 2
                                        : constraint.biggest.shortestSide / 1.5,
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),

                      Padding(
                        padding: EdgeInsets.all(10.0),
                        child: LayoutBuilder(
                          builder: (context, constraint) => Container(
                            width: constraint.biggest.width / 1.5,
                            padding: EdgeInsets.symmetric(
                              horizontal: 16.0,
                              vertical: 8.0,
                            ),
                            color: Colors.white,
                            child: Text(
                              currentTerpie.description,
                              style: TextStyle(fontSize: 12.0),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
