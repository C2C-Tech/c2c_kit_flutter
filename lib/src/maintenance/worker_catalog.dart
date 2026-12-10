import 'package:flutter/material.dart';

/// Trade niches collected for a Handwerker profile. [id] is the API value.
enum WorkerNiche {
  roofer(
    id: 'roofer',
    titleEn: 'Roofer',
    titleDe: 'Dachdecker',
    icon: Icons.roofing_outlined,
  ),
  facadeBuilder(
    id: 'facade_builder',
    titleEn: 'Facade Builder',
    titleDe: 'Fassadenbauer',
    icon: Icons.house_siding_outlined,
  ),
  electrician(
    id: 'electrician',
    titleEn: 'Electrician',
    titleDe: 'Elektriker',
    icon: Icons.electrical_services_outlined,
  ),
  plumber(
    id: 'plumber',
    titleEn: 'Plumber (Gas-Water)',
    titleDe: 'Sanitär (Gas-Wasser)',
    icon: Icons.water_drop_outlined,
  ),
  heatingBuilder(
    id: 'heating_builder',
    titleEn: 'Heating Builder',
    titleDe: 'Heizungsbauer',
    icon: Icons.thermostat_outlined,
  ),
  painter(
    id: 'painter',
    titleEn: 'Painter',
    titleDe: 'Maler',
    icon: Icons.format_paint_outlined,
  ),
  floorLayer(
    id: 'floor_layer',
    titleEn: 'Floor Layer',
    titleDe: 'Bodenleger',
    icon: Icons.grid_view_rounded,
  ),
  tiler(
    id: 'tiler',
    titleEn: 'Tiler',
    titleDe: 'Fliesenleger',
    icon: Icons.grid_on_outlined,
  ),
  drywallBuilder(
    id: 'drywall_builder',
    titleEn: 'Drywall Builder',
    titleDe: 'Trockenbauer',
    icon: Icons.dashboard_outlined,
  ),
  mason(
    id: 'mason',
    titleEn: 'Mason',
    titleDe: 'Maurer',
    icon: Icons.foundation_outlined,
  ),
  windowBuilder(
    id: 'window_builder',
    titleEn: 'Window Builder',
    titleDe: 'Fensterbauer',
    icon: Icons.window_outlined,
  ),
  doorBuilder(
    id: 'door_builder',
    titleEn: 'Door Builder',
    titleDe: 'Türenbauer',
    icon: Icons.door_front_door_outlined,
  ),
  locksmithMetalworker(
    id: 'locksmith_metalworker',
    titleEn: 'Locksmith / Metalworker',
    titleDe: 'Schlosser / Metallbauer',
    icon: Icons.build_outlined,
  ),
  landscaping(
    id: 'landscaping',
    titleEn: 'Garden & Landscaping',
    titleDe: 'Garten- und Landschaftsbau',
    icon: Icons.grass_outlined,
  ),
  buildingCleaning(
    id: 'building_cleaning',
    titleEn: 'Building Cleaning',
    titleDe: 'Gebäudereinigung',
    icon: Icons.cleaning_services_outlined,
  ),
  pestControl(
    id: 'pest_control',
    titleEn: 'Pest Control',
    titleDe: 'Schädlingsbekämpfung',
    icon: Icons.pest_control_outlined,
  ),
  moldWaterDamage(
    id: 'mold_water_damage',
    titleEn: 'Mold & Water Damage Restoration',
    titleDe: 'Schimmel- und Wasserschadensanierung',
    icon: Icons.water_damage_outlined,
  ),
  caretakerService(
    id: 'caretaker_service',
    titleEn: 'Caretaker Service',
    titleDe: 'Hausmeisterservice',
    icon: Icons.handyman_outlined,
  ),
  assessorExpert(
    id: 'assessor_expert',
    titleEn: 'Assessor / Expert',
    titleDe: 'Gutachter / Sachverständiger',
    icon: Icons.assignment_outlined,
  );

  const WorkerNiche({
    required this.id,
    required this.titleEn,
    required this.titleDe,
    required this.icon,
  });

  final String id;
  final String titleEn;
  final String titleDe;
  final IconData icon;

  String title(bool isGerman) => isGerman ? titleDe : titleEn;

  static WorkerNiche? fromId(String id) {
    for (final WorkerNiche type in WorkerNiche.values) {
      if (type.id == id) return type;
    }
    return null;
  }
}

enum WorkerQualification {
  technician(id: 'technician'),
  master(id: 'master');

  const WorkerQualification({required this.id});

  final String id;

  static WorkerQualification? fromId(String id) {
    for (final WorkerQualification value in WorkerQualification.values) {
      if (value.id == id) return value;
    }
    return null;
  }
}
