import 'package:flutter/material.dart';

import 'tutorial_sheet.dart';

/// Punto de entrada único del tutorial (primer inicio y Ajustes): la guía rápida de 4 pasos.
/// `showTutorial` la marca como vista salga como salga el usuario, así nunca vuelve a aparecer sola.
Future<void> launchTutorial(BuildContext context) => showTutorial(context);
