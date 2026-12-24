import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LayerId {
  flights,
  satellites,
  ships,
  wildfire,
  seismic,
  weather,
  cameras,
  avalanche,
}

class LayerDef {
  final LayerId id;
  final String label;
  final bool partial; // spec §2.2 — cameras and avalanche are "partial"

  const LayerDef(this.id, this.label, {this.partial = false});
}

const List<LayerDef> kLayerDefs = [
  LayerDef(LayerId.flights, 'FLIGHTS'),
  LayerDef(LayerId.satellites, 'SATELLITES'),
  LayerDef(LayerId.ships, 'SHIPS'),
  LayerDef(LayerId.wildfire, 'WILDFIRE'),
  LayerDef(LayerId.seismic, 'SEISMIC'),
  LayerDef(LayerId.weather, 'WEATHER'),
  LayerDef(LayerId.cameras, 'CAMERAS', partial: true),
  LayerDef(LayerId.avalanche, 'AVALANCHE', partial: true),
];

final activeLayersProvider =
StateProvider<Set<LayerId>>((ref) => <LayerId>{
  LayerId.flights,
  LayerId.satellites,
  LayerId.ships,
  LayerId.seismic,
  LayerId.cameras,
  LayerId.weather,
});