import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/export_stl.dart';
import '../../application/import_stl.dart';
import '../../application/import_svg.dart';
import '../../application/text_nodes.dart';
import '../../data/engine/rust_text_shaper.dart';
import '../../domain/ports/text_shaper.dart';
import '../../data/engine/rust_svg_importer.dart';
import '../../domain/ports/svg_importer.dart';

import '../../application/scene_evaluator.dart';
import '../../data/engine/rust_cam_engine.dart';
import '../../data/engine/rust_geometry_engine.dart';
import '../../domain/ports/cam_engine.dart';
import '../../domain/ports/geometry_engine.dart';

/// The 3D kernel. Override in tests with a fake: `engineProvider.overrideWithValue(FakeGeometryEngine())`.
final engineProvider = Provider<GeometryEngine>((ref) => const RustGeometryEngine());

final camEngineProvider = Provider<CamEngine>((ref) => const RustCamEngine());

final evaluatorProvider = Provider<SceneEvaluator>((ref) => SceneEvaluator(ref.watch(engineProvider)));

final exportStlProvider = Provider<ExportStl>((ref) => ExportStl(ref.watch(evaluatorProvider), ref.watch(engineProvider)));

final svgImporterProvider = Provider<SvgImporter>((ref) => const RustSvgImporter());

final importSvgProvider = Provider<ImportSvg>((ref) => ImportSvg(ref.watch(svgImporterProvider)));

final importStlProvider = Provider<ImportStl>((ref) => ImportStl(ref.watch(engineProvider)));

/// The bundled font (Roboto, SIL OFL 1.1) lives in the engine plugin's assets.
Future<Uint8List> _loadBundledFont() async {
  final data = await rootBundle.load('packages/empucad_engine/assets/fonts/Roboto.ttf');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// Turns text into outlines. Override in tests with a fake.
final textShaperProvider = Provider<TextShaper>((ref) => RustTextShaper(_loadBundledFont));

final textNodesProvider = Provider<TextNodes>((ref) => TextNodes(ref.watch(textShaperProvider)));
