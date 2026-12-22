import '../../features/timer/domain/timer_models.dart';
import '../theme/tag_palette.dart';

const seedTags = [
  WorkTag(id: 'deep-work', name: 'Deep Work', colorHex: TagPalette.neutral),
  WorkTag(
    id: 'coding',
    name: 'Coding',
    colorHex: TagPalette.blue,
    sortOrder: 1,
  ),
  WorkTag(
    id: 'study',
    name: 'Study',
    colorHex: TagPalette.violet,
    sortOrder: 2,
  ),
  WorkTag(
    id: 'reading',
    name: 'Reading',
    colorHex: TagPalette.green,
    sortOrder: 3,
  ),
];
