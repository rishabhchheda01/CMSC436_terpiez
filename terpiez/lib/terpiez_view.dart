import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:terpiez/shader_widget.dart';
import 'package:terpiez/terpie.dart';

class TerpiezView extends StatelessWidget {
  const TerpiezView({super.key, this.terpie});

  final Terpie? terpie;

  BoxDecoration _panelDecoration() {
    return BoxDecoration(
      color: Colors.white.withAlpha(220),
      borderRadius: BorderRadius.circular(16.0),
    );
  }

  Widget _buildImagePanel(Terpie currentTerpie) {
    return DecoratedBox(
      decoration: _panelDecoration(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.0),
        child: Hero(
          tag: currentTerpie.id,
          child: FutureBuilder<Image>(
            future: currentTerpie.getFullImage(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.done &&
                  snapshot.hasData) {
                return Center(
                  child: FittedBox(fit: BoxFit.contain, child: snapshot.data),
                );
              }
              return const Center(child: CircularProgressIndicator());
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMapPanel(
    Terpie currentTerpie,
    LatLng mapCenter,
    bool hasLocations,
  ) {
    return DecoratedBox(
      decoration: _panelDecoration(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.0),
        child: hasLocations
            ? FlutterMap(
                options: MapOptions(
                  initialCenter: mapCenter,
                  initialZoom: 16.0,
                  keepAlive: false,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'edu.umd.terpiez',
                  ),
                  MarkerLayer(
                    markers: currentTerpie.locations
                        .map(
                          (location) => Marker(
                            point: location,
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.location_on,
                              color: Colors.red,
                              size: 36,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              )
            : Container(
                color: Colors.black12,
                alignment: Alignment.center,
                child: const Text('No capture locations yet'),
              ),
      ),
    );
  }

  Widget _buildDescriptionPanel(String description) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: _panelDecoration(),
      child: Text(description, style: const TextStyle(fontSize: 12.0)),
    );
  }

  Widget _buildStatTile(MapEntry<String, int>? entry) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: Colors.purple.withAlpha(20),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: Colors.purple.withAlpha(70)),
      ),
      child: Text(
        entry == null ? '' : '${entry.key}: ${entry.value}',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13.0),
      ),
    );
  }

  Widget _buildStatsPortrait(
    BuildContext context,
    List<MapEntry<String, int>> statsEntries,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: _panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Stats', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12.0),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12.0,
            crossAxisSpacing: 12.0,
            childAspectRatio: 2.2,
            children: List.generate(4, (index) {
              final entry = index < statsEntries.length
                  ? statsEntries[index]
                  : null;
              return _buildStatTile(entry);
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsLandscape(
    BuildContext context,
    List<MapEntry<String, int>> statsEntries,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      decoration: _panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Stats', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12.0),
          SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: Column(
              children: [
                for (var index = 0; index < 4; index++) ...[
                  if (index != 0) const SizedBox(width: 12.0),
                  SizedBox(
                    width: 180,
                    child: _buildStatTile(
                      index < statsEntries.length ? statsEntries[index] : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentTerpie = terpie;
    if (currentTerpie == null) {
      return const Scaffold(body: Center(child: Text('Missing Terpie data.')));
    }

    double totLat = 0;
    double totLon = 0;

    for (final loc in currentTerpie.locations) {
      totLat += loc.latitude;
      totLon += loc.longitude;
    }

    final hasLocations = currentTerpie.locations.isNotEmpty;
    final mapCenter = hasLocations
        ? LatLng(
            totLat / currentTerpie.locations.length,
            totLon / currentTerpie.locations.length,
          )
        : const LatLng(0, 0);
    final statsEntries = currentTerpie.stats.entries.toList();

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: Colors.pink.shade600,
        title: Text(
          currentTerpie.name,
          style: const TextStyle(fontSize: 40.0, fontWeight: FontWeight.w600),
        ),
      ),
      body: ShaderWidget(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraint) {
              return OrientationBuilder(
                builder: (context, orientation) {
                  final isLandscape = orientation == Orientation.landscape;
                  if (!isLandscape) {
                    return SizedBox(
                      height: constraint.maxHeight,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: constraint.maxHeight * 0.35,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 16.0),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8.0,
                                        ),
                                        child: _buildImagePanel(currentTerpie),
                                      ),
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          left: 8.0,
                                        ),
                                        child: _buildMapPanel(
                                          currentTerpie,
                                          mapCenter,
                                          hasLocations,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Container(
                              margin: const EdgeInsets.only(bottom: 16.0),
                              child: _buildDescriptionPanel(
                                currentTerpie.description,
                              ),
                            ),
                            _buildStatsPortrait(context, statsEntries),
                          ],
                        ),
                      ),
                    );
                  }

                  return SizedBox(
                    height: constraint.maxHeight,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12.0),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: _buildImagePanel(currentTerpie),
                                  ),
                                  const SizedBox(height: 12.0),
                                  Expanded(
                                    child: _buildMapPanel(
                                      currentTerpie,
                                      mapCenter,
                                      hasLocations,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.0,
                              ),
                              child: _buildDescriptionPanel(
                                currentTerpie.description,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 12.0),
                              child: _buildStatsLandscape(
                                context,
                                statsEntries,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
