import 'package:flutter/widgets.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Catálogo unificado de íconos Phosphor para toda la interfaz del mapa
/// (sin modificar los marcadores cartográficos sobre el lienzo del mapa).
abstract final class CampusUiIcons {
  static const IconData search = PhosphorIconsRegular.magnifyingGlass;
  static const IconData close = PhosphorIconsRegular.x;
  static const IconData sliders = PhosphorIconsRegular.slidersHorizontal;
  static const IconData settings = PhosphorIconsRegular.gearSix;
  static const IconData layers = PhosphorIconsRegular.stack;
  static const IconData satellite = PhosphorIconsRegular.globeHemisphereWest;
  static const IconData streets = PhosphorIconsRegular.mapTrifold;
  static const IconData offline = PhosphorIconsRegular.cloudSlash;
  static const IconData download = PhosphorIconsRegular.cloudArrowDown;
  static const IconData trash = PhosphorIconsRegular.trash;
  static const IconData polygon = PhosphorIconsRegular.polygon;
  static const IconData location = PhosphorIconsRegular.crosshair;
  static const IconData gpsFix = PhosphorIconsRegular.gpsFix;
  static const IconData gpsOff = PhosphorIconsRegular.gpsSlash;
  static const IconData compass = PhosphorIconsRegular.compass;
  static const IconData zoomIn = PhosphorIconsRegular.plus;
  static const IconData zoomOut = PhosphorIconsRegular.minus;
  static const IconData parking = PhosphorIconsRegular.letterCircleP;
  static const IconData alert = PhosphorIconsRegular.warning;
  static const IconData megaphone = PhosphorIconsRegular.megaphone;
  static const IconData ar = PhosphorIconsRegular.cube;
  static const IconData sidebar = PhosphorIconsRegular.sidebarSimple;
  static const IconData caretLeft = PhosphorIconsRegular.caretLeft;
  static const IconData caretRight = PhosphorIconsRegular.caretRight;
  static const IconData walk = PhosphorIconsRegular.personSimpleWalk;
  static const IconData covered = PhosphorIconsRegular.umbrella;
  static const IconData accessible = PhosphorIconsRegular.wheelchair;
  static const IconData vehicle = PhosphorIconsRegular.car;
  static const IconData route = PhosphorIconsRegular.path;
  static const IconData stairs = PhosphorIconsRegular.stairs;
  static const IconData arrive = PhosphorIconsRegular.flagCheckered;
  static const IconData stepsList = PhosphorIconsRegular.listBullets;
  static const IconData origin = PhosphorIconsRegular.signpost;
  static const IconData sun = PhosphorIconsRegular.sun;
  static const IconData moon = PhosphorIconsRegular.moon;
  static const IconData palette = PhosphorIconsRegular.palette;
  static const IconData play = PhosphorIconsRegular.play;
  static const IconData stop = PhosphorIconsRegular.stop;
  static const IconData info = PhosphorIconsRegular.info;
  static const IconData starFilled = PhosphorIconsFill.star;
  static const IconData starOutline = PhosphorIconsRegular.star;
  static const IconData door = PhosphorIconsRegular.doorOpen;
  static const IconData user = PhosphorIconsRegular.userCircle;
  static const IconData school = PhosphorIconsRegular.graduationCap;
  static const IconData thumbsUp = PhosphorIconsRegular.thumbsUp;
  static const IconData pencilSimple = PhosphorIconsRegular.pencilSimple;
  static const IconData check = PhosphorIconsRegular.check;
  static const IconData checkCircle = PhosphorIconsRegular.checkCircle;
  static const IconData building = PhosphorIconsRegular.buildings;
  static const IconData mapPin = PhosphorIconsRegular.mapPin;
  static const IconData allCategories = PhosphorIconsRegular.squaresFour;
  static const IconData cafes = PhosphorIconsRegular.coffee;
  static const IconData libraries = PhosphorIconsRegular.books;
  static const IconData vector = PhosphorIconsRegular.polygon;

  /// Ícono de interfaz por categoría de lugar (solo para paneles, listas y fichas).
  static IconData categoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'faculty':
        return PhosphorIconsRegular.graduationCap;
      case 'library':
      case 'bibliotecas':
        return PhosphorIconsRegular.books;
      case 'cafeterias':
        return PhosphorIconsRegular.coffee;
      case 'parking':
        return PhosphorIconsRegular.letterCircleP;
      case 'sanitarios':
        return PhosphorIconsRegular.toilet;
      case 'cajeros':
        return PhosphorIconsRegular.currencyDollar;
      case 'garitas':
        return PhosphorIconsRegular.shieldCheck;
      case 'admin':
      case 'oficinas':
        return PhosphorIconsRegular.bank;
      case 'laboratorios':
        return PhosphorIconsRegular.flask;
      case 'aulas':
      case 'auditorios':
        return PhosphorIconsRegular.chalkboardTeacher;
      case 'sports':
        return PhosphorIconsRegular.soccerBall;
      case 'green_area':
      case 'garden':
      case 'park':
        return PhosphorIconsRegular.tree;
      case 'cultural':
      case 'monumentos':
        return PhosphorIconsRegular.buildings;
      default:
        return PhosphorIconsRegular.mapPin;
    }
  }
}
